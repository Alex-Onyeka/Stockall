import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_history.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';

enum RoomsSortField {
  name,
  status,
  category,
  defaultRate,
  totalBookings,
  roomServices,
  billedHours,
  roomRevenue,
  ordersRevenue,
  totalRevenue,
  totalPaid,
  unpaidBalance,
  createdAt,
}

enum RoomsGroupBy { off, status, category, department, attendant }

extension RoomsGroupByLabel on RoomsGroupBy {
  String get label {
    switch (this) {
      case RoomsGroupBy.off:
        return 'Off';
      case RoomsGroupBy.status:
        return 'Status';
      case RoomsGroupBy.category:
        return 'Category';
      case RoomsGroupBy.department:
        return 'Department';
      case RoomsGroupBy.attendant:
        return 'Attendant';
    }
  }
}

class RoomsReportFilters {
  String search = '';
  RoomStatus? status;
  String? categoryKey; // null = All, '__none__' = Uncategorized, else uuid
  String? departmentKey; // null = All, '__none__' = Unassigned, else uuid
  String? attendantKey; // null = All, '__none__' = Unassigned, else uuid
  double? minRevenue;
  double? maxRevenue;
  int? minBookings;
  int? maxBookings;

  bool get hasActiveFilters =>
      search.trim().isNotEmpty ||
      status != null ||
      categoryKey != null ||
      departmentKey != null ||
      attendantKey != null ||
      minRevenue != null ||
      maxRevenue != null ||
      minBookings != null ||
      maxBookings != null;

  void reset() {
    search = '';
    status = null;
    categoryKey = null;
    departmentKey = null;
    attendantKey = null;
    minRevenue = null;
    maxRevenue = null;
    minBookings = null;
    maxBookings = null;
  }
}

class RoomsReportRow {
  final RoomClass room;
  final RoomStatus status;
  final String statusLabel;
  final String categoryNames;
  final String departmentNames;
  final String attendantNames;
  final double defaultRate;
  final String defaultRateLabel;
  final double discount;
  final int totalBookings;
  final int activeBookings;
  final int checkedOutBookings;
  final int cancelledBookings;
  // Done in the period, for a guest or with nobody in the room.
  final int roomServices;
  final int billedHours;
  final double roomRevenue;
  final double ordersRevenue;
  final double totalRevenue;
  final double totalPaid;
  final double unpaidBalance;

  const RoomsReportRow({
    required this.room,
    required this.status,
    required this.statusLabel,
    required this.categoryNames,
    required this.departmentNames,
    required this.attendantNames,
    required this.defaultRate,
    required this.defaultRateLabel,
    required this.discount,
    required this.totalBookings,
    required this.activeBookings,
    required this.checkedOutBookings,
    required this.cancelledBookings,
    this.roomServices = 0,
    required this.billedHours,
    required this.roomRevenue,
    required this.ordersRevenue,
    required this.totalRevenue,
    required this.totalPaid,
    required this.unpaidBalance,
  });
}

class RoomsReportTotals {
  final int roomCount;
  final int availableCount;
  final int bookedCount;
  final int unavailableCount;
  final int totalBookings;
  final int roomServices;
  final int billedHours;
  final double roomRevenue;
  final double ordersRevenue;
  final double totalRevenue;
  final double totalPaid;
  final double unpaidBalance;

  const RoomsReportTotals({
    required this.roomCount,
    required this.availableCount,
    required this.bookedCount,
    required this.unavailableCount,
    required this.totalBookings,
    this.roomServices = 0,
    required this.billedHours,
    required this.roomRevenue,
    required this.ordersRevenue,
    required this.totalRevenue,
    required this.totalPaid,
    required this.unpaidBalance,
  });
}

class RoomsReportGroup {
  final String key;
  final String label;
  final List<RoomsReportRow> rows;
  final RoomsReportTotals totals;

  const RoomsReportGroup({
    required this.key,
    required this.label,
    required this.rows,
    required this.totals,
  });
}

