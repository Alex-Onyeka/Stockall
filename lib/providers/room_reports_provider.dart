import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_room_reports/room_report.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/local_database/room_reports/room_reports_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RoomReportsProvider extends ChangeNotifier {
  static final RoomReportsProvider _instance = RoomReportsProvider._internal();
  factory RoomReportsProvider() => _instance;
  RoomReportsProvider._internal();

  final SupabaseClient supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'room_reports';

  List<RoomReport> reportsMain = [];
  bool isLoading = false;

  RoomReport? reportByUuid(String uuid) {
    for (final r in reportsMain) {
      if (r.uuid == uuid) return r;
    }
    return null;
  }

  List<RoomReport> reportsForRoom(String roomUuid) {
    return reportsMain.where((r) => r.roomUuid == roomUuid).toList();
  }

  List<RoomReport> reportsForBooking(String bookingUuid) {
    return reportsMain.where((r) => r.bookingUuid == bookingUuid).toList();
  }

  void clearReports() {
    reportsMain.clear();
    notifyListeners();
  }

  String _currentStaffName() {
    final user = currentUser();
    return '${user.name} ${user.lastName ?? ''}'.trim();
  }

  Future<RoomReport?> createReport({
    required String roomUuid,
    required String roomName,
    required String title,
    required String message,
    DateTime? reportTime,
    String? bookingUuid,
    String? customerUuid,
    String? customerName,
    String? customerPhone,
    String? departmentUuid,
    String? departmentName,
  }) async {
    try {
      final sid = shopId();
      final now = DateTime.now();
      final user = currentUser();
      final staffId = user.userId ?? AuthService().currentUser;
      final staffName = _currentStaffName();
      final currentDept = returnDepartmentProvider().currentDepartment();

      final report = RoomReport(
        uuid: uuidGen(),
        shopId: sid,
        roomUuid: roomUuid,
        roomName: roomName,
        title: title.trim(),
        message: message.trim(),
        reportTime: reportTime ?? now,
        bookingUuid: bookingUuid,
        customerUuid: customerUuid,
        customerName: customerName,
        customerPhone: customerPhone,
        staffId: staffId,
        staffName: staffName,
        departmentUuid: departmentUuid ?? currentDept?.uuid,
        departmentName: departmentName ?? currentDept?.name,
        createdAt: now,
        updatedAt: now,
      );

      await RoomReportsFunc().put(report);
      await CreatedRoomReportsFunc().put(CreatedRoomReport(report: report));
      await getReportsOffline();

      await returnEventsLogProvider().createLog(
        TempEventLogClass(
          shopId: sid,
          tableName: tableName,
          title: 'Room Report · ${report.roomName}',
          event: 'created',
          message: '${report.title} (${report.roomName})',
          staffName: staffName,
          departmentName: report.departmentName,
          departmentUuid: report.departmentUuid,
        ),
      );

      syncData();
      return report;
    } catch (e) {
      await mainLocalLog('Error Creating Room Report: $e');
      return null;
    }
  }

  Future<int> updateReport(RoomReport report) async {
    try {
      final updated = report.copyWith(updatedAt: DateTime.now());
      await RoomReportsFunc().put(updated);
      if (CreatedRoomReportsFunc().contains(updated.uuid)) {
        await CreatedRoomReportsFunc().put(CreatedRoomReport(report: updated));
      } else {
        await UpdatedRoomReportsFunc().put(UpdatedRoomReport(report: updated));
      }
      await getReportsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Updating Room Report: $e');
      return 0;
    }
  }

  Future<int> deleteReport(RoomReport report) async {
    try {
      await RoomReportsFunc().delete(report.uuid);
      await UpdatedRoomReportsFunc().delete(report.uuid);
      if (CreatedRoomReportsFunc().contains(report.uuid)) {
        await CreatedRoomReportsFunc().delete(report.uuid);
      } else {
        await DeletedRoomReportsFunc().put(
          DeletedRoomReport(reportUuid: report.uuid, shopId: report.shopId),
        );
      }
      await getReportsOffline();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Deleting Room Report: $e');
      return 0;
    }
  }

  Future<List<RoomReport>> getReportsOffline() async {
    reportsMain = RoomReportsFunc().getAll();
    notifyListeners();
    return reportsMain;
  }

  Future<List<RoomReport>> getReports() async {
    isLoading = true;
    notifyListeners();
    try {
      final online = await connectivity.isOnline();
      if (!online) {
        reportsMain = RoomReportsFunc().getAll();
        return reportsMain;
      }

      await syncData();

      final sid = shopId();
      final data = await supabase
          .from(tableName)
          .select()
          .eq('shop_id', sid)
          .order('report_time', ascending: false);

      final fetched =
          (data as List)
              .map((e) => RoomReport.fromJson(Map<String, dynamic>.from(e)))
              .toList();

      final deletedIds =
          DeletedRoomReportsFunc().getAll().map((d) => d.reportUuid).toSet();
      fetched.removeWhere((r) => deletedIds.contains(r.uuid));

      for (final created in CreatedRoomReportsFunc().getAll()) {
        if (!fetched.any((r) => r.uuid == created.report.uuid)) {
          fetched.add(created.report);
        }
      }
      for (final updated in UpdatedRoomReportsFunc().getAll()) {
        final idx = fetched.indexWhere((r) => r.uuid == updated.report.uuid);
        if (idx != -1) {
          fetched[idx] = updated.report;
        }
      }

      fetched.sort((a, b) => b.reportTime.compareTo(a.reportTime));
      await RoomReportsFunc().insertAll(fetched);
      reportsMain = fetched;
      return reportsMain;
    } catch (e) {
      await mainLocalLog('Error Fetching Room Reports: $e');
      reportsMain = RoomReportsFunc().getAll();
      return reportsMain;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> syncData() async {
    await createRoomReportsSync();
    await updateRoomReportsSync();
    await deleteRoomReportsSync();
  }

  Future<void> createRoomReportsSync() async {
    try {
      final items = CreatedRoomReportsFunc().getAll();
      if (items.isEmpty || !await connectivity.isOnline()) return;
      for (final item in items) {
        try {
          await supabase
              .from(tableName)
              .upsert(item.report.toJson(), onConflict: 'uuid');
          await CreatedRoomReportsFunc().delete(item.report.uuid);
        } catch (e) {
          await mainLocalLog(
            'Error Syncing Created Room Report ${item.report.uuid}: $e',
          );
        }
      }
    } catch (e) {
      await mainLocalLog('Error in createRoomReportsSync: $e');
    }
  }

  Future<void> updateRoomReportsSync() async {
    try {
      final items = UpdatedRoomReportsFunc().getAll();
      if (items.isEmpty || !await connectivity.isOnline()) return;
      for (final item in items) {
        try {
          await supabase
              .from(tableName)
              .update(item.report.toJson())
              .eq('uuid', item.report.uuid);
          await UpdatedRoomReportsFunc().delete(item.report.uuid);
        } catch (e) {
          await mainLocalLog(
            'Error Syncing Updated Room Report ${item.report.uuid}: $e',
          );
        }
      }
    } catch (e) {
      await mainLocalLog('Error in updateRoomReportsSync: $e');
    }
  }

  Future<void> deleteRoomReportsSync() async {
    try {
      final items = DeletedRoomReportsFunc().getAll();
      if (items.isEmpty || !await connectivity.isOnline()) return;
      for (final item in items) {
        try {
          await supabase
              .from(tableName)
              .delete()
              .eq('uuid', item.reportUuid);
          await DeletedRoomReportsFunc().delete(item.reportUuid);
        } catch (e) {
          await mainLocalLog(
            'Error Syncing Deleted Room Report ${item.reportUuid}: $e',
          );
        }
      }
    } catch (e) {
      await mainLocalLog('Error in deleteRoomReportsSync: $e');
    }
  }
}
