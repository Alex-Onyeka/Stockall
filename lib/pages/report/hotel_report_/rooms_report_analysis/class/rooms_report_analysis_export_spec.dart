import 'package:flutter/material.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_analysis/class/rooms_report_analysis_logic.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_logic.dart';

ReportExportSpec roomsReportAnalysisExportSpec({
  required RoomsReportTotals totals,
  required List<RoomsReportRow> topRooms,
  required List<RoomAnalysisGroupSummary> distribution,
  required String distributionLabel,
  required String rangeLabel,
  DateTimeRange? range,
}) {
  return ReportExportSpec(
    reportName: 'Rooms Report Analysis',
    fileSlug: 'rooms_report_analysis',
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
            label: 'Total Rooms',
            value: totals.roomCount,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Available Now',
            value: totals.availableCount,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Booked Now',
            value: totals.bookedCount,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Unavailable',
            value: totals.unavailableCount,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Total Bookings',
            value: totals.totalBookings,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Billed Hours',
            value: totals.billedHours,
            format: ExportFormat.integer,
          ),
          ExportMetric(
            label: 'Total Revenue',
            value: totals.totalRevenue,
            format: ExportFormat.money,
          ),
          ExportMetric(
            label: 'Total Paid',
            value: totals.totalPaid,
            format: ExportFormat.money,
          ),
          ExportMetric(
            label: 'Unpaid Balance',
            value: totals.unpaidBalance,
            format: ExportFormat.money,
          ),
        ],
      ),
      ExportTableSection<RoomsReportRow>(
        title: 'Top Performing Rooms',
        rows: topRooms,
        columns: [
          ExportColumn(
            id: 'room',
            label: 'Room',
            value: (r) => r.room.name,
            width: 2.2,
          ),
          ExportColumn(
            id: 'status',
            label: 'Status',
            value: (r) => r.statusLabel,
            width: 1.4,
          ),
          ExportColumn(
            id: 'bookings',
            label: 'Bookings',
            format: ExportFormat.integer,
            value: (r) => r.totalBookings,
            width: 1.2,
          ),
          ExportColumn(
            id: 'revenue',
            label: 'Total Revenue',
            format: ExportFormat.money,
            value: (r) => r.totalRevenue,
            width: 1.8,
          ),
          ExportColumn(
            id: 'paid',
            label: 'Paid',
            format: ExportFormat.money,
            value: (r) => r.totalPaid,
            width: 1.8,
          ),
        ],
        roll: const RollLayout(
          cols58: ['room', 'revenue'],
          cols80: ['room', 'bookings', 'revenue'],
        ),
      ),
      ExportTableSection<RoomAnalysisGroupSummary>(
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
            id: 'rooms',
            label: 'Rooms',
            format: ExportFormat.integer,
            value: (g) => g.roomCount,
            width: 1.2,
          ),
          ExportColumn(
            id: 'bookings',
            label: 'Bookings',
            format: ExportFormat.integer,
            value: (g) => g.bookingsCount,
            width: 1.2,
          ),
          ExportColumn(
            id: 'revenue',
            label: 'Revenue',
            format: ExportFormat.money,
            value: (g) => g.totalRevenue,
            width: 1.8,
          ),
          ExportColumn(
            id: 'paid',
            label: 'Paid',
            format: ExportFormat.money,
            value: (g) => g.totalPaid,
            width: 1.8,
          ),
        ],
        roll: const RollLayout(
          cols58: ['group', 'revenue'],
          cols80: ['group', 'rooms', 'revenue'],
        ),
      ),
    ],
  );
}
