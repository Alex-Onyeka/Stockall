import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/services/unsynced/created_service_record.dart';
import 'package:stockall/classes/services/unsynced/deleted_service_record.dart';
import 'package:stockall/classes/services/unsynced/updated_service_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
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

  factory ServiceRecordResult.clash(List<ServiceRecord> conflicts) =>
      ServiceRecordResult._(
        isOk: false,
        conflicts: conflicts,
        error:
            'This service is already booked during the selected date and time.',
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
        AuthService().currentUser ??
        returnUserProviderSingle().currentUserMain?.userId;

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
    return recordsMain.where((r) => r.serviceUuid == serviceUuid).toList();
  }

  ServiceRecord? recordByUuid(String uuid) {
    for (final r in recordsMain) {
      if (r.uuid == uuid) return r;
    }
    return null;
  }

  ServiceLiveStatus liveStatusOf(ServiceModel service, {DateTime? at}) {
    return serviceLiveStatusAt(
      service: service,
      records: recordsForService(service.uuid),
      at: at,
    );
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
    final list =
        returnReceiptProviderSingle().receipts
            .where(
              (r) =>
                  r.serviceRecordUuid == serviceRecordUuid &&
                  (r.salesTypeIndex == ServiceRecordReceiptType.payment ||
                      r.salesTypeIndex == ServiceRecordReceiptType.refund),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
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
      notifyListeners();
      final res = await supabase
          .from(tableName)
          .select()
          .eq('shop_id', currentShopId)
          .order('record_start', ascending: false);

      final fetched =
          (res as List)
              .whereType<Map>()
              .map(
                (m) => ServiceRecord.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList();

      // Keep local unsynced creations/updates intact while merging remote data.
      final pendingCreates = {
        for (final c in CreatedServiceRecordsFunc().getAll()) c.record.uuid: c.record,
      };
      final pendingUpdates = {
        for (final u in UpdatedServiceRecordsFunc().getAll()) u.record.uuid: u.record,
      };
      final pendingDeletes = {
        for (final d in DeletedServiceRecordsFunc().getAll()) d.recordUuid,
      };

      final merged = <String, ServiceRecord>{};
      for (final r in fetched) {
        if (pendingDeletes.contains(r.uuid)) continue;
        merged[r.uuid] = pendingUpdates[r.uuid] ?? r;
      }
      for (final entry in pendingCreates.entries) {
        if (!pendingDeletes.contains(entry.key)) {
          merged[entry.key] = pendingUpdates[entry.key] ?? entry.value;
        }
      }

      await ServiceRecordsFunc().insertAll(merged.values.toList());
      recordsMain = ServiceRecordsFunc().getAll();
    } catch (e) {
      await mainLocalLog('Error fetching service records: $e');
      await loadOffline();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  //
  // Local writes + sync queue
  //

  Future<void> _saveCreate(ServiceRecord record, {bool sync = true}) async {
    record.updatedAt = DateTime.now();
    await ServiceRecordsFunc().put(record);
    await CreatedServiceRecordsFunc().put(CreatedServiceRecord(record: record));
    recordsMain = ServiceRecordsFunc().getAll();
    notifyListeners();
    if (sync) syncPending();
  }

  Future<void> _saveUpdate(ServiceRecord record, {bool sync = true}) async {
    record.updatedAt = DateTime.now();
    await ServiceRecordsFunc().put(record);
    final isUnsyncedCreate = CreatedServiceRecordsFunc()
        .getAll()
        .any((c) => c.record.uuid == record.uuid);
    if (isUnsyncedCreate) {
      await CreatedServiceRecordsFunc().put(
        CreatedServiceRecord(record: record),
      );
    } else {
      await UpdatedServiceRecordsFunc().put(
        UpdatedServiceRecord(record: record),
      );
    }
    recordsMain = ServiceRecordsFunc().getAll();
    notifyListeners();
    if (sync) syncPending();
  }

  Future<void> _saveDelete(ServiceRecord record, {bool sync = true}) async {
    await ServiceRecordsFunc().delete(record.uuid);
    final wasUnsyncedCreate = CreatedServiceRecordsFunc()
        .getAll()
        .any((c) => c.record.uuid == record.uuid);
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

  Future<void> syncPending() async {
    final online = await connectivity.isOnline();
    if (!online) return;

    // 1. Creates
    for (final item in CreatedServiceRecordsFunc().getAll()) {
      try {
        await supabase
            .from(tableName)
            .upsert(item.record.toJson(), onConflict: 'uuid');
        await CreatedServiceRecordsFunc().delete(item.record.uuid);
      } catch (e) {
        await mainLocalLog('Error syncing created service record: $e');
      }
    }

    // 2. Updates
    for (final item in UpdatedServiceRecordsFunc().getAll()) {
      try {
        await supabase
            .from(tableName)
            .upsert(item.record.toJson(), onConflict: 'uuid');
        await UpdatedServiceRecordsFunc().delete(item.record.uuid);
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

    final conflicts = serviceRecordConflicts(
      serviceUuid: record.serviceUuid,
      start: record.start,
      end: record.end,
      records: recordsMain,
    );
    if (conflicts.isNotEmpty) {
      return ServiceRecordResult.clash(conflicts);
    }

    final breakdown = PaymentBreakdown(payments);
    final payTotal = roundServiceMoney(breakdown.total);

    TempMainReceipt? createdReceipt;
    if (payTotal > 0.01) {
      final now = DateTime.now();
      final user = AuthService().currentUser;
      final staffName =
          returnUserProviderSingle().currentUserMain?.name ?? '';
      createdReceipt = buildServiceRecordPaymentReceipt(
        uuid: uuidGen(),
        record: record,
        payments: payments,
        createdAt: now,
        staffId: user ?? record.staffId,
        staffName: staffName.isNotEmpty ? staffName : record.staffName,
        selectedBank: selectedBank,
      );
      await returnReceiptProviderSingle().createReceipt(createdReceipt);
      record.amountPaid = roundServiceMoney(record.paid + payTotal);
    }

    await _saveCreate(record, sync: false);
    returnData().syncData();
    syncPending();
    return ServiceRecordResult.ok(record: record, receipt: createdReceipt);
  }

  Future<ServiceRecordResult> editServiceRecord(ServiceRecord updated) async {
    final dateErr = validateServiceRecordDates(
      start: updated.start,
      end: updated.end,
    );
    if (dateErr != null) return ServiceRecordResult.error(dateErr);

    final conflicts = serviceRecordConflicts(
      serviceUuid: updated.serviceUuid,
      start: updated.start,
      end: updated.end,
      records: recordsMain,
      ignoreUuid: updated.uuid,
    );
    if (conflicts.isNotEmpty) {
      return ServiceRecordResult.clash(conflicts);
    }

    await _saveUpdate(updated);
    return ServiceRecordResult.ok(record: updated);
  }

  /// Manually ends a service record (before scheduled end time or when open-ended).
  Future<ServiceRecordResult> endServiceRecord(
    ServiceRecord record, {
    String? completedStatusKey,
  }) async {
    if (record.isCancelled) {
      return ServiceRecordResult.error('A cancelled record cannot be ended.');
    }
    final now = DateTime.now();
    final updated = record.copyWith(
      endedAt: now,
      serviceStatus: completedStatusKey ?? record.serviceStatus,
      updatedAt: now,
    );
    await _saveUpdate(updated);
    return ServiceRecordResult.ok(record: updated);
  }

  /// Updates the customizable service status on [record].
  Future<ServiceRecordResult> updateServiceStatus(
    ServiceRecord record,
    String? statusKey,
  ) async {
    final now = DateTime.now();
    final normalized = statusKey?.toLowerCase().trim();
    DateTime? nextEndedAt = record.endedAt;
    DateTime? nextCancelledAt = record.cancelledAt;

    if ((normalized == 'completed' ||
            normalized == 'delivered' ||
            normalized == 'closed') &&
        nextEndedAt == null) {
      nextEndedAt = now;
    }
    if (normalized == 'cancelled' && nextCancelledAt == null) {
      nextCancelledAt = now;
    }

    final updated = record.copyWith(
      serviceStatus: statusKey,
      clearServiceStatus: statusKey == null,
      endedAt: nextEndedAt,
      cancelledAt: nextCancelledAt,
      updatedAt: now,
    );
    await _saveUpdate(updated);
    return ServiceRecordResult.ok(record: updated);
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
    final refundTotal = roundServiceMoney(PaymentBreakdown(refundPayments).total);
    TempMainReceipt? refundReceipt;
    var nextPaid = record.paid;

    if (refundTotal > 0.01) {
      final user = AuthService().currentUser;
      final staffName =
          returnUserProviderSingle().currentUserMain?.name ?? '';
      refundReceipt = buildServiceRecordRefundReceipt(
        uuid: uuidGen(),
        record: record,
        payments: refundPayments,
        createdAt: now,
        staffId: user ?? record.staffId,
        staffName: staffName.isNotEmpty ? staffName : record.staffName,
        comment: reason,
        selectedBank: selectedBank,
      );
      await returnReceiptProviderSingle().createReceipt(refundReceipt);
      nextPaid = roundServiceMoney((nextPaid - refundTotal).clamp(0.0, double.infinity));
    }

    final updated = record.copyWith(
      cancelledAt: now,
      cancelReason: reason,
      serviceStatus: 'cancelled',
      amountPaid: nextPaid,
      updatedAt: now,
    );
    await _saveUpdate(updated, sync: false);
    returnData().syncData();
    syncPending();
    return ServiceRecordResult.ok(record: updated, receipt: refundReceipt);
  }

  /// Records a payment against a service record and its unpaid added-item invoices.
  Future<ServiceRecordResult> addPaymentWithOrders({
    required ServiceRecord record,
    required List<PaymentEntry> entries,
    PaymentMethod? selectedBank,
  }) async {
    if (record.isCancelled) {
      return ServiceRecordResult.error(
        'A cancelled service record cannot take payments.',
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
      final ratio = total > 0 ? payAmt / total : 1.0;
      final scaledEntries =
          entries
              .map(
                (e) => PaymentEntry(
                  method: e.method,
                  amount: roundServiceMoney(e.amount * ratio),
                ),
              )
              .where((e) => e.amount > 0)
              .toList();
      final scaled = PaymentBreakdown(scaledEntries);
      await returnInvoicesProvider().makeInvoicePayment(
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
    }

    // 2. Apply remainder to the service record itself.
    TempMainReceipt? serviceReceipt;
    var updated = record;
    if (allocation.servicePayment > 0.01) {
      final payAmt = roundServiceMoney(allocation.servicePayment);
      final ratio = total > 0 ? payAmt / total : 1.0;
      final scaledEntries =
          entries
              .map(
                (e) => PaymentEntry(
                  method: e.method,
                  amount: roundServiceMoney(e.amount * ratio),
                ),
              )
              .where((e) => e.amount > 0)
              .toList();
      final now = DateTime.now();
      final user = AuthService().currentUser;
      final staffName =
          returnUserProviderSingle().currentUserMain?.name ?? '';
      serviceReceipt = buildServiceRecordPaymentReceipt(
        uuid: uuidGen(),
        record: record,
        payments: scaledEntries.isEmpty ? entries : scaledEntries,
        createdAt: now,
        staffId: user ?? record.staffId,
        staffName: staffName.isNotEmpty ? staffName : record.staffName,
        selectedBank: selectedBank,
      );
      await returnReceiptProviderSingle().createReceipt(serviceReceipt);
      updated = record.copyWith(
        amountPaid: roundServiceMoney(record.paid + payAmt),
        updatedAt: now,
      );
      await _saveUpdate(updated, sync: false);
    }

    returnData().syncData();
    syncPending();
    notifyListeners();
    return ServiceRecordResult.ok(record: updated, receipt: serviceReceipt);
  }

  Future<ServiceRecordResult> deleteServiceRecord(ServiceRecord record) async {
    await returnSalesProvider().discardServiceRecordCart(record.uuid);
    await _saveDelete(record);
    return ServiceRecordResult.ok(record: record);
  }
}
