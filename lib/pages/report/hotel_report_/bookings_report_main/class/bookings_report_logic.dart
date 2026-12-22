import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';

enum BookingsReportStatusFilter {
  reserved,
  active,
  upcoming,
  overdue,
  checkedOut,
  cancelled,
  noShow,
}

extension BookingsReportStatusFilterLabel on BookingsReportStatusFilter {
  String get label {
    switch (this) {
      case BookingsReportStatusFilter.reserved:
        return 'Reserved';
      case BookingsReportStatusFilter.active:
        return 'Active';
      case BookingsReportStatusFilter.upcoming:
        return 'Upcoming';
      case BookingsReportStatusFilter.overdue:
        return 'Due for Check-Out';
      case BookingsReportStatusFilter.checkedOut:
        return 'Checked Out';
      case BookingsReportStatusFilter.cancelled:
        return 'Cancelled';
      case BookingsReportStatusFilter.noShow:
        return 'No-Show';
    }
  }
}

enum BookingsPaymentStatusFilter { paid, partPaid, unpaid, overpaid }

extension BookingsPaymentStatusFilterLabel on BookingsPaymentStatusFilter {
  String get label {
    switch (this) {
      case BookingsPaymentStatusFilter.paid:
        return 'Paid';
      case BookingsPaymentStatusFilter.partPaid:
        return 'Part-paid';
      case BookingsPaymentStatusFilter.unpaid:
        return 'Unpaid';
      case BookingsPaymentStatusFilter.overpaid:
        return 'Overpaid';
    }
  }
}

enum BookingsSortField {
  createdAt,
  start,
  end,
  roomName,
  customerName,
  status,
  billedHours,
  roomAmount,
  ordersAmount,
  totalAmount,
  amountPaid,
  balance,
}

enum BookingsGroupBy {
  off,
  room,
  status,
  customer,
  staff,
  bookingType,
  paymentStatus,
}

extension BookingsGroupByLabel on BookingsGroupBy {
  String get label {
    switch (this) {
      case BookingsGroupBy.off:
        return 'Off';
      case BookingsGroupBy.room:
        return 'Room';
      case BookingsGroupBy.status:
        return 'Status';
      case BookingsGroupBy.customer:
        return 'Customer';
      case BookingsGroupBy.staff:
        return 'Staff';
      case BookingsGroupBy.bookingType:
        return 'Booking Type';
      case BookingsGroupBy.paymentStatus:
        return 'Payment Status';
    }
  }
}

class BookingsReportFilters {
  String search = '';
  BookingsReportStatusFilter? status;
  int? bookingType; // null = All, BookingType.shortTime / fullTime
  BookingsPaymentStatusFilter? paymentStatus;
  String? roomUuid;
  String? attendantUuid;
  String? departmentUuid;
  double? minTotal;
  double? maxTotal;

  bool get hasActiveFilters =>
      search.trim().isNotEmpty ||
      status != null ||
      bookingType != null ||
      paymentStatus != null ||
      roomUuid != null ||
      attendantUuid != null ||
      departmentUuid != null ||
      minTotal != null ||
      maxTotal != null;

  void reset() {
    search = '';
    status = null;
    bookingType = null;
    paymentStatus = null;
    roomUuid = null;
    attendantUuid = null;
    departmentUuid = null;
    minTotal = null;
    maxTotal = null;
  }
}

class BookingsReportRow {
  final BookingRecord booking;
  final BookingMoney money;
  final String ref;
  final String customerName;
  final String? customerPhone;
  final String? customerIdNumber;
  final String? customerAdditionalInfo;
  final BookingsReportStatusFilter status;
  final String statusLabel;
  final String bookingTypeLabel;
  final BookingsPaymentStatusFilter paymentStatus;
  final String paymentStatusLabel;
  final String staffName;
  final String attendantNames;
  final List<String> attendantUuids;
  final String departmentName;
  final double roomAmount;
  final double extraServicesAmount;
  final double overstayAmount;
  final double ordersAmount;
  final double totalAmount;
  final double amountPaid;
  final double unpaidBalance;
  final int ordersCount;
  final int servicesCount;

