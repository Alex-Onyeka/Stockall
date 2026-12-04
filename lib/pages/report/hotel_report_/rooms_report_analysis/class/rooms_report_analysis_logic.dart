import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_logic.dart';

enum RoomAnalysisPeriod { today, thisWeek, thisMonth, thisYear, custom, allTime }

extension RoomAnalysisPeriodLabel on RoomAnalysisPeriod {
  String get label {
    switch (this) {
      case RoomAnalysisPeriod.today:
        return 'Today';
      case RoomAnalysisPeriod.thisWeek:
        return 'This Week';
      case RoomAnalysisPeriod.thisMonth:
        return 'This Month';
      case RoomAnalysisPeriod.thisYear:
        return 'This Year';
      case RoomAnalysisPeriod.custom:
        return 'Custom';
      case RoomAnalysisPeriod.allTime:
        return 'All Time';
    }
  }
}

enum RoomPerformanceMetric {
  totalRevenue,
  roomRevenue,
  totalBookings,
  billedHours,
  totalPaid,
}

extension RoomPerformanceMetricLabel on RoomPerformanceMetric {
  String get label {
    switch (this) {
      case RoomPerformanceMetric.totalRevenue:
        return 'Total Revenue';
      case RoomPerformanceMetric.roomRevenue:
        return 'Room Revenue';
      case RoomPerformanceMetric.totalBookings:
        return 'Bookings';
      case RoomPerformanceMetric.billedHours:
        return 'Billed Hours';
      case RoomPerformanceMetric.totalPaid:
        return 'Amount Paid';
    }
  }

  bool get isMoney =>
      this == RoomPerformanceMetric.totalRevenue ||
      this == RoomPerformanceMetric.roomRevenue ||
      this == RoomPerformanceMetric.totalPaid;
}

class RoomAnalysisGroupSummary {
  final String key;
  final String label;
  final int roomCount;
  final int bookingsCount;
  final int billedHours;
  final double totalRevenue;
  final double totalPaid;
  final double unpaidBalance;

  const RoomAnalysisGroupSummary({
    required this.key,
    required this.label,
    required this.roomCount,
    required this.bookingsCount,
    required this.billedHours,
    required this.totalRevenue,
    required this.totalPaid,
    required this.unpaidBalance,
  });
}

class RoomsReportAnalysisBuilder {
  static DateTimeRange? resolveDateRange({
    required RoomAnalysisPeriod period,
    required DateTime now,
    DateTimeRange? customRange,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    switch (period) {
      case RoomAnalysisPeriod.allTime:
        return null;
      case RoomAnalysisPeriod.today:
        return DateTimeRange(start: today, end: today);
      case RoomAnalysisPeriod.thisWeek:
        final start = today.subtract(Duration(days: today.weekday - 1));
        return DateTimeRange(start: start, end: today);
      case RoomAnalysisPeriod.thisMonth:
        return DateTimeRange(
          start: DateTime(today.year, today.month, 1),
          end: today,
        );
      case RoomAnalysisPeriod.thisYear:
        return DateTimeRange(
          start: DateTime(today.year, 1, 1),
          end: today,
        );
      case RoomAnalysisPeriod.custom:
        return customRange ?? DateTimeRange(start: today, end: today);
    }
  }

  static double metricValue(RoomsReportRow row, RoomPerformanceMetric metric) {
    switch (metric) {
      case RoomPerformanceMetric.totalRevenue:
        return row.totalRevenue;
      case RoomPerformanceMetric.roomRevenue:
        return row.roomRevenue;
      case RoomPerformanceMetric.totalBookings:
        return row.totalBookings.toDouble();
      case RoomPerformanceMetric.billedHours:
        return row.billedHours.toDouble();
      case RoomPerformanceMetric.totalPaid:
        return row.totalPaid;
    }
  }

  static List<RoomsReportRow> topRooms(
    List<RoomsReportRow> rows,
    RoomPerformanceMetric metric, {
    int limit = 10,
  }) {
    final sorted = [...rows]..sort(
      (a, b) => metricValue(b, metric).compareTo(metricValue(a, metric)),
    );
    return sorted.take(limit).toList();
  }

  static List<RoomAnalysisGroupSummary> summarizeByStatus(
    List<RoomsReportRow> rows,
  ) {
    return RoomStatus.values.map((s) {
      final matching = rows.where((r) => r.status == s).toList();
      final t = RoomsReportBuilder.computeTotals(matching);
      return RoomAnalysisGroupSummary(
        key: s.name,
        label: RoomsReportBuilder.statusText(s),
        roomCount: t.roomCount,
        bookingsCount: t.totalBookings,
        billedHours: t.billedHours,
        totalRevenue: t.totalRevenue,
        totalPaid: t.totalPaid,
        unpaidBalance: t.unpaidBalance,
      );
    }).toList();
  }

  static List<RoomAnalysisGroupSummary> summarizeGroups(
    List<RoomsReportGroup> groups,
  ) {
    return groups.map((g) {
      return RoomAnalysisGroupSummary(
        key: g.key,
        label: g.label,
        roomCount: g.totals.roomCount,
        bookingsCount: g.totals.totalBookings,
        billedHours: g.totals.billedHours,
        totalRevenue: g.totals.totalRevenue,
        totalPaid: g.totals.totalPaid,
        unpaidBalance: g.totals.unpaidBalance,
      );
    }).toList();
  }
}
