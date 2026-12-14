import 'package:intl/intl.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/sold_service_lines.dart'
    show receiptListsServices;
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';

// Appointments: service lines with a time, on orders (pay on
// arrival), invoices (deposit) and receipts (paid up front).

// How long an appointment with no duration counts as, when looking for
// clashes.
const Duration defaultAppointmentLength = Duration(hours: 1);

// Statuses of appointments that aren't happening: they clash with
// nothing, and on an unpaid order there is nothing left to deliver or
// charge.
const Set<String> calledOffStatuses = {'cancelled', 'no_show'};

// "Mon 14 Dec, 10:00 AM"; the year too when it isn't this year.
String appointmentTimeText(DateTime start) {
  final local = start.toLocal();
  final pattern =
      local.year == DateTime.now().year
          ? 'EEE d MMM, h:mm a'
          : 'EEE d MMM yyyy, h:mm a';
  return DateFormat(pattern).format(local);
}

// "30 min", "1 hr 30 min".
String appointmentLengthText(Duration length) {
  final hours = length.inHours;
  final minutes = length.inMinutes % 60;
  return [
    if (hours > 0) '$hours hr',
    if (minutes > 0 || hours == 0) '$minutes min',
  ].join(' ');
}

// "Mon 14 Dec, 10:00 AM · Amaka": a line's time and who does it, or
// empty for a walk-in with no one assigned.
String serviceLineDetailsText(ServiceLineDetails line) {
  final staff = line.staffDisplayName ?? '';
  return [
    if (line.scheduledStart != null)
      appointmentTimeText(line.scheduledStart!),
    if (line.assignedStaff != null) staff.isEmpty ? 'Staff' : staff,
  ].join(' · ');
}

// What documents print under a service: its time, with the year as
// documents are kept, then who does it. Empty for a walk-in with no
// one assigned.
List<String> serviceLineNotes(ServiceLineDetails line) => serviceNotes(
  start: line.scheduledStart,
  staffName: line.assignedStaff == null ? null : line.staffDisplayName,
);

List<String> serviceNotes({DateTime? start, String? staffName}) {
  final staff = cleanServiceStaffName(staffName) ?? '';
  return [
    if (start != null)
      DateFormat('EEE d MMM yyyy, h:mm a').format(start.toLocal()),
    if (staff.isNotEmpty) 'Staff: $staff',
  ];
}

// The same for an order line, after "Cancelled - N8,000 not charged"
// when it was called off. [amount]: the line's full value, in the same
// terms as the price printed beside it.
List<String> orderLineNotes(
  OrderItems line, {
  required double amount,
  required String Function(double amount) money,
}) {
  final uncharged = amount * (1 - line.chargedShare);
  return [
    if (line.isCalledOff)
      [
        ServiceStatusCatalog.findByKey(line.serviceStatus)?.label ??
            'Cancelled',
        if (uncharged >= 0.005) '${money(uncharged)} not charged',
      ].join(' - '),
    ...serviceLineNotes(line),
  ];
}

DateTime appointmentEnd(ServiceLineDetails line) {
  final start = line.scheduledStart!;
  final end = line.scheduledEnd;
  return end != null && end.isAfter(start)
      ? end
      : start.add(defaultAppointmentLength);
}

// Whether the same person is down for both lines at the same time.
// Back to back (one ends as the other starts) is fine.
bool appointmentsClash(ServiceLineDetails a, ServiceLineDetails b) {
  if (!a.isAppointment || !b.isAppointment) return false;
  final staff = a.assignedStaff;
  final other = b.assignedStaff;
  if (staff == null ||
      other == null ||
      staff.staffType != other.staffType ||
      staff.effectiveId != other.effectiveId) {
    return false;
  }
  return a.scheduledStart!.isBefore(appointmentEnd(b)) &&
      b.scheduledStart!.isBefore(appointmentEnd(a));
}

// Whether an order holds appointments and nothing else. Any plan with
// Services may save one; other orders need the Orders plan.
bool holdsOnlyAppointments(Iterable<ServiceLineDetails> lines) =>
    lines.isNotEmpty && lines.every((line) => line.isAppointment);

enum AppointmentPayment {
  unpaid('Unpaid'),
  deposit('Deposit'),
  paid('Paid');

  final String label;
  const AppointmentPayment(this.label);
}

// One appointment: a service line with a time and the document it is
// on.
class Appointment {
  final ServiceLineDetails line;
  final Orders? order;
  final TempInvoice? invoice;
  final TempMainReceipt? receipt;

