import 'package:hive/hive.dart';
import 'package:stockall/classes/service_attendants/unsynced/updated_service_attendant.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class UpdatedServiceAttendantsFunc {
  static final UpdatedServiceAttendantsFunc instance =
      UpdatedServiceAttendantsFunc._internal();
  factory UpdatedServiceAttendantsFunc() => instance;
  UpdatedServiceAttendantsFunc._internal();

  Box<UpdatedServiceAttendant>? _box;
  final String boxName = 'updatedServiceAttendantsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(UpdatedServiceAttendantAdapter());
    _box = await openBoxSafely<UpdatedServiceAttendant>(boxName);
  }

  Box<UpdatedServiceAttendant> get box {
    if (_box == null) {
      throw Exception(
        'UpdatedServiceAttendantsFunc not initialized. Call await UpdatedServiceAttendantsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<UpdatedServiceAttendant> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  UpdatedServiceAttendant? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  Future<void> _ensureInitialized() async {
    if (_box == null || !_box!.isOpen) {
      await init();
    }
  }

  Future<int> put(UpdatedServiceAttendant item) async {
    try {
      await _ensureInitialized();
      await box.put(item.attendant.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedServiceAttendantsFunc put failed ❌: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      await _ensureInitialized();
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedServiceAttendantsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await _ensureInitialized();
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedServiceAttendantsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