class RoomsReportBuilder {
  static String statusText(RoomStatus status) {
    switch (status) {
      case RoomStatus.available:
        return 'Available';
      case RoomStatus.booked:
        return 'Booked';
      case RoomStatus.unavailable:
        return 'Unavailable';
    }
  }

  static (double, String) defaultRateOf(RoomClass room) {
    final prices = room.getPrices();
    if (prices.isEmpty) return (0, 'Not Set');
    final daily =
        prices.where((p) => p.unit == RoomPriceUnit.daily).firstOrNull;
    final chosen = daily ?? prices.first;
    final label =
        chosen.unit == RoomPriceUnit.custom
            ? (chosen.name ?? 'Custom')
            : RoomPriceUnit.label(chosen.unit);
    return (chosen.priceValue, label);
  }

  static List<RoomsReportRow> buildRows({
    required List<RoomClass> rooms,
    required List<BookingRecord> bookings,
    required RoomStatusInfo Function(RoomClass room) statusOf,
    required BookingMoney Function(BookingRecord b) moneyOf,
    required Map<String, String> categoryNames,
    required Map<String, String> departmentNames,
    required Map<String, String> attendantNames,
    // Counted by the day they were done, not by their booking's day.
    Iterable<RoomServiceEntry> services = const [],
    DateTimeRange? range,
  }) {
    bool inRange(DateTime at) {
      if (range == null) return true;
      final d = DateTime(at.year, at.month, at.day);
      final s = DateTime(range.start.year, range.start.month, range.start.day);
      final e = DateTime(range.end.year, range.end.month, range.end.day);
      return !d.isBefore(s) && !d.isAfter(e);
    }

    final byRoom = <String, List<BookingRecord>>{};
    for (final b in bookings) {
      if (!inRange(b.createdAt)) continue;
      byRoom.putIfAbsent(b.roomUuid, () => []).add(b);
    }
    final servicesByRoom = <String, int>{};
    for (final s in services) {
      if (!inRange(s.service.time)) continue;
      servicesByRoom.update(s.roomUuid, (n) => n + 1, ifAbsent: () => 1);
    }

    return rooms.map((room) {
      final info = statusOf(room);
      final cats = (room.categories ?? const [])
          .map((id) => categoryNames[id])
          .whereType<String>()
          .where((n) => n.isNotEmpty)
          .toList();
      final depts = (room.departmentUuids ?? const [])
          .map((id) => departmentNames[id])
          .whereType<String>()
          .where((n) => n.isNotEmpty)
          .toList();
      final atts = room
          .getAttendantUuids()
          .map((id) => attendantNames[id])
          .whereType<String>()
          .where((n) => n.isNotEmpty)
          .toList();
      final (rateVal, rateLbl) = defaultRateOf(room);

      final roomBookings = byRoom[room.uuid] ?? const [];
      var active = 0;
      var checkedOut = 0;
      var cancelled = 0;
      var hours = 0;
      var roomRev = 0.0;
      var extraRev = 0.0;
      var ordersRev = 0.0;
      var paid = 0.0;
      var balance = 0.0;

      for (final b in roomBookings) {
        if (b.status == BookingStatus.active) active++;
        if (b.status == BookingStatus.checkedOut) checkedOut++;
        if (b.status == BookingStatus.cancelled) cancelled++;
        final m = moneyOf(b);
        if (b.status != BookingStatus.cancelled &&
            b.status != BookingStatus.noShow) {
          hours += b.billedHours;
          roomRev += m.room + m.overstay;
          // Recorded before Services: billed with the room.
          extraRev += m.extraServices;
        }
        // Service orders are sales and invoices of their own, kept like
        // orders whatever happens to the booking.
        extraRev += m.services;
        ordersRev += m.items;
        paid += m.paid;
        if (m.unpaidBalance > 0) balance += m.unpaidBalance;
      }

      return RoomsReportRow(
        room: room,
        status: info.status,
        statusLabel: statusText(info.status),
        categoryNames: cats.isEmpty ? 'Uncategorized' : cats.join(', '),
        departmentNames: depts.isEmpty ? 'Unassigned' : depts.join(', '),
        attendantNames: atts.isEmpty ? 'Unassigned' : atts.join(', '),
        defaultRate: rateVal,
        defaultRateLabel: rateLbl,
        discount: room.discount ?? 0,
        totalBookings: roomBookings.length,
        activeBookings: active,
        checkedOutBookings: checkedOut,
        cancelledBookings: cancelled,
        roomServices: servicesByRoom[room.uuid] ?? 0,
        billedHours: hours,
        roomRevenue: roundMoney(roomRev),
        ordersRevenue: roundMoney(ordersRev),
        totalRevenue: roundMoney(roomRev + extraRev + ordersRev),
        totalPaid: roundMoney(paid),
        unpaidBalance: roundMoney(balance),
      );
    }).toList();
  }

