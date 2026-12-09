import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/providers/services_provider.dart';

// The services pending queue: queued 'service_record' entries are
// discarded (records are gone); 'service' entries stay to be replayed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  final func = ServicesFunc();

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('stockall_services_queue');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async => dir.path,
        );
    Hive.init(dir.path);
    await func.init();
  });

  tearDownAll(() async {
    await Hive.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  setUp(() async {
    await func.pendingSyncBox.clear();
  });

  test('An empty queue is synced', () {
    expect(func.isSynced(), isTrue);
    expect(func.pendingCount(), 0);
  });

  test('Queued service_record entries are discarded, services stay',
      () async {
    await func.queueSyncOperation(
      entity: 'service',
      action: 'update',
      uuid: 'svc-1',
      shopId: 1,
      payload: {'uuid': 'svc-1', 'name': 'Haircut'},
    );
    await func.queueSyncOperation(
      entity: 'service_record',
      action: 'create',
      uuid: 'rec-1',
      shopId: 1,
      payload: {'uuid': 'rec-1'},
    );
    await func.queueSyncOperation(
      entity: 'service_record',
      action: 'delete',
      uuid: 'rec-2',
      shopId: 1,
    );
    expect(func.pendingCount(), 3);
    expect(func.isSynced(), isFalse);

    final discarded =
        await ServicesProvider().discardServiceRecordOperations();

    expect(discarded, 2);
    expect(func.pendingCount(), 1);
    expect(func.isSynced(), isFalse);
    final left = func.getPendingSyncOperations().single;
    expect(left['entity'], 'service');
    expect(left['uuid'], 'svc-1');
    expect(left['action'], 'update');
  });

  test('Discarding with no service_record entries changes nothing', () async {
    await func.queueSyncOperation(
      entity: 'service',
      action: 'delete',
      uuid: 'svc-2',
      shopId: 1,
    );
    expect(await ServicesProvider().discardServiceRecordOperations(), 0);
    expect(func.pendingCount(), 1);
  });
}