  const BookingsReportRow({
    required this.booking,
    required this.money,
    required this.ref,
    required this.customerName,
    this.customerPhone,
    this.customerIdNumber,
    this.customerAdditionalInfo,
    required this.status,
    required this.statusLabel,
    required this.bookingTypeLabel,
    required this.paymentStatus,
    required this.paymentStatusLabel,
    required this.staffName,
    required this.attendantNames,
    required this.attendantUuids,
    required this.departmentName,
    required this.roomAmount,
    this.extraServicesAmount = 0.0,
    this.overstayAmount = 0.0,
    required this.ordersAmount,
    required this.totalAmount,
    required this.amountPaid,
    required this.unpaidBalance,
    required this.ordersCount,
    required this.servicesCount,
  });

  // When the guest was checked in (an estimate for older bookings with
  // no recorded time), or null if they weren't (checkInTimeOf).
  DateTime? get checkedInAt => checkInTimeOf(booking);

  // When the guest was checked out (or booked end for legacy checked-out
  // bookings with no recorded time), or null if not checked out yet.
  DateTime? get checkedOutAt =>
      booking.checkedOutAt ??
      (booking.status == BookingStatus.checkedOut ? booking.end : null);
}

class BookingsReportTotals {
  final int count;
  final int activeCount;
  final int checkedOutCount;
  final int cancelledCount;
  final int billedHours;
  final double roomAmount;
  final double extraServicesAmount;
  final double overstayAmount;
  final double ordersAmount;
  final double totalAmount;
  final double amountPaid;
  final double unpaidBalance;

  const BookingsReportTotals({
    required this.count,
    required this.activeCount,
    required this.checkedOutCount,
    required this.cancelledCount,
    required this.billedHours,
    required this.roomAmount,
    this.extraServicesAmount = 0.0,
    this.overstayAmount = 0.0,
    required this.ordersAmount,
    required this.totalAmount,
    required this.amountPaid,
    required this.unpaidBalance,
  });
}

class BookingsReportGroup {
  final String key;
  final String label;
  final List<BookingsReportRow> rows;
  final BookingsReportTotals totals;

  const BookingsReportGroup({
    required this.key,
    required this.label,
    required this.rows,
    required this.totals,
  });
}

class BookingsReportBuilder {
  static BookingsReportStatusFilter statusOf(BookingRecord b, DateTime now) {
    switch (b.status) {
      case BookingStatus.cancelled:
        return BookingsReportStatusFilter.cancelled;
      case BookingStatus.checkedOut:
        return BookingsReportStatusFilter.checkedOut;
      case BookingStatus.noShow:
        return BookingsReportStatusFilter.noShow;
      case BookingStatus.reserved:
        return BookingsReportStatusFilter.reserved;
      default:
        if (now.isBefore(b.start)) return BookingsReportStatusFilter.upcoming;
        if (now.isAfter(b.end)) return BookingsReportStatusFilter.overdue;
        return BookingsReportStatusFilter.active;
    }
  }

  static BookingsPaymentStatusFilter paymentStatusOf(BookingMoney m) {
    if (m.balance < -bookingMoneyTolerance) {
      return BookingsPaymentStatusFilter.overpaid;
    }
    if (m.unpaidBalance <= bookingMoneyTolerance) {
      return BookingsPaymentStatusFilter.paid;
    }
    if (m.paid > bookingMoneyTolerance) {
      return BookingsPaymentStatusFilter.partPaid;
    }
    return BookingsPaymentStatusFilter.unpaid;
  }

