import 'package:flutter/material.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_analysis/class/bookings_report_analysis_logic.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/class/bookings_report_logic.dart';

ReportExportSpec bookingsReportAnalysisExportSpec({
  required BookingsReportTotals totals,
  required List<BookingAnalysisGroupSummary> statusBreakdown,
  required List<BookingAnalysisGroupSummary> distribution,
  required String distributionLabel,
  required String rangeLabel,
  DateTimeRange? range,
}) {
  return ReportExportSpec(
    reportName: 'Bookings Report Analysis',
    fileSlug: 'bookings_report_analysis',
    period: ExportPeriod(
      label: rangeLabel,
      start: range?.start,
      end: range?.end,
    ),
    gate: ReportPrintGate.generalReport,
    sections: [
      ExportSummarySection(
        title: 'Summary',
        metrics: [
          ExportMetric(
            label: 'Total Bookings',
            value: totals.count,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Active',
            value: totals.activeCount,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Checked Out',
            value: totals.checkedOutCount,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Cancelled',
            value: totals.cancelledCount,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Billed Hours',
            value: totals.billedHours,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Room Revenue',
            value: totals.roomAmount,
            format: ExportFormat.money,
          ),
          ExportMetric(
            label: 'Orders Revenue',
            value: totals.ordersAmount,
            format: ExportFormat.money,
          ),
          ExportMetric(
            label: 'Total Revenue',
            value: totals.totalAmount,
            format: ExportFormat.money,
          ),
          ExportMetric(
            label: 'Amount Paid',
            value: totals.amountPaid,
            format: ExportFormat.money,
          ),
          ExportMetric(
            label: 'Unpaid Balance',
            value: totals.unpaidBalance,
            format: ExportFormat.money,
          ),
          ExportMetric(
            label: 'Collection Rate',
            value: BookingsReportAnalysisBuilder.collectionRate(totals),
            format: ExportFormat.percent,
          ),
        ],
      ),
      ExportTableSection<BookingAnalysisGroupSummary>(
        title: 'Status Breakdown',
        rows: statusBreakdown,
        columns: [
          ExportColumn(
            id: 'status',
            label: 'Status',
            value: (g) => g.label,
            width: 2.0,
          ),
          ExportColumn(
            id: 'count',
            label: 'Bookings',
            format: ExportFormat.integer,
            value: (g) => g.count,
            width: 1.2,
          ),
          ExportColumn(
            id: 'total',
            label: 'Total',
            format: ExportFormat.money,
            value: (g) => g.totalAmount,
            width: 1.8,
          ),
          ExportColumn(
            id: 'paid',
            label: 'Paid',
            format: ExportFormat.money,
            value: (g) => g.amountPaid,
            width: 1.8,
          ),
        ],
        roll: const RollLayout(
          cols58: ['status', 'total'],
          cols80: ['status', 'count', 'total'],
        ),
      ),
      ExportTableSection<BookingAnalysisGroupSummary>(
        title: 'Breakdown $distributionLabel',
        rows: distribution,
        columns: [
          ExportColumn(
            id: 'group',
            label: 'Group',
            value: (g) => g.label,
            width: 2.2,
          ),
          ExportColumn(
            id: 'count',
            label: 'Bookings',
            format: ExportFormat.integer,
            value: (g) => g.count,
            width: 1.2,
          ),
          ExportColumn(
            id: 'total',
            label: 'Total',
            format: ExportFormat.money,
            value: (g) => g.totalAmount,
            width: 1.8,
          ),
          ExportColumn(
            id: 'paid',
            label: 'Paid',
            format: ExportFormat.money,
            value: (g) => g.amountPaid,
            width: 1.8,
          ),
          ExportColumn(
            id: 'balance',
            label: 'Balance',
            format: ExportFormat.money,
            value: (g) => g.unpaidBalance,
            width: 1.6,
          ),
        ],
        roll: const RollLayout(
          cols58: ['group', 'total'],
          cols80: ['group', 'count', 'total'],
        ),
      ),
    ],
  );
}
