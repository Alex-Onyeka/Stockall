import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/created/created_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/deleted/deleted_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/updated/updated_service_records_func.dart';
import 'package:stockall/main.dart';

class ServiceRecordsFunc {
  static final ServiceRecordsFunc instance = ServiceRecordsFunc._internal();
  factory ServiceRecordsFunc() => instance;
  ServiceRecordsFunc._internal();

  Box<ServiceRecord>? _box;
  final String boxName = 'serviceRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(ServiceRecordAdapter());
    _box = await openBoxSafely<ServiceRecord>(boxName);
    try {
      await CreatedServiceRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing CreatedServiceRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await UpdatedServiceRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing UpdatedServiceRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await DeletedServiceRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing DeletedServiceRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    await mainLocalLog('Service Records Box Initialized');
  }

  Box<ServiceRecord> get box {
    if (_box == null) {
      throw Exception(
        'ServiceRecordsFunc not initialized. Call await ServiceRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<ServiceRecord> getAll() {
    try {
      if (_box == null || !_box!.isOpen) return [];
      final items = box.values.toList();
      items.sort((a, b) => b.start.compareTo(a.start));
      return items;
    } catch (e, s) {
      mainLocalLog(
        'Error reading Service Records: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  ServiceRecord? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  Future<int> insertAll(List<ServiceRecord> items) async {
    try {
      if (_box == null || !_box!.isOpen) return 0;
      await box.clear();
      await box.putAll({for (final item in items) item.uuid: item});
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Records insert failed: $e');
      return 0;
    }
  }

  Future<int> putAll(List<ServiceRecord> items) async {
    try {
      if (_box == null || !_box!.isOpen) return 0;
      await box.putAll({for (final item in items) item.uuid: item});
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Records putAll failed: $e');
      return 0;
    }
  }

  Future<int> put(ServiceRecord item) async {
    try {
      if (_box == null || !_box!.isOpen) return 0;
      await box.put(item.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Records put failed: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      if (_box == null || !_box!.isOpen) return 0;
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Records delete failed: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      if (_box == null || !_box!.isOpen) return 0;
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Records clear failed: $e');
      return 0;
    }
  }

  bool hasPendingChanges() {
    return CreatedServiceRecordsFunc().getAll().isNotEmpty ||
        UpdatedServiceRecordsFunc().getAll().isNotEmpty ||
        DeletedServiceRecordsFunc().getAll().isNotEmpty;
  }

  bool isSynced() {
    return !hasPendingChanges() && returnData().isSyncing == false;
  }
}
