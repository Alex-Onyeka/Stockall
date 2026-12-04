import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_attendants/unsynced/created/created_room_attendant.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class CreatedRoomAttendantsFunc {
  static final CreatedRoomAttendantsFunc instance =
      CreatedRoomAttendantsFunc._internal();
  factory CreatedRoomAttendantsFunc() => instance;
  CreatedRoomAttendantsFunc._internal();

  Box<CreatedRoomAttendant>? _box;
  final String boxName = 'createdRoomAttendantsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(CreatedRoomAttendantAdapter());
    _box = await openBoxSafely<CreatedRoomAttendant>(boxName);
  }

  Box<CreatedRoomAttendant> get box {
    if (_box == null) {
      throw Exception(
        'CreatedRoomAttendantsFunc not initialized. Call await CreatedRoomAttendantsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<CreatedRoomAttendant> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  Future<int> put(CreatedRoomAttendant item) async {
    try {
      await box.put(item.attendant.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomAttendantsFunc put failed ❌: $e');
      return 0;
    }
  }

  bool contains(String uuid) {
    if (_box == null || !_box!.isOpen) return false;
    return box.containsKey(uuid);
  }

  Future<int> delete(String uuid) async {
    try {
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomAttendantsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomAttendantsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
