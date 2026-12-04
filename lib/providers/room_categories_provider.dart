import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_room_categories/room_category_class.dart';
import 'package:stockall/classes/temp_room_categories/unsynced/created/created_room_category.dart';
import 'package:stockall/classes/temp_room_categories/unsynced/deleted/deleted_room_category.dart';
import 'package:stockall/classes/temp_room_categories/unsynced/updated/updated_room_category.dart';
import 'package:stockall/local_database/room_categories/room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/created/created_room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/deleted/deleted_room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/updated/updated_room_categories_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Room categories (room_categories table), separate from item
// categories. Writes go to Hive, then a sync queue, then syncData().
class RoomCategoriesProvider extends ChangeNotifier {
  static final RoomCategoriesProvider _instance =
      RoomCategoriesProvider._internal();
  factory RoomCategoriesProvider() => _instance;
  RoomCategoriesProvider._internal();

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'room_categories';

  List<RoomCategoryClass> categoriesMain = [];

  // Categories visible in the current department, like item categories.
  List<RoomCategoryClass> categories() {
    return categoriesMain.where((cat) {
      return returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuid: cat.departmentId,
        includeUnassignedWhenDeptSelected: true,
      );
    }).toList();
  }

  RoomCategoryClass? categoryByUuid(String uuid) {
    for (final cat in categoriesMain) {
      if (cat.uuid == uuid) return cat;
    }
    return null;
  }

  bool _hotelOn() => returnShopProvider().isHotelOn();

  void clearCategories() {
    categoriesMain.clear();
    notifyListeners();
  }

  //
  // Local writes
  //

  Future<int> createCategory(RoomCategoryClass category) async {
    try {
      category.createdAt ??= DateTime.now();
      category.updatedAt = DateTime.now();
      await RoomCategoriesFunc().put(category);
      await CreatedRoomCategoriesFunc().put(
        CreatedRoomCategory(category: category),
      );
      await getCategoriesOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Creating Room Category: $e');
      return 0;
    }
  }

  Future<int> updateCategory(RoomCategoryClass category) async {
    try {
      category.updatedAt = DateTime.now();
      await RoomCategoriesFunc().put(category);
      if (CreatedRoomCategoriesFunc().contains(category.uuid)) {
        await CreatedRoomCategoriesFunc().put(
          CreatedRoomCategory(category: category),
        );
      } else {
        await UpdatedRoomCategoriesFunc().put(
          UpdatedRoomCategory(category: category),
        );
      }
      await getCategoriesOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Updating Room Category: $e');
      return 0;
    }
  }

  Future<int> deleteCategory(RoomCategoryClass category) async {
    try {
      await RoomCategoriesFunc().delete(category.uuid);
      await UpdatedRoomCategoriesFunc().delete(category.uuid);
      if (CreatedRoomCategoriesFunc().contains(category.uuid)) {
        await CreatedRoomCategoriesFunc().delete(category.uuid);
      } else {
        await DeletedRoomCategoriesFunc().put(
          DeletedRoomCategory(
            categoryUuid: category.uuid,
            shopId: category.shopId,
          ),
        );
      }
      await getCategoriesOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Deleting Room Category: $e');
      return 0;
    }
  }

  //
  // Sync (called from DataProvider.syncData)
  //

  Future<void> createRoomCategoriesSync() async {
    await _upsertQueue(
      items:
          CreatedRoomCategoriesFunc()
              .getAll()
              .map((c) => c.category)
              .toList(),
      onDone: (uuid) => CreatedRoomCategoriesFunc().delete(uuid),
      label: 'Created',
    );
  }

  Future<void> updateRoomCategoriesSync() async {
    await _upsertQueue(
      items:
          UpdatedRoomCategoriesFunc()
              .getAll()
              .map((u) => u.category)
              .toList(),
      onDone: (uuid) => UpdatedRoomCategoriesFunc().delete(uuid),
      label: 'Updated',
    );
  }

  Future<void> _upsertQueue({
    required List<RoomCategoryClass> items,
    required Future<int> Function(String uuid) onDone,
    required String label,
  }) async {
    try {
      if (items.isEmpty || !await connectivity.isOnline()) return;
      var count = 0;
      for (final category in items) {
        try {
          // updated_at is stamped at upload, not at the local edit,
          // so a change made offline and uploaded later is still newer
          // than other devices' last pull.
          final payload =
              category.toJson()
                ..['updated_at'] =
                    DateTime.now().toUtc().toIso8601String();
          await supabase
              .from(tableName)
              .upsert(payload, onConflict: 'uuid');
          await onDone(category.uuid);
          count++;
        } on PostgrestException catch (e) {
          await mainLocalLog(
            'Error Syncing $label Room Category ${category.uuid}: $e',
          );
        }
      }
      await mainLocalLog('$count $label Room Categories synced ✅');
    } catch (e) {
      await mainLocalLog('$label Room Categories sync failed ❌: $e');
    }
  }

  Future<void> deleteRoomCategoriesSync() async {
    try {
      final deleted = DeletedRoomCategoriesFunc().getAll();
      if (deleted.isEmpty || !await connectivity.isOnline()) return;
      final uuids = deleted.map((d) => d.categoryUuid).toList();
      await supabase.from(tableName).delete().inFilter('uuid', uuids);
      for (final uuid in uuids) {
        await DeletedRoomCategoriesFunc().delete(uuid);
      }
      await mainLocalLog('${uuids.length} Room Categories deleted ✅');
    } catch (e) {
      await mainLocalLog('Deleted Room Categories sync failed ❌: $e');
    }
  }

  //
  // Loading
  //

  Future<List<RoomCategoryClass>> getCategories() async {
    await getCategoriesOffline();
    try {
      if (!_hotelOn() ||
          !RoomCategoriesFunc().isSynced() ||
          !await connectivity.isOnline()) {
        return categoriesMain;
      }
      final data = await supabase
          .from(tableName)
          .select()
          .eq('shop_id', shopId())
          .order('name', ascending: true);
      final fetched =
          data.map((json) => RoomCategoryClass.fromJson(json)).toList();
      if (RoomCategoriesFunc().isSynced()) {
        await RoomCategoriesFunc().insertAll(fetched);
      }
      await mainLocalLog('Room Categories Gotten: ${fetched.length}');
    } catch (e) {
      await mainLocalLog('Error Getting Room Categories: $e');
    }
    return getCategoriesOffline();
  }

  Future<List<RoomCategoryClass>> getCategoriesOffline() async {
    final current = shopId();
    categoriesMain =
        RoomCategoriesFunc()
            .getAll()
            .where((c) => c.shopId == current)
            .toList();
    notifyListeners();
    return categoriesMain;
  }
}
