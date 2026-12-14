import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_rooms/unsynced/updated/updated_room.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class UpdatedRoomsFunc {
  static final UpdatedRoomsFunc instance = UpdatedRoomsFunc._internal();
  factory UpdatedRoomsFunc() => instance;
  UpdatedRoomsFunc._internal();

  Box<UpdatedRoom>? _box;
  final String boxName = 'updatedRoomsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(UpdatedRoomAdapter());
    _box = await openBoxSafely<UpdatedRoom>(boxName);
  }

  Box<UpdatedRoom> get box {
    if (_box == null) {
      throw Exception(
        'UpdatedRoomsFunc not initialized. Call await UpdatedRoomsFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<UpdatedRoom> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // A housekeeping-only change has its own entry, so it neither replaces
  // nor is replaced by a full update of the same room.
  static String housekeepingKey(String uuid) => '$uuid|housekeeping';

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(UpdatedRoom item) async {
    try {
      final uuid = item.room.uuid;
      await box.put(
        item.isHousekeepingOnly ? housekeepingKey(uuid) : uuid,
        item,
      );
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedRoomsFunc put failed ❌: $e');
      return 0;
    }
  }

  UpdatedRoom? housekeepingOf(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(housekeepingKey(uuid));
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
      await mainLocalLog('UpdatedRoomsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedRoomsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
