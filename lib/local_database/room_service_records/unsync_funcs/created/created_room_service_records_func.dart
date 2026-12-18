import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_service_records/unsynced/created/created_room_service_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class CreatedRoomServiceRecordsFunc {
  static final CreatedRoomServiceRecordsFunc instance =
      CreatedRoomServiceRecordsFunc._internal();
  factory CreatedRoomServiceRecordsFunc() => instance;
  CreatedRoomServiceRecordsFunc._internal();

  Box<CreatedRoomServiceRecord>? _box;
  final String boxName = 'createdRoomServiceRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(CreatedRoomServiceRecordAdapter());
    _box = await openBoxSafely<CreatedRoomServiceRecord>(boxName);
  }

  Box<CreatedRoomServiceRecord> get box {
    if (_box == null) {
      throw Exception(
        'CreatedRoomServiceRecordsFunc not initialized. Call await CreatedRoomServiceRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<CreatedRoomServiceRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  Future<int> put(CreatedRoomServiceRecord item) async {
    try {
      await box.put(item.record.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomServiceRecordsFunc put failed ❌: $e');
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
      await mainLocalLog('CreatedRoomServiceRecordsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('CreatedRoomServiceRecordsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
