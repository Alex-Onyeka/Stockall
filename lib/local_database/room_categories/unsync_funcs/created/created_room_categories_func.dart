import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_categories/unsynced/created/created_room_category.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class CreatedRoomCategoriesFunc {
  static final CreatedRoomCategoriesFunc instance = CreatedRoomCategoriesFunc._internal();
  factory CreatedRoomCategoriesFunc() => instance;
  CreatedRoomCategoriesFunc._internal();

  Box<CreatedRoomCategory>? _box;
  final String boxName = 'createdRoomCategoriesBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(CreatedRoomCategoryAdapter());
    _box = await openBoxSafely<CreatedRoomCategory>(boxName);
  }

  Box<CreatedRoomCategory> get box {
    if (_box == null) {
      throw Exception(
        'CreatedRoomCategoriesFunc not initialized. Call await CreatedRoomCategoriesFunc().init() first.',
      );
    }
    return _box!;
  }

  // Empty when the box isn't open, so sync checks never throw.
  List<CreatedRoomCategory> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  // Keyed by uuid: queueing the same record again replaces it.
  Future<int> put(CreatedRoomCategory item) async {
    try {
      await box.put(item.category.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomCategoriesFunc put failed ❌: $e');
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
      await mainLocalLog('CreatedRoomCategoriesFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomCategoriesFunc clear failed ❌: $e');
      return 0;
    }
  }
}