  const Appointment.onOrder(Orders this.order, OrderItems this.line)
    : invoice = null,
      receipt = null;

  const Appointment.onInvoice(
    TempInvoice this.invoice,
    TempProductSaleRecord this.line,
  ) : order = null,
      receipt = null;

  const Appointment.onReceipt(
    TempMainReceipt this.receipt,
    TempProductSaleRecord this.line,
  ) : order = null,
      invoice = null;

  OrderItems? get _orderLine =>
      line is OrderItems ? line as OrderItems : null;
  TempProductSaleRecord? get _saleLine =>
      line is TempProductSaleRecord ? line as TempProductSaleRecord : null;

  DateTime get start => line.scheduledStart!;
  DateTime get end => appointmentEnd(line);

  String? get lineUuid => serviceLineUuid(line);
  String? get documentUuid =>
      order?.uuid ?? invoice?.uuid ?? receipt?.uuid;
  String get documentLabel =>
      order != null
          ? 'Order'
          : invoice != null
          ? 'Invoice'
          : 'Receipt';

  String get serviceName => serviceLineName(line);
  double get quantity => _orderLine?.quantity ?? _saleLine?.quantity ?? 0;
  String? get unit => _orderLine?.getUnit() ?? _saleLine?.unit;
  double get amount =>
      _orderLine?.getTotalRevenue() ?? _saleLine?.revenue ?? 0;

  String? get status => serviceLineSavedStatus(line);
  bool get isCalledOff => calledOffStatuses.contains(status);

  String? get customerUuid =>
      order?.customerId ?? invoice?.customerUuid ?? receipt?.customerUuid;
  String? get customerName {
    final name =
        (order?.customerName ??
                invoice?.customerName ??
                receipt?.customerName)
            ?.trim();
    return name == null || name.isEmpty ? null : name;
  }

  String? get departmentUuid =>
      order != null
          ? order!.departmentUuid
          : invoice != null
          ? invoice!.departmentUuidNew
          : receipt?.departmentUuidNew;

  // The user who made the order, invoice or receipt.
  String? get bookedByUuid =>
      order?.staffId ?? invoice?.staffId ?? receipt?.staffId;

  // What has been paid on the document.
  double get amountPaid {
    if (order != null) return order!.getTotalPayment();
    if (invoice != null) return invoice!.getAmountPaid();
    return receipt!.bank +
        receipt!.cashAlt +
        (receipt!.customerAccount ?? 0);
  }

  AppointmentPayment get payment {
    if (receipt != null) return AppointmentPayment.paid;
    if (amountPaid <= 0.01) return AppointmentPayment.unpaid;
    if (invoice != null && invoice!.getInvoiceStatus() == 2) {
      return AppointmentPayment.paid;
    }
    return AppointmentPayment.deposit;
  }

  bool isAssignedTo(String? userId) {
    final staff = line.assignedStaff;
    return userId != null &&
        staff != null &&
        staff.isRealUser &&
        staff.userId == userId;
  }
}

// Every appointment on these documents, earliest first, each once: an
// order line until all of it is delivered, then its receipt line.
// Invoice payment receipts copy the invoice's lines, so they are left
// out.
List<Appointment> appointmentsFrom({
  required Iterable<Orders> orders,
  required Iterable<TempInvoice> invoices,
  required Iterable<TempMainReceipt> receipts,
}) {
  final saleReceipts = receipts.where(receiptListsServices).toList();
  final deliveredLines = {
    for (final receipt in saleReceipts)
      for (final line in receipt.getItemsNoVoid())
        if (line.orderLineUuid != null) line.orderLineUuid!,
  };
  final onOrders = <Appointment>[];
  final listedOrderLines = <String>{};
  for (final order in orders) {
    for (final line in order.orderItems) {
      if (!line.isServiceLine || !line.isAppointment) continue;
      final uuid = line.uuid;
      final delivered = (line.remainingQuantity ?? line.quantity) <= 0;
      // The receipt may not be on this device yet.
      if (delivered && deliveredLines.contains(uuid)) continue;
      listedOrderLines.add(uuid);
      onOrders.add(Appointment.onOrder(order, line));
    }
  }
  return [
    ...onOrders,
    for (final invoice in invoices)
      for (final line
          in invoice.getItemsNoVoid() ?? const <TempProductSaleRecord>[])
        if (line.isServiceLine && line.isAppointment)
          Appointment.onInvoice(invoice, line),
    for (final receipt in saleReceipts)
      for (final line in receipt.getItemsNoVoid())
        if (line.isServiceLine &&
            line.isAppointment &&
            !listedOrderLines.contains(line.orderLineUuid))
          Appointment.onReceipt(receipt, line),
  ]..sort((a, b) {
    final byTime = a.start.compareTo(b.start);
    return byTime != 0
        ? byTime
        : a.serviceName.toLowerCase().compareTo(
          b.serviceName.toLowerCase(),
        );
  });
}

