import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/local_database/service_attendants/service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/created/created_service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/deleted/deleted_service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/updated/updated_service_attendants_func.dart';
import 'package:stockall/local_database/service_records/service_records_func.dart';
import 'package:stockall/providers/service_attendants_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';

import 'service_records_env.dart';

// Service attendants: saved on the device first, then uploaded, with
// nothing lost offline or while uploading.
final attendants = ServiceAttendantsProvider();

ServiceAttendant attendant(String uuid, {String name = 'Bola'}) =>
    ServiceAttendant(uuid: uuid, shopId: 1, name: name);

Map<String, dynamic>? onServer(String uuid) =>
    server.table('service_attendants')[uuid];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpServiceRecords);

  setUp(() async {
    await resetServiceRecords();
    await ServiceAttendantsFunc().clear();
    await CreatedServiceAttendantsFunc().clear();
    await UpdatedServiceAttendantsFunc().clear();
    await DeletedServiceAttendantsFunc().clear();
    await attendants.getAttendantsOffline();
  });

  test('added and edited offline, then uploaded as one create', () async {
    expect(await attendants.createAttendant(attendant('a1')), 1);
    expect(
      await attendants.updateAttendant(
        attendants.attendantByUuid('a1')!.copyWith(
          name: 'Bola A',
          isActive: false,
        ),
      ),
      1,
    );
    expect(UpdatedServiceAttendantsFunc().getAll(), isEmpty);

    goOnline();
    await attendants.createServiceAttendantsSync();
    expect(onServer('a1')!['name'], 'Bola A');
    expect(onServer('a1')!['is_active'], false);
    expect(ServiceAttendantsFunc().hasPendingChanges(), isFalse);
  });

  test('a change made during the upload goes up too', () async {
    await attendants.createAttendant(attendant('a1'));
    goOnline();
    server.onWrite = (method, table) async {
      server.onWrite = null;
      await attendants.updateAttendant(
        attendants.attendantByUuid('a1')!.copyWith(name: 'Renamed'),
      );
    };
    await attendants.createServiceAttendantsSync();
    await attendants.createServiceAttendantsSync();
    expect(onServer('a1')!['name'], 'Renamed');
    expect(attendants.attendantByUuid('a1')!.name, 'Renamed');
  });

  test('one added and deleted offline never reaches the server', () async {
    await attendants.createAttendant(attendant('a1'));
    expect(await attendants.deleteAttendant(attendants.attendantsMain.single), 1);
    expect(ServiceAttendantsFunc().hasPendingChanges(), isFalse);
    expect(attendants.attendantsMain, isEmpty);
  });

  test('a delete is queued offline and then removes the row', () async {
    await attendants.createAttendant(attendant('a1'));
    goOnline();
    await attendants.createServiceAttendantsSync();
    goOffline();
    expect(await attendants.deleteAttendant(attendants.attendantsMain.single), 1);
    expect(onServer('a1'), isNotNull);
    goOnline();
    await attendants.deleteServiceAttendantsSync();
    expect(onServer('a1'), isNull);
  });

  test('a failed upload stays queued', () async {
    await attendants.createAttendant(attendant('a1'));
    goOnline();
    server.failing.add('service_attendants');
    await attendants.createServiceAttendantsSync();
    expect(CreatedServiceAttendantsFunc().contains('a1'), isTrue);
  });

  test('can\'t be deleted with bookings to do; past ones keep the name',
      () async {
    await attendants.createAttendant(attendant('a1'));
    final ahead = newRecord().copyWith(
      attendantUuid: 'a1',
      attendantName: 'Bola',
    );
    final from = DateTime.now().subtract(const Duration(days: 2));
    final past = newRecord(start: from).copyWith(
      attendantUuid: 'a1',
      attendantName: 'Bola',
    );
    await ServiceRecordsFunc().put(ahead);
    await ServiceRecordsFunc().put(past);
    await records.loadOffline();

    expect(attendants.openBookingsOf('a1').single.uuid, ahead.uuid);
    expect(await attendants.deleteAttendant(attendants.attendantsMain.single), 0);
    expect(attendants.attendantsMain, hasLength(1));

    await ServiceRecordsFunc().delete(ahead.uuid);
    await records.loadOffline();
    expect(await attendants.deleteAttendant(attendants.attendantsMain.single), 1);
    expect(stored(past.uuid).attendantLabel, 'Bola');
  });

  test('online, the list comes from the server once nothing waits', () async {
    final shop = ShopProvider().userShops.single;
    shop.manageServices = true;
    SubscriptionProvider().subscription = SubscriptionClass(
      plan: 5,
      oldPlan: 5,
      email: '',
    );
    addTearDown(() {
      shop.manageServices = false;
      SubscriptionProvider().subscription = null;
    });
    server.table('service_attendants')['s1'] =
        attendant('s1', name: 'From Server').toJson();
    await attendants.createAttendant(attendant('a1'));
    goOnline();
    expect((await attendants.getAttendants()).map((a) => a.uuid), ['a1']);
    await attendants.createServiceAttendantsSync();
    expect((await attendants.getAttendants()).map((a) => a.name), [
      'Bola',
      'From Server',
    ]);
  });
}
