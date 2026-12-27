import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_availability.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/services/unsynced/created_service_record.dart';
import 'package:stockall/classes/services/unsynced/deleted_service_record.dart';
import 'package:stockall/classes/services/unsynced/updated_service_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart'
    show mergeBookingReceipts;
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/created/created_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/deleted/deleted_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/updated/updated_receipts_func.dart';
import 'package:stockall/local_database/service_records/service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/created/created_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/deleted/deleted_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/updated/updated_service_records_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ServiceRecordResult {
  final bool isOk;
  final String? error;
  final List<ServiceRecord> conflicts;
  final ServiceRecord? record;
  final TempMainReceipt? receipt;

  const ServiceRecordResult._({
    required this.isOk,
    this.error,
    this.conflicts = const [],
    this.record,
    this.receipt,
  });

  factory ServiceRecordResult.ok({
    ServiceRecord? record,
    TempMainReceipt? receipt,
  }) => ServiceRecordResult._(isOk: true, record: record, receipt: receipt);

  factory ServiceRecordResult.error(String message) =>
      ServiceRecordResult._(isOk: false, error: message);

  /// [record] can't have its time: [conflicts] take it.
  factory ServiceRecordResult.clash(
    ServiceRecord record,
    List<ServiceRecord> conflicts,
  ) => ServiceRecordResult._(
    isOk: false,
    conflicts: conflicts,
    error: serviceClashMessage(record, conflicts),
  );
}

class ServiceRecordsProvider extends ChangeNotifier {
  static final ServiceRecordsProvider _instance =
      ServiceRecordsProvider._internal();
  factory ServiceRecordsProvider() => _instance;
  ServiceRecordsProvider._internal();

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'service_records';

  List<ServiceRecord> recordsMain = [];
  bool isLoading = false;

