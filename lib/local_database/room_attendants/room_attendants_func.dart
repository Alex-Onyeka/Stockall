import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/created/created_room_attendants_func.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/deleted/deleted_room_attendants_func.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/updated/updated_room_attendants_func.dart';
import 'package:stockall/main.dart';

class RoomAttendantsFunc {
  static final RoomAttendantsFunc instance = RoomAttendantsFunc._internal();
  factory RoomAttendantsFunc() => instance;
  RoomAttendantsFunc._internal();

  Box<RoomAttendantClass>? _box;
  final String boxName = 'roomAttendantsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(RoomAttendantClassAdapter());
    _box = await openBoxSafely<RoomAttendantClass>(boxName);
    try {
      await CreatedRoomAttendantsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing CreatedRoomAttendantsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await UpdatedRoomAttendantsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing UpdatedRoomAttendantsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await DeletedRoomAttendantsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing DeletedRoomAttendantsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    await mainLocalLog('Room Attendants Box Initialized');
  }

  Box<RoomAttendantClass> get box {
    if (_box == null) {
      throw Exception(
        'RoomAttendantsFunc not initialized. Call await RoomAttendantsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<RoomAttendantClass> getAll() {
    try {
      if (_box == null || !_box!.isOpen) return [];
      final items = box.values.toList();
      items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return items;
    } catch (e, s) {
      mainLocalLog(
        'Error reading Room Attendants: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  RoomAttendantClass? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  Future<int> insertAll(List<RoomAttendantClass> items) async {
    try {
      await box.clear();
      await box.putAll({for (final item in items) item.uuid: item});
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Attendants insert failed ❌: $e');
      return 0;
    }
  }

  Future<int> put(RoomAttendantClass item) async {
    try {
      await box.put(item.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Attendants put failed ❌: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Attendants delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Attendants clear failed ❌: $e');
      return 0;
    }
  }

  bool hasPendingChanges() {
    return CreatedRoomAttendantsFunc().getAll().isNotEmpty ||
        UpdatedRoomAttendantsFunc().getAll().isNotEmpty ||
        DeletedRoomAttendantsFunc().getAll().isNotEmpty;
  }

  bool isSynced() {
    return !hasPendingChanges() && returnData().isSyncing == false;
  }
}