  static List<BookingsReportRow> buildRows({
    required List<BookingRecord> bookings,
    required Map<String, RoomClass> roomsByUuid,
    required BookingMoney Function(BookingRecord b) moneyOf,
    required int Function(String bookingUuid) ordersCountOf,
    required Map<String, String> attendantNames,
    required Map<String, String> departmentNames,
    required DateTime now,
    DateTimeRange? range,
  }) {
    final rows = <BookingsReportRow>[];
    for (final b in bookings) {
      if (range != null) {
        final d = DateTime(b.createdAt.year, b.createdAt.month, b.createdAt.day);
        final s = DateTime(range.start.year, range.start.month, range.start.day);
        final e = DateTime(range.end.year, range.end.month, range.end.day);
        if (d.isBefore(s) || d.isAfter(e)) continue;
      }

      final m = moneyOf(b);
      final status = statusOf(b, now);
      final pStatus = paymentStatusOf(m);
      final head = b.uuid.split('-').first;
      final ref = (head.length > 6 ? head.substring(0, 6) : head).toUpperCase();

      final room = roomsByUuid[b.roomUuid];
      final attIds = <String>{
        ...?room?.getAttendantUuids(),
        for (final s in b.getRoomServices())
          if (s.subStaffUuid != null) s.subStaffUuid!,
      }.toList();
      final attLabels =
          attIds
              .map((id) => attendantNames[id])
              .whereType<String>()
              .where((n) => n.isNotEmpty)
              .toList();

      final deptName =
          b.departmentUuid != null
              ? (departmentNames[b.departmentUuid!] ?? 'Unassigned')
              : 'Unassigned';

      rows.add(
        BookingsReportRow(
          booking: b,
          money: m,
          ref: ref,
          customerName: bookingCustomerText(b),
          customerPhone:
              (b.customerPhone?.trim().isNotEmpty ?? false)
                  ? b.customerPhone!.trim()
                  : null,
          customerIdNumber:
              (b.customerIdNumber?.trim().isNotEmpty ?? false)
                  ? b.customerIdNumber!.trim()
                  : null,
          customerAdditionalInfo:
              (b.customerAdditionalInfo?.trim().isNotEmpty ?? false)
                  ? b.customerAdditionalInfo!.trim()
                  : null,
          status: status,
          statusLabel: status.label,
          bookingTypeLabel: BookingType.label(b.bookingType),
          paymentStatus: pStatus,
          paymentStatusLabel: pStatus.label,
          staffName:
              (b.staffName?.trim().isNotEmpty == true)
                  ? b.staffName!.trim()
                  : 'Unknown',
          attendantNames:
              attLabels.isEmpty ? 'Unassigned' : attLabels.join(', '),
          attendantUuids: attIds,
          departmentName: deptName,
          roomAmount: m.room,
          extraServicesAmount: m.extraServicesTotal,
          overstayAmount: m.overstay,
          ordersAmount: m.items,
          totalAmount: m.total,
          amountPaid: m.paid,
          unpaidBalance: m.unpaidBalance > 0 ? m.unpaidBalance : 0,
          ordersCount: ordersCountOf(b.uuid),
          servicesCount: b.getRoomServices().length,
        ),
      );
    }
    return rows;
  }

  static List<BookingsReportRow> applyFiltersAndSort({
    required List<BookingsReportRow> rows,
    required BookingsReportFilters filters,
    required BookingsSortField sortField,
    required bool ascending,
  }) {
    final q = filters.search.trim().toLowerCase();
    final filtered =
        rows.where((r) {
          if (q.isNotEmpty) {
            final match =
                r.ref.toLowerCase().contains(q) ||
                r.booking.roomName.toLowerCase().contains(q) ||
                r.customerName.toLowerCase().contains(q) ||
                (r.customerPhone?.toLowerCase().contains(q) ?? false) ||
                (r.customerIdNumber?.toLowerCase().contains(q) ?? false) ||
                (r.customerAdditionalInfo?.toLowerCase().contains(q) ?? false) ||
                r.staffName.toLowerCase().contains(q);
            if (!match) return false;
          }
          if (filters.status != null && r.status != filters.status) {
            return false;
          }
          if (filters.bookingType != null &&
              r.booking.bookingType != filters.bookingType) {
            return false;
          }
          if (filters.paymentStatus != null &&
              r.paymentStatus != filters.paymentStatus) {
            return false;
          }
          if (filters.roomUuid != null &&
              r.booking.roomUuid != filters.roomUuid) {
            return false;
          }
          if (filters.attendantUuid != null) {
            if (filters.attendantUuid == '__none__') {
              if (r.attendantUuids.isNotEmpty) return false;
            } else if (!r.attendantUuids.contains(filters.attendantUuid)) {
              return false;
            }
          }
          if (filters.departmentUuid != null) {
            if (filters.departmentUuid == '__none__') {
              if (r.booking.departmentUuid != null) return false;
            } else if (r.booking.departmentUuid != filters.departmentUuid) {
              return false;
            }
          }
          if (filters.minTotal != null && r.totalAmount < filters.minTotal!) {
            return false;
          }
          if (filters.maxTotal != null && r.totalAmount > filters.maxTotal!) {
            return false;
          }
          return true;
        }).toList();

    filtered.sort((a, b) {
      int cmp;
      switch (sortField) {
        case BookingsSortField.createdAt:
          cmp = a.booking.createdAt.compareTo(b.booking.createdAt);
        case BookingsSortField.start:
          cmp = a.booking.start.compareTo(b.booking.start);
        case BookingsSortField.end:
          cmp = a.booking.end.compareTo(b.booking.end);
        case BookingsSortField.roomName:
          cmp = a.booking.roomName.toLowerCase().compareTo(
            b.booking.roomName.toLowerCase(),
          );
        case BookingsSortField.customerName:
          cmp = a.customerName.toLowerCase().compareTo(
            b.customerName.toLowerCase(),
          );
        case BookingsSortField.status:
          cmp = a.statusLabel.compareTo(b.statusLabel);
        case BookingsSortField.billedHours:
          cmp = a.booking.billedHours.compareTo(b.booking.billedHours);
        case BookingsSortField.roomAmount:
          cmp = a.roomAmount.compareTo(b.roomAmount);
        case BookingsSortField.ordersAmount:
          cmp = a.ordersAmount.compareTo(b.ordersAmount);
        case BookingsSortField.totalAmount:
          cmp = a.totalAmount.compareTo(b.totalAmount);
        case BookingsSortField.amountPaid:
          cmp = a.amountPaid.compareTo(b.amountPaid);
        case BookingsSortField.balance:
          cmp = a.unpaidBalance.compareTo(b.unpaidBalance);
      }
      return ascending ? cmp : -cmp;
    });

    return filtered;
  }

