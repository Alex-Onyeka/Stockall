import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_attendants/unsynced/deleted/deleted_room_attendant.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class DeletedRoomAttendantsFunc {
  static final DeletedRoomAttendantsFunc instance =
      DeletedRoomAttendantsFunc._internal();
  factory DeletedRoomAttendantsFunc() => instance;
  DeletedRoomAttendantsFunc._internal();

  Box<DeletedRoomAttendant>? _box;
  final String boxName = 'deletedRoomAttendantsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(DeletedRoomAttendantAdapter());
    _box = await openBoxSafely<DeletedRoomAttendant>(boxName);
  }

  Box<DeletedRoomAttendant> get box {
    if (_box == null) {
      throw Exception(
        'DeletedRoomAttendantsFunc not initialized. Call await DeletedRoomAttendantsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<DeletedRoomAttendant> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  Future<int> put(DeletedRoomAttendant item) async {
    try {
      await box.put(item.attendantUuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedRoomAttendantsFunc put failed ❌: $e');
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
      await mainLocalLog('DeletedRoomAttendantsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedRoomAttendantsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