// The appointments a user may see: every one with Manage Appointments
// ([canManage]), otherwise those assigned to them or made by them.
List<Appointment> appointmentsVisibleTo(
  String? userId,
  Iterable<Appointment> appointments, {
  required bool canManage,
}) =>
    appointments
        .where(
          (appointment) =>
              canManage ||
              appointment.isAssignedTo(userId) ||
              (userId != null && appointment.bookedByUuid == userId),
        )
        .toList();

// "Amaka already has Braids at Mon 14 Dec, 10:00 AM for Ada."
String appointmentClashText(String? staffName, Appointment clash) {
  final customer = clash.customerName;
  return '${staffName ?? 'This person'} already has ${clash.serviceName} at '
      '${appointmentTimeText(clash.start)}'
      '${customer == null ? '' : ' for $customer'}.';
}

// How many appointments are on each local day, those called off left
// out.
Map<DateTime, int> appointmentCounts(Iterable<Appointment> appointments) {
  final counts = <DateTime, int>{};
  for (final appointment in appointments) {
    if (appointment.isCalledOff) continue;
    final day = appointmentDay(appointment);
    counts[day] = (counts[day] ?? 0) + 1;
  }
  return counts;
}

// The appointments in [appointments] that clash with [line], leaving
// out the line itself ([exceptLineUuid]) and those called off.
List<Appointment> clashingAppointments(
  ServiceLineDetails line,
  Iterable<Appointment> appointments, {
  String? exceptLineUuid,
}) =>
    appointments
        .where(
          (other) =>
              (exceptLineUuid == null || other.lineUuid != exceptLineUuid) &&
              !other.isCalledOff &&
              appointmentsClash(line, other.line),
        )
        .toList();

// The staff filter's choice for appointments with no one assigned.
const String unassignedStaffFilter = 'unassigned';

String appointmentStaffKey(ServiceLineDetails line) {
  final staff = line.assignedStaff;
  return staff == null
      ? unassignedStaffFilter
      : '${staff.staffType.value}:${staff.effectiveId}';
}

// [appointments] on the local days [from] to [to] (dates, both
// included; either can be left open), with [staffKey]
// (appointmentStaffKey) and [statusKey] when given, whose customer or
// service name contains [search] (case ignored).
List<Appointment> filterAppointments(
  Iterable<Appointment> appointments, {
  DateTime? from,
  DateTime? to,
  String? staffKey,
  String? statusKey,
  String? search,
}) {
  final query = search?.trim().toLowerCase() ?? '';
  return appointments.where((appointment) {
    if (from != null && appointmentDay(appointment).isBefore(from)) {
      return false;
    }
    if (to != null && appointmentDay(appointment).isAfter(to)) {
      return false;
    }
    if (staffKey != null &&
        appointmentStaffKey(appointment.line) != staffKey) {
      return false;
    }
    if (statusKey != null && appointment.status != statusKey) {
      return false;
    }
    if (query.isEmpty) return true;
    return appointment.serviceName.toLowerCase().contains(query) ||
        (appointment.customerName?.toLowerCase().contains(query) ?? false);
  }).toList();
}

DateTime appointmentDay(Appointment appointment) {
  final start = appointment.start.toLocal();
  return DateTime(start.year, start.month, start.day);
}

// [appointments] by local day, earliest day first.
Map<DateTime, List<Appointment>> appointmentsByDay(
  Iterable<Appointment> appointments,
) {
  final days = <DateTime, List<Appointment>>{};
  for (final appointment in appointments) {
    days.putIfAbsent(appointmentDay(appointment), () => []).add(appointment);
  }
  final keys = days.keys.toList()..sort();
  return {for (final day in keys) day: days[day]!};
}

// The statuses an appointment can always be set to, besides the
// service's own.
const List<ServiceStatusDefinition> appointmentStatuses = [
  ServiceStatusCatalog.booked,
  ServiceStatusCatalog.inProgress,
  ServiceStatusCatalog.completed,
  ServiceStatusCatalog.cancelled,
  ServiceStatusCatalog.noShow,
];
