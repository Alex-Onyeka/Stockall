import 'package:flutter/material.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/service_attendants/unsynced/created_service_attendant.dart';
import 'package:stockall/classes/service_attendants/unsynced/deleted_service_attendant.dart';
import 'package:stockall/classes/service_attendants/unsynced/updated_service_attendant.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/local_database/service_attendants/service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/created/created_service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/deleted/deleted_service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/updated/updated_service_attendants_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ServiceAttendantsProvider extends ChangeNotifier {
  static final ServiceAttendantsProvider _instance =
      ServiceAttendantsProvider._internal();
  factory ServiceAttendantsProvider() => _instance;
  ServiceAttendantsProvider._internal() {
    returnSubStaffProvider().addListener(_syncFromSubStaff);
  }

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'service_attendants';

  List<ServiceAttendant> attendantsMain = [];

  ServiceAttendant _fromSubStaff(TempSubStaff s) {
    return ServiceAttendant(
      uuid: s.uuid!,
      shopId: s.shopId,
      name:
          (s.staffName != null && s.staffName!.trim().isNotEmpty)
              ? s.staffName!.trim()
              : 'Sub-Staff',
      phone: s.phone,
      departmentUuid: s.departmentUuid,
      departmentName: s.departmentName,
      isActive: true,
      createdAt: s.createdAt,
      updatedAt: s.updatedAt,
    );
  }

  void _syncFromSubStaff() {
    final mapped =
        returnSubStaffProvider().subStaffsMain
            .where((s) => s.isServiceAttendantEnabled && s.uuid != null)
            .map(_fromSubStaff)
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          );
    attendantsMain = mapped;
    notifyListeners();
  }

  // The current department's service-enabled sub-staffs.
  List<ServiceAttendant> attendants() {
    return returnSubStaffProvider()
        .serviceAttendantSubStaffs()
        .where((s) => s.uuid != null)
        .map(_fromSubStaff)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  ServiceAttendant? attendantByUuid(String uuid) {
    for (final a in attendantsMain) {
      if (a.uuid == uuid) return a;
    }
    return null;
  }

  // Who can do [service], active or not. Deleted ones are skipped.
  List<ServiceAttendant> attendantsOf(ServiceModel service) {
    final uuids = service.attendantUuids ?? const [];
    if (uuids.isEmpty) return const [];
    return attendantsMain.where((a) => uuids.contains(a.uuid)).toList();
  }

  // Services that [attendantUuid] can do.
  List<ServiceModel> servicesOf(String attendantUuid) {
    return returnServicesProvider().services
        .where((s) => s.attendantUuids?.contains(attendantUuid) ?? false)
        .toList();
  }

  // [attendantUuid]'s bookings, newest first.
  List<ServiceRecord> bookingsOf(String attendantUuid) {
    return returnServiceRecordsProvider().recordsMain
        .where((r) => r.hasAttendantUuid(attendantUuid))
        .toList()
      ..sort((a, b) => b.start.compareTo(a.start));
  }

  // Bookings still to be done: running now or booked ahead, soonest first.
  List<ServiceRecord> openBookingsOf(String attendantUuid, {DateTime? now}) {
    return bookingsOf(attendantUuid)
        .where((r) => !isServiceRecordEnded(r, now: now))
        .toList()
        .reversed
        .toList();
  }

  void clearAttendants() {
    attendantsMain.clear();
    notifyListeners();
  }

  Future<int> createAttendant(ServiceAttendant attendant) async {
    try {
      attendant.createdAt ??= DateTime.now();
      attendant.updatedAt = DateTime.now();
      await ServiceAttendantsFunc().put(attendant);
      await CreatedServiceAttendantsFunc().put(
        CreatedServiceAttendant(attendant: attendant),
      );
      await getAttendantsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Creating Service Attendant: $e');
      return 0;
    }
  }

  Future<int> updateAttendant(ServiceAttendant attendant) async {
    try {
      attendant.updatedAt = DateTime.now();
      await ServiceAttendantsFunc().put(attendant);
      if (CreatedServiceAttendantsFunc().contains(attendant.uuid)) {
        await CreatedServiceAttendantsFunc().put(
          CreatedServiceAttendant(attendant: attendant),
        );
      } else {
        await UpdatedServiceAttendantsFunc().put(
          UpdatedServiceAttendant(attendant: attendant),
        );
      }
      await getAttendantsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Updating Service Attendant: $e');
      return 0;
    }
  }

  // Refused (0) while they have bookings to do: reassign those first, or
  // make the attendant inactive. Past bookings keep the saved name.
  Future<int> deleteAttendant(ServiceAttendant attendant) async {
    if (openBookingsOf(attendant.uuid).isNotEmpty) return 0;
    try {
      await ServiceAttendantsFunc().delete(attendant.uuid);
      await UpdatedServiceAttendantsFunc().delete(attendant.uuid);
      // A create being uploaded right now may reach the server: delete it
      // there too.
      final onlyHere =
          CreatedServiceAttendantsFunc().contains(attendant.uuid) &&
          _uploadingCreate != attendant.uuid;
      await CreatedServiceAttendantsFunc().delete(attendant.uuid);
      if (!onlyHere) {
        await DeletedServiceAttendantsFunc().put(
          DeletedServiceAttendant(
            attendantUuid: attendant.uuid,
            shopId: attendant.shopId,
          ),
        );
      }
      await getAttendantsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Deleting Service Attendant: $e');
      return 0;
    }
  }

  String? _uploadingCreate;

  Future<void> createServiceAttendantsSync() async {
    final queue = CreatedServiceAttendantsFunc();
    try {
      final items = queue.getAll();
      if (items.isEmpty || !await connectivity.isOnline()) return;
      var count = 0;
      for (final item in items) {
        final uuid = item.attendant.uuid;
        // Deleted here since the list was read.
        if (!queue.contains(uuid)) continue;
        _uploadingCreate = uuid;
        if (await _upload(item.attendant)) {
          count++;
          // Changed while uploading: it stays queued and goes up again.
          if (identical(queue.getByUuid(uuid), item)) await queue.delete(uuid);
        }
        _uploadingCreate = null;
      }
      await mainLocalLog('$count Created Service Attendants synced ✅');
    } catch (e) {
      await mainLocalLog('Created Service Attendants sync failed ❌: $e');
    } finally {
      _uploadingCreate = null;
    }
  }

  Future<void> updateServiceAttendantsSync() async {
    final queue = UpdatedServiceAttendantsFunc();
    try {
      final items = queue.getAll();
      if (items.isEmpty || !await connectivity.isOnline()) return;
      var count = 0;
      for (final item in items) {
        final uuid = item.attendant.uuid;
        if (queue.getByUuid(uuid) == null) continue;
        if (await _upload(item.attendant)) {
          count++;
          if (identical(queue.getByUuid(uuid), item)) await queue.delete(uuid);
        }
      }
      await mainLocalLog('$count Updated Service Attendants synced ✅');
    } catch (e) {
      await mainLocalLog('Updated Service Attendants sync failed ❌: $e');
    }
  }

  Future<bool> _upload(ServiceAttendant attendant) async {
    try {
      await supabase
          .from(tableName)
          .upsert(attendant.toJson(), onConflict: 'uuid');
      return true;
    } on PostgrestException catch (e) {
      await mainLocalLog(
        'Error Syncing Service Attendant ${attendant.uuid}: $e',
      );
      return false;
    }
  }

  Future<void> deleteServiceAttendantsSync() async {
    try {
      final deleted = DeletedServiceAttendantsFunc().getAll();
      if (deleted.isEmpty || !await connectivity.isOnline()) return;
      final uuids = deleted.map((d) => d.attendantUuid).toList();
      await supabase.from(tableName).delete().inFilter('uuid', uuids);
      for (final uuid in uuids) {
        await DeletedServiceAttendantsFunc().delete(uuid);
      }
      await mainLocalLog('${uuids.length} Service Attendants deleted ✅');
    } catch (e) {
      await mainLocalLog('Deleted Service Attendants sync failed ❌: $e');
    }
  }

  Future<List<ServiceAttendant>> getAttendants() async {
    await returnSubStaffProvider().getSubStaffs();
    _syncFromSubStaff();
    return attendantsMain;
  }

  Future<List<ServiceAttendant>> getAttendantsOffline() async {
    await returnSubStaffProvider().getSubStaffsOffline();
    _syncFromSubStaff();
    return attendantsMain;
  }
}
