import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_service_records/unsynced/deleted/deleted_room_service_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class DeletedRoomServiceRecordsFunc {
  static final DeletedRoomServiceRecordsFunc instance =
      DeletedRoomServiceRecordsFunc._internal();
  factory DeletedRoomServiceRecordsFunc() => instance;
  DeletedRoomServiceRecordsFunc._internal();

  Box<DeletedRoomServiceRecord>? _box;
  final String boxName = 'deletedRoomServiceRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(DeletedRoomServiceRecordAdapter());
    _box = await openBoxSafely<DeletedRoomServiceRecord>(boxName);
  }

  Box<DeletedRoomServiceRecord> get box {
    if (_box == null) {
      throw Exception(
        'DeletedRoomServiceRecordsFunc not initialized. Call await DeletedRoomServiceRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<DeletedRoomServiceRecord> getAll() {
    if (_box == null || !_box!.isOpen) return [];
    return box.values.toList();
  }

  Future<int> put(DeletedRoomServiceRecord item) async {
    try {
      await box.put(item.recordUuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedRoomServiceRecordsFunc put failed ❌: $e');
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
      await mainLocalLog('DeletedRoomServiceRecordsFunc delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('DeletedRoomServiceRecordsFunc clear failed ❌: $e');
      return 0;
    }
  }
}
