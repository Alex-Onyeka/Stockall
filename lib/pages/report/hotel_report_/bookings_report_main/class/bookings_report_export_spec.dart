import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/class/bookings_report_logic.dart';

const Map<BookingsSortField, String> bookingsSortLabels = {
  BookingsSortField.createdAt: 'Created Date',
  BookingsSortField.start: 'Start Date',
  BookingsSortField.end: 'End Date',
  BookingsSortField.roomName: 'Room',
  BookingsSortField.customerName: 'Customer',
  BookingsSortField.status: 'Status',
  BookingsSortField.billedHours: 'Hours',
  BookingsSortField.roomAmount: 'Room Amount',
  BookingsSortField.ordersAmount: 'Orders Amount',
  BookingsSortField.totalAmount: 'Total Amount',
  BookingsSortField.amountPaid: 'Amount Paid',
  BookingsSortField.balance: 'Balance',
};

ReportExportSpec bookingsReportExportSpec({
  required List<BookingsReportRow> rows,
  required BookingsReportFilters filters,
  required BookingsSortField sortField,
  required bool ascending,
  required BookingsGroupBy groupBy,
  required String rangeLabel,
  DateTimeRange? range,
  required Map<String, String> roomNames,
  required Map<String, String> attendantNames,
}) {
  final filterItems = <ExportFilter>[
    if (filters.search.trim().isNotEmpty)
      ExportFilter('Search', filters.search.trim()),
    if (filters.status != null) ExportFilter('Status', filters.status!.label),
    if (filters.bookingType != null)
      ExportFilter('Type', BookingType.label(filters.bookingType!)),
    if (filters.paymentStatus != null)
      ExportFilter('Payment', filters.paymentStatus!.label),
    if (filters.roomUuid != null)
      ExportFilter('Room', roomNames[filters.roomUuid] ?? filters.roomUuid!),
    if (filters.attendantUuid != null)
      ExportFilter(
        'Attendant',
        filters.attendantUuid == '__none__'
            ? 'Unassigned'
            : (attendantNames[filters.attendantUuid] ??
                filters.attendantUuid!),
      ),
  ];

  Map<String, Object?> totalsFor(List<BookingsReportRow> subset) {
    final t = BookingsReportBuilder.computeTotals(subset);
    return {
      'hours': t.billedHours,
      'room_amt': t.roomAmount,
      'overstay_amt': t.overstayAmount,
      'extra_services_amt': t.extraServicesAmount,
      'orders_amt': t.ordersAmount,
      'total_amt': t.totalAmount,
      'paid': t.amountPaid,
      'balance': t.unpaidBalance,
    };
  }

  final columns = <ExportColumn<BookingsReportRow>>[
    ExportColumn(
      id: 'ref',
      label: 'Ref',
      value: (r) => '#${r.ref}',
      width: 1.2,
    ),
    ExportColumn(
      id: 'room',
      label: 'Room',
      value: (r) => r.booking.roomName,
      width: 1.8,
    ),
    ExportColumn(
      id: 'customer',
      label: 'Customer',
      value: (r) => r.customerName,
      width: 1.9,
    ),
    ExportColumn(
      id: 'customerPhone',
      label: 'Customer Phone',
      value: (r) => r.customerPhone ?? '',
      width: 1.5,
      inPdf: false,
    ),
    ExportColumn(
      id: 'customerIdNumber',
      label: 'Customer ID',
      value: (r) => r.customerIdNumber ?? '',
      width: 1.5,
      inPdf: false,
    ),
    ExportColumn(
      id: 'customerAdditionalInfo',
      label: 'Additional Info',
      value: (r) => r.customerAdditionalInfo ?? '',
      width: 1.8,
      inPdf: false,
    ),
    ExportColumn(
      id: 'status',
      label: 'Status',
      value: (r) => r.statusLabel,
      width: 1.3,
    ),
    ExportColumn(
      id: 'type',
      label: 'Type',
      value: (r) => r.bookingTypeLabel,
      width: 1.2,
      inPdf: false,
    ),
    ExportColumn(
      id: 'created_at',
      label: 'Created',
      format: ExportFormat.dateTime,
      value: (r) => r.booking.createdAt,
      width: 1.8,
    ),
    ExportColumn(
      id: 'checked_in',
      label: 'Check-In',
      format: ExportFormat.dateTime,
      // Nil/empty when the guest hasn't checked in yet.
      value: (r) => r.checkedInAt,
      width: 1.8,
    ),
    ExportColumn(
      id: 'checked_out',
      label: 'Check-Out',
      format: ExportFormat.dateTime,
      // Nil/empty when the guest hasn't checked out yet.
      value: (r) => r.checkedOutAt,
      width: 1.8,
    ),
    ExportColumn(
      id: 'hours',
      label: 'Hours',
      format: ExportFormat.integer,
      value: (r) => r.booking.billedHours,
      width: 0.9,
      inPdf: false,
    ),
    ExportColumn(
      id: 'room_amt',
      label: 'Room Amt',
      format: ExportFormat.money,
      value: (r) => r.roomAmount,
      width: 1.5,
      inPdf: false,
    ),
    ExportColumn(
      id: 'overstay_amt',
      label: 'Overstay Charge',
      format: ExportFormat.money,
      value: (r) => r.overstayAmount,
      width: 1.5,
      inPdf: false,
    ),
    ExportColumn(
      id: 'extra_services_amt',
      label: 'Extra Services',
      format: ExportFormat.money,
      value: (r) => r.extraServicesAmount,
      width: 1.5,
      inPdf: false,
    ),
    ExportColumn(
      id: 'orders_amt',
      label: 'Orders',
      format: ExportFormat.money,
      value: (r) => r.ordersAmount,
      width: 1.4,
      inPdf: false,
    ),
    ExportColumn(
      id: 'total_amt',
      label: 'Total',
      format: ExportFormat.money,
      value: (r) => r.totalAmount,
      width: 1.6,
    ),
    ExportColumn(
      id: 'paid',
      label: 'Paid',
      format: ExportFormat.money,
      value: (r) => r.amountPaid,
      width: 1.5,
    ),
    ExportColumn(
      id: 'balance',
      label: 'Balance',
      format: ExportFormat.money,
      value: (r) => r.unpaidBalance,
      width: 1.5,
    ),
  ];

  final splits = <ExportSplit<BookingsReportRow>>[
    ExportSplit(
      id: 'status',
      label: 'Status',
      keys: (r) => [r.status.name],
      name: (k) => k[0].toUpperCase() + k.substring(1),
      noneLabel: 'Other',
    ),
    ExportSplit(
      id: 'room',
      label: 'Room',
      keys: (r) => [r.booking.roomUuid],
      name: (k) => roomNames[k] ?? 'Unknown Room',
      noneLabel: 'Unknown',
    ),
  ];

  return ReportExportSpec(
    reportName: 'Bookings Report',
    fileSlug: 'bookings_report',
    period: ExportPeriod(
      label: rangeLabel,
      start: range?.start,
      end: range?.end,
    ),
    filters: filterItems,
    sortedBy:
        '${bookingsSortLabels[sortField] ?? sortField.name} (${ascending ? 'ascending' : 'descending'})',
    groupedBy: groupBy == BookingsGroupBy.off ? null : groupBy.label,
    gate: ReportPrintGate.generalReport,
    sections: [
      ExportTableSection<BookingsReportRow>(
        title: 'Bookings',
        columns: columns,
        rows: rows,
        totalsFor: totalsFor,
        splits: splits,
        roll: const RollLayout(
          cols58: ['room', 'total_amt'],
          cols80: ['room', 'status', 'total_amt'],
          sub58: ['customer', 'status'],
          sub80: ['customer', 'paid'],
        ),
      ),
    ],
  );
}
