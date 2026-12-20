import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/providers/service_attendants_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import 'service_records_env.dart';

// Saving bookings with attendants: what is refused, what the server knows
// that this device doesn't, and giving bookings to someone else.

final _ada = ServiceAttendant(uuid: 'att-ada', shopId: 1, name: 'Ada');
final _bola = ServiceAttendant(uuid: 'att-bola', shopId: 1, name: 'Bola');

// Tomorrow at ten, so nothing is running or in the past.
final _ten = () {
  final t = DateTime.now().add(const Duration(days: 1));
  return DateTime(t.year, t.month, t.day, 10);
}();

ServiceRecord _with(
  ServiceAttendant attendant, {
  int afterHours = 0,
  String serviceUuid = 'svc-hair',
}) => newRecord(
  serviceUuid: serviceUuid,
  start: _ten.add(Duration(hours: afterHours)),
).copyWith(attendantUuid: attendant.uuid, attendantName: attendant.name);

Future<void> _seedServices(List<ServiceModel> services) async {
  await ServicesFunc().insertAllServices(1, services);
  await ServicesProvider().loadServicesOffline(1);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpServiceRecords);
  setUp(() async {
    await resetServiceRecords();
    ServiceAttendantsProvider().attendantsMain = [_ada, _bola];
  });

  Future<bool> save(ServiceRecord record) async =>
      (await records.createServiceRecordWithPayment(
        record: record,
        payments: const [],
      )).isOk;

  test('two attendants can do one service at the same time', () async {
    expect(await save(_with(_ada)), isTrue);
    expect(await save(_with(_bola)), isTrue);
    final again = await records.createServiceRecordWithPayment(
      record: _with(_ada, serviceUuid: 'svc-nails'),
      payments: const [],
    );
    expect(again.isOk, isFalse);
    expect(again.error, 'Ada already has a booking at that time.');
  });

  test('a booking only the server has is seen before saving', () async {
    final other = _with(_ada);
    server.table('service_records')[other.uuid] = other.toJson();

    goOnline();
    expect(await save(_with(_ada)), isFalse);
    expect(records.recordByUuid(other.uuid), isNotNull);
    expect(await save(_with(_bola)), isTrue);
  });

  test('offline it saves, and both are flagged after the sync', () async {
    final other = _with(_ada);
    server.table('service_records')[other.uuid] = other.toJson();

    final mine = _with(_ada);
    expect(await save(mine), isTrue);
    expect(records.clashesOf(mine), isEmpty);

    goOnline();
    await records.syncPending();
    await records.fetchServiceRecords(shopIdOverride: 1);
    final a = records.recordByUuid(mine.uuid)!;
    final b = records.recordByUuid(other.uuid)!;
    expect(records.clashesOf(a).map((r) => r.uuid), [other.uuid]);
    expect(records.clashesOf(b).map((r) => r.uuid), [mine.uuid]);

    // Giving one to someone else clears both.
    final moved = await records.editServiceRecord(
      a.copyWith(
        clearAttendant: true,
        attendantUuid: _bola.uuid,
        attendantName: _bola.name,
      ),
    );
    expect(moved.isOk, isTrue);
    expect(records.clashesOf(records.recordByUuid(mine.uuid)!), isEmpty);
    expect(records.clashesOf(records.recordByUuid(other.uuid)!), isEmpty);
  });

  test('a service with attendants shows who is free including Myself', () async {
    final service = newService()..attendantUuids = [_ada.uuid, _bola.uuid];
    expect(records.availabilityOf(service, at: _ten).label, '3 of 3 free');
    await save(_with(_ada));
    expect(records.availabilityOf(service, at: _ten).label, '2 of 3 free');
    await save(_with(_bola));
    expect(records.availabilityOf(service, at: _ten).label, '1 of 3 free');
    // Only Fully Booked once Myself is also booked.
    final myUserId = UserProvider().currentUserMain!.userId!;
    final me = newRecord(
      serviceUuid: 'svc-hair',
      start: _ten,
    ).copyWith(attendantUserId: myUserId, attendantName: 'Owner');
    expect(await save(me), isTrue);
    expect(records.availabilityOf(service, at: _ten).label, 'Fully Booked');
    // Deleted from the list: the service is back to one at a time.
    ServiceAttendantsProvider().attendantsMain = [];
    expect(
      records
          .availabilityOf(service, at: _ten.add(const Duration(days: 3)))
          .label,
      'Available',
    );
  });

  test('a single booking can assign two attendants and blocks both', () async {
    final pair = newRecord(
      serviceUuid: 'svc-hair',
      start: _ten,
    ).copyWith(
      attendantUuid: ServiceRecord.encodeAttendantUuids([_ada.uuid, _bola.uuid]),
      attendantName: 'Ada, Bola',
    );
    expect(await save(pair), isTrue);
    expect(await save(_with(_ada)), isFalse);
    expect(await save(_with(_bola)), isFalse);
  });

  test('reassigning moves what the other can take', () async {
    await _seedServices([
      newService()..attendantUuids = [_ada.uuid, _bola.uuid],
      newService(uuid: 'svc-nails', name: 'Nails')
        ..attendantUuids = [_ada.uuid],
    ]);
    final free = _with(_ada);
    final taken = _with(_ada, afterHours: 2);
    final nails = _with(_ada, afterHours: 4, serviceUuid: 'svc-nails');
    for (final r in [free, taken, nails, _with(_bola, afterHours: 2)]) {
      expect(await save(r), isTrue);
    }

    final res = await records.reassignBookings(
      fromAttendantUuid: _ada.uuid,
      to: _bola,
    );
    expect((res.moved, res.stayed), (1, 2));
    expect(stored(free.uuid).attendantUuid, _bola.uuid);
    expect(stored(free.uuid).attendantName, 'Bola');
    expect(stored(taken.uuid).attendantUuid, _ada.uuid);
    expect(stored(nails.uuid).attendantUuid, _ada.uuid);
  });
}
