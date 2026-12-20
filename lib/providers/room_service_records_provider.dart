import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_history.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_record.dart';
import 'package:stockall/classes/temp_room_service_records/unsynced/created/created_room_service_record.dart';
import 'package:stockall/classes/temp_room_service_records/unsynced/deleted/deleted_room_service_record.dart';
import 'package:stockall/classes/temp_room_service_records/unsynced/updated/updated_room_service_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/room_service_records/room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/created/created_room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/deleted/deleted_room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/updated/updated_room_service_records_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Room services recorded on Room Details. With a guest in the room they
// go on the guest's booking (no charge); otherwise they are kept here,
// on the room. Writes go to Hive, then a sync queue, then syncData().
class RoomServiceRecordsProvider extends ChangeNotifier {
  static final RoomServiceRecordsProvider _instance =
      RoomServiceRecordsProvider._internal();
  factory RoomServiceRecordsProvider() => _instance;
  RoomServiceRecordsProvider._internal();

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'room_service_records';

  List<RoomServiceRecord> recordsMain = [];

  // Same department rule as bookings, for lists that span rooms.
  List<RoomServiceRecord> records() {
    if (authorization(authorized: Authorizations().viewAllBookings)) {
      return List<RoomServiceRecord>.from(recordsMain);
    }
    return recordsMain.where((r) {
      return returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuid: r.departmentUuid,
        includeUnassignedWhenDeptSelected: true,
      );
    }).toList();
  }

  bool _hotelOn() => returnShopProvider().isHotelOn();

  void clearRecords() {
    recordsMain.clear();
    notifyListeners();
  }

  // The guest in the room now (checked in, past check-out included).
  BookingRecord? guestIn(String roomUuid) => activeBookingFor(
    returnBookingRecordsProvider().bookingsForRoom(roomUuid),
    DateTime.now(),
  );

  // Every room service of the room, its bookings' included.
  List<RoomServiceEntry> historyForRoom(String roomUuid) => roomServiceHistory(
    bookings: returnBookingRecordsProvider().bookingsForRoom(roomUuid),
    records: recordsMain.where((r) => r.roomUuid == roomUuid),
  );

  // Every room service the user can see, across rooms.
  List<RoomServiceEntry> history() => roomServiceHistory(
    bookings: returnBookingRecordsProvider().bookings(),
    records: records(),
  );

  //
  // Local writes
  //

  // Saves [service] on the guest's booking, or on the room when nobody is
  // in it; an edited entry stays where it was. Returns why it wasn't
  // saved, or null.
  Future<String?> saveService({
    required String roomUuid,
    required BookingRoomService service,
    RoomServiceEntry? editing,
  }) async {
    final denied = _deniedReason(roomUuid);
    if (denied != null) return denied;
    final booking = editing == null ? guestIn(roomUuid) : editing.booking;
    if (booking != null) {
      final result = await returnBookingRecordsProvider().saveRoomService(
        booking.uuid,
        service,
      );
      return result.isOk ? null : result.error ?? 'Please try again.';
    }
    final previous = editing?.record;
    if (previous != null && !_exists(previous.uuid)) {
      return 'This room service no longer exists.';
    }
    final room = returnRoomsProvider().roomByUuid(roomUuid)!;
    final department = returnDepartmentProvider().currentDepartment();
    final record = RoomServiceRecord(
      uuid: service.uuid,
      shopId: room.shopId,
      roomUuid: room.uuid,
      roomName: room.name,
      serviceTime: service.time,
      note: service.note,
      subStaffUuid: service.subStaffUuid,
      subStaffName: service.subStaffName,
      staffId: service.staffId,
      staffName: service.staffName,
      departmentUuid:
          previous == null ? department?.uuid : previous.departmentUuid,
      departmentName:
          previous == null ? department?.name : previous.departmentName,
      createdAt: service.createdAt,
      updatedAt: DateTime.now(),
    );
    final saved =
        previous == null
            ? await _createRecord(record)
            : await _updateRecord(record);
    return saved == 1
        ? null
        : 'The room service could not be saved. Please try again.';
  }

  // Returns why it wasn't removed, or null.
  Future<String?> removeService(RoomServiceEntry entry) async {
    final denied = _deniedReason(entry.roomUuid);
    if (denied != null) return denied;
    final booking = entry.booking;
    if (booking != null) {
      final result = await returnBookingRecordsProvider().removeRoomService(
        booking.uuid,
        entry.service.uuid,
      );
      return result.isOk ? null : result.error ?? 'Please try again.';
    }
    return await _deleteRecord(entry.record!) == 1
        ? null
        : 'The room service could not be removed. Please try again.';
  }

  String? _deniedReason(String roomUuid) {
    if (!authorization(
      authorized: Authorizations().manageBookingRoomServices,
    )) {
      return 'You don\'t have permission to change room services.';
    }
    final room = returnRoomsProvider().roomByUuid(roomUuid);
    if (room == null) return 'This room no longer exists.';
    if (room.ordersRestricted) {
      return restrictedRoomServiceReason(room.restrictedReason);
    }
    return null;
  }

  bool _exists(String uuid) => recordsMain.any((r) => r.uuid == uuid);

  Future<int> _createRecord(RoomServiceRecord record) async {
    try {
      if (await RoomServiceRecordsFunc().put(record) != 1) return 0;
      await CreatedRoomServiceRecordsFunc().put(
        CreatedRoomServiceRecord(record: record),
      );
      await getRecordsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Creating Room Service Record: $e');
      return 0;
    }
  }

  Future<int> _updateRecord(RoomServiceRecord record) async {
    try {
      if (await RoomServiceRecordsFunc().put(record) != 1) return 0;
      if (CreatedRoomServiceRecordsFunc().contains(record.uuid)) {
        await CreatedRoomServiceRecordsFunc().put(
          CreatedRoomServiceRecord(record: record),
        );
      } else {
        await UpdatedRoomServiceRecordsFunc().put(
          UpdatedRoomServiceRecord(record: record),
        );
      }
      await getRecordsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Updating Room Service Record: $e');
      return 0;
    }
  }

  Future<int> _deleteRecord(RoomServiceRecord record) async {
    try {
      if (await RoomServiceRecordsFunc().delete(record.uuid) != 1) return 0;
      await UpdatedRoomServiceRecordsFunc().delete(record.uuid);
      if (CreatedRoomServiceRecordsFunc().contains(record.uuid)) {
        await CreatedRoomServiceRecordsFunc().delete(record.uuid);
      } else {
        await DeletedRoomServiceRecordsFunc().put(
          DeletedRoomServiceRecord(
            recordUuid: record.uuid,
            shopId: record.shopId,
          ),
        );
      }
      await getRecordsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Deleting Room Service Record: $e');
      return 0;
    }
  }

  //
  // Sync
  //

  Future<void> createRoomServiceRecordsSync() async {
    await _upsertQueue(
      items:
          CreatedRoomServiceRecordsFunc().getAll().map((c) => c.record).toList(),
      onDone: (uuid) => CreatedRoomServiceRecordsFunc().delete(uuid),
      label: 'Created',
    );
  }

  Future<void> updateRoomServiceRecordsSync() async {
    await _upsertQueue(
      items:
          UpdatedRoomServiceRecordsFunc().getAll().map((u) => u.record).toList(),
      onDone: (uuid) => UpdatedRoomServiceRecordsFunc().delete(uuid),
      label: 'Updated',
    );
  }

  Future<void> _upsertQueue({
    required List<RoomServiceRecord> items,
    required Future<int> Function(String uuid) onDone,
    required String label,
  }) async {
    try {
      if (items.isEmpty || !await connectivity.isOnline()) return;
      var count = 0;
      for (final record in items) {
        try {
          final payload =
              record.toJson()
                ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
          await supabase.from(tableName).upsert(payload, onConflict: 'uuid');
          await onDone(record.uuid);
          count++;
        } on PostgrestException catch (e) {
          await mainLocalLog(
            'Error Syncing $label Room Service Record ${record.uuid}: $e',
          );
        }
      }
      await mainLocalLog('$count $label Room Service Records synced ✅');
    } catch (e) {
      await mainLocalLog('$label Room Service Records sync failed ❌: $e');
    }
  }

  Future<void> deleteRoomServiceRecordsSync() async {
    try {
      final deleted = DeletedRoomServiceRecordsFunc().getAll();
      if (deleted.isEmpty || !await connectivity.isOnline()) return;
      final uuids = deleted.map((d) => d.recordUuid).toList();
      await supabase.from(tableName).delete().inFilter('uuid', uuids);
      for (final uuid in uuids) {
        await DeletedRoomServiceRecordsFunc().delete(uuid);
      }
      await mainLocalLog('${uuids.length} Room Service Records deleted ✅');
    } catch (e) {
      await mainLocalLog('Deleted Room Service Records sync failed ❌: $e');
    }
  }

  // The shop's records, or only one room's with [roomUuid] (Room Details,
  // so opening a room doesn't download every room's history).
  Future<List<RoomServiceRecord>> getRecords({String? roomUuid}) async {
    await getRecordsOffline();
    try {
      if (!_hotelOn() ||
          !RoomServiceRecordsFunc().isSynced() ||
          !await connectivity.isOnline()) {
        return recordsMain;
      }
      final shop = shopId();
      final fetched = <RoomServiceRecord>[];
      const pageSize = 1000;
      var from = 0;
      while (true) {
        var query = supabase.from(tableName).select().eq('shop_id', shop);
        if (roomUuid != null) query = query.eq('room_uuid', roomUuid);
        final data = await query
            .order('service_time', ascending: false)
            .order('uuid')
            .range(from, from + pageSize - 1);
        fetched.addAll(data.map((json) => RoomServiceRecord.fromJson(json)));
        if (data.length < pageSize) break;
        from += pageSize;
      }
      if (RoomServiceRecordsFunc().isSynced()) {
        await RoomServiceRecordsFunc().replaceFetched(
          shop,
          fetched,
          roomUuid: roomUuid,
        );
      }
      await mainLocalLog('Room Service Records Gotten: ${fetched.length}');
    } catch (e) {
      await mainLocalLog('Error Getting Room Service Records: $e');
    }
    return getRecordsOffline();
  }

  // Loads today's room service records for [roomUuid]; if fewer than
  // [minCount] exist for today, also loads the latest [minCount] overall
  // from previous dates so Room Details stays fast and lightweight.
  Future<List<RoomServiceRecord>> getRecentRecordsForRoom(
    String roomUuid, {
    int minCount = 5,
  }) async {
    await getRecordsOffline();
    try {
      if (!_hotelOn() || !await connectivity.isOnline()) {
        return recordsMain;
      }
      final shop = shopId();
      final now = DateTime.now();
      final startOfToday = DateTime(now.year, now.month, now.day).toUtc();

      final todayData = await supabase
          .from(tableName)
          .select()
          .eq('shop_id', shop)
          .eq('room_uuid', roomUuid)
          .gte('service_time', startOfToday.toIso8601String())
          .order('service_time', ascending: false);

      final fetched = <String, RoomServiceRecord>{
        for (final json in todayData)
          (json['uuid'] as String): RoomServiceRecord.fromJson(json),
      };

      if (fetched.length < minCount) {
        final recentData = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shop)
            .eq('room_uuid', roomUuid)
            .order('service_time', ascending: false)
            .limit(minCount);
        for (final json in recentData) {
          final rec = RoomServiceRecord.fromJson(json);
          fetched[rec.uuid] = rec;
        }
      }

      await RoomServiceRecordsFunc().mergeFetched(fetched.values.toList());
      await mainLocalLog(
        'Recent Room Service Records Gotten ($roomUuid): ${fetched.length}',
      );
    } catch (e) {
      await mainLocalLog('Error Getting Recent Room Service Records: $e');
    }
    return getRecordsOffline();
  }

  // Loads room service records for [roomUuid] whose service_time falls in
  // [start, end), used by the "See All" Room Services date filter view.
  Future<List<RoomServiceRecord>> getRecordsForRoomInRange({
    required String roomUuid,
    required DateTime start,
    required DateTime end,
  }) async {
    await getRecordsOffline();
    try {
      if (!_hotelOn() || !await connectivity.isOnline()) {
        return recordsMain;
      }
      final shop = shopId();
      final fetched = <RoomServiceRecord>[];
      const pageSize = 1000;
      var from = 0;
      while (true) {
        final data = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shop)
            .eq('room_uuid', roomUuid)
            .gte('service_time', start.toUtc().toIso8601String())
            .lt('service_time', end.toUtc().toIso8601String())
            .order('service_time', ascending: false)
            .order('uuid')
            .range(from, from + pageSize - 1);
        fetched.addAll(data.map((json) => RoomServiceRecord.fromJson(json)));
        if (data.length < pageSize) break;
        from += pageSize;
      }
      await RoomServiceRecordsFunc().mergeFetched(fetched);
      await mainLocalLog(
        'Range Room Service Records Gotten ($roomUuid): ${fetched.length}',
      );
    } catch (e) {
      await mainLocalLog('Error Getting Range Room Service Records: $e');
    }
    return getRecordsOffline();
  }

  Future<List<RoomServiceRecord>> getRecordsOffline() async {
    final current = shopId();
    recordsMain =
        RoomServiceRecordsFunc()
            .getAll()
            .where((r) => r.shopId == current)
            .toList();
    notifyListeners();
    return recordsMain;
  }
}
