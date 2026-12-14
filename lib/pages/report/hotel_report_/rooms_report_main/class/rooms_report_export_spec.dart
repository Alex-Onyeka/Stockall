import 'package:flutter/material.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_logic.dart';

const Map<RoomsSortField, String> roomsSortLabels = {
  RoomsSortField.name: 'Room Name',
  RoomsSortField.status: 'Status',
  RoomsSortField.category: 'Category',
  RoomsSortField.defaultRate: 'Default Rate',
  RoomsSortField.totalBookings: 'Bookings',
  RoomsSortField.roomServices: 'Room Services',
  RoomsSortField.billedHours: 'Billed Hours',
  RoomsSortField.roomRevenue: 'Room Revenue',
  RoomsSortField.ordersRevenue: 'Orders Revenue',
  RoomsSortField.totalRevenue: 'Total Revenue',
  RoomsSortField.totalPaid: 'Total Paid',
  RoomsSortField.unpaidBalance: 'Unpaid Balance',
  RoomsSortField.createdAt: 'Created Date',
};

ReportExportSpec roomsReportExportSpec({
  required List<RoomsReportRow> rows,
  required RoomsReportFilters filters,
  required RoomsSortField sortField,
  required bool ascending,
  required RoomsGroupBy groupBy,
  required String rangeLabel,
  DateTimeRange? range,
  required Map<String, String> categoryNames,
  required Map<String, String> departmentNames,
  required Map<String, String> attendantNames,
}) {
  final filterItems = <ExportFilter>[
    if (filters.search.trim().isNotEmpty)
      ExportFilter('Search', filters.search.trim()),
    if (filters.status != null)
      ExportFilter('Status', RoomsReportBuilder.statusText(filters.status!)),
    if (filters.categoryKey != null)
      ExportFilter(
        'Category',
        filters.categoryKey == '__none__'
            ? 'Uncategorized'
            : (categoryNames[filters.categoryKey] ?? filters.categoryKey!),
      ),
    if (filters.departmentKey != null)
      ExportFilter(
        'Department',
        filters.departmentKey == '__none__'
            ? 'Unassigned'
            : (departmentNames[filters.departmentKey] ??
                filters.departmentKey!),
      ),
    if (filters.attendantKey != null)
      ExportFilter(
        'Attendant',
        filters.attendantKey == '__none__'
            ? 'Unassigned'
            : (attendantNames[filters.attendantKey] ?? filters.attendantKey!),
      ),
  ];

  Map<String, Object?> totalsFor(List<RoomsReportRow> subset) {
    final t = RoomsReportBuilder.computeTotals(subset);
    return {
      'bookings': t.totalBookings,
      'room_services': t.roomServices,
      'hours': t.billedHours,
      'room_rev': t.roomRevenue,
      'orders_rev': t.ordersRevenue,
      'total_rev': t.totalRevenue,
      'paid': t.totalPaid,
      'balance': t.unpaidBalance,
    };
  }

  final columns = <ExportColumn<RoomsReportRow>>[
    ExportColumn(
      id: 'name',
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
      id: 'category',
      label: 'Category',
      value: (r) => r.categoryNames,
      width: 1.8,
      inPdf: false,
    ),
    ExportColumn(
      id: 'attendant',
      label: 'Attendants',
      value: (r) => r.attendantNames,
      width: 1.8,
      inPdf: false,
    ),
    ExportColumn(
      id: 'rate',
      label: 'Default Rate',
      format: ExportFormat.money,
      value: (r) => r.defaultRate,
      width: 1.5,
    ),
    ExportColumn(
      id: 'bookings',
      label: 'Bookings',
      format: ExportFormat.integer,
      value: (r) => r.totalBookings,
      width: 1.1,
    ),
    ExportColumn(
      id: 'room_services',
      label: 'Room Services',
      format: ExportFormat.integer,
      value: (r) => r.roomServices,
      width: 1.1,
      inPdf: false,
    ),
    ExportColumn(
      id: 'hours',
      label: 'Hours',
      format: ExportFormat.integer,
      value: (r) => r.billedHours,
      width: 1.0,
      inPdf: false,
    ),
    ExportColumn(
      id: 'room_rev',
      label: 'Room Rev.',
      format: ExportFormat.money,
      value: (r) => r.roomRevenue,
      width: 1.6,
    ),
    ExportColumn(
      id: 'orders_rev',
      label: 'Orders Rev.',
      format: ExportFormat.money,
      value: (r) => r.ordersRevenue,
      width: 1.6,
      inPdf: false,
    ),
    ExportColumn(
      id: 'total_rev',
      label: 'Total Rev.',
      format: ExportFormat.money,
      value: (r) => r.totalRevenue,
      width: 1.7,
    ),
    ExportColumn(
      id: 'paid',
      label: 'Paid',
      format: ExportFormat.money,
      value: (r) => r.totalPaid,
      width: 1.6,
    ),
    ExportColumn(
      id: 'balance',
      label: 'Balance',
      format: ExportFormat.money,
      value: (r) => r.unpaidBalance,
      width: 1.5,
    ),
  ];

  final splits = <ExportSplit<RoomsReportRow>>[
    ExportSplit(
      id: 'status',
      label: 'Status',
      keys: (r) => [r.status.name],
      name: (k) => k[0].toUpperCase() + k.substring(1),
      noneLabel: 'Other',
    ),
    ExportSplit(
      id: 'category',
      label: 'Category',
      keys: (r) => r.room.categories ?? const [],
      name: (k) => categoryNames[k] ?? 'Uncategorized',
      noneLabel: 'Uncategorized',
    ),
  ];

  return ReportExportSpec(
    reportName: 'Rooms Report',
    fileSlug: 'rooms_report',
    period: ExportPeriod(
      label: rangeLabel,
      start: range?.start,
      end: range?.end,
    ),
    filters: filterItems,
    sortedBy:
        '${roomsSortLabels[sortField] ?? sortField.name} (${ascending ? 'ascending' : 'descending'})',
    groupedBy: groupBy == RoomsGroupBy.off ? null : groupBy.label,
    gate: ReportPrintGate.generalReport,
    sections: [
      ExportTableSection<RoomsReportRow>(
        title: 'Rooms',
        columns: columns,
        rows: rows,
        totalsFor: totalsFor,
        splits: splits,
        roll: const RollLayout(
          cols58: ['name', 'total_rev'],
          cols80: ['name', 'rate', 'bookings', 'total_rev'],
          sub58: ['status', 'rate', 'bookings'],
          sub80: ['status', 'paid'],
        ),
      ),
    ],
  );
}
