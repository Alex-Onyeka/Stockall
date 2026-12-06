import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_rooms/unsynced/deleted/deleted_room.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class DeletedRoomsFunc {
  static final DeletedRoomsFunc instance = DeletedRoomsFunc._internal();
  factory DeletedRoomsFunc() => instance;
  DeletedRoomsFunc._internal();

  Box<DeletedRoom>? _box;
  final String boxName = 'deletedRoomsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(DeletedRoomAdapter());
    _box = await openBoxSafely<DeletedRoom>(boxName);
  }

  Box<DeletedRoom> get box {
    if (_box == null) {
      throw Exception(
        'DeletedRoomsFunc not initialized. Call await DeletedRoomsFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<DeletedRoom> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(DeletedRoom item) async {
    try {
      await box.put(item.roomUuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedRoomsFunc put failed ❌: $e');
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
      await mainLocalLog('DeletedRoomsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedRoomsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