  /// Records visible to the current user (managed like Receipts):
  /// - Filtered by department (their department + unassigned).
  /// - Users with "View All Services" see all records in scope;
  ///   otherwise restricted to records created by the current user.
  List<ServiceRecord> records() {
    final canViewAll = authorization(
      authorized: Authorizations().viewAllServices,
    );
    final currentUid =
        returnUserProviderSingle().currentUserMain?.userId ??
        AuthService().currentUser;

    return recordsMain.where((record) {
      final deptMatch = returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuid: record.departmentUuid,
        includeUnassignedWhenDeptSelected: true,
      );
      if (!deptMatch) return false;
      if (canViewAll) return true;
      if (currentUid == null || currentUid.isEmpty) return true;
      return record.staffId == currentUid;
    }).toList();
  }

  List<ServiceRecord> recordsForService(String serviceUuid) {
    return records().where((r) => r.serviceUuid == serviceUuid).toList();
  }

  ServiceRecord? recordByUuid(String uuid) {
    for (final r in recordsMain) {
      if (r.uuid == uuid) return r;
    }
    return null;
  }

  ServiceAvailability availabilityOf(ServiceModel service, {DateTime? at}) {
    final myUserId =
        returnUserProviderSingle().currentUserMain?.userId ??
        AuthService().currentUser;
    return serviceAvailabilityAt(
      service: service,
      attendants: returnServiceAttendantsProvider().attendantsOf(service),
      records: recordsMain,
      myUserId: myUserId,
      at: at,
    );
  }

  bool _allowsConcurrent(ServiceRecord record) {
    final svc =
        returnServicesProvider().services
            .where((s) => s.uuid == record.serviceUuid)
            .firstOrNull;
    return svc?.allowsConcurrentBookings ?? false;
  }

  /// Open bookings that take the same time as [record]. Two devices can
  /// make them while one is offline.
  List<ServiceRecord> clashesOf(ServiceRecord record) {
    if (_allowsConcurrent(record)) return const [];
    return openServiceClashes(record, recordsMain);
  }

  List<ServiceRecordOrderEntry> ordersForRecord(String serviceRecordUuid) {
    return serviceRecordOrderEntries(
      serviceRecordUuid: serviceRecordUuid,
      receipts: returnReceiptProviderSingle().receipts,
      invoices: returnInvoicesProvider().invoicesMain,
      orders: returnOrdersProvider().orders,
    );
  }

  List<TempMainReceipt> paymentReceiptsForRecord(String serviceRecordUuid) {
    // This device's, plus any read from the server, minus those waiting to
    // be deleted.
    return mergeBookingReceipts(
      server: _serverReceipts[serviceRecordUuid] ?? const [],
      localPending: returnReceiptProviderSingle().receipts.where(
        (r) =>
            r.serviceRecordUuid == serviceRecordUuid && r.isServiceRecordReceipt,
      ),
      pendingDeleteUuids:
          DeletedReceiptsFunc()
              .getReceiptIds()
              .map((d) => d.receiptUuid)
              .toSet(),
    )..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  ServiceRecordMoney moneyOf(ServiceRecord record) {
    return serviceRecordMoneyOf(
      record: record,
      receipts: returnReceiptProviderSingle().receipts,
      invoices: returnInvoicesProvider().invoicesMain,
      orders: returnOrdersProvider().orders,
    );
  }

  void clearRecords() {
    recordsMain.clear();
    _serverReceipts.clear();
    _repairQueue.clear();
    notifyListeners();
  }

  Future<void> loadOffline() async {
    recordsMain = ServiceRecordsFunc().getAll();
    notifyListeners();
  }

  Future<void> fetchServiceRecords({int? shopIdOverride}) async {
    final currentShopId = shopIdOverride ?? shopId();
    if (currentShopId == 0) return;
    final online = await connectivity.isOnline();
    if (!online) {
      await loadOffline();
      return;
    }
    try {
      isLoading = true;
      _beginReading();
      notifyListeners();
      // Paged, so the server's row limit never drops older bookings;
      // ordered by uuid as well so pages don't overlap.
      const pageSize = 1000;
      final fetched = <ServiceRecord>[];
      while (true) {
        final data = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', currentShopId)
            .order('record_start', ascending: false)
            .order('uuid')
            .range(fetched.length, fetched.length + pageSize - 1);
        fetched.addAll(data.map((m) => ServiceRecord.fromJson(m)));
        if (data.length < pageSize) break;
      }

      final merged = _mergeRead(fetched);
      await ServiceRecordsFunc().insertAll(merged.values.toList());
      recordsMain = ServiceRecordsFunc().getAll();
    } catch (e) {
      await mainLocalLog('Error fetching service records: $e');
      await loadOffline();
    } finally {
      isLoading = false;
      _reading--;
      notifyListeners();
    }
  }

  // Reads of the bookings running now, and the bookings saved or deleted
  // here meanwhile: the rows read are older than those.
  int _reading = 0;
  final Set<String> _changedWhileFetching = {};

  void _beginReading() {
    if (_reading == 0) _changedWhileFetching.clear();
    _reading++;
  }

  // The bookings to keep, given the rows [fetched] from the server: those,
  // with this device's changes that aren't uploaded yet.
  Map<String, ServiceRecord> _mergeRead(List<ServiceRecord> fetched) {
    final pendingCreates = {
      for (final c in CreatedServiceRecordsFunc().getAll())
        c.record.uuid: c.record,
    };
    final pendingUpdates = {
      for (final u in UpdatedServiceRecordsFunc().getAll()) u.record.uuid: u,
    };
    final pendingDeletes = {
      for (final d in DeletedServiceRecordsFunc().getAll()) d.recordUuid,
    };

    final merged = <String, ServiceRecord>{};
    for (final r in fetched) {
      if (pendingDeletes.contains(r.uuid)) continue;
      final pending = pendingUpdates[r.uuid];
      merged[r.uuid] =
          pending == null
              ? r
              : mergeServiceRecord(
                remote: r,
                local: pending.record,
                columns: pending.changedColumns,
              );
    }
    for (final entry in pendingCreates.entries) {
      if (!pendingDeletes.contains(entry.key)) {
        merged[entry.key] = pendingUpdates[entry.key]?.record ?? entry.value;
      }
    }
    for (final uuid in _changedWhileFetching) {
      final local = ServiceRecordsFunc().getByUuid(uuid);
      if (local == null) {
        merged.remove(uuid);
      } else {
        merged[uuid] = local;
      }
    }
    return merged;
  }

  // Before a booking is saved: the server's bookings around its time, so a
  // clash made on another device is seen. Offline, or when the server is
  // slow, the bookings on this device are used as they are.
  Future<void> _refreshAround(ServiceRecord record) async {
    var reading = false;
    try {
      if (!await connectivity.isOnline()) return;
      _beginReading();
      reading = true;
      // From the day before: a booking can run past midnight.
      final from = serviceDayStart(
        record.start,
      ).subtract(const Duration(days: 1));
      final to = serviceDayEnd(record.end ?? record.start);
      final data = await supabase
          .from(tableName)
          .select()
          .eq('shop_id', record.shopId)
          .gte('record_start', from.toUtc().toIso8601String())
          .lt('record_start', to.toUtc().toIso8601String())
          .order('uuid')
          .timeout(const Duration(seconds: 6));
      final merged = _mergeRead([
        for (final m in data) ServiceRecord.fromJson(m),
      ]);
      // [record] itself stays as it is here: what changed is worked out from
      // this device's copy, so another device's changes to it are kept.
      merged.remove(record.uuid);
      await ServiceRecordsFunc().putAll(merged.values.toList());
      if (data.length < 1000) {
        // Deleted on another device.
        for (final r in recordsMain.toList()) {
          if (r.uuid != record.uuid &&
              !merged.containsKey(r.uuid) &&
              !r.start.isBefore(from) &&
              r.start.isBefore(to)) {
            await ServiceRecordsFunc().delete(r.uuid);
          }
        }
      }
      recordsMain = ServiceRecordsFunc().getAll();
      notifyListeners();
    } catch (e) {
      await mainLocalLog('Error checking service bookings online: $e');
    } finally {
      if (reading) _reading--;
    }
  }

  //
  // Local writes + sync queue
  //

  Future<void> _saveCreate(ServiceRecord record, {bool sync = true}) async {
    record.updatedAt = DateTime.now();
    if (_reading > 0) _changedWhileFetching.add(record.uuid);
    await ServiceRecordsFunc().put(record);
    await CreatedServiceRecordsFunc().put(CreatedServiceRecord(record: record));
    recordsMain = ServiceRecordsFunc().getAll();
    notifyListeners();
    if (sync) syncPending();
  }

  Future<void> _saveUpdate(ServiceRecord record, {bool sync = true}) async {
    record.updatedAt = DateTime.now();
    if (_reading > 0) _changedWhileFetching.add(record.uuid);
    // The columns changed since the last upload: this change's, plus any
    // still waiting. Null (send them all) when they can't be told.
    final previous = ServiceRecordsFunc().getByUuid(record.uuid);
    final waiting = UpdatedServiceRecordsFunc().getByUuid(record.uuid);
    final changed =
        previous == null ||
                identical(previous, record) ||
                (waiting != null && waiting.changedColumns == null)
            ? null
            : <String>{
              ...?waiting?.changedColumns,
              ...serviceRecordChangedColumns(previous, record),
            }.toList();
    await ServiceRecordsFunc().put(record);
    if (CreatedServiceRecordsFunc().getByUuid(record.uuid) != null) {
      await CreatedServiceRecordsFunc().put(
        CreatedServiceRecord(record: record),
      );
    } else {
      await UpdatedServiceRecordsFunc().put(
        UpdatedServiceRecord(record: record, changedColumns: changed),
      );
    }
    recordsMain = ServiceRecordsFunc().getAll();
    notifyListeners();
    if (sync) syncPending();
  }

  Future<void> _saveDelete(ServiceRecord record, {bool sync = true}) async {
    if (_reading > 0) _changedWhileFetching.add(record.uuid);
    await ServiceRecordsFunc().delete(record.uuid);
    // A create being uploaded right now may reach the server: delete it
    // there too.
    final wasUnsyncedCreate =
        CreatedServiceRecordsFunc().getByUuid(record.uuid) != null &&
        _uploadingCreate != record.uuid;
    await CreatedServiceRecordsFunc().delete(record.uuid);
    await UpdatedServiceRecordsFunc().delete(record.uuid);
    if (!wasUnsyncedCreate) {
      await DeletedServiceRecordsFunc().put(
        DeletedServiceRecord(recordUuid: record.uuid, shopId: record.shopId),
      );
    }
    recordsMain = ServiceRecordsFunc().getAll();
    notifyListeners();
    if (sync) syncPending();
  }

  // One sync at a time: a call during one runs it once more after, so a
  // newer change never races an older one to the server.
  Future<void>? _syncing;
  bool _syncAgain = false;
  String? _uploadingCreate;

  Future<void> syncPending() {
    final running = _syncing;
    if (running != null) {
      _syncAgain = true;
      return running;
    }
    return _syncing = _syncUntilDone().whenComplete(() => _syncing = null);
  }

  Future<void> _syncUntilDone() async {
    do {
      _syncAgain = false;
      await _syncOnce();
    } while (_syncAgain);
  }

  Future<void> _syncOnce() async {
    final online = await connectivity.isOnline();
    if (!online) return;

    // An entry is removed only if it is still the one uploaded. A newer
    // change made meanwhile stays, and goes up in another round.

    // 1. Creates
    for (final item in CreatedServiceRecordsFunc().getAll()) {
      final uuid = item.record.uuid;
      try {
        _uploadingCreate = uuid;
        await supabase
            .from(tableName)
            .upsert(item.record.toJson(), onConflict: 'uuid');
        final current = CreatedServiceRecordsFunc().getByUuid(uuid);
        if (identical(current, item)) {
          await CreatedServiceRecordsFunc().delete(uuid);
        } else {
          _syncAgain = true;
        }
      } catch (e) {
        await mainLocalLog('Error syncing created service record: $e');
      } finally {
        _uploadingCreate = null;
      }
    }

    // 2. Updates
    for (final item in UpdatedServiceRecordsFunc().getAll()) {
      final uuid = item.record.uuid;
      try {
        await supabase
            .from(tableName)
            .update(serviceRecordPayload(item.record, item.changedColumns))
            .eq('uuid', uuid)
            .eq('shop_id', item.record.shopId);
        final current = UpdatedServiceRecordsFunc().getByUuid(uuid);
        if (identical(current, item)) {
          await UpdatedServiceRecordsFunc().delete(uuid);
        } else {
          _syncAgain = true;
        }
      } catch (e) {
        await mainLocalLog('Error syncing updated service record: $e');
      }
    }

    // 3. Deletes
    for (final item in DeletedServiceRecordsFunc().getAll()) {
      try {
        await supabase
            .from(tableName)
            .delete()
            .eq('uuid', item.recordUuid)
            .eq('shop_id', item.shopId);
        await DeletedServiceRecordsFunc().delete(item.recordUuid);
      } catch (e) {
        await mainLocalLog('Error syncing deleted service record: $e');
      }
    }
  }

  //
  // Domain Actions
  //

  Future<ServiceRecordResult> createServiceRecordWithPayment({
    required ServiceRecord record,
    List<PaymentEntry> payments = const [],
    PaymentMethod? selectedBank,
  }) async {
    final dateErr = validateServiceRecordDates(
      start: record.start,
      end: record.end,
    );
    if (dateErr != null) return ServiceRecordResult.error(dateErr);
    if (record.isCalledOff) {
      return ServiceRecordResult.error('A new booking cannot be cancelled.');
    }
    final now = DateTime.now();
    final tooEarly = serviceStatusTooEarlyError(
      record.serviceStatus,
      record.start,
      now: now,
    );
    if (tooEarly != null) return ServiceRecordResult.error(tooEarly);
    // Recorded as done: it ended at its planned end, or just now.
    if (isCompletedStatusKey(record.serviceStatus)) {
      final end = record.end;
      record.endedAt ??= end != null && end.isBefore(now) ? end : now;
    } else if (record.serviceStatus == ServiceStatus.inProgress.value) {
      record.startedAt ??= record.start;
    }

    await _refreshAround(record);
    if (!_allowsConcurrent(record)) {
      final conflicts = serviceRecordClashes(record, recordsMain, now: now);
      if (conflicts.isNotEmpty) {
        return ServiceRecordResult.clash(record, conflicts);
      }
    }

    // The session it was booked in. Payments get the one open when paid.
    record.sessionUuid ??= returnBusinessSessionProviderSingle()
        .activeSessionUuidForNewRecord(
          BusinessSessionRecordTypes.services,
          record.departmentUuid,
        );

    // The booking first, then the receipt, then the amount paid: if the app
    // stops in between, repairAmountPaid sets the amount from the receipt.
    record.amountPaid = 0;
    await _saveCreate(record, sync: false);

    TempMainReceipt? createdReceipt;
    var saved = record;
    if (roundServiceMoney(PaymentBreakdown(payments).total) > 0.01) {
      createdReceipt = await _savePayment(
        record: record,
        payments: payments,
        selectedBank: selectedBank,
      );
      if (createdReceipt == null) {
        await _saveDelete(record, sync: false);
        return ServiceRecordResult.error(
          'The payment could not be saved, so the booking was not created. Please try again.',
        );
      }
      saved = record.copyWith(
        amountPaid: roundServiceMoney(createdReceipt.getTotalRevenue()),
      );
      await _saveUpdate(saved, sync: false);
    }
    await _log(saved, 'created', 'Service Booked', amount: saved.amount);
    if (createdReceipt != null) {
      await _log(
        saved,
        'created',
        'Service Payment',
        amount: createdReceipt.getTotalRevenue(),
      );
    }

    returnData().syncData();
    syncPending();
    return ServiceRecordResult.ok(record: saved, receipt: createdReceipt);
  }

  // [what] happened to [record], for the events log. [event] is created,
  // updated or deleted.
  Future<void> _log(
    ServiceRecord record,
    String event,
    String what, {
    double? amount,
  }) async {
    final code = record.uuid.split('-').first;
    final department = returnDepartmentProvider().currentDepartment();
    await returnEventsLogProvider().createLog(
      TempEventLogClass(
        shopId: record.shopId,
        tableName: tableName,
        title: record.serviceName,
        event: event,
        message:
            '$what #${(code.length > 5 ? code.substring(0, 5) : code).toUpperCase()}',
        amount: amount,
        itemName: record.serviceName,
        staffName: _currentStaffName(record),
        departmentUuid: department?.uuid,
        departmentName: department?.name,
      ),
    );
  }

  ServiceModel? _serviceOf(ServiceRecord record) {
    for (final s in returnServicesProvider().services) {
      if (s.uuid == record.serviceUuid) return s;
    }
    return null;
  }

  String? _currentStaffName(ServiceRecord record) {
    final name = returnUserProviderSingle().currentUserMain?.name ?? '';
    return name.isNotEmpty ? name : record.staffName;
  }

  // Saves [receipt] and reloads the list, so the booking shows it at once.
  Future<TempMainReceipt?> _saveReceipt(TempMainReceipt receipt) async {
    final saved = await returnReceiptProviderSingle().createReceipt(receipt);
    if (saved != null) {
      await returnReceiptProviderSingle().loadReceiptsOffline(receipt.shopId);
    }
    return saved;
  }

  // A payment receipt (type 6), or null if it couldn't be saved.
  Future<TempMainReceipt?> _savePayment({
    required ServiceRecord record,
    required List<PaymentEntry> payments,
    PaymentMethod? selectedBank,
  }) {
    return _saveReceipt(
      buildServiceRecordPaymentReceipt(
        uuid: uuidGen(),
        record: record,
        payments: payments,
        createdAt: DateTime.now(),
        staffId:
            returnUserProviderSingle().currentUserMain?.userId ??
            AuthService().currentUser ??
            record.staffId,
        staffName: _currentStaffName(record),
        selectedBank: selectedBank,
      ),
    );
  }

  // A refund receipt (type 7, negative amounts) for [payments], which are
  // the positive amounts paid back. Null if it couldn't be saved.
  Future<TempMainReceipt?> _saveRefund({
    required ServiceRecord record,
    required List<PaymentEntry> payments,
    PaymentMethod? selectedBank,
    String? comment,
  }) {
    return _saveReceipt(
      buildServiceRecordRefundReceipt(
        uuid: uuidGen(),
        record: record,
        payments: payments,
        createdAt: DateTime.now(),
        staffId:
            returnUserProviderSingle().currentUserMain?.userId ??
            AuthService().currentUser ??
            record.staffId,
        staffName: _currentStaffName(record),
        comment: comment,
        selectedBank: selectedBank,
      ),
    );
  }

  Future<ServiceRecordResult> editServiceRecord(ServiceRecord updated) async {
    final dateErr = validateServiceRecordDates(
      start: updated.start,
      end: updated.end,
    );
    if (dateErr != null) return ServiceRecordResult.error(dateErr);

    final now = DateTime.now();
    final previous = recordByUuid(updated.uuid);
    var next = updated;
    if (previous != null && previous.serviceStatus != updated.serviceStatus) {
      // The status changed in the form: its times change as they do on the
      // details page. [updated] still has the times of the old status.
      final key = updated.serviceStatus;
      if (key == ServiceStatus.cancelled.value) {
        return ServiceRecordResult.error(
          'Use Cancel Record to cancel this booking.',
        );
      }
      final tooEarly = serviceStatusTooEarlyError(key, updated.start, now: now);
      if (tooEarly != null) return ServiceRecordResult.error(tooEarly);
      next = withServiceStatus(
        updated.copyWith(
          serviceStatus: previous.serviceStatus,
          clearServiceStatus: previous.serviceStatus == null,
        ),
        key,
        now,
      );
    }

    final endedAt = next.endedAt;
    if (endedAt != null && !next.start.isBefore(endedAt)) {
      return ServiceRecordResult.error(
        'This booking has ended. Reopen it first, then move it.',
      );
    }
    // Moved: a start before its new time no longer counts.
    final startedAt = next.startedAt;
    if (startedAt != null && startedAt.isBefore(next.start)) {
      if (next.start.isAfter(now)) {
        final wasInProgress =
            next.serviceStatus == ServiceStatus.inProgress.value;
        final open = serviceOpenStatus(_serviceOf(next), started: false);
        next = next.copyWith(
          clearStartedAt: true,
          serviceStatus: wasInProgress ? open : null,
          clearServiceStatus: wasInProgress && open == null,
        );
      } else {
        next = next.copyWith(startedAt: next.start);
      }
    }

    if (previous == null || serviceRecordTimeChanged(previous, next)) {
      await _refreshAround(next);
      if (!_allowsConcurrent(next)) {
        final conflicts = serviceRecordClashes(next, recordsMain, now: now);
        if (conflicts.isNotEmpty) {
          return ServiceRecordResult.clash(next, conflicts);
        }
      }
    }

    await _saveUpdate(next);
    await _log(next, 'updated', 'Service Booking Updated');
    return ServiceRecordResult.ok(record: next);
  }

  /// Gives [from]'s open bookings to [to], except those at a time [to] is
  /// busy and those for a service [to] doesn't do. Returns how many moved
  /// and how many stayed.
  Future<({int moved, int stayed})> reassignBookings({
    required String fromAttendantUuid,
    required ServiceAttendant to,
  }) async {
    final now = DateTime.now();
    final open =
        recordsMain
            .where(
              (r) =>
                  r.hasAttendantUuid(fromAttendantUuid) &&
                  !isServiceRecordEnded(r, now: now),
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    var moved = 0;
    final attendantsProvider = returnServiceAttendantsProvider();
    for (final record in open) {
      final service = _serviceOf(record);
      if (service != null &&
          !(service.attendantUuids?.contains(to.uuid) ?? false)) {
        continue;
      }
      final nextUuids = [
        for (final u in record.attendantUuidList)
          u == fromAttendantUuid ? to.uuid : u,
      ];
      final encoded = ServiceRecord.encodeAttendantUuids(nextUuids);
      final uniqueUuids = encoded?.split(',') ?? const <String>[];
      String? selfAttendantName;
      if (record.attendantUserId != null &&
          record.attendantUserId!.trim().isNotEmpty) {
        final uid = record.attendantUserId!.trim();
        final matchedUser =
            returnUserProviderSingle().usersMain
                .where((u) => u.userId == uid)
                .firstOrNull;
        if (matchedUser != null) {
          selfAttendantName =
              '${matchedUser.name} ${matchedUser.lastName ?? ''}'.trim();
        } else if (returnUserProviderSingle().currentUserMain?.userId == uid) {
          selfAttendantName =
              returnUserProviderSingle().currentUserMain?.name ?? 'Myself';
        } else {
          selfAttendantName = 'Staff';
        }
      }
      final names = <String>[
        for (final u in uniqueUuids)
          u == to.uuid
              ? to.name
              : (attendantsProvider.attendantByUuid(u)?.name ?? 'Staff'),
        if (selfAttendantName != null && selfAttendantName.isNotEmpty)
          selfAttendantName,
      ];
      final next = record.copyWith(
        clearAttendant: true,
        attendantUuid: encoded,
        attendantUserId: record.attendantUserId,
        attendantName: names.join(', '),
      );
      if (!_allowsConcurrent(next) &&
          serviceRecordClashes(next, recordsMain, now: now).isNotEmpty) {
        continue;
      }
      await _saveUpdate(next, sync: false);
      await _log(next, 'updated', 'Service Booking Given to ${to.name}');
      moved++;
    }
    if (moved > 0) syncPending();
    return (moved: moved, stayed: open.length - moved);
  }

  /// Starts [record] now. Starting early moves it to now, so the result is
  /// a clash when something else is booked; [force] starts it anyway.
  Future<ServiceRecordResult> startServiceRecord(
    ServiceRecord record, {
    bool force = false,
  }) async {
    final now = DateTime.now();
    if (record.isCalledOff ||
        record.endedAt != null ||
        isServiceRecordCompletedStatus(record)) {
      return ServiceRecordResult.error(
        'This booking is closed. Reopen it first.',
      );
    }
    if (record.startedAt != null) {
      return ServiceRecordResult.error('This booking has already started.');
    }
    final hasInProgress =
        _serviceOf(record)?.supportsStatus(ServiceStatus.inProgress.value) ==
        true;
    final updated = startedServiceRecord(record, now).copyWith(
      serviceStatus: hasInProgress ? ServiceStatus.inProgress.value : null,
    );
    if (!force &&
        !_allowsConcurrent(updated) &&
        serviceRecordTimeChanged(record, updated)) {
      final clashes = serviceRecordClashes(updated, recordsMain, now: now);
      if (clashes.isNotEmpty) return ServiceRecordResult.clash(updated, clashes);
    }
    await _saveUpdate(updated);
    await _log(updated, 'updated', 'Service Started');
    return ServiceRecordResult.ok(record: updated);
  }

  /// Opens [record] again after it was ended, completed, cancelled or
  /// marked as a no-show. A clash when its time was given away meanwhile;
  /// [force] opens it anyway.
  Future<ServiceRecordResult> reopenServiceRecord(
    ServiceRecord record, {
    bool force = false,
  }) async {
    if (!record.isCalledOff &&
        record.endedAt == null &&
        !isServiceRecordCompletedStatus(record)) {
      return ServiceRecordResult.error('This booking is already open.');
    }
    final now = DateTime.now();
    final updated = reopenedServiceRecord(
      record,
      openStatus: serviceOpenStatus(
        _serviceOf(record),
        started: record.startedAt != null,
      ),
      now: now,
    );
    if (!force && !_allowsConcurrent(updated)) {
      final clashes = serviceRecordClashes(updated, recordsMain, now: now);
      if (clashes.isNotEmpty) return ServiceRecordResult.clash(updated, clashes);
    }
    await _saveUpdate(updated);
    await _log(updated, 'updated', 'Service Booking Reopened');
    return ServiceRecordResult.ok(record: updated);
  }

  /// Manually ends a service record (before scheduled end time or when open-ended).
  Future<ServiceRecordResult> endServiceRecord(
    ServiceRecord record, {
    String? completedStatusKey,
  }) async {
    final now = DateTime.now();
    final error = serviceRecordEndError(record, now: now);
    if (error != null) return ServiceRecordResult.error(error);
    final updated = record.copyWith(
      endedAt: now,
      serviceStatus: completedStatusKey ?? record.serviceStatus,
      updatedAt: now,
    );
    await _saveUpdate(updated);
    await _log(updated, 'updated', 'Service Ended');
    return ServiceRecordResult.ok(record: updated);
  }

  /// Updates the customizable service status on [record].
  Future<ServiceRecordResult> updateServiceStatus(
    ServiceRecord record,
    String? statusKey,
  ) async {
    final now = DateTime.now();
    // Money was paid: Cancel asks what to do with it.
    if (statusKey?.toLowerCase().trim() == 'cancelled' &&
        record.cancelledAt == null &&
        record.paid > 0.01) {
      return ServiceRecordResult.error(
        'This booking has been paid for. Use Cancel, so the refund can be recorded.',
      );
    }
    if (isCompletedStatusKey(statusKey)) {
      final error = serviceRecordEndError(record, now: now);
      if (error != null) return ServiceRecordResult.error(error);
    }

    final updated = withServiceStatus(record, statusKey, now);
    // Started early or opened again: its time may be taken.
    if (!_allowsConcurrent(updated) &&
        serviceRecordTimeChanged(record, updated)) {
      final clashes = serviceRecordClashes(updated, recordsMain, now: now);
      if (clashes.isNotEmpty) return ServiceRecordResult.clash(updated, clashes);
    }
    await _saveUpdate(updated);
    await _log(
      updated,
      'updated',
      'Service Status: ${_statusLabel(record, statusKey)}',
    );
    return ServiceRecordResult.ok(record: updated);
  }

  /// Replaces the bundled additional services on [record].
  Future<ServiceRecordResult> updateExtraServices(
    ServiceRecord record,
    List<ServiceRecordExtraService> extras,
  ) async {
    final updated = record.copyWith(
      extraServicesRaw: extras.map((e) => e.toJson()).toList(),
      updatedAt: DateTime.now(),
    );
    await _saveUpdate(updated);
    await _log(
      updated,
      'updated',
      'Updated Additional Services (${extras.length})',
    );
    return ServiceRecordResult.ok(record: updated);
  }

  String _statusLabel(ServiceRecord record, String? key) {
    if (key == null) return 'None';
    return _serviceOf(record)?.getStatusDefinition(key)?.label ?? key;
  }

  /// Marks [record] as a no-show once its start has passed. The deposit is
  /// kept unless [refundPayments] pays some or all of it back.
  Future<ServiceRecordResult> markNoShow({
    required ServiceRecord record,
    List<PaymentEntry> refundPayments = const [],
    PaymentMethod? selectedBank,
  }) async {
    final now = DateTime.now();
    final error =
        serviceRecordNoShowError(record, now: now) ??
        _refundError(record, refundPayments);
    if (error != null) return ServiceRecordResult.error(error);
    final result = await _callOff(
      record: record,
      updated: record.copyWith(noShowAt: now, updatedAt: now),
      refundPayments: refundPayments,
      selectedBank: selectedBank,
      refundComment: 'No-show',
      refundFailed:
          'The refund could not be saved, so the booking was not marked as a no-show. Please try again.',
    );
    if (result.isOk) await _log(result.record!, 'updated', 'Service No-Show');
    return result;
  }

  /// Cancels a service record with optional refund receipt.
  Future<ServiceRecordResult> cancelServiceRecord({
    required ServiceRecord record,
    String? reason,
    List<PaymentEntry> refundPayments = const [],
    PaymentMethod? selectedBank,
  }) async {
    if (record.isCancelled) {
      return ServiceRecordResult.error('This service record is already cancelled.');
    }
    final now = DateTime.now();
    final refundError = _refundError(record, refundPayments);
    if (refundError != null) return ServiceRecordResult.error(refundError);

    final result = await _callOff(
      record: record,
      updated: record.copyWith(
        cancelledAt: now,
        cancelReason: reason,
        serviceStatus: 'cancelled',
        updatedAt: now,
      ),
      refundPayments: refundPayments,
      selectedBank: selectedBank,
      refundComment: reason,
      refundFailed:
          'The refund could not be saved, so the booking was not cancelled. Please try again.',
    );
    if (result.isOk) await _log(result.record!, 'updated', 'Service Cancelled');
    return result;
  }

  // Saves [updated] (cancelled or a no-show) and its refund, if any. When
  // the refund can't be saved, [record] is put back as it was.
  Future<ServiceRecordResult> _callOff({
    required ServiceRecord record,
    required ServiceRecord updated,
    required List<PaymentEntry> refundPayments,
    required PaymentMethod? selectedBank,
    required String? refundComment,
    required String refundFailed,
  }) async {
    await _saveUpdate(updated, sync: false);

    TempMainReceipt? refundReceipt;
    if (roundServiceMoney(PaymentBreakdown(refundPayments).total) > 0.01) {
      refundReceipt = await _saveRefund(
        record: updated,
        payments: refundPayments,
        selectedBank: selectedBank,
        comment: refundComment,
      );
      if (refundReceipt == null) {
        await _saveUpdate(record.copyWith(), sync: false);
        return ServiceRecordResult.error(refundFailed);
      }
      updated = updated.copyWith(
        amountPaid: roundServiceMoney(
          updated.paid + serviceReceiptNet(refundReceipt),
        ),
      );
      await _saveUpdate(updated, sync: false);
      await _logRefund(updated, refundReceipt);
    }
    returnData().syncData();
    syncPending();
    return ServiceRecordResult.ok(record: updated, receipt: refundReceipt);
  }

  Future<void> _logRefund(ServiceRecord record, TempMainReceipt receipt) =>
      _log(
        record,
        'created',
        'Service Refund',
        amount: receipt.getTotalRevenue(),
      );

  // Why [payments] can't be paid back on [record], or null.
  String? _refundError(
    ServiceRecord record,
    List<PaymentEntry> payments, {
    double? maxRefund,
    String overLimitMessage = 'The refund is more than what was paid.',
  }) {
    final total = roundServiceMoney(PaymentBreakdown(payments).total);
    final limit = maxRefund ?? record.paid;
    if (total - limit > 0.01) {
      return overLimitMessage;
    }
    return null;
  }

  /// Pays back money still held on a cancelled booking, a no-show, or an
  /// overpaid active/completed service record.
  Future<ServiceRecordResult> refundServiceRecord({
    required ServiceRecord record,
    required List<PaymentEntry> payments,
    PaymentMethod? selectedBank,
    String? reason,
  }) async {
    final overpaid = moneyOf(record).overpaid;
    if (!record.isCalledOff && overpaid <= 0.01) {
      return ServiceRecordResult.error(
        'Cancel the booking first, then refund it.',
      );
    }
    if (roundServiceMoney(PaymentBreakdown(payments).total) <= 0.01) {
      return ServiceRecordResult.error('Enter a refund amount greater than 0.');
    }
    final refundError = _refundError(
      record,
      payments,
      maxRefund: record.isCalledOff ? record.paid : overpaid,
      overLimitMessage:
          record.isCalledOff
              ? 'The refund is more than what was paid.'
              : 'The refund is more than the overpaid amount.',
    );
    if (refundError != null) return ServiceRecordResult.error(refundError);
    final receipt = await _saveRefund(
      record: record,
      payments: payments,
      selectedBank: selectedBank,
      comment: reason,
    );
    if (receipt == null) {
      return ServiceRecordResult.error(
        'The refund could not be saved. Please try again.',
      );
    }
    final updated = record.copyWith(
      amountPaid: roundServiceMoney(record.paid + serviceReceiptNet(receipt)),
    );
    await _saveUpdate(updated, sync: false);
    await _logRefund(updated, receipt);
    returnData().syncData();
    syncPending();
    return ServiceRecordResult.ok(record: updated, receipt: receipt);
  }

  /// Scales [entries] proportionally so their rounded sum equals [targetAmount]
  /// exactly (absorbing any 0.01 rounding residual into the largest entry).
  List<PaymentEntry> _scalePaymentEntries({
    required List<PaymentEntry> entries,
    required double targetAmount,
    required double totalAmount,
  }) {
    final target = roundServiceMoney(targetAmount);
    if (target <= 0 || entries.isEmpty) return const [];
    final ratio = totalAmount > 0 ? target / totalAmount : 1.0;
    final scaled = <PaymentEntry>[
      for (final e in entries)
        if (roundServiceMoney(e.amount * ratio) > 0)
          PaymentEntry(
            method: e.method,
            amount: roundServiceMoney(e.amount * ratio),
          ),
    ];
    if (scaled.isEmpty) {
      return [PaymentEntry(method: entries.first.method, amount: target)];
    }
    final sum = roundServiceMoney(
      scaled.fold<double>(0, (acc, e) => acc + e.amount),
    );
    final diff = roundServiceMoney(target - sum);
    if (diff.abs() >= 0.005) {
      int maxIdx = 0;
      for (int i = 1; i < scaled.length; i++) {
        if (scaled[i].amount > scaled[maxIdx].amount) maxIdx = i;
      }
      final adjusted = roundServiceMoney(scaled[maxIdx].amount + diff);
      if (adjusted > 0) {
        scaled[maxIdx] = PaymentEntry(
          method: scaled[maxIdx].method,
          amount: adjusted,
        );
      }
    }
    return scaled;
  }

  /// Records a payment against a service record and its unpaid added-item invoices.
  Future<ServiceRecordResult> addPaymentWithOrders({
    required ServiceRecord record,
    required List<PaymentEntry> entries,
    PaymentMethod? selectedBank,
  }) async {
    if (record.isCalledOff) {
      return ServiceRecordResult.error(
        record.isNoShow
            ? 'A no-show cannot take payments.'
            : 'A cancelled service record cannot take payments.',
      );
    }
    final breakdown = PaymentBreakdown(entries);
    final total = roundServiceMoney(breakdown.total);
    if (total <= 0.01) {
      return ServiceRecordResult.error('Enter a payment amount greater than 0.');
    }

    final money = moneyOf(record);
    if (total - money.owed > 0.01) {
      return ServiceRecordResult.error(
        'Payment exceeds the remaining balance.',
      );
    }

    final orderEntries = ordersForRecord(record.uuid);
    final allocation = allocateServiceRecordPayment(
      paymentAmount: total,
      entries: orderEntries,
    );

    // 1. Settle unpaid added-item invoices oldest-first.
    for (final entry in allocation.invoicePayments.entries) {
      final inv =
          returnInvoicesProvider().invoicesMain
              .where((i) => i.uuid == entry.key)
              .firstOrNull;
      if (inv == null) continue;
      final payAmt = roundServiceMoney(entry.value);
      final scaledEntries = _scalePaymentEntries(
        entries: entries,
        targetAmount: payAmt,
        totalAmount: total,
      );
      final scaled = PaymentBreakdown(scaledEntries);
      final paid = await returnInvoicesProvider().makeInvoicePayment(
        invoice: inv,
        salesRecords: inv.getItemsNoVoid() ?? [],
        currentPayment: payAmt,
        cashAmount: scaled.cash,
        bankAmount: scaled.bank,
        customerAmount: scaled.account,
        entries: scaledEntries,
        entriesBank: selectedBank,
        isMultiple: true,
      );
      if (paid != 1) {
        returnData().syncData();
        return ServiceRecordResult.error(
          'The payment for the added items could not be saved. Check the balance before trying again.',
        );
      }
    }

    // 2. Apply remainder to the service record itself.
    TempMainReceipt? serviceReceipt;
    var updated = record;
    if (allocation.servicePayment > 0.01) {
      final payAmt = roundServiceMoney(allocation.servicePayment);
      final scaledEntries = _scalePaymentEntries(
        entries: entries,
        targetAmount: payAmt,
        totalAmount: total,
      );
      serviceReceipt = await _savePayment(
        record: record,
        payments: scaledEntries,
        selectedBank: selectedBank,
      );
      if (serviceReceipt == null) {
        returnData().syncData();
        return ServiceRecordResult.error(
          allocation.invoicePayments.isEmpty
              ? 'The payment could not be saved. Please try again.'
              : 'The added items were paid, but the payment for the service could not be saved. Check the balance before trying again.',
        );
      }
      updated = record.copyWith(
        amountPaid: roundServiceMoney(
          record.paid + serviceReceipt.getTotalRevenue(),
        ),
      );
      await _saveUpdate(updated, sync: false);
    }
    await _log(updated, 'created', 'Service Payment', amount: total);

    returnData().syncData();
    syncPending();
    notifyListeners();
    return ServiceRecordResult.ok(record: updated, receipt: serviceReceipt);
  }

  Future<ServiceRecordResult> deleteServiceRecord(ServiceRecord record) async {
    await returnSalesProvider().discardServiceRecordCart(record.uuid);
    await _saveDelete(record);
    _serverReceipts.remove(record.uuid);
    _repairQueue.remove(record.uuid);
    await _log(record, 'deleted', 'Service Booking Deleted');
    return ServiceRecordResult.ok(record: record);
  }

  //
  // Deleting a payment or refund receipt (receipt page)
  //

  // Why [receipt] can't be deleted (a payment whose delete would leave
  // refunds above payments), or null.
  String? deleteBlockedReason(TempMainReceipt receipt) {
    final uuid = receipt.serviceRecordUuid;
    if (uuid == null) return null;
    return serviceReceiptDeleteError(
      receipt: receipt,
      receipts: paymentReceiptsForRecord(uuid),
      record: recordByUuid(uuid),
    );
  }

  // Deletes a payment (type 6) or refund (7) and corrects the booking's
  // amount paid. 1 when deleted, 0 when not.
  Future<int> deleteServiceReceipt(TempMainReceipt receipt) async {
    if (deleteBlockedReason(receipt) != null) return 0;
    try {
      await returnReceiptProviderSingle()
          .deleteReceiptWithoutUpdatingInventory(receipt: receipt);
      final uuid = receipt.serviceRecordUuid;
      if (uuid != null) {
        _serverReceipts[uuid]?.removeWhere((r) => r.uuid == receipt.uuid);
        _repairQueue.add(uuid);
        final record = recordByUuid(uuid);
        if (record != null) {
          await _saveUpdate(
            record.copyWith(
              amountPaid: roundServiceMoney(
                record.paid - serviceReceiptNet(receipt),
              ),
            ),
            sync: false,
          );
        }
      }
      returnData().syncData();
      syncPending();
      return 1;
    } catch (e) {
      await mainLocalLog('Error deleting service receipt: $e');
      return 0;
    }
  }

  //
  // amountPaid repair, as for room bookings. Receipts are the source of
  // truth: two devices taking payments each save their own total, so it
  // is recomputed from the server's receipts plus this device's queued
  // ones after they upload, and when a booking is opened online.
  //

  // A booking's receipts last read from the server. Receipts are pulled
  // by date window, so older payments may not be on this device.
  final Map<String, List<TempMainReceipt>> _serverReceipts = {};

  // Bookings to check again although no receipt of theirs is queued (one
  // was deleted here).
  final Set<String> _repairQueue = {};

  // Called by syncData before the receipts are uploaded.
  Set<String> recordsWithQueuedReceipts() {
    final uuids = <String>{..._repairQueue};
    for (final created in CreatedReceiptsFunc().getReceipts()) {
      final receipt = created.receipt;
      if (receipt.isServiceRecordReceipt) uuids.add(receipt.serviceRecordUuid!);
    }
    final updated =
        UpdatedReceiptsFunc().getReceiptIds().map((u) => u.receiptUuid).toSet();
    if (updated.isNotEmpty) {
      for (final receipt in returnReceiptProviderSingle().receipts) {
        if (receipt.isServiceRecordReceipt && updated.contains(receipt.uuid)) {
          uuids.add(receipt.serviceRecordUuid!);
        }
      }
    }
    return uuids;
  }

  // Recomputes amountPaid for [recordUuids] and queues an update for any
  // that differ. Does nothing offline or when the server can't be read.
  // Returns how many changed.
  Future<int> repairAmountPaid(Iterable<String> recordUuids) async {
    final wanted = recordUuids.toSet();
    if (wanted.isEmpty) return 0;
    try {
      if (!await connectivity.isOnline()) return 0;
      final fromServer = <TempMainReceipt>[];
      final list = wanted.toList();
      const chunk = 100;
      const pageSize = 1000;
      for (var i = 0; i < list.length; i += chunk) {
        final part = list.skip(i).take(chunk).toList();
        var from = 0;
        while (true) {
          final data = await supabase
              .from('receipts')
              .select()
              .eq('shop_id', shopId())
              .inFilter('service_record_uuid', part)
              .inFilter('sale_type_index', [
                ServiceRecordReceiptType.payment,
                ServiceRecordReceiptType.refund,
              ])
              .order('uuid')
              .range(from, from + pageSize - 1);
          fromServer.addAll(data.map((m) => TempMainReceipt.fromJson(m)));
          if (data.length < pageSize) break;
          from += pageSize;
        }
      }
      return await _applyAmountPaidRepair(wanted, fromServer);
    } catch (e) {
      await mainLocalLog('Error repairing service amount paid: $e');
      return 0;
    }
  }

  Future<int> _applyAmountPaidRepair(
    Set<String> wanted,
    List<TempMainReceipt> fromServer,
  ) async {
    final queued =
        CreatedReceiptsFunc()
            .getReceipts()
            .map((c) => c.receipt)
            .where((r) => r.isServiceRecordReceipt)
            .toList();
    final deletes =
        DeletedReceiptsFunc().getReceiptIds().map((d) => d.receiptUuid).toSet();
    var changed = 0;
    for (final uuid in wanted) {
      final server =
          fromServer.where((r) => r.serviceRecordUuid == uuid).toList();
      _serverReceipts[uuid] = server;
      final record = recordByUuid(uuid);
      if (record == null) continue;
      final net = netPaidFromServiceReceipts(
        mergeBookingReceipts(
          server: server,
          localPending: queued.where((r) => r.serviceRecordUuid == uuid),
          pendingDeleteUuids: deletes,
        ),
      );
      if ((net - record.paid).abs() > 0.01) {
        await mainLocalLog(
          'Service record $uuid amount paid repaired: ${record.paid} -> $net',
        );
        await _saveUpdate(record.copyWith(amountPaid: net), sync: false);
        changed++;
      }
    }
    _repairQueue.removeAll(wanted);
    notifyListeners();
    return changed;
  }

  // Booking details: checks the amount paid against the server when
  // online, and uploads a corrected total straight away.
  Future<void> refreshPayments(String recordUuid) async {
    if (await repairAmountPaid([recordUuid]) > 0) syncPending();
  }
}
