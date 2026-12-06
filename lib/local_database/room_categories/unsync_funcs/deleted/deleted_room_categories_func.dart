import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_categories/unsynced/deleted/deleted_room_category.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class DeletedRoomCategoriesFunc {
  static final DeletedRoomCategoriesFunc instance = DeletedRoomCategoriesFunc._internal();
  factory DeletedRoomCategoriesFunc() => instance;
  DeletedRoomCategoriesFunc._internal();

  Box<DeletedRoomCategory>? _box;
  final String boxName = 'deletedRoomCategoriesBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(DeletedRoomCategoryAdapter());
    _box = await openBoxSafely<DeletedRoomCategory>(boxName);
  }

  Box<DeletedRoomCategory> get box {
    if (_box == null) {
      throw Exception(
        'DeletedRoomCategoriesFunc not initialized. Call await DeletedRoomCategoriesFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<DeletedRoomCategory> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(DeletedRoomCategory item) async {
    try {
      await box.put(item.categoryUuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedRoomCategoriesFunc put failed ❌: $e');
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
      await mainLocalLog('DeletedRoomCategoriesFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedRoomCategoriesFunc clear failed ❌: $e');
      return 0;
    }
  }
}
