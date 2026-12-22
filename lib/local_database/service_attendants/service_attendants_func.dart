import 'package:hive/hive.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/created/created_service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/deleted/deleted_service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/updated/updated_service_attendants_func.dart';
import 'package:stockall/main.dart';

class ServiceAttendantsFunc {
  static final ServiceAttendantsFunc instance =
      ServiceAttendantsFunc._internal();
  factory ServiceAttendantsFunc() => instance;
  ServiceAttendantsFunc._internal();

  Box<ServiceAttendant>? _box;
  final String boxName = 'serviceAttendantsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(ServiceAttendantAdapter());
    _box = await openBoxSafely<ServiceAttendant>(boxName);
    try {
      await CreatedServiceAttendantsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing CreatedServiceAttendantsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await UpdatedServiceAttendantsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing UpdatedServiceAttendantsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await DeletedServiceAttendantsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing DeletedServiceAttendantsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    await mainLocalLog('Service Attendants Box Initialized');
  }

  Box<ServiceAttendant> get box {
    if (_box == null) {
      throw Exception(
        'ServiceAttendantsFunc not initialized. Call await ServiceAttendantsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<ServiceAttendant> getAll() {
    try {
      if (_box == null || !_box!.isOpen) return [];
      final items = box.values.toList();
      items.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return items;
    } catch (e, s) {
      mainLocalLog(
        'Error reading Service Attendants: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  Future<void> _ensureInitialized() async {
    if (_box == null || !_box!.isOpen) {
      await init();
    }
  }

  Future<int> insertAll(List<ServiceAttendant> items) async {
    try {
      await _ensureInitialized();
      await box.clear();
      await box.putAll({for (final item in items) item.uuid: item});
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Attendants insert failed ❌: $e');
      return 0;
    }
  }

  Future<int> put(ServiceAttendant item) async {
    try {
      await _ensureInitialized();
      await box.put(item.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Attendants put failed ❌: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      await _ensureInitialized();
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Attendants delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await _ensureInitialized();
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Service Attendants clear failed ❌: $e');
      return 0;
    }
  }

  bool hasPendingChanges() {
    return CreatedServiceAttendantsFunc().getAll().isNotEmpty ||
        UpdatedServiceAttendantsFunc().getAll().isNotEmpty ||
        DeletedServiceAttendantsFunc().getAll().isNotEmpty;
  }

  bool isSynced() {
    return !hasPendingChanges() && returnData().isSyncing == false;
  }
}
