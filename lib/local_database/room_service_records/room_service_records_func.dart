import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_record.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/created/created_room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/deleted/deleted_room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/updated/updated_room_service_records_func.dart';
import 'package:stockall/main.dart';

class RoomServiceRecordsFunc {
  static final RoomServiceRecordsFunc instance =
      RoomServiceRecordsFunc._internal();
  factory RoomServiceRecordsFunc() => instance;
  RoomServiceRecordsFunc._internal();

  Box<RoomServiceRecord>? _box;
  final String boxName = 'roomServiceRecordsBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(RoomServiceRecordAdapter());
    _box = await openBoxSafely<RoomServiceRecord>(boxName);
    try {
      await CreatedRoomServiceRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing CreatedRoomServiceRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await UpdatedRoomServiceRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing UpdatedRoomServiceRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    try {
      await DeletedRoomServiceRecordsFunc().init();
    } catch (e, s) {
      await mainLocalLog(
        'Error initializing DeletedRoomServiceRecordsFunc: $e',
        error: e,
        stackTrace: s,
      );
    }
    await mainLocalLog('Room Service Records Box Initialized');
  }

  Box<RoomServiceRecord> get box {
    if (_box == null) {
      throw Exception(
        'RoomServiceRecordsFunc not initialized. Call await RoomServiceRecordsFunc().init() first.',
      );
    }
    return _box!;
  }

  List<RoomServiceRecord> getAll() {
    try {
      if (_box == null || !_box!.isOpen) return [];
      return box.values.toList();
    } catch (e, s) {
      mainLocalLog(
        'Error reading Room Service Records: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  // Puts what the server has in place of what is here: the shop's
  // records, or only one room's with [roomUuid].
  Future<int> replaceFetched(
    int shopId,
    List<RoomServiceRecord> items, {
    String? roomUuid,
  }) async {
    try {
      final kept = {for (final item in items) item.uuid};
      final staleKeys = [
        for (final entry in box.toMap().entries)
          if (entry.value.shopId == shopId &&
              (roomUuid == null || entry.value.roomUuid == roomUuid) &&
              !kept.contains(entry.value.uuid))
            entry.key,
      ];
      await box.putAll({for (final item in items) item.uuid: item});
      if (staleKeys.isNotEmpty) await box.deleteAll(staleKeys);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Service Records insert failed ❌: $e');
      return 0;
    }
  }

  Future<int> put(RoomServiceRecord item) async {
    try {
      await box.put(item.uuid, item);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Service Records put failed ❌: $e');
      return 0;
    }
  }

  // Merges fetched records into Hive without removing records from other
  // dates, skipping any UUID with pending local create/update/delete.
  Future<int> mergeFetched(List<RoomServiceRecord> items) async {
    if (items.isEmpty) return 1;
    try {
      final toPut = <String, RoomServiceRecord>{};
      for (final item in items) {
        if (CreatedRoomServiceRecordsFunc().contains(item.uuid) ||
            UpdatedRoomServiceRecordsFunc().contains(item.uuid) ||
            DeletedRoomServiceRecordsFunc().contains(item.uuid)) {
          continue;
        }
        toPut[item.uuid] = item;
      }
      if (toPut.isNotEmpty) {
        await box.putAll(toPut);
      }
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Service Records merge failed ❌: $e');
      return 0;
    }
  }

  Future<int> delete(String uuid) async {
    try {
      await box.delete(uuid);
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Service Records delete failed ❌: $e');
      return 0;
    }
  }

  Future<int> clear() async {
    try {
      await box.clear();
      return 1;
    } catch (e) {
      await mainLocalLog('Offline Room Service Records clear failed ❌: $e');
      return 0;
    }
  }

  bool hasPendingChanges() {
    return CreatedRoomServiceRecordsFunc().getAll().isNotEmpty ||
        UpdatedRoomServiceRecordsFunc().getAll().isNotEmpty ||
        DeletedRoomServiceRecordsFunc().getAll().isNotEmpty;
  }

  bool isSynced() {
    return !hasPendingChanges() && returnData().isSyncing == false;
  }
}
