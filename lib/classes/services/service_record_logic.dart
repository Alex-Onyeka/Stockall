import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';

// salesTypeIndex values on TempMainReceipt for service record payments/refunds.
// (Hotel bookings use 4 & 5.)
class ServiceRecordReceiptType {
  static const int payment = 6;
  static const int refund = 7;
}

enum ServiceRecordPayNow { paid, part, unpaid }

enum ServiceRecordState { upcoming, active, ended, cancelled }

enum ServiceRecordListTab { all, active, upcoming, past, unpaid }

enum ServiceLiveStatus { available, inUse, unavailable }

DateTime serviceDayStart(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime serviceDayEnd(DateTime d) =>
    DateTime(d.year, d.month, d.day).add(const Duration(days: 1));

bool isServiceRecordCancelled(ServiceRecord r) => r.isCancelled;

bool isServiceRecordCompletedStatus(ServiceRecord r) {
  final s = r.serviceStatus?.toLowerCase().trim();
  return s == 'completed' || s == 'delivered' || s == 'closed';
}

/// True when the service record has finished (cancelled, manually ended,
/// completed status, or its scheduled end time has passed).
bool isServiceRecordEnded(ServiceRecord r, {DateTime? now}) {
  if (isServiceRecordCancelled(r)) return true;
  if (r.endedAt != null) return true;
  if (isServiceRecordCompletedStatus(r)) return true;
  final current = now ?? DateTime.now();
  if (r.end != null && !r.end!.isAfter(current)) return true;
  return false;
}

/// True when the record is currently occupying the service at [at].
bool isServiceRecordActiveAt(ServiceRecord r, DateTime at) {
  if (isServiceRecordCancelled(r)) return false;
  if (r.endedAt != null && !r.endedAt!.isAfter(at)) return false;
  if (isServiceRecordCompletedStatus(r) && r.endedAt == null) return false;
  if (at.isBefore(r.start)) return false;
  final effEnd = r.effectiveEnd;
  if (effEnd != null && !effEnd.isAfter(at)) return false;
  return true;
}

/// Lifecycle state of a service record at [now].
ServiceRecordState serviceRecordStateOf(ServiceRecord r, {DateTime? now}) {
  if (isServiceRecordCancelled(r)) return ServiceRecordState.cancelled;
  if (r.endedAt != null || isServiceRecordCompletedStatus(r)) {
    return ServiceRecordState.ended;
  }
  final current = now ?? DateTime.now();
  if (current.isBefore(r.start)) return ServiceRecordState.upcoming;
  if (r.end != null && !r.end!.isAfter(current)) {
    return ServiceRecordState.ended;
  }
  return ServiceRecordState.active;
}

/// Live status of a [ServiceModel] at [at], considering its availability
/// toggle and any active service record occupying it right now.
ServiceLiveStatus serviceLiveStatusAt({
  required ServiceModel service,
  required Iterable<ServiceRecord> records,
  DateTime? at,
}) {
  if (service.serviceStatusEnum == ServiceStatus.unavailable ||
      !service.isActive) {
    return ServiceLiveStatus.unavailable;
  }
  final moment = at ?? DateTime.now();
  final hasActive = records.any(
    (r) => r.serviceUuid == service.uuid && isServiceRecordActiveAt(r, moment),
  );
  return hasActive ? ServiceLiveStatus.inUse : ServiceLiveStatus.available;
}

/// True if a record still holds a time slot (for no-overlap checks).
/// Cancelled records never hold a slot. Completed/ended records only hold
/// `[start, effectiveEnd)` up to when they ended (never open-ended).
bool _holdsSlot(ServiceRecord r) => !isServiceRecordCancelled(r);

/// Effective end time of [r] for overlap checking.
/// If [r] is completed without an explicit `endedAt`, falls back to `end ?? updatedAt ?? start`.
/// If [r] is active/upcoming and has no `end` and no `endedAt`, returns `null` (open-ended ∞).
DateTime? _slotEndForOverlap(ServiceRecord r) {
  if (r.endedAt != null) return r.endedAt;
  if (r.end != null) return r.end;
  if (isServiceRecordCompletedStatus(r)) {
    return r.updatedAt ?? r.start;
  }
  return null; // open-ended: holds slot until manually ended
}

/// Checks whether two intervals `[aStart, aEnd)` and `[bStart, bEnd)` overlap,
/// where a `null` end means open-ended (`+∞`).
bool intervalsOverlap({
  required DateTime aStart,
  DateTime? aEnd,
  required DateTime bStart,
  DateTime? bEnd,
}) {
  if (aEnd != null && !aEnd.isAfter(bStart)) return false;
  if (bEnd != null && !bEnd.isAfter(aStart)) return false;
  return true;
}

/// Returns all existing records for [serviceUuid] that overlap `[start, end)`.
/// Cancelled records and [ignoreUuid] are excluded.
List<ServiceRecord> serviceRecordConflicts({
  required String serviceUuid,
  required DateTime start,
  DateTime? end,
  required Iterable<ServiceRecord> records,
  String? ignoreUuid,
}) {
  return records.where((r) {
    if (r.serviceUuid != serviceUuid) return false;
    if (ignoreUuid != null && r.uuid == ignoreUuid) return false;
    if (!_holdsSlot(r)) return false;
    final rEnd = _slotEndForOverlap(r);
    return intervalsOverlap(
      aStart: start,
      aEnd: end,
      bStart: r.start,
      bEnd: rEnd,
    );
  }).toList()..sort((a, b) => a.start.compareTo(b.start));
}

/// Validates start/end dates before saving a service record.
/// Returns an error message or null when valid.
String? validateServiceRecordDates({
  required DateTime start,
  DateTime? end,
}) {
  if (end != null && !end.isAfter(start)) {
    return 'End date & time must be after the start date & time.';
  }
  return null;
}

/// Day summary for the service calendar (mirrors RoomDayInfo).
class ServiceDayInfo {
  final DateTime day;
  final bool isUnavailable;
  final List<ServiceRecord> records;

  const ServiceDayInfo({
    required this.day,
    required this.isUnavailable,
    required this.records,
  });

  bool get hasRecords => records.isNotEmpty;
}

ServiceDayInfo serviceDayInfo({
  required ServiceModel service,
  required Iterable<ServiceRecord> records,
  required DateTime day,
}) {
  final dayStart = serviceDayStart(day);
  final dayEnd = serviceDayEnd(day);
  final matching =
      records.where((r) {
        if (r.serviceUuid != service.uuid) return false;
        if (!_holdsSlot(r)) return false;
        final rEnd = _slotEndForOverlap(r);
        return intervalsOverlap(
          aStart: dayStart,
          aEnd: dayEnd,
          bStart: r.start,
          bEnd: rEnd,
        );
      }).toList()..sort((a, b) => a.start.compareTo(b.start));

  return ServiceDayInfo(
    day: dayStart,
    isUnavailable:
        service.serviceStatusEnum == ServiceStatus.unavailable ||
        !service.isActive,
    records: matching,
  );
}

/// Pricing calculation for a service record.
class ServiceRecordPrice {
  final double subtotal;
  final double discountAmount;
  final double amount;

  const ServiceRecordPrice({
    required this.subtotal,
    required this.discountAmount,
    required this.amount,
  });
}

ServiceRecordPrice priceServiceRecord({
  required double unitPrice,
  required double quantity,
  double? discount,
  int? discountType,
}) {
  final qty = quantity <= 0 ? 1.0 : quantity;
  final price = unitPrice < 0 ? 0.0 : unitPrice;
  final subtotal = price * qty;
  final rawDisc = (discount ?? 0).clamp(0.0, double.infinity);
  double discountAmount;
  if (ServiceRecordDiscountType.isFixed(discountType)) {
    discountAmount = rawDisc.clamp(0.0, subtotal);
  } else {
    final pct = rawDisc.clamp(0.0, 100.0);
    discountAmount = subtotal * (pct / 100.0);
  }
  final amount = (subtotal - discountAmount).clamp(0.0, double.infinity);
  return ServiceRecordPrice(
    subtotal: subtotal,
    discountAmount: discountAmount,
    amount: amount,
  );
}

//
// Linked item orders & combined money (mirrors BookingOrdersLogic / BookingMoney)
//

enum ServiceRecordOrderKind { sale, invoice, order }

class ServiceRecordOrderEntry {
  final ServiceRecordOrderKind kind;
  final String uuid;
  final DateTime createdAt;
  final double total;
  final double paid;
  final int itemCount;
  final String summary;
  final TempMainReceipt? receipt;
  final TempInvoice? invoice;
  final Orders? order;

  const ServiceRecordOrderEntry({
    required this.kind,
    required this.uuid,
    required this.createdAt,
    required this.total,
    required this.paid,
    required this.itemCount,
    required this.summary,
    this.receipt,
    this.invoice,
    this.order,
  });

  double get balance => (total - paid).clamp(0.0, double.infinity);
  bool get isPaid => balance <= 0.01;
}

List<ServiceRecordOrderEntry> serviceRecordOrderEntries({
  required String serviceRecordUuid,
  required Iterable<TempMainReceipt> receipts,
  required Iterable<TempInvoice> invoices,
  required Iterable<Orders> orders,
}) {
  final entries = <ServiceRecordOrderEntry>[];

  // Linked item receipts (Pay Now) — exclude service record payment/refund receipts (6 & 7)
  // and exclude invoice payment receipts (invoiceUuid != null).
  for (final r in receipts) {
    if (r.serviceRecordUuid != serviceRecordUuid) continue;
    if (r.salesTypeIndex == ServiceRecordReceiptType.payment ||
        r.salesTypeIndex == ServiceRecordReceiptType.refund) {
      continue;
    }
    if (r.invoiceUuid != null) continue;
    final items = r.items ?? const [];
    final summary =
        items.isEmpty
            ? 'Item Sale'
            : items.length == 1
            ? (items.first.productName)
            : '${items.first.productName} +${items.length - 1} more';
    final total = r.getTotalRevenue();
    entries.add(
      ServiceRecordOrderEntry(
        kind: ServiceRecordOrderKind.sale,
        uuid: r.uuid ?? '',
        createdAt: r.createdAt,
        total: total,
        paid: total,
        itemCount: items.length,
        summary: summary,
        receipt: r,
      ),
    );
  }

  // Linked item invoices (Add to Record)
  for (final inv in invoices) {
    if (inv.serviceRecordUuid != serviceRecordUuid) continue;
    final items = inv.items ?? const [];
    final summary =
        items.isEmpty
            ? 'Added Items'
            : items.length == 1
            ? (items.first.productName)
            : '${items.first.productName} +${items.length - 1} more';
    final total = inv.getTotalMainRevenueInvoice();
    final paid = receipts
        .where((r) => r.invoiceUuid == inv.uuid)
        .fold<double>(0.0, (sum, r) => sum + r.getTotalRevenue());
    entries.add(
      ServiceRecordOrderEntry(
        kind: ServiceRecordOrderKind.invoice,
        uuid: inv.uuid ?? '',
        createdAt: inv.createdAt,
        total: total,
        paid: paid.clamp(0.0, total),
        itemCount: items.length,
        summary: summary,
        invoice: inv,
      ),
    );
  }

  // Linked orders (if any)
  for (final ord in orders) {
    if (ord.serviceRecordUuid != serviceRecordUuid) continue;
    final items = ord.orderItems;
    final summary =
        items.isEmpty
            ? 'Order'
            : items.length == 1
            ? items.first.productName
            : '${items.first.productName} +${items.length - 1} more';
    final total = ord.getTotalMainRevenueOrder();
    final paid = receipts
        .where((r) => r.orderUuid == ord.uuid)
        .fold<double>(0.0, (sum, r) => sum + r.getTotalRevenue());
    entries.add(
      ServiceRecordOrderEntry(
        kind: ServiceRecordOrderKind.order,
        uuid: ord.uuid ?? '',
        createdAt: ord.createdAt,
        total: total,
        paid: paid.clamp(0.0, total),
        itemCount: items.length,
        summary: summary,
        order: ord,
      ),
    );
  }

  entries.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return entries;
}

class ServiceRecordMoney {
  final double serviceAmount;
  final double servicePaid;
  final double itemsTotal;
  final double itemsPaid;
  final double invoicesOwed;

  const ServiceRecordMoney({
    required this.serviceAmount,
    required this.servicePaid,
    required this.itemsTotal,
    required this.itemsPaid,
    required this.invoicesOwed,
  });

  double get total => serviceAmount + itemsTotal;
  double get paid => servicePaid + itemsPaid;
  double get serviceOwed =>
      (serviceAmount - servicePaid).clamp(0.0, double.infinity);
  double get owed => (serviceOwed + invoicesOwed).clamp(0.0, double.infinity);
  double get overpaid => (paid - total).clamp(0.0, double.infinity);
  bool get isFullyPaid => owed <= 0.01;
}

ServiceRecordMoney serviceRecordMoneyOf({
  required ServiceRecord record,
  required Iterable<TempMainReceipt> receipts,
  required Iterable<TempInvoice> invoices,
  Iterable<Orders> orders = const [],
}) {
  final entries = serviceRecordOrderEntries(
    serviceRecordUuid: record.uuid,
    receipts: receipts,
    invoices: invoices,
    orders: orders,
  );
  double itemsTotal = 0;
  double itemsPaid = 0;
  double invoicesOwed = 0;
  for (final e in entries) {
    itemsTotal += e.total;
    itemsPaid += e.paid;
    if (e.kind == ServiceRecordOrderKind.invoice) {
      invoicesOwed += e.balance;
    }
  }
  return ServiceRecordMoney(
    serviceAmount: record.amount,
    servicePaid: record.paid,
    itemsTotal: itemsTotal,
    itemsPaid: itemsPaid,
    invoicesOwed: invoicesOwed,
  );
}

/// Allocates a payment across unpaid linked invoices (oldest first), then
/// applies any remainder to the service record's own balance.
class ServiceRecordPaymentAllocation {
  final Map<String, double> invoicePayments;
  final double servicePayment;

  const ServiceRecordPaymentAllocation({
    required this.invoicePayments,
    required this.servicePayment,
  });
}

ServiceRecordPaymentAllocation allocateServiceRecordPayment({
  required double paymentAmount,
  required List<ServiceRecordOrderEntry> entries,
}) {
  var remaining = paymentAmount;
  final invoicePayments = <String, double>{};

  final unpaidInvoices =
      entries
          .where(
            (e) =>
                e.kind == ServiceRecordOrderKind.invoice &&
                e.balance > 0.01 &&
                e.uuid.isNotEmpty,
          )
          .toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  for (final inv in unpaidInvoices) {
    if (remaining <= 0.01) break;
    final take = remaining >= inv.balance ? inv.balance : remaining;
    invoicePayments[inv.uuid] = take;
    remaining -= take;
  }

  return ServiceRecordPaymentAllocation(
    invoicePayments: invoicePayments,
    servicePayment: remaining > 0.01 ? remaining : 0.0,
  );
}

/// Filters service records by tab and optional search / status.
List<ServiceRecord> filterServiceRecords({
  required Iterable<ServiceRecord> records,
  ServiceRecordListTab tab = ServiceRecordListTab.all,
  String? statusKey,
  String? query,
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final q = (query ?? '').trim().toLowerCase();

  return records.where((r) {
    if (statusKey != null && statusKey.isNotEmpty) {
      if ((r.serviceStatus ?? '') != statusKey) return false;
    }
    if (q.isNotEmpty) {
      final hitName = r.serviceName.toLowerCase().contains(q);
      final hitCust = (r.customerName ?? '').toLowerCase().contains(q);
      final hitComment = (r.comment ?? '').toLowerCase().contains(q);
      if (!hitName && !hitCust && !hitComment) return false;
    }
    final state = serviceRecordStateOf(r, now: current);
    switch (tab) {
      case ServiceRecordListTab.all:
        return true;
      case ServiceRecordListTab.active:
        return state == ServiceRecordState.active;
      case ServiceRecordListTab.upcoming:
        return state == ServiceRecordState.upcoming;
      case ServiceRecordListTab.past:
        return state == ServiceRecordState.ended ||
            state == ServiceRecordState.cancelled;
      case ServiceRecordListTab.unpaid:
        return !r.isCancelled && (r.amount - r.paid) > 0.01;
    }
  }).toList()..sort((a, b) => b.start.compareTo(a.start));
}

double roundServiceMoney(double value) => (value * 100).round() / 100;

/// Builds a payment receipt (`salesTypeIndex = 6`) for a [ServiceRecord].
TempMainReceipt buildServiceRecordPaymentReceipt({
  required String uuid,
  required ServiceRecord record,
  required List<PaymentEntry> payments,
  required DateTime createdAt,
  String? staffId,
  String? staffName,
  String? comment,
  PaymentMethod? selectedBank,
  String? sessionUuid,
}) {
  final breakdown = PaymentBreakdown(payments);
  return TempMainReceipt(
    uuid: uuid,
    createdAt: createdAt,
    shopId: record.shopId,
    staffId: staffId ?? record.staffId,
    staffName: staffName ?? record.staffName,
    customerUuid: record.customerUuid,
    customerName: record.customerName,
    paymentMethod: breakdown.label,
    cashAlt: breakdown.cash,
    bank: breakdown.bank,
    customerAccount: breakdown.account,
    paymentEntries: breakdown.compact,
    selectedBank: selectedBank,
    departmentUuidNew: record.departmentUuid,
    departmentName: record.departmentName,
    cartName: null,
    subStaffUuid: record.subStaffUuid,
    subStaffName: record.subStaffName,
    isInvoice: false,
    salesTypeIndex: ServiceRecordReceiptType.payment,
    serviceRecordUuid: record.uuid,
    serviceRecordServiceUuid: record.serviceUuid,
    serviceRecordServiceName: record.serviceName,
    serviceRecordStart: record.start,
    serviceRecordEnd: record.effectiveEnd,
    sessionUuid: sessionUuid ?? record.sessionUuid,
    comment: comment,
    originalCost: 0,
    balance: 0,
  );
}

/// Builds a refund receipt (`salesTypeIndex = 7`) for a [ServiceRecord].
TempMainReceipt buildServiceRecordRefundReceipt({
  required String uuid,
  required ServiceRecord record,
  required List<PaymentEntry> payments,
  required DateTime createdAt,
  String? staffId,
  String? staffName,
  String? comment,
  PaymentMethod? selectedBank,
  String? sessionUuid,
}) {
  final breakdown = PaymentBreakdown(payments);
  return TempMainReceipt(
    uuid: uuid,
    createdAt: createdAt,
    shopId: record.shopId,
    staffId: staffId ?? record.staffId,
    staffName: staffName ?? record.staffName,
    customerUuid: record.customerUuid,
    customerName: record.customerName,
    paymentMethod: breakdown.label,
    cashAlt: breakdown.cash,
    bank: breakdown.bank,
    customerAccount: breakdown.account,
    paymentEntries: breakdown.compact,
    selectedBank: selectedBank,
    departmentUuidNew: record.departmentUuid,
    departmentName: record.departmentName,
    cartName: null,
    subStaffUuid: record.subStaffUuid,
    subStaffName: record.subStaffName,
    isInvoice: false,
    salesTypeIndex: ServiceRecordReceiptType.refund,
    serviceRecordUuid: record.uuid,
    serviceRecordServiceUuid: record.serviceUuid,
    serviceRecordServiceName: record.serviceName,
    serviceRecordStart: record.start,
    serviceRecordEnd: record.effectiveEnd,
    sessionUuid: sessionUuid ?? record.sessionUuid,
    comment: comment,
    originalCost: 0,
    balance: 0,
  );
}
