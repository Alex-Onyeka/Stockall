import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_categories/room_category_class.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/created/created_room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/deleted/deleted_room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/updated/updated_room_categories_func.dart';
import 'package:stockall/main.dart';

class RoomCategoriesFunc {
  static final RoomCategoriesFunc instance = RoomCategoriesFunc._internal();
  factory RoomCategoriesFunc() => instance;
  RoomCategoriesFunc._internal();

  Box<RoomCategoryClass>? _box;
  final String boxName = 'roomCategoriesBoxStockall';

  // Opens the main box, then its sync queue boxes.
  Future<void> init() async {
    safeRegisterAdapter(RoomCategoryClassAdapter());
    _box = await openBoxSafely<RoomCategoryClass>(boxName);
    try {
      await CreatedRoomCategoriesFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing CreatedRoomCategoriesFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await UpdatedRoomCategoriesFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing UpdatedRoomCategoriesFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await DeletedRoomCategoriesFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing DeletedRoomCategoriesFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    await mainLocalLog('Room Categories Box Initialized');
  }

  Box<RoomCategoryClass> get box {
    if (_box == null) {
      throw Exception(
        'RoomCategoriesFunc not initialized. Call await RoomCategoriesFunc().init() first.',
      );
    }
    return _box!;
  }

  List<RoomCategoryClass> getAll() {
    try {
      if (_box == null || !_box!.isOpen) return [];
      final items = box.values.toList();
      items.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return items;
    } catch (e, s) {
      mainLocalLog(
        'Error reading Room Categories: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  RoomCategoryClass? getByUuid(String uuid) {
    if (_box == null || !_box!.isOpen) return null;
    return box.get(uuid);
  }

  // Replaces the whole box with a fresh list from Supabase.
  Future<int> insertAll(List<RoomCategoryClass> items) async {
    try {
      await box.clear();
      await box.putAll({for (final item in items) item.uuid: item});
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Categories insert failed ❌: $e');
      return 0;
    }
  }

  Future<int> put(RoomCategoryClass item) async {
    try {
      await box.put(item.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Categories put failed ❌: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Categories delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Categories clear failed ❌: $e');
      return 0;
    }
  }

  bool hasPendingChanges() {
    return CreatedRoomCategoriesFunc().getAll().isNotEmpty ||
        UpdatedRoomCategoriesFunc().getAll().isNotEmpty ||
        DeletedRoomCategoriesFunc().getAll().isNotEmpty;
  }

  // Nothing waiting to sync and no sync running.
  bool isSynced() {
    return !hasPendingChanges() && returnData().isSyncing == false;
  }
}
