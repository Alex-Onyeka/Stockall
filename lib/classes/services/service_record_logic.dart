import 'dart:math';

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

enum ServiceRecordState { upcoming, active, ended, cancelled, noShow }

enum ServiceRecordListTab {
  all,
  active,
  upcoming,
  ready,
  overdue,
  past,
  unpaid,
}

enum ServiceLiveStatus { available, inUse, unavailable }

DateTime serviceDayStart(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime serviceDayEnd(DateTime d) =>
    DateTime(d.year, d.month, d.day).add(const Duration(days: 1));

bool isServiceRecordCancelled(ServiceRecord r) => r.isCancelled;

bool isCompletedStatusKey(String? key) {
  final s = key?.toLowerCase().trim();
  return s == 'completed' || s == 'delivered' || s == 'closed';
}

bool isServiceRecordCompletedStatus(ServiceRecord r) =>
    isCompletedStatusKey(r.serviceStatus);

/// True when a service record has been marked Ready (for pickup/collection)
/// and has not yet been ended/collected or called off.
bool isServiceRecordReadyForPickup(ServiceRecord r) {
  if (r.isCalledOff || r.endedAt != null) return false;
  final s = r.serviceStatus?.toLowerCase().trim();
  return s == 'ready' || s == 'ready_for_pickup';
}

/// True when a record has an expected end/pickup time that has passed and it
/// has not yet been ended, completed, or called off.
bool isServiceRecordOverduePickup(ServiceRecord r, {DateTime? now}) {
  if (r.isCalledOff || r.endedAt != null) return false;
  if (isServiceRecordCompletedStatus(r)) return false;
  final expected = r.end;
  if (expected == null) return false;
  final current = now ?? DateTime.now();
  return current.isAfter(expected);
}

/// How long a booking with no end keeps its time (longer while it is
/// still running: up to now).
const Duration openEndedServiceHold = Duration(hours: 1);

/// A booking nobody ended shows as running over for this long after its
/// end. After that it has ended, so forgotten ones don't stay open.
const Duration serviceRunOverLimit = Duration(hours: 12);

/// [r] started at [now]. Started early, its time moves with it: an hour
/// booked for 4 PM and started at 10 takes 10 to 11, not 10 to 5.
ServiceRecord startedServiceRecord(ServiceRecord r, DateTime now) {
  final early = now.isBefore(r.start);
  return r.copyWith(
    startedAt: r.startedAt ?? now,
    start: early ? now : null,
    end: early ? r.end?.subtract(r.start.difference(now)) : null,
    updatedAt: now,
  );
}

/// Past its end, and nobody ended it yet. Its time is free again.
bool isServiceRecordRunningOver(ServiceRecord r, {DateTime? now}) {
  final end = r.end;
  if (end == null || r.isCalledOff || r.endedAt != null) return false;
  if (isServiceRecordCompletedStatus(r)) return false;
  final current = now ?? DateTime.now();
  return !current.isBefore(end) &&
      current.isBefore(end.add(serviceRunOverLimit));
}

/// True when the service record has finished: cancelled, a no-show, ended,
/// completed, or long past its scheduled end.
bool isServiceRecordEnded(ServiceRecord r, {DateTime? now}) {
  return switch (serviceRecordStateOf(r, now: now)) {
    ServiceRecordState.upcoming || ServiceRecordState.active => false,
    _ => true,
  };
}

/// True when the record is currently occupying the service at [at].
bool isServiceRecordActiveAt(ServiceRecord r, DateTime at) {
  if (r.isCalledOff) return false;
  if (r.endedAt != null && !r.endedAt!.isAfter(at)) return false;
  if (isServiceRecordCompletedStatus(r) && r.endedAt == null) return false;
  if (at.isBefore(r.start)) return false;
  final effEnd = r.effectiveEnd;
  if (effEnd != null && !effEnd.isAfter(at)) return false;
  return true;
}

/// Lifecycle state of a service record at [now]. One that is running over
/// is still active.
ServiceRecordState serviceRecordStateOf(ServiceRecord r, {DateTime? now}) {
  if (isServiceRecordCancelled(r)) return ServiceRecordState.cancelled;
  if (r.isNoShow) return ServiceRecordState.noShow;
  if (r.endedAt != null || isServiceRecordCompletedStatus(r)) {
    return ServiceRecordState.ended;
  }
  final current = now ?? DateTime.now();
  if (current.isBefore(r.start)) return ServiceRecordState.upcoming;
  if (r.end != null &&
      !r.end!.isAfter(current) &&
      !isServiceRecordRunningOver(r, now: current)) {
    return ServiceRecordState.ended;
  }
  return ServiceRecordState.active;
}

/// What [r]'s state is called on screens and prints.
String serviceRecordStateLabel(ServiceRecord r, {DateTime? now}) =>
    isServiceRecordRunningOver(r, now: now)
        ? 'Running Over'
        : serviceStateLabel(serviceRecordStateOf(r, now: now));

String serviceStateLabel(ServiceRecordState state) => switch (state) {
  ServiceRecordState.active => 'Active',
  ServiceRecordState.upcoming => 'Scheduled',
  ServiceRecordState.ended => 'Ended',
  ServiceRecordState.cancelled => 'Cancelled',
  ServiceRecordState.noShow => 'No-Show',
};

/// Why [r] can't be ended or completed yet, or null.
String? serviceRecordEndError(ServiceRecord r, {DateTime? now}) {
  if (r.isCancelled) return 'A cancelled record cannot be ended.';
  if (r.isNoShow) return 'A no-show cannot be ended.';
  if (serviceRecordStateOf(r, now: now) == ServiceRecordState.upcoming) {
    return 'This booking has not started yet. Start it first, or cancel it.';
  }
  return null;
}

/// Why [r] can't be a no-show, or null.
String? serviceRecordNoShowError(ServiceRecord r, {DateTime? now}) {
  if (r.isCancelled) return 'This booking was cancelled.';
  if (r.isNoShow) return 'This booking is already a no-show.';
  if (r.endedAt != null || isServiceRecordCompletedStatus(r)) {
    return 'This booking has ended.';
  }
  if (r.startedAt != null) {
    return 'This booking was started. End it or cancel it instead.';
  }
  if ((now ?? DateTime.now()).isBefore(r.start)) {
    return 'This booking has not reached its start time yet.';
  }
  return null;
}

/// Why a booking starting at [start] can't have status [key] yet, or null.
String? serviceStatusTooEarlyError(
  String? key,
  DateTime start, {
  required DateTime now,
}) {
  final begins =
      isCompletedStatusKey(key) || key?.toLowerCase().trim() == 'in_progress';
  return begins && start.isAfter(now)
      ? 'This booking starts later, so it can\'t be in progress or completed yet.'
      : null;
}

/// The status a booking goes back to when it is opened again: In Progress
/// if it had [started], else the service's first open one.
String? serviceOpenStatus(ServiceModel? service, {required bool started}) {
  final open = [
    for (final s in service?.saleStatuses ?? const <ServiceStatusDefinition>[])
      if (!isCompletedStatusKey(s.key) && s.key != 'cancelled') s.key,
  ];
  if (started && open.contains('in_progress')) return 'in_progress';
  final waiting = open.where((key) => key != 'in_progress');
  return waiting.isEmpty ? null : waiting.first;
}

/// [r] at status [key], with the times that go with it: completing ends it,
/// In Progress starts it, Booked undoes the start, and leaving Completed or
/// Cancelled opens it again.
ServiceRecord withServiceStatus(ServiceRecord r, String? key, DateTime now) {
  final normalized = key?.toLowerCase().trim();
  final completes = isCompletedStatusKey(key);
  final cancels = normalized == 'cancelled';
  final starts = normalized == 'in_progress' && r.startedAt == null;
  return (starts ? startedServiceRecord(r, now) : r).copyWith(
    serviceStatus: key,
    clearServiceStatus: key == null,
    endedAt: completes && r.endedAt == null ? now : null,
    clearStartedAt: normalized == 'booked',
    clearEndedAt: !completes && !cancels && isServiceRecordCompletedStatus(r),
    cancelledAt: cancels && r.cancelledAt == null ? now : null,
    clearCancelledAt: !cancels,
    clearNoShowAt: !cancels,
    updatedAt: now,
  );
}

/// [r] open again, after it was ended, completed, cancelled or marked as a
/// no-show. [openStatus] replaces a Completed or Cancelled status.
ServiceRecord reopenedServiceRecord(
  ServiceRecord r, {
  required String? openStatus,
  required DateTime now,
}) {
  final closedStatus =
      isServiceRecordCompletedStatus(r) ||
      r.serviceStatus?.toLowerCase().trim() == 'cancelled';
  return r.copyWith(
    serviceStatus: closedStatus ? openStatus : null,
    clearServiceStatus: closedStatus && openStatus == null,
    clearEndedAt: true,
    clearCancelledAt: true,
    clearNoShowAt: true,
    updatedAt: now,
  );
}

/// How long one [unitName] is, when it is a unit of time.
Duration? serviceTimeUnit(String? unitName) =>
    switch (unitName?.trim().toLowerCase()) {
      'minute' || 'minutes' || 'min' || 'mins' => const Duration(minutes: 1),
      'hour' || 'hours' || 'hr' || 'hrs' => const Duration(hours: 1),
      'day' || 'days' => const Duration(days: 1),
      'week' || 'weeks' => const Duration(days: 7),
      _ => null,
    };

/// How long a booking of [service] takes: [quantity] units when it is
/// priced by time ("2 hours"), else its duration. Null when neither is set.
Duration? plannedServiceDuration(ServiceModel service, {double quantity = 1}) {
  if (service.pricingMethodEnum == ServicePricingMethod.unitBased) {
    final unit = serviceTimeUnit(service.pricingConfig.unitName);
    if (unit != null && quantity > 0) {
      final minutes = (unit.inMinutes * quantity).round();
      if (minutes > 0) return Duration(minutes: minutes);
    }
  }
  final minutes = service.durationMinutes ?? 0;
  return minutes > 0 ? Duration(minutes: minutes) : null;
}

/// "45 min", "1 hr", "1 hr 30 min".
String serviceDurationLabel(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return [
    if (hours > 0) '$hours hr',
    if (rest > 0 || hours == 0) '$rest min',
  ].join(' ');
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

/// The time [r] keeps taken, its buffer included, or null when it keeps
/// none (cancelled, a no-show, or ended as it began).
///
/// - Ended early: up to when it ended. Ended late: up to its planned end,
///   since whatever follows was booked from there.
/// - Past its end and not ended: up to its end. It shows as running over.
/// - No end: open-ended (`end: null`) — stays occupied until manually ended.
({DateTime start, DateTime? end})? serviceRecordHold(
  ServiceRecord r, {
  DateTime? now,
}) {
  if (r.isCalledOff) return null;
  final start = r.start;
  final ended = r.endedAt;
  final planned = r.end;
  DateTime? end;
  if (ended != null) {
    end = planned != null && planned.isBefore(ended) ? planned : ended;
  } else if (planned != null) {
    end = planned;
  } else if (isServiceRecordCompletedStatus(r)) {
    end = r.updatedAt ?? r.start;
  } else {
    // Open-ended and not yet manually ended: occupied indefinitely until ended.
    return (start: start, end: null);
  }
  if (!end.isAfter(start)) return null;
  final buffer = r.bufferMinutes ?? 0;
  if (buffer > 0) end = end.add(Duration(minutes: buffer));
  return (start: start, end: end);
}

/// Whether [a] and [b] can't share the same time: any attendant in common
/// (in any service), the same "Myself" user, or the same service when either
/// has no attendant.
bool serviceRecordsCompete(ServiceRecord a, ServiceRecord b) {
  final aUuids = a.attendantUuidList;
  if (aUuids.isNotEmpty) {
    final bUuids = b.attendantUuidList;
    for (final u in aUuids) {
      if (bUuids.contains(u)) return true;
    }
  }
  if (a.attendantUserId != null &&
      a.attendantUserId!.trim().isNotEmpty &&
      a.attendantUserId == b.attendantUserId) {
    return true;
  }
  return a.serviceUuid == b.serviceUuid &&
      (!a.hasAttendant && !b.hasAttendant);
}

/// The [records] that take [record]'s time, soonest first.
List<ServiceRecord> serviceRecordClashes(
  ServiceRecord record,
  Iterable<ServiceRecord> records, {
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final hold = serviceRecordHold(record, now: current);
  if (hold == null) return const [];
  return records.where((r) {
      if (r.uuid == record.uuid || !serviceRecordsCompete(record, r)) {
        return false;
      }
      final other = serviceRecordHold(r, now: current);
      return other != null &&
          intervalsOverlap(
            aStart: hold.start,
            aEnd: hold.end,
            bStart: other.start,
            bEnd: other.end,
          );
    }).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
}

/// Why [record] can't have its time, when [clashes] take it.
String serviceClashMessage(ServiceRecord record, List<ServiceRecord> clashes) {
  final aUuids = record.attendantUuidList;
  final sameAttendant =
      record.hasAttendant &&
      clashes.any(
        (r) =>
            r.hasAttendant &&
            (aUuids.any(r.hasAttendantUuid) ||
                (record.attendantUserId != null &&
                    record.attendantUserId == r.attendantUserId)),
      );
  final name = record.attendantName?.trim() ?? '';
  return sameAttendant
      ? '${name.isEmpty ? 'This attendant' : name} already has a booking at that time.'
      : 'This service is already booked during the selected date and time.';
}

/// What [serviceRecordHold] depends on changed between [a] and [b], so the
/// time has to be checked again. Editing a note never does.
bool serviceRecordTimeChanged(ServiceRecord a, ServiceRecord b) =>
    a.start != b.start ||
    a.end != b.end ||
    a.serviceUuid != b.serviceUuid ||
    a.attendantUuid != b.attendantUuid ||
    a.attendantUserId != b.attendantUserId ||
    (a.endedAt != null && b.endedAt == null) ||
    (a.isCalledOff && !b.isCalledOff) ||
    (isServiceRecordCompletedStatus(a) && !isServiceRecordCompletedStatus(b));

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

/// As [serviceRecordClashes], for a booking not made yet: [serviceUuid]
/// from [start] to [end], with that attendant (or none). [ignoreUuid] is
/// the booking being edited.
List<ServiceRecord> serviceRecordConflicts({
  required String serviceUuid,
  required DateTime start,
  DateTime? end,
  required Iterable<ServiceRecord> records,
  String? ignoreUuid,
  String? attendantUuid,
  String? attendantUserId,
  int? bufferMinutes,
  DateTime? now,
}) {
  return serviceRecordClashes(
    ServiceRecord(
      uuid: ignoreUuid ?? '',
      shopId: 0,
      serviceUuid: serviceUuid,
      serviceName: '',
      start: start,
      end: end,
      subtotal: 0,
      amount: 0,
      createdAt: start,
      attendantUuid: attendantUuid,
      attendantUserId: attendantUserId,
      bufferMinutes: bufferMinutes,
    ),
    records,
    now: now,
  );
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

/// [anyService]: [records] are the bookings to show, whatever their
/// service (an attendant's, say). Otherwise only [service]'s count.
ServiceDayInfo serviceDayInfo({
  required ServiceModel service,
  required Iterable<ServiceRecord> records,
  required DateTime day,
  bool anyService = false,
}) {
  final dayStart = serviceDayStart(day);
  final dayEnd = serviceDayEnd(day);
  final matching =
      records.where((r) {
        if (!anyService && r.serviceUuid != service.uuid) return false;
        final hold = serviceRecordHold(r);
        if (hold == null) return false;
        return intervalsOverlap(
          aStart: dayStart,
          aEnd: dayEnd,
          bStart: hold.start,
          bEnd: hold.end,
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
  final double extraServicesTotal;
  final double servicePaid;
  final double itemsTotal;
  final double itemsPaid;
  final double invoicesOwed;

  const ServiceRecordMoney({
    required this.serviceAmount,
    this.extraServicesTotal = 0.0,
    required this.servicePaid,
    required this.itemsTotal,
    required this.itemsPaid,
    required this.invoicesOwed,
  });

  double get total => serviceAmount + extraServicesTotal + itemsTotal;
  double get paid => servicePaid + itemsPaid;
  double get serviceOwed =>
      ((serviceAmount + extraServicesTotal) - servicePaid)
          .clamp(0.0, double.infinity);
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
    // A cancelled booking or a no-show is worth what was kept of its
    // payments: nothing more is owed for the service.
    serviceAmount: record.isCalledOff ? record.paid : record.amount,
    extraServicesTotal: record.isCalledOff ? 0.0 : record.extraServicesTotal,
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

/// Filters service records by tab and optional search / status. [window]
/// keeps only bookings starting in it on the All and Past tabs; the others
/// list what is still to be done or paid, whenever it is.
List<ServiceRecord> filterServiceRecords({
  required Iterable<ServiceRecord> records,
  ServiceRecordListTab tab = ServiceRecordListTab.all,
  String? statusKey,
  String? query,
  DateTime? now,
  ({DateTime start, DateTime end})? window,
}) {
  final dated =
      window != null &&
      (tab == ServiceRecordListTab.all || tab == ServiceRecordListTab.past);
  final current = now ?? DateTime.now();
  final q = (query ?? '').trim().toLowerCase();

  return records.where((r) {
    if (dated &&
        (r.start.isBefore(window.start) || !r.start.isBefore(window.end))) {
      return false;
    }
    if (statusKey != null && statusKey.isNotEmpty) {
      if ((r.serviceStatus ?? '') != statusKey) return false;
    }
    if (q.isNotEmpty) {
      final hitName = r.serviceName.toLowerCase().contains(q);
      final hitCust = (r.customerName ?? '').toLowerCase().contains(q);
      final hitComment = (r.comment ?? '').toLowerCase().contains(q);
      final hitTag = (r.tagNumber ?? '').toLowerCase().contains(q);
      final hitIntake = (r.intakeNotes ?? '').toLowerCase().contains(q);
      if (!hitName && !hitCust && !hitComment && !hitTag && !hitIntake) {
        return false;
      }
    }
    final state = serviceRecordStateOf(r, now: current);
    switch (tab) {
      case ServiceRecordListTab.all:
        return true;
      case ServiceRecordListTab.active:
        return state == ServiceRecordState.active;
      case ServiceRecordListTab.upcoming:
        return state == ServiceRecordState.upcoming;
      case ServiceRecordListTab.ready:
        return isServiceRecordReadyForPickup(r);
      case ServiceRecordListTab.overdue:
        return isServiceRecordOverduePickup(r, now: current);
      case ServiceRecordListTab.past:
        return isServiceRecordEnded(r, now: current);
      case ServiceRecordListTab.unpaid:
        return !r.isCalledOff &&
            ((r.amount + r.extraServicesTotal) - r.paid) > 0.01;
    }
  }).toList()..sort((a, b) => b.start.compareTo(a.start));
}

double roundServiceMoney(double value) => (value * 100).round() / 100;

/// Generates a unique 6-character ALL-CAPS alphanumeric Claim Tag / Ticket #
/// (excluding ambiguous characters like 0/O and 1/I/L) that always contains
/// both letters and digits, e.g. "K7M4P9".
String generateClaimTag({Iterable<String> existingTags = const []}) {
  const letters = 'ABCDEFGHJKMNPQRSTUVWXYZ';
  const digits = '23456789';
  const all = '$letters$digits';
  final used = {
    for (final t in existingTags)
      if (t.trim().isNotEmpty) t.trim().toUpperCase(),
  };
  final rng = Random.secure();
  for (var attempt = 0; attempt < 100; attempt++) {
    final chars = <String>[
      letters[rng.nextInt(letters.length)],
      digits[rng.nextInt(digits.length)],
      for (var i = 0; i < 4; i++) all[rng.nextInt(all.length)],
    ]..shuffle(rng);
    final code = chars.join();
    if (!used.contains(code)) return code;
  }
  return DateTime.now()
      .millisecondsSinceEpoch
      .toRadixString(36)
      .toUpperCase()
      .padLeft(6, 'A')
      .substring(0, 6);
}

//
// Sync: only the columns a device changed are sent, so an old copy never
// undoes another device's change.
//

bool _jsonValuesEqual(Object? a, Object? b) {
  if (a == b) return true;
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (!_jsonValuesEqual(a[i], b[i])) return false;
    }
    return true;
  }
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_jsonValuesEqual(a[key], b[key])) {
        return false;
      }
    }
    return true;
  }
  return false;
}

/// The JSON columns that differ between [from] and [to]. `updated_at` is
/// left out: it is sent with every change.
List<String> serviceRecordChangedColumns(ServiceRecord from, ServiceRecord to) {
  final before = from.toJson();
  final after = to.toJson();
  return [
    for (final key in {...before.keys, ...after.keys})
      if (key != 'updated_at' && !_jsonValuesEqual(before[key], after[key]))
        key,
  ];
}

/// What is sent for [record] when only [columns] changed (null: all).
Map<String, dynamic> serviceRecordPayload(
  ServiceRecord record,
  List<String>? columns,
) {
  final json = record.toJson();
  if (columns == null) return json;
  return {
    for (final column in columns) column: json[column],
    'updated_at': json['updated_at'],
  };
}

/// The server's [remote] with this device's waiting [columns] of [local]
/// on top (null: all of [local]).
ServiceRecord mergeServiceRecord({
  required ServiceRecord remote,
  required ServiceRecord local,
  required List<String>? columns,
}) {
  if (columns == null) return local;
  return ServiceRecord.fromJson({
    ...remote.toJson(),
    ...serviceRecordPayload(local, columns),
  });
}

//
// A booking's payments and refunds (receipt types 6 and 7)
//

/// What [receipt] adds to its booking's amount paid. Refunds are saved
/// negative; ones from older versions were saved positive, so the sign
/// comes from the type.
double serviceReceiptNet(TempMainReceipt receipt) =>
    receipt.isServiceRecordRefund
        ? -receipt.getTotalRevenue().abs()
        : receipt.getTotalRevenue();

double netPaidFromServiceReceipts(Iterable<TempMainReceipt> receipts) =>
    roundServiceMoney(
      receipts.fold<double>(0, (sum, r) => sum + serviceReceiptNet(r)),
    );

/// Deleting a payment must not leave refunds above payments. Null when the
/// delete may go ahead.
String? serviceReceiptDeleteError({
  required TempMainReceipt receipt,
  required Iterable<TempMainReceipt> receipts,
  ServiceRecord? record,
}) {
  if (receipt.isServiceRecordRefund) return null;
  final left = netPaidFromServiceReceipts(
    receipts.where((r) => r.uuid != receipt.uuid),
  );
  final leftOnRecord =
      record == null ? 0.0 : record.paid - serviceReceiptNet(receipt);
  if (left < -0.01 || leftOnRecord < -0.01) {
    return 'Refunds on this booking would then be more than its payments. Delete the refund receipt first, then this payment.';
  }
  return null;
}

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
    serviceRecordAttendantName: record.attendantLabel,
    // Not the booking's session: the payment may be taken days later.
    // createReceipt stamps the one open now.
    sessionUuid: sessionUuid,
    comment: comment,
    originalCost: 0,
    balance: 0,
  );
}

/// Builds a refund receipt (`salesTypeIndex = 7`) for a [ServiceRecord].
/// [payments] are the positive amounts paid back. They are saved negative,
/// as a room booking's refund, so sales net to what was kept.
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
    cashAlt: 0 - breakdown.cash,
    bank: 0 - breakdown.bank,
    customerAccount: 0 - breakdown.account,
    paymentEntries: [
      for (final entry in breakdown.compact)
        PaymentEntry(method: entry.method, amount: 0 - entry.amount),
    ],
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
    serviceRecordAttendantName: record.attendantLabel,
    sessionUuid: sessionUuid,
    comment: comment,
    originalCost: 0,
    balance: 0,
  );
}
