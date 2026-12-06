import 'package:flutter/material.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/class/bookings_report_logic.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_analysis/class/rooms_report_analysis_logic.dart';

enum BookingPerformanceMetric {
  totalAmount,
  amountPaid,
  unpaidBalance,
  bookingCount,
  billedHours,
}

extension BookingPerformanceMetricLabel on BookingPerformanceMetric {
  String get label {
    switch (this) {
      case BookingPerformanceMetric.totalAmount:
        return 'Total Revenue';
      case BookingPerformanceMetric.amountPaid:
        return 'Amount Paid';
      case BookingPerformanceMetric.unpaidBalance:
        return 'Unpaid Balance';
      case BookingPerformanceMetric.bookingCount:
        return 'Bookings';
      case BookingPerformanceMetric.billedHours:
        return 'Billed Hours';
    }
  }

  bool get isMoney =>
      this == BookingPerformanceMetric.totalAmount ||
      this == BookingPerformanceMetric.amountPaid ||
      this == BookingPerformanceMetric.unpaidBalance;
}

class BookingAnalysisGroupSummary {
  final String key;
  final String label;
  final int count;
  final int billedHours;
  final double roomAmount;
  final double ordersAmount;
  final double totalAmount;
  final double amountPaid;
  final double unpaidBalance;

  const BookingAnalysisGroupSummary({
    required this.key,
    required this.label,
    required this.count,
    required this.billedHours,
    required this.roomAmount,
    required this.ordersAmount,
    required this.totalAmount,
    required this.amountPaid,
    required this.unpaidBalance,
  });
}

class BookingsReportAnalysisBuilder {
  static DateTimeRange? resolveDateRange({
    required RoomAnalysisPeriod period,
    required DateTime now,
    DateTimeRange? customRange,
  }) => RoomsReportAnalysisBuilder.resolveDateRange(
    period: period,
    now: now,
    customRange: customRange,
  );

  static double groupMetricValue(
    BookingAnalysisGroupSummary g,
    BookingPerformanceMetric metric,
  ) {
    switch (metric) {
      case BookingPerformanceMetric.totalAmount:
        return g.totalAmount;
      case BookingPerformanceMetric.amountPaid:
        return g.amountPaid;
      case BookingPerformanceMetric.unpaidBalance:
        return g.unpaidBalance;
      case BookingPerformanceMetric.bookingCount:
        return g.count.toDouble();
      case BookingPerformanceMetric.billedHours:
        return g.billedHours.toDouble();
    }
  }

  static List<BookingAnalysisGroupSummary> summarizeBy(
    List<BookingsReportRow> rows,
    BookingsGroupBy groupBy,
    BookingPerformanceMetric metric,
  ) {
    final groups = BookingsReportBuilder.groupRows(
      rows: rows,
      groupBy: groupBy,
    );
    final list =
        groups.map((g) {
          return BookingAnalysisGroupSummary(
            key: g.key,
            label: g.label,
            count: g.totals.count,
            billedHours: g.totals.billedHours,
            roomAmount: g.totals.roomAmount,
            ordersAmount: g.totals.ordersAmount,
            totalAmount: g.totals.totalAmount,
            amountPaid: g.totals.amountPaid,
            unpaidBalance: g.totals.unpaidBalance,
          );
        }).toList();

    list.sort(
      (a, b) => groupMetricValue(b, metric).compareTo(groupMetricValue(a, metric)),
    );
    return list;
  }

  static double collectionRate(BookingsReportTotals t) {
    if (t.totalAmount <= 0) return 0;
    return ((t.amountPaid / t.totalAmount) * 100).clamp(0, 100);
  }
}
