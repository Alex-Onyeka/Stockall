import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_categories/unsynced/updated/updated_room_category.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class UpdatedRoomCategoriesFunc {
  static final UpdatedRoomCategoriesFunc instance = UpdatedRoomCategoriesFunc._internal();
  factory UpdatedRoomCategoriesFunc() => instance;
  UpdatedRoomCategoriesFunc._internal();

  Box<UpdatedRoomCategory>? _box;
  final String boxName = 'updatedRoomCategoriesBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(UpdatedRoomCategoryAdapter());
    _box = await openBoxSafely<UpdatedRoomCategory>(boxName);
  }

  Box<UpdatedRoomCategory> get box {
    if (_box == null) {
      throw Exception(
        'UpdatedRoomCategoriesFunc not initialized. Call await UpdatedRoomCategoriesFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<UpdatedRoomCategory> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(UpdatedRoomCategory item) async {
    try {
      await box.put(item.category.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedRoomCategoriesFunc put failed ❌: $e');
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
      await mainLocalLog('UpdatedRoomCategoriesFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedRoomCategoriesFunc clear failed ❌: $e');
      return 0;
    }
  }
}
