import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/created/created_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/deleted/deleted_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/updated/updated_service_records_func.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/providers/services_provider.dart';

import 'service_records_env.dart';

// Nothing is lost between a device and the server: services made and
// edited offline, changes made during an upload, and two devices changing
// one booking.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpServiceRecords);
  setUp(resetServiceRecords);

  // A booking already on the server and on this device, nothing queued.
  Future<String> syncedRecord() async {
    final record = newRecord();
    await records.createServiceRecordWithPayment(record: record);
    goOnline();
    await records.syncPending();
    goOffline();
    expect(CreatedServiceRecordsFunc().getAll(), isEmpty);
    expect(server.table('service_records'), contains(record.uuid));
    return record.uuid;
  }

  // A change made while the connection has dropped for a moment, so its
  // own upload doesn't start.
  Future<void> whileDisconnected(Future<void> Function() change) async {
    goOffline();
    await change();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    goOnline();
  }

  group('a service made offline', () {
    test('then edited offline still reaches the server', () async {
      final services = ServicesProvider();
      final service = newService();
      expect(await services.createService(service), isTrue);
      service.price = 6000;
      expect(await services.updateService(service), isTrue);

      goOnline();
      await services.fetchServices(shopId: 1);
      expect(server.table('services')['svc-hair']?['price'], 6000);
      expect(services.services.map((s) => s.uuid), contains('svc-hair'));
    });

    test('then edited online before it synced keeps the edit', () async {
      final services = ServicesProvider();
      final service = newService();
      await services.createService(service);
      goOnline();
      service.price = 7000;
      await services.updateService(service);
      await services.syncPendingOperations();
      expect(server.table('services')['svc-hair']?['price'], 7000);
      expect(ServicesFunc().isSynced(), isTrue);
    });

    test('then deleted online before it synced stays deleted', () async {
      final services = ServicesProvider();
      await services.createService(newService());
      goOnline();
      await services.deleteService('svc-hair', 1);
      await services.syncPendingOperations();
      expect(server.table('services'), isEmpty);
      expect(ServicesFunc().isSynced(), isTrue);
    });

    test('stays on the device when the upload fails', () async {
      final services = ServicesProvider();
      await services.createService(newService());
      goOnline();
      server.failing.add('services');
      await services.fetchServices(shopId: 1);
      expect(services.services.map((s) => s.uuid), contains('svc-hair'));
      expect(ServicesFunc().isSynced(), isFalse);
    });
  });

  group('a change made while the last one uploads', () {
    test('is uploaded too', () async {
      final uuid = await syncedRecord();
      await records.editServiceRecord(stored(uuid).copyWith(comment: 'First'));
      goOnline();
      var changed = false;
      server.onWrite = (method, table) async {
        if (table != 'service_records' || changed) return;
        changed = true;
        await whileDisconnected(
          () => records.updateServiceStatus(stored(uuid), 'in_progress'),
        );
      };
      await records.syncPending();
      await records.syncPending();
      final row = server.table('service_records')[uuid]!;
      expect(changed, isTrue);
      expect(row['comment'], 'First');
      expect(row['service_status'], 'in_progress');
      expect(UpdatedServiceRecordsFunc().getAll(), isEmpty);
    });

    test('to a new booking is uploaded too', () async {
      final record = newRecord();
      await records.createServiceRecordWithPayment(record: record);
      goOnline();
      var changed = false;
      server.onWrite = (method, table) async {
        if (table != 'service_records' || changed) return;
        changed = true;
        await whileDisconnected(
          () => records.updateServiceStatus(stored(record.uuid), 'in_progress'),
        );
      };
      await records.syncPending();
      await records.syncPending();
      expect(
        server.table('service_records')[record.uuid]!['service_status'],
        'in_progress',
      );
      expect(CreatedServiceRecordsFunc().getAll(), isEmpty);
    });

    test('a new booking deleted during its upload is deleted', () async {
      final record = newRecord();
      await records.createServiceRecordWithPayment(record: record);
      goOnline();
      var deleted = false;
      server.onWrite = (method, table) async {
        if (table != 'service_records' || deleted) return;
        deleted = true;
        await records.deleteServiceRecord(stored(record.uuid));
      };
      await records.syncPending();
      await records.syncPending();
      expect(server.table('service_records'), isEmpty);
      expect(DeletedServiceRecordsFunc().getAll(), isEmpty);
    });
  });

  group('two devices', () {
    test('an old copy does not undo a cancellation', () async {
      final uuid = await syncedRecord();
      // Another device cancels it.
      final at = DateTime.now().toUtc().toIso8601String();
      server.table('service_records')[uuid]!.addAll({
        'cancelled_at': at,
        'service_status': 'cancelled',
        'updated_at': at,
      });
      // This one, still offline, edits the note and then syncs.
      await records.editServiceRecord(
        stored(uuid).copyWith(comment: 'Prefers the window seat'),
      );
      goOnline();
      await records.syncPending();
      final row = server.table('service_records')[uuid]!;
      expect(row['comment'], 'Prefers the window seat');
      expect(row['service_status'], 'cancelled');
      expect(row['cancelled_at'], at);
    });

    test('a refresh keeps the change that could not upload', () async {
      final uuid = await syncedRecord();
      server.table('service_records')[uuid]!['customer_name'] = 'Bola';
      await records.editServiceRecord(stored(uuid).copyWith(comment: 'Mine'));
      goOnline();
      server.failing.add('service_records');
      await records.fetchServiceRecords();
      final record = records.recordByUuid(uuid)!;
      expect(record.comment, 'Mine');
      expect(record.customerName, 'Bola');
    });
  });

  test('every booking is fetched, not only the first 1,000', () async {
    for (var i = 0; i < 1250; i++) {
      final uuid = 'bulk-${i.toString().padLeft(5, '0')}';
      server.table('service_records')[uuid] =
          (newRecord().toJson())..['uuid'] = uuid;
    }
    goOnline();
    await records.fetchServiceRecords();
    expect(records.recordsMain, hasLength(1250));
  });
}
