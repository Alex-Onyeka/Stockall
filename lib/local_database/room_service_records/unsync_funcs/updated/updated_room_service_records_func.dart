import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_service_records/unsynced/updated/updated_room_service_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class UpdatedRoomServiceRecordsFunc {
  static final UpdatedRoomServiceRecordsFunc instance =
      UpdatedRoomServiceRecordsFunc._internal();
  factory UpdatedRoomServiceRecordsFunc() => instance;
  UpdatedRoomServiceRecordsFunc._internal();

  Box<UpdatedRoomServiceRecord>? _box;
  final String boxName = 'updatedRoomServiceRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(UpdatedRoomServiceRecordAdapter());
    _box = await openBoxSafely<UpdatedRoomServiceRecord>(boxName);
  }

  Box<UpdatedRoomServiceRecord> get box {
    if (_box == null) {
      throw Exception(
        'UpdatedRoomServiceRecordsFunc not initialized. Call await UpdatedRoomServiceRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<UpdatedRoomServiceRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  Future<int> put(UpdatedRoomServiceRecord item) async {
    try {
      await box.put(item.record.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedRoomServiceRecordsFunc put failed ❌: $e');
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
      await mainLocalLog('UpdatedRoomServiceRecordsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('UpdatedRoomServiceRecordsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
