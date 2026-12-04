import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_rooms/unsynced/created/created_room.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class CreatedRoomsFunc {
  static final CreatedRoomsFunc instance = CreatedRoomsFunc._internal();
  factory CreatedRoomsFunc() => instance;
  CreatedRoomsFunc._internal();

  Box<CreatedRoom>? _box;
  final String boxName = 'createdRoomsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(CreatedRoomAdapter());
    _box = await openBoxSafely<CreatedRoom>(boxName);
  }

  Box<CreatedRoom> get box {
    if (_box == null) {
      throw Exception(
        'CreatedRoomsFunc not initialized. Call await CreatedRoomsFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<CreatedRoom> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(CreatedRoom item) async {
    try {
      await box.put(item.room.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomsFunc put failed ❌: $e');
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
      await mainLocalLog('CreatedRoomsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
