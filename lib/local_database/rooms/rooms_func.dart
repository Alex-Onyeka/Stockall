import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/created/created_rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/deleted/deleted_rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/updated/updated_rooms_func.dart';
import 'package:stockall/main.dart';

class RoomsFunc {
  static final RoomsFunc instance = RoomsFunc._internal();
  factory RoomsFunc() => instance;
  RoomsFunc._internal();

  Box<RoomClass>? _box;
  final String boxName = 'roomsBoxStockall';

  // Opens the main box, then its sync queue boxes.
  Future<void> init() async {
    safeRegisterAdapter(RoomClassAdapter());
    safeRegisterAdapter(RoomPriceClassAdapter());
    safeRegisterAdapter(RoomUnavailablePeriodAdapter());
    _box = await openBoxSafely<RoomClass>(boxName);
    try {
      await CreatedRoomsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing CreatedRoomsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await UpdatedRoomsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing UpdatedRoomsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await DeletedRoomsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing DeletedRoomsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    await mainLocalLog('Rooms Box Initialized');
  }

  Box<RoomClass> get box {
    if (_box == null) {
      throw Exception(
        'RoomsFunc not initialized. Call await RoomsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<RoomClass> getAll() {
    try {
      if (_box == null || !_box!.isOpen) return [];
      final items = box.values.toList();
      items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return items;
    } catch (e, s) {
      mainLocalLog(
        'Error reading Rooms: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  RoomClass? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  // Replaces the whole box with a fresh list from Supabase.
  Future<int> insertAll(List<RoomClass> items) async {
    try {
      await box.clear();
      await box.putAll({for (final item in items) item.uuid: item});
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Rooms insert failed ❌: $e');
      return 0;
    }
  }

  Future<int> put(RoomClass item) async {
    try {
      await box.put(item.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Rooms put failed ❌: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Rooms delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Rooms clear failed ❌: $e');
      return 0;
    }
  }

  bool hasPendingChanges() {
    return CreatedRoomsFunc().getAll().isNotEmpty ||
        UpdatedRoomsFunc().getAll().isNotEmpty ||
        DeletedRoomsFunc().getAll().isNotEmpty;
  }

  // Nothing waiting to sync and no sync running.
  bool isSynced() {
    return !hasPendingChanges() && returnData().isSyncing == false;
  }
}
