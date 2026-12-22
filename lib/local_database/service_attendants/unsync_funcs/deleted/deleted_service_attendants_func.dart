import 'package:hive/hive.dart';
import 'package:stockall/classes/service_attendants/unsynced/deleted_service_attendant.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class DeletedServiceAttendantsFunc {
  static final DeletedServiceAttendantsFunc instance =
      DeletedServiceAttendantsFunc._internal();
  factory DeletedServiceAttendantsFunc() => instance;
  DeletedServiceAttendantsFunc._internal();

  Box<DeletedServiceAttendant>? _box;
  final String boxName = 'deletedServiceAttendantsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(DeletedServiceAttendantAdapter());
    _box = await openBoxSafely<DeletedServiceAttendant>(boxName);
  }

  Box<DeletedServiceAttendant> get box {
    if (_box == null) {
      throw Exception(
        'DeletedServiceAttendantsFunc not initialized. Call await DeletedServiceAttendantsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<DeletedServiceAttendant> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  Future<void> _ensureInitialized() async {
    if (_box == null || !_box!.isOpen) {
      await init();
    }
  }

  Future<int> put(DeletedServiceAttendant item) async {
    try {
      await _ensureInitialized();
      await box.put(item.attendantUuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedServiceAttendantsFunc put failed ❌: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      await _ensureInitialized();
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedServiceAttendantsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await _ensureInitialized();
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedServiceAttendantsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
