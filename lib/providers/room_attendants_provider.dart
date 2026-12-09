import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';
import 'package:stockall/classes/temp_room_attendants/unsynced/created/created_room_attendant.dart';
import 'package:stockall/classes/temp_room_attendants/unsynced/deleted/deleted_room_attendant.dart';
import 'package:stockall/classes/temp_room_attendants/unsynced/updated/updated_room_attendant.dart';
import 'package:stockall/local_database/room_attendants/room_attendants_func.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/created/created_room_attendants_func.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/deleted/deleted_room_attendants_func.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/updated/updated_room_attendants_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RoomAttendantsProvider extends ChangeNotifier {
  static final RoomAttendantsProvider _instance =
      RoomAttendantsProvider._internal();
  factory RoomAttendantsProvider() => _instance;
  RoomAttendantsProvider._internal();

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'room_attendants';

  List<RoomAttendantClass> attendantsMain = [];

  List<RoomAttendantClass> attendants() {
    return attendantsMain.where((a) {
      return returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuid: a.departmentUuid,
        includeUnassignedWhenDeptSelected: true,
      );
    }).toList();
  }

  RoomAttendantClass? attendantByUuid(String uuid) {
    for (final a in attendantsMain) {
      if (a.uuid == uuid) return a;
    }
    return null;
  }

  bool _hotelOn() => returnShopProvider().isHotelOn();

  void clearAttendants() {
    attendantsMain.clear();
    notifyListeners();
  }

  Future<int> createAttendant(RoomAttendantClass attendant) async {
    try {
      attendant.createdAt ??= DateTime.now();
      attendant.updatedAt = DateTime.now();
      await RoomAttendantsFunc().put(attendant);
      await CreatedRoomAttendantsFunc().put(
        CreatedRoomAttendant(attendant: attendant),
      );
      await getAttendantsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Creating Room Attendant: $e');
      return 0;
    }
  }

  Future<int> updateAttendant(RoomAttendantClass attendant) async {
    try {
      attendant.updatedAt = DateTime.now();
      await RoomAttendantsFunc().put(attendant);
      if (CreatedRoomAttendantsFunc().contains(attendant.uuid)) {
        await CreatedRoomAttendantsFunc().put(
          CreatedRoomAttendant(attendant: attendant),
        );
      } else {
        await UpdatedRoomAttendantsFunc().put(
          UpdatedRoomAttendant(attendant: attendant),
        );
      }
      await getAttendantsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Updating Room Attendant: $e');
      return 0;
    }
  }

  Future<int> deleteAttendant(RoomAttendantClass attendant) async {
    try {
      await RoomAttendantsFunc().delete(attendant.uuid);
      await UpdatedRoomAttendantsFunc().delete(attendant.uuid);
      if (CreatedRoomAttendantsFunc().contains(attendant.uuid)) {
        await CreatedRoomAttendantsFunc().delete(attendant.uuid);
      } else {
        await DeletedRoomAttendantsFunc().put(
          DeletedRoomAttendant(
            attendantUuid: attendant.uuid,
            shopId: attendant.shopId,
          ),
        );
      }
      await getAttendantsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Deleting Room Attendant: $e');
      return 0;
    }
  }

  Future<void> createRoomAttendantsSync() async {
    await _upsertQueue(
      items:
          CreatedRoomAttendantsFunc()
              .getAll()
              .map((c) => c.attendant)
              .toList(),
      onDone: (uuid) => CreatedRoomAttendantsFunc().delete(uuid),
      label: 'Created',
    );
  }

  Future<void> updateRoomAttendantsSync() async {
    await _upsertQueue(
      items:
          UpdatedRoomAttendantsFunc()
              .getAll()
              .map((u) => u.attendant)
              .toList(),
      onDone: (uuid) => UpdatedRoomAttendantsFunc().delete(uuid),
      label: 'Updated',
    );
  }

  Future<void> _upsertQueue({
    required List<RoomAttendantClass> items,
    required Future<int> Function(String uuid) onDone,
    required String label,
  }) async {
    try {
      if (items.isEmpty || !await connectivity.isOnline()) return;
      var count = 0;
      for (final attendant in items) {
        try {
          final payload =
              attendant.toJson()
                ..['updated_at'] = DateTime.now().toUtc().toIso8601String();
          await supabase
              .from(tableName)
              .upsert(payload, onConflict: 'uuid');
          await onDone(attendant.uuid);
          count++;
        } on PostgrestException catch (e) {
          await mainLocalLog(
            'Error Syncing $label Room Attendant ${attendant.uuid}: $e',
          );
        }
      }
      await mainLocalLog('$count $label Room Attendants synced ✅');
    } catch (e) {
      await mainLocalLog('$label Room Attendants sync failed ❌: $e');
    }
  }

  Future<void> deleteRoomAttendantsSync() async {
    try {
      final deleted = DeletedRoomAttendantsFunc().getAll();
      if (deleted.isEmpty || !await connectivity.isOnline()) return;
      final uuids = deleted.map((d) => d.attendantUuid).toList();
      await supabase.from(tableName).delete().inFilter('uuid', uuids);
      for (final uuid in uuids) {
        await DeletedRoomAttendantsFunc().delete(uuid);
      }
      await mainLocalLog('${uuids.length} Room Attendants deleted ✅');
    } catch (e) {
      await mainLocalLog('Deleted Room Attendants sync failed ❌: $e');
    }
  }

  Future<List<RoomAttendantClass>> getAttendants() async {
    await getAttendantsOffline();
    try {
      if (!_hotelOn() ||
          !RoomAttendantsFunc().isSynced() ||
          !await connectivity.isOnline()) {
        return attendantsMain;
      }
      final data = await supabase
          .from(tableName)
          .select()
          .eq('shop_id', shopId())
          .order('name', ascending: true);
      final fetched =
          data.map((json) => RoomAttendantClass.fromJson(json)).toList();
      if (RoomAttendantsFunc().isSynced()) {
        await RoomAttendantsFunc().insertAll(fetched);
      }
      await mainLocalLog('Room Attendants Gotten: ${fetched.length}');
    } catch (e) {
      await mainLocalLog('Error Getting Room Attendants: $e');
    }
    return getAttendantsOffline();
  }

  Future<List<RoomAttendantClass>> getAttendantsOffline() async {
    final current = shopId();
    attendantsMain =
        RoomAttendantsFunc()
            .getAll()
            .where((a) => a.shopId == current)
            .toList();
    notifyListeners();
    return attendantsMain;
  }
}
