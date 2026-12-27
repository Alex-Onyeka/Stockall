import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';
import 'package:stockall/classes/temp_rooms/unsynced/created/created_room.dart';
import 'package:stockall/classes/temp_rooms/unsynced/deleted/deleted_room.dart';
import 'package:stockall/classes/temp_rooms/unsynced/updated/updated_room.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/created/created_rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/deleted/deleted_rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/updated/updated_rooms_func.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/item_image_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RoomsDeleteResult {
  final List<RoomClass> deleted;

  // Rooms not deleted, with the active or upcoming bookings that block them.
  final Map<RoomClass, List<BookingRecord>> blocked;
  final List<RoomClass> failed;

  const RoomsDeleteResult({
    required this.deleted,
    required this.blocked,
    required this.failed,
  });
}

// Hotel rooms. Writes go to Hive, then a sync queue, then syncData().
class RoomsProvider extends ChangeNotifier {
  static final RoomsProvider _instance = RoomsProvider._internal();
  factory RoomsProvider() => _instance;
  RoomsProvider._internal();

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'rooms';

  List<RoomClass> roomsMain = [];

  bool isLoading = false;

  // Same rule as items (DataProvider.productList): with a department
  // selected, rooms in no department are shown too. Staff in no
  // department (without "view all") see only rooms in no department.
  static const bool includeRoomsWithNoDepartment = true;