  static BookingsReportTotals computeTotals(List<BookingsReportRow> rows) {
    var active = 0;
    var checkedOut = 0;
    var cancelled = 0;
    var hours = 0;
    var roomAmt = 0.0;
    var extraAmt = 0.0;
    var overstayAmt = 0.0;
    var ordersAmt = 0.0;
    var totalAmt = 0.0;
    var paid = 0.0;
    var balance = 0.0;

    for (final r in rows) {
      if (r.booking.status == BookingStatus.active) active++;
      if (r.booking.status == BookingStatus.checkedOut) checkedOut++;
      if (r.booking.status == BookingStatus.cancelled) cancelled++;
      if (r.booking.status != BookingStatus.cancelled &&
          r.booking.status != BookingStatus.noShow) {
        hours += r.booking.billedHours;
      }
      roomAmt += r.roomAmount;
      extraAmt += r.extraServicesAmount;
      overstayAmt += r.overstayAmount;
      ordersAmt += r.ordersAmount;
      totalAmt += r.totalAmount;
      paid += r.amountPaid;
      balance += r.unpaidBalance;
    }

    return BookingsReportTotals(
      count: rows.length,
      activeCount: active,
      checkedOutCount: checkedOut,
      cancelledCount: cancelled,
      billedHours: hours,
      roomAmount: roundMoney(roomAmt),
      extraServicesAmount: roundMoney(extraAmt),
      overstayAmount: roundMoney(overstayAmt),
      ordersAmount: roundMoney(ordersAmt),
      totalAmount: roundMoney(totalAmt),
      amountPaid: roundMoney(paid),
      unpaidBalance: roundMoney(balance),
    );
  }

  static List<BookingsReportGroup> groupRows({
    required List<BookingsReportRow> rows,
    required BookingsGroupBy groupBy,
  }) {
    if (groupBy == BookingsGroupBy.off) return const [];
    final buckets = <String, List<BookingsReportRow>>{};
    final labels = <String, String>{};

    for (final r in rows) {
      late String key;
      late String label;
      switch (groupBy) {
        case BookingsGroupBy.off:
          key = '';
          label = '';
        case BookingsGroupBy.room:
          key = r.booking.roomUuid;
          label = r.booking.roomName;
        case BookingsGroupBy.status:
          key = r.status.name;
          label = r.statusLabel;
        case BookingsGroupBy.customer:
          key = r.booking.customerUuid ?? r.customerName;
          label = r.customerName;
        case BookingsGroupBy.staff:
          key = r.booking.staffId ?? r.staffName;
          label = r.staffName;
        case BookingsGroupBy.bookingType:
          key = '${r.booking.bookingType}';
          label = r.bookingTypeLabel;
        case BookingsGroupBy.paymentStatus:
          key = r.paymentStatus.name;
          label = r.paymentStatusLabel;
      }
      labels[key] = label;
      buckets.putIfAbsent(key, () => []).add(r);
    }

    final groups =
        buckets.entries.map((e) {
          return BookingsReportGroup(
            key: e.key,
            label: labels[e.key] ?? e.key,
            rows: e.value,
            totals: computeTotals(e.value),
          );
        }).toList();

    groups.sort((a, b) => b.totals.totalAmount.compareTo(a.totals.totalAmount));
    return groups;
  }
}