  static List<RoomsReportRow> applyFiltersAndSort({
    required List<RoomsReportRow> rows,
    required RoomsReportFilters filters,
    required RoomsSortField sortField,
    required bool ascending,
  }) {
    final q = filters.search.trim().toLowerCase();
    final filtered =
        rows.where((r) {
          if (q.isNotEmpty) {
            final match =
                r.room.name.toLowerCase().contains(q) ||
                r.categoryNames.toLowerCase().contains(q) ||
                r.attendantNames.toLowerCase().contains(q) ||
                r.statusLabel.toLowerCase().contains(q);
            if (!match) return false;
          }
          if (filters.status != null && r.status != filters.status) {
            return false;
          }
          if (filters.categoryKey != null) {
            final cats = r.room.categories ?? const [];
            if (filters.categoryKey == '__none__') {
              if (cats.isNotEmpty) return false;
            } else if (!cats.contains(filters.categoryKey)) {
              return false;
            }
          }
          if (filters.departmentKey != null) {
            final depts = r.room.departmentUuids ?? const [];
            if (filters.departmentKey == '__none__') {
              if (depts.isNotEmpty) return false;
            } else if (!depts.contains(filters.departmentKey)) {
              return false;
            }
          }
          if (filters.attendantKey != null) {
            final atts = r.room.getAttendantUuids();
            if (filters.attendantKey == '__none__') {
              if (atts.isNotEmpty) return false;
            } else if (!atts.contains(filters.attendantKey)) {
              return false;
            }
          }
          if (filters.minRevenue != null &&
              r.totalRevenue < filters.minRevenue!) {
            return false;
          }
          if (filters.maxRevenue != null &&
              r.totalRevenue > filters.maxRevenue!) {
            return false;
          }
          if (filters.minBookings != null &&
              r.totalBookings < filters.minBookings!) {
            return false;
          }
          if (filters.maxBookings != null &&
              r.totalBookings > filters.maxBookings!) {
            return false;
          }
          return true;
        }).toList();

    filtered.sort((a, b) {
      int cmp;
      switch (sortField) {
        case RoomsSortField.name:
          cmp = a.room.name.toLowerCase().compareTo(b.room.name.toLowerCase());
        case RoomsSortField.status:
          cmp = a.statusLabel.compareTo(b.statusLabel);
        case RoomsSortField.category:
          cmp = a.categoryNames.compareTo(b.categoryNames);
        case RoomsSortField.defaultRate:
          cmp = a.defaultRate.compareTo(b.defaultRate);
        case RoomsSortField.totalBookings:
          cmp = a.totalBookings.compareTo(b.totalBookings);
        case RoomsSortField.roomServices:
          cmp = a.roomServices.compareTo(b.roomServices);
        case RoomsSortField.billedHours:
          cmp = a.billedHours.compareTo(b.billedHours);
        case RoomsSortField.roomRevenue:
          cmp = a.roomRevenue.compareTo(b.roomRevenue);
        case RoomsSortField.ordersRevenue:
          cmp = a.ordersRevenue.compareTo(b.ordersRevenue);
        case RoomsSortField.totalRevenue:
          cmp = a.totalRevenue.compareTo(b.totalRevenue);
        case RoomsSortField.totalPaid:
          cmp = a.totalPaid.compareTo(b.totalPaid);
        case RoomsSortField.unpaidBalance:
          cmp = a.unpaidBalance.compareTo(b.unpaidBalance);
        case RoomsSortField.createdAt:
          cmp = a.room.createdAt.compareTo(b.room.createdAt);
      }
      return ascending ? cmp : -cmp;
    });

    return filtered;
  }

