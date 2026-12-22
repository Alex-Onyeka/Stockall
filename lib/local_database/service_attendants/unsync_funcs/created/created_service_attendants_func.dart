import 'package:hive/hive.dart';
import 'package:stockall/classes/service_attendants/unsynced/created_service_attendant.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class CreatedServiceAttendantsFunc {
  static final CreatedServiceAttendantsFunc instance =
      CreatedServiceAttendantsFunc._internal();
  factory CreatedServiceAttendantsFunc() => instance;
  CreatedServiceAttendantsFunc._internal();

  Box<CreatedServiceAttendant>? _box;
  final String boxName = 'createdServiceAttendantsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(CreatedServiceAttendantAdapter());
    _box = await openBoxSafely<CreatedServiceAttendant>(boxName);
  }

  Box<CreatedServiceAttendant> get box {
    if (_box == null) {
      throw Exception(
        'CreatedServiceAttendantsFunc not initialized. Call await CreatedServiceAttendantsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<CreatedServiceAttendant> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  CreatedServiceAttendant? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  Future<void> _ensureInitialized() async {
    if (_box == null || !_box!.isOpen) {
      await init();
    }
  }

  Future<int> put(CreatedServiceAttendant item) async {
    try {
      await _ensureInitialized();
      await box.put(item.attendant.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedServiceAttendantsFunc put failed ❌: $e');
      return 0;
    }
  }

  bool contains(String uuid) {
    if (_box == null || !_box!.isOpen) return false;
    return box.containsKey(uuid);
  }

  Future<int> delete(String uuid) async {
    try {
      await _ensureInitialized();
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedServiceAttendantsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await _ensureInitialized();
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedServiceAttendantsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
