import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_attendants/unsynced/updated/updated_room_attendant.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class UpdatedRoomAttendantsFunc {
  static final UpdatedRoomAttendantsFunc instance =
      UpdatedRoomAttendantsFunc._internal();
  factory UpdatedRoomAttendantsFunc() => instance;
  UpdatedRoomAttendantsFunc._internal();

  Box<UpdatedRoomAttendant>? _box;
  final String boxName = 'updatedRoomAttendantsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(UpdatedRoomAttendantAdapter());
    _box = await openBoxSafely<UpdatedRoomAttendant>(boxName);
  }

  Box<UpdatedRoomAttendant> get box {
    if (_box == null) {
      throw Exception(
        'UpdatedRoomAttendantsFunc not initialized. Call await UpdatedRoomAttendantsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<UpdatedRoomAttendant> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  Future<int> put(UpdatedRoomAttendant item) async {
    try {
      await box.put(item.attendant.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedRoomAttendantsFunc put failed ❌: $e');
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
      await mainLocalLog('UpdatedRoomAttendantsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedRoomAttendantsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