  // Rooms visible to the current user:
  // - Users with "View All Rooms" see all rooms regardless of department.
  // - Otherwise, same rule as items: staff in a department see rooms in their
  //   department plus rooms in no department; staff in no department see rooms
  //   in no department. Never filtered by who created the room.
  List<RoomClass> rooms() {
    if (authorization(authorized: Authorizations().viewAllRooms)) {
      return List<RoomClass>.from(roomsMain);
    }
    return roomsMain.where((room) {
      return returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuids: room.departmentUuids,
        includeUnassignedWhenDeptSelected: includeRoomsWithNoDepartment,
      );
    }).toList();
  }

  RoomClass? roomByUuid(String uuid) {
    for (final room in roomsMain) {
      if (room.uuid == uuid) return room;
    }
    return null;
  }

  // Status now (or at [at]), from local bookings: works offline.
  RoomStatusInfo statusOf(RoomClass room, {DateTime? at}) {
    return roomStatusAt(
      room: room,
      bookings: BookingRecordsProvider().bookingsForRoom(room.uuid),
      at: at ?? DateTime.now(),
    );
  }

  bool _hotelOn() => returnShopProvider().isHotelOn();

  // Also stops the status timer (store switch, logout).
  void clearRooms() {
    roomsMain.clear();
    _statusTimer?.cancel();
    _statusTimer = null;
    notifyListeners();
  }

  //
  // Live status: rebuild listeners when a booking or unavailable period
  // starts or ends, or a room becomes ready by itself, so tiles move
  // between tabs without a refresh.
  //

  Timer? _statusTimer;

  // Long waits are split so a changed device clock or a sleeping
  // computer is caught up within this time.
  static const Duration _maxStatusWait = Duration(hours: 1);

  void scheduleStatusRefresh() {
    _statusTimer?.cancel();
    final now = DateTime.now();
    final next = nextStatusChange(
      rooms: roomsMain,
      bookings: BookingRecordsProvider().bookingsMain,
      now: now,
    );
    if (next == null) return;
    var wait = next.difference(now) + const Duration(seconds: 1);
    if (wait > _maxStatusWait) wait = _maxStatusWait;
    _statusTimer = Timer(wait, () {
      notifyListeners();
      scheduleStatusRefresh();
    });
  }

  //
  // Select mode (mass delete / duplicate)
  //

  bool isSelectRooms = false;
  final Set<String> selectedRoomUuids = {};

  void toggleIsSelectRooms(bool value) {
    isSelectRooms = value;
    if (!value) selectedRoomUuids.clear();
    notifyListeners();
  }

  void selectRoom(RoomClass room) {
    if (!selectedRoomUuids.remove(room.uuid)) {
      selectedRoomUuids.add(room.uuid);
    }
    notifyListeners();
  }

  void selectRoomsBulk(Iterable<String> uuids) {
    selectedRoomUuids.addAll(uuids);
    notifyListeners();
  }

  void deselectRoomsBulk(Iterable<String> uuids) {
    selectedRoomUuids.removeAll(uuids);
    notifyListeners();
  }

  List<RoomClass> selectedRooms() =>
      roomsMain
          .where((r) => selectedRoomUuids.contains(r.uuid))
          .toList();

  Future<RoomsDeleteResult> deleteSelectedRooms() async {
    final res = await deleteRooms(selectedRooms());
    toggleIsSelectRooms(false);
    return res;
  }

  // Copies the selected rooms in this shop, named like item copies.
  // Prices, settings, categories, departments and attendants are copied;
  // the copy starts available with no unavailable periods or bookings.
  Future<int> duplicateSelectedRooms() async {
    var result = 1;
    final staff = currentUser();
    for (final room in selectedRooms()) {
      final newUuid = uuidGen();
      final now = DateTime.now();
      final copy = room.copyWith(
        uuid: newUuid,
        name: '${room.name} Copy ${randomCode()}',
        pricesList:
            room
                .getPrices()
                .map(
                  (p) => p.copyWith(
                    uuid: uuidGen(),
                    roomUuid: newUuid,
                    createdAt: now,
                  ),
                )
                .toList(),
        isAvailable: true,
        manualBooked: false,
        unavailablePeriods: [],
        staffUuid: staff.userId,
        staffName: staff.name,
        createdAt: now,
      );
      copy.unavailableReason = null;
      copy.housekeepingStatus = null;
      copy.housekeepingUpdatedAt = null;
      copy.housekeepingReadyAt = null;
      if (await createRoom(copy, sync: false) != 1) result = 0;
    }
    syncData();
    toggleIsSelectRooms(false);
    return result;
  }

  //
  // Local writes
  //

  Future<int> createRoom(RoomClass room, {bool sync = true}) async {
    try {
      room.updatedAt = DateTime.now();
      await RoomsFunc().put(room);
      await CreatedRoomsFunc().put(CreatedRoom(room: room));
      await getRoomsOffline();
      if (sync) syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Creating Room: $e');
      return 0;
    }
  }

  // Add Room's "Add Multiple": createRoom for each room, but the list is
  // reloaded and synced once. Returns the uuids of rooms that failed.
  Future<List<String>> createRooms(List<RoomClass> rooms) async {
    final failed = <String>[];
    for (final room in rooms) {
      try {
        room.updatedAt = DateTime.now();
        await RoomsFunc().put(room);
        await CreatedRoomsFunc().put(CreatedRoom(room: room));
      } catch (e) {
        await mainLocalLog('Error Creating Room: $e');
        failed.add(room.uuid);
      }
    }
    try {
      await getRoomsOffline();
    } catch (e) {
      await mainLocalLog('Error Reloading Rooms: $e');
    }
    syncData();
    return failed;
  }

  Future<int> updateRoom(RoomClass room, {bool sync = true}) async {
    try {
      room.updatedAt = DateTime.now();
      // Housekeeping has its own updates, so a page opened before one
      // can't bring the old one back.
      final stored = RoomsFunc().getByUuid(room.uuid);
      if (stored != null) room.setHousekeepingFrom(stored);
      await RoomsFunc().put(room);
      // Not uploaded yet: replace the pending create instead.
      if (CreatedRoomsFunc().contains(room.uuid)) {
        await CreatedRoomsFunc().put(CreatedRoom(room: room));
      } else {
        await UpdatedRoomsFunc().put(UpdatedRoom(room: room));
      }
      await getRoomsOffline();
      if (sync) syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Updating Room: $e');
      return 0;
    }
  }

  // Room Details: the Available switch. The reason is kept only while
  // the room is unavailable.
  Future<int> setRoomAvailability(
    RoomClass room, {
    required bool isAvailable,
    String? reason,
    bool sync = true,
  }) {
    final updated = room.copyWith(isAvailable: isAvailable);
    final trimmed = reason?.trim();
    updated.unavailableReason =
        isAvailable || trimmed == null || trimmed.isEmpty ? null : trimmed;
    return updateRoom(updated, sync: sync);
  }

  Future<int> setRoomOrderRestriction(
    RoomClass room, {
    required bool ordersRestricted,
    String? reason,
  }) {
    final updated = room.copyWith(ordersRestricted: ordersRestricted);
    final trimmed = reason?.trim();
    updated.restrictedReason =
        !ordersRestricted || trimmed == null || trimmed.isEmpty
            ? null
            : trimmed;
    return updateRoom(updated);
  }

  // Room Details: Booked / Available for rooms Stockall doesn't manage.
  Future<int> setRoomManualBooked(RoomClass room, bool booked) {
    return updateRoom(room.copyWith(manualBooked: booked));
  }

  // Room Details: staff move the room to its next step (Start Cleaning,
  // Mark Ready, Mark Needs Cleaning). Needs Update Room Housekeeping.
  // Works on the stored room, so a step taken since the page opened
  // isn't repeated.
  Future<int> setHousekeepingStatus(RoomClass room, int status) async {
    if (!authorization(
      authorized: Authorizations().updateRoomHousekeeping,
    )) {
      return 0;
    }
    final stored = roomByUuid(room.uuid);
    if (stored == null ||
        status != RoomHousekeepingStatus.next(stored.housekeeping)) {
      return 0;
    }
    return _saveHousekeeping(
      stored,
      status,
      // Cleaning started before the room is due ready: it still is.
      readyAt:
          status == RoomHousekeepingStatus.cleaning
              ? stored.housekeepingReadyAt
              : null,
    );
  }

  /// Bulk housekeeping status update from Total Rooms multi-selection.
  Future<int> setHousekeepingStatusBulk(
    List<RoomClass> rooms,
    int status,
  ) async {
    if (!authorization(
      authorized: Authorizations().updateRoomHousekeeping,
    )) {
      return 0;
    }
    var result = 1;
    final minutes = returnShopProvider().userShop()?.roomCleaningMinutes;
    for (final room in rooms) {
      final stored = roomByUuid(room.uuid);
      if (stored == null) continue;
      final DateTime? readyAt =
          status == RoomHousekeepingStatus.dirty &&
                  minutes != null &&
                  minutes > 0
              ? DateTime.now().add(Duration(minutes: minutes))
              : status == RoomHousekeepingStatus.cleaning
              ? stored.housekeepingReadyAt
              : null;
      if (await _saveHousekeeping(
            stored,
            status,
            readyAt: readyAt,
            sync: false,
          ) !=
          1) {
        result = 0;
      }
    }
    syncData();
    toggleIsSelectRooms(false);
    return result;
  }

  /// Bulk availability toggle from Total Rooms multi-selection.
  Future<int> setAvailabilityBulk(
    List<RoomClass> rooms, {
    required bool isAvailable,
    String? reason,
  }) async {
    if (!authorization(authorized: Authorizations().updateRooms)) {
      return 0;
    }
    var result = 1;
    for (final room in rooms) {
      final stored = roomByUuid(room.uuid);
      if (stored == null) continue;
      if (await setRoomAvailability(
            stored,
            isAvailable: isAvailable,
            reason: reason,
            sync: false,
          ) !=
          1) {
        result = 0;
      }
    }
    syncData();
    toggleIsSelectRooms(false);
    return result;
  }

  // The guest left the room (check out, moved, or an active stay
  // cancelled). With auto-ready on, it is ready by itself after the
  // shop's cleaning time. Anyone who may do those may cause this.
  Future<int> markNeedsCleaning(String roomUuid) async {
    final room = roomByUuid(roomUuid);
    if (room == null) return 0;
    final minutes = returnShopProvider().userShop()?.roomCleaningMinutes;
    return _saveHousekeeping(
      room,
      RoomHousekeepingStatus.dirty,
      readyAt:
          minutes != null && minutes > 0
              ? DateTime.now().add(Duration(minutes: minutes))
              : null,
    );
  }

  Future<int> _saveHousekeeping(
    RoomClass room,
    int status, {
    required DateTime? readyAt,
    bool sync = true,
  }) async {
    try {
      final updated =
          room.copyWith()
            ..housekeepingStatus = status
            ..housekeepingUpdatedAt = DateTime.now()
            ..housekeepingReadyAt = readyAt;
      await RoomsFunc().put(updated);
      // Not uploaded yet: the create takes it along.
      if (CreatedRoomsFunc().contains(room.uuid)) {
        await CreatedRoomsFunc().put(CreatedRoom(room: updated));
      } else {
        await UpdatedRoomsFunc().put(
          UpdatedRoom(room: updated, housekeepingOnly: true),
        );
      }
      await getRoomsOffline();
      if (sync) syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Updating Housekeeping: $e');
      return 0;
    }
  }

  Future<int> addUnavailablePeriod(
    RoomClass room,
    RoomUnavailablePeriod period,
  ) {
    return updateRoom(
      room.copyWith(
        unavailablePeriods: [...room.getUnavailablePeriods(), period],
      ),
    );
  }

  Future<int> removeUnavailablePeriod(RoomClass room, String periodUuid) {
    return updateRoom(
      room.copyWith(
        unavailablePeriods:
            room
                .getUnavailablePeriods()
                .where((p) => p.uuid != periodUuid)
                .toList(),
      ),
    );
  }

  // Room Details: room attendants (sub-staff). Works on the stored room,
  // so a change saved since the page opened is kept. Each uuid once.
  Future<int> assignAttendants(String roomUuid, List<String> subStaffUuids) {
    final room = roomByUuid(roomUuid);
    if (room == null) return Future.value(0);
    final current = room.getAttendantUuids();
    return updateRoom(
      room.copyWith(
        attendantUuids: [
          ...current,
          ...subStaffUuids.where((u) => !current.contains(u)).toSet(),
        ],
      ),
    );
  }

  Future<int> unassignAttendant(String roomUuid, String subStaffUuid) {
    final room = roomByUuid(roomUuid);
    if (room == null) return Future.value(0);
    return updateRoom(
      room.copyWith(
        attendantUuids:
            room.getAttendantUuids().where((u) => u != subStaffUuid).toList(),
      ),
    );
  }

  // Deletes rooms that have no active or upcoming booking. Blocked rooms
  // are left untouched and returned with their bookings, so the page can
  // say which rooms and why. Past bookings of deleted rooms are kept.
  Future<RoomsDeleteResult> deleteRooms(List<RoomClass> rooms) async {
    final now = DateTime.now();
    final bookings = BookingRecordsProvider().bookingsMain;
    final blocked = <RoomClass, List<BookingRecord>>{};
    final deleted = <RoomClass>[];
    final failed = <RoomClass>[];
    for (final room in rooms) {
      final blocking = bookingsBlockingDelete(
        room: room,
        bookings: bookings,
        now: now,
      );
      if (blocking.isNotEmpty) {
        blocked[room] = blocking;
      } else if (await _deleteRoomLocal(room) == 1) {
        deleted.add(room);
      } else {
        failed.add(room);
      }
    }
    if (deleted.isNotEmpty) {
      await getRoomsOffline();
      syncData();
    }
    return RoomsDeleteResult(
      deleted: deleted,
      blocked: blocked,
      failed: failed,
    );
  }

  Future<int> _deleteRoomLocal(RoomClass room) async {
    try {
      await ItemImageService().removeAllItemImages(
        itemUuid: room.uuid,
        shopId: room.shopId,
        isStorage: false,
        isRoom: true,
        urls: room.effectiveImageUrls,
      );
      await RoomsFunc().delete(room.uuid);
      await UpdatedRoomsFunc().delete(room.uuid);
      await UpdatedRoomsFunc().delete(
        UpdatedRoomsFunc.housekeepingKey(room.uuid),
      );
      if (CreatedRoomsFunc().contains(room.uuid)) {
        await CreatedRoomsFunc().delete(room.uuid);
      } else {
        await DeletedRoomsFunc().put(
          DeletedRoom(roomUuid: room.uuid, shopId: room.shopId),
        );
      }
      return 1;
    } catch (e) {
      await mainLocalLog('Error Deleting Room: $e');
      return 0;
    }
  }

  //
  // Sync (called from DataProvider.syncData)
  //

  Future<void> createRoomsSync() async {
    await _upsertQueue(
      items: CreatedRoomsFunc().getAll().map((c) => c.room).toList(),
      onDone: (uuid) => CreatedRoomsFunc().delete(uuid),
      label: 'Created',
      withHousekeeping: true,
    );
  }

  Future<void> updateRoomsSync() async {
    final queued = UpdatedRoomsFunc().getAll();
    await _upsertQueue(
      items:
          queued
              .where((u) => !u.isHousekeepingOnly)
              .map((u) => u.room)
              .toList(),
      onDone: (uuid) => UpdatedRoomsFunc().delete(uuid),
      label: 'Updated',
    );
    await _updateHousekeepingSync(
      queued
          .where((u) => u.isHousekeepingOnly)
          .map((u) => u.room)
          .toList(),
    );
  }

  // Sends only the housekeeping columns, and only over an older change:
  // a device that was offline can't undo a newer one.
  Future<void> _updateHousekeepingSync(List<RoomClass> rooms) async {
    try {
      if (rooms.isEmpty || !await connectivity.isOnline()) return;
      for (final room in rooms) {
        try {
          final changedAt =
              room.housekeepingUpdatedAt!.toUtc().toIso8601String();
          await supabase
              .from(tableName)
              .update(room.housekeepingJson())
              .eq('uuid', room.uuid)
              .or(
                'housekeeping_updated_at.is.null,'
                'housekeeping_updated_at.lt."$changedAt"',
              );
          // Changed again while this was sending: keep the newer one.
          final queued = UpdatedRoomsFunc().housekeepingOf(room.uuid);
          if (queued?.room.housekeepingUpdatedAt ==
              room.housekeepingUpdatedAt) {
            await UpdatedRoomsFunc().delete(
              UpdatedRoomsFunc.housekeepingKey(room.uuid),
            );
          }
        } on PostgrestException catch (e) {
          await mainLocalLog(
            'Error Syncing Room Housekeeping ${room.uuid}: $e',
          );
        }
      }
      await mainLocalLog('${rooms.length} Rooms\' housekeeping synced ✅');
    } catch (e) {
      await mainLocalLog('Room housekeeping sync failed ❌: $e');
    }
  }

  // Upserts on uuid, so a retried create or an update of a row that
  // isn't there yet both work. Each row is sent on its own so one bad
  // row doesn't block the rest.
  Future<void> _upsertQueue({
    required List<RoomClass> items,
    required Future<int> Function(String uuid) onDone,
    required String label,
    bool withHousekeeping = false,
  }) async {
    try {
      if (items.isEmpty || !await connectivity.isOnline()) return;
      var count = 0;
      for (final room in items) {
        try {
          // updated_at is stamped at upload, not at the local edit,
          // so a change made offline and uploaded later is still newer
          // than other devices' last pull.
          final payload =
              room.toJson()
                ..['updated_at'] =
                    DateTime.now().toUtc().toIso8601String();
          if (withHousekeeping && room.housekeepingUpdatedAt != null) {
            payload.addAll(room.housekeepingJson());
          }
          await supabase
              .from(tableName)
              .upsert(payload, onConflict: 'uuid');
          await onDone(room.uuid);
          count++;
        } on PostgrestException catch (e) {
          await mainLocalLog(
            'Error Syncing $label Room ${room.uuid}: $e',
          );
        }
      }
      await mainLocalLog('$count $label Rooms synced ✅');
    } catch (e) {
      await mainLocalLog('$label Rooms sync failed ❌: $e');
    }
  }

  Future<void> deleteRoomsSync() async {
    try {
      final deleted = DeletedRoomsFunc().getAll();
      if (deleted.isEmpty || !await connectivity.isOnline()) return;
      final uuids = deleted.map((d) => d.roomUuid).toList();
      await supabase.from(tableName).delete().inFilter('uuid', uuids);
      for (final uuid in uuids) {
        await DeletedRoomsFunc().delete(uuid);
      }
      await mainLocalLog('${uuids.length} Rooms deleted ✅');
    } catch (e) {
      await mainLocalLog('Deleted Rooms sync failed ❌: $e');
    }
  }

  //
  // Loading
  //

  // Housekeeping never set on the server (from before it was synced):
  // the room keeps this device's.
  static void keepLocalHousekeeping({
    required List<RoomClass> fetched,
    required List<RoomClass> local,
  }) {
    final localByUuid = {for (final r in local) r.uuid: r};
    for (final room in fetched) {
      final own = localByUuid[room.uuid];
      if (room.housekeepingStatus == null && own != null) {
        room.setHousekeepingFrom(own);
      }
    }
  }

  // Loads from Supabase when online, Manage Hotel is on and nothing is
  // waiting to sync (so pending local changes are never overwritten).
  Future<List<RoomClass>> getRooms() async {
    await getRoomsOffline();
    try {
      if (!_hotelOn() ||
          !RoomsFunc().isSynced() ||
          !await connectivity.isOnline()) {
        return roomsMain;
      }
      isLoading = true;
      notifyListeners();
      final fetched = <RoomClass>[];
      const pageSize = 1000;
      var from = 0;
      while (true) {
        final data = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId())
            .order('created_at', ascending: true)
            .range(from, from + pageSize - 1);
        fetched.addAll(data.map((json) => RoomClass.fromJson(json)));
        if (data.length < pageSize) break;
        from += pageSize;
      }
      // Re-check: a write may have been queued while fetching.
      if (RoomsFunc().isSynced()) {
        keepLocalHousekeeping(fetched: fetched, local: RoomsFunc().getAll());
        await RoomsFunc().insertAll(fetched);
      }
      await mainLocalLog('Rooms Gotten: ${fetched.length}');
    } catch (e) {
      await mainLocalLog('Error Getting Rooms: $e');
    } finally {
      isLoading = false;
      await getRoomsOffline();
    }
    return roomsMain;
  }

  Future<List<RoomClass>> getRoomsOffline() async {
    final current = shopId();
    roomsMain =
        RoomsFunc().getAll().where((r) => r.shopId == current).toList();
    selectedRoomUuids.removeWhere(
      (uuid) => !roomsMain.any((r) => r.uuid == uuid),
    );
    scheduleStatusRefresh();
    notifyListeners();
    return roomsMain;
  }

  Future<void> syncPendingRoomImages() async {
    await ItemImageService().syncPendingImages(
      isStorage: false,
      isRoom: true,
      onItemImagesSynced: (
        itemUuid,
        newPrimaryUrl,
        addedUrls,
        removedUrls,
      ) async {
        List<String> mergeUrls(
          List<String> current,
          String? primary,
        ) {
          final merged =
              current
                  .where((u) => u.isNotEmpty && !removedUrls.contains(u))
                  .toList();
          for (final u in addedUrls) {
            if (u.isNotEmpty && !merged.contains(u)) merged.add(u);
          }
          if (primary != null && primary.isNotEmpty) {
            merged.remove(primary);
            merged.insert(0, primary);
          }
          return merged;
        }

        final local = RoomsFunc().getByUuid(itemUuid);
        if (local != null) {
          final merged = mergeUrls(
            local.effectiveImageUrls,
            newPrimaryUrl,
          );
          local.imageUrls = merged;
          local.imageUrl = merged.isNotEmpty ? merged.first : null;
          await RoomsFunc().put(local);
        }

        final createdMatch =
            CreatedRoomsFunc()
                .getAll()
                .where((c) => c.room.uuid == itemUuid)
                .toList();
        if (createdMatch.isNotEmpty) {
          final merged = mergeUrls(
            createdMatch.first.room.effectiveImageUrls,
            newPrimaryUrl,
          );
          createdMatch.first.room.imageUrls = merged;
          createdMatch.first.room.imageUrl =
              merged.isNotEmpty ? merged.first : null;
          await CreatedRoomsFunc().put(createdMatch.first);
          await getRoomsOffline();
          return;
        }

        final updatedMatch =
            UpdatedRoomsFunc()
                .getAll()
                .where(
                  (u) => u.room.uuid == itemUuid && !u.isHousekeepingOnly,
                )
                .toList();
        if (updatedMatch.isNotEmpty) {
          final merged = mergeUrls(
            updatedMatch.first.room.effectiveImageUrls,
            newPrimaryUrl,
          );
          updatedMatch.first.room.imageUrls = merged;
          updatedMatch.first.room.imageUrl =
              merged.isNotEmpty ? merged.first : null;
          updatedMatch.first.room.updatedAt = DateTime.now().toUtc();
          await UpdatedRoomsFunc().put(updatedMatch.first);
        }

        final merged =
            local != null
                ? local.effectiveImageUrls
                : mergeUrls(const [], newPrimaryUrl);
        await supabase
            .from(tableName)
            .update({
              'image_url': merged.isNotEmpty ? merged.first : null,
              'image_urls': merged,
            })
            .eq('uuid', itemUuid);
        await getRoomsOffline();
      },
    );
  }
}