  static RoomsReportTotals computeTotals(List<RoomsReportRow> rows) {
    var avail = 0;
    var booked = 0;
    var unavail = 0;
    var bookings = 0;
    var services = 0;
    var hours = 0;
    var roomRev = 0.0;
    var ordersRev = 0.0;
    var totalRev = 0.0;
    var paid = 0.0;
    var balance = 0.0;

    for (final r in rows) {
      if (r.status == RoomStatus.available) avail++;
      if (r.status == RoomStatus.booked) booked++;
      if (r.status == RoomStatus.unavailable) unavail++;
      bookings += r.totalBookings;
      services += r.roomServices;
      hours += r.billedHours;
      roomRev += r.roomRevenue;
      ordersRev += r.ordersRevenue;
      totalRev += r.totalRevenue;
      paid += r.totalPaid;
      balance += r.unpaidBalance;
    }

    return RoomsReportTotals(
      roomCount: rows.length,
      availableCount: avail,
      bookedCount: booked,
      unavailableCount: unavail,
      totalBookings: bookings,
      roomServices: services,
      billedHours: hours,
      roomRevenue: roundMoney(roomRev),
      ordersRevenue: roundMoney(ordersRev),
      totalRevenue: roundMoney(totalRev),
      totalPaid: roundMoney(paid),
      unpaidBalance: roundMoney(balance),
    );
  }

  static List<RoomsReportGroup> groupRows({
    required List<RoomsReportRow> rows,
    required RoomsGroupBy groupBy,
    required Map<String, String> categoryNames,
    required Map<String, String> departmentNames,
    required Map<String, String> attendantNames,
  }) {
    if (groupBy == RoomsGroupBy.off) return const [];
    final buckets = <String, List<RoomsReportRow>>{};
    final labels = <String, String>{};

    for (final r in rows) {
      switch (groupBy) {
        case RoomsGroupBy.off:
          break;
        case RoomsGroupBy.status:
          final k = r.status.name;
          labels[k] = r.statusLabel;
          buckets.putIfAbsent(k, () => []).add(r);
        case RoomsGroupBy.category:
          final cats = r.room.categories ?? const [];
          if (cats.isEmpty) {
            labels['__none__'] = 'Uncategorized';
            buckets.putIfAbsent('__none__', () => []).add(r);
          } else {
            for (final id in cats) {
              labels[id] = categoryNames[id] ?? 'Unknown Category';
              buckets.putIfAbsent(id, () => []).add(r);
            }
          }
        case RoomsGroupBy.department:
          final depts = r.room.departmentUuids ?? const [];
          if (depts.isEmpty) {
            labels['__none__'] = 'Unassigned';
            buckets.putIfAbsent('__none__', () => []).add(r);
          } else {
            for (final id in depts) {
              labels[id] = departmentNames[id] ?? 'Unknown Department';
              buckets.putIfAbsent(id, () => []).add(r);
            }
          }
        case RoomsGroupBy.attendant:
          final atts = r.room.getAttendantUuids();
          if (atts.isEmpty) {
            labels['__none__'] = 'Unassigned';
            buckets.putIfAbsent('__none__', () => []).add(r);
          } else {
            for (final id in atts) {
              labels[id] = attendantNames[id] ?? 'Unknown Attendant';
              buckets.putIfAbsent(id, () => []).add(r);
            }
          }
      }
    }

    final groups =
        buckets.entries.map((e) {
          return RoomsReportGroup(
            key: e.key,
            label: labels[e.key] ?? e.key,
            rows: e.value,
            totals: computeTotals(e.value),
          );
        }).toList();

    groups.sort((a, b) => b.totals.totalRevenue.compareTo(a.totals.totalRevenue));
    return groups;
  }
}
