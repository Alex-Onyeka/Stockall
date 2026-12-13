// Export spec of Services by Staff: the people, then each person's
// services, every filtered row (not just the page), with the screen's
// totals (StaffServicesTotals).

import 'package:stockall/pages/report/components/export/report_export_format.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/class/staff_report_export_spec.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_logic.dart';

const Map<StaffServicesSortField, String> staffServicesSortLabels = {
  StaffServicesSortField.name: 'Staff',
  StaffServicesSortField.count: 'Services',
  StaffServicesSortField.quantity: 'Quantity',
  StaffServicesSortField.value: 'Value',
  StaffServicesSortField.unpaid: 'Unpaid',
};

/// The notes under the toolbar, also on the exports.
List<String> staffServicesNotes({required ReceiptsReportPeriod period}) => [
  'Appointments count on their own date, other services on the date of '
      'sale. Cancelled and No Show are left out.',
  ...staffReportNotes(period: period),
];

String _servicesText(int count) => '$count service${count == 1 ? '' : 's'}';

// A row's small roll line: only what is owed is worth the paper.
String _rollNote(ExportFormatter f, String first, double unpaid) => [
  first,
  if (unpaid > 0.005) 'Unpaid ${f.money(unpaid)}',
].join(', ');

ExportTableSection<StaffServicesRow> staffServicesPeopleSection({
  required List<StaffServicesRow> rows,
  required ExportFormatter f,
}) {
  final t = StaffServicesTotals.of(rows);
  return ExportTableSection<StaffServicesRow>(
    title: 'Staff',
    rows: rows,
    columns: [
      ExportColumn(id: 'staff', label: 'Staff', value: (r) => r.name, width: 2),
      ExportColumn(
        id: 'count',
        label: 'Services',
        format: ExportFormat.integer,
        value: (r) => r.count,
      ),
      ExportColumn(
        id: 'quantity',
        label: 'Quantity',
        format: ExportFormat.quantity,
        value: (r) => r.quantity,
      ),
      ExportColumn(
        id: 'value',
        label: 'Value',
        format: ExportFormat.money,
        value: (r) => r.value,
        width: 1.3,
      ),
      ExportColumn(
        id: 'unpaid',
        label: 'Unpaid',
        format: ExportFormat.money,
        value: (r) => r.unpaid,
        width: 1.3,
      ),
      ExportColumn(
        id: 'rollNote',
        label: 'Details',
        value: (r) => _rollNote(f, _servicesText(r.count), r.unpaid),
        inPdf: false,
        inExcel: false,
      ),
    ],
    totals: {
      'staff': '${f.integer(t.staff)} staff',
      'count': t.count,
      'quantity': t.quantity,
      'value': t.value,
      'unpaid': t.unpaid,
    },
    roll: const RollLayout(
      cols58: ['staff', 'value'],
      cols80: ['staff', 'count', 'value'],
      sub58: ['rollNote'],
      sub80: ['rollNote'],
      flex58: [1, 1],
      flex80: [18, 11, 16],
    ),
    emptyMessage: 'No services in this period.',
  );
}

/// One person's service, for the second table.
typedef StaffServiceExportRow = ({String staff, StaffServiceTotal service});

ExportTableSection<StaffServiceExportRow> staffServicesDetailSection({
  required List<StaffServicesRow> rows,
  required ExportFormatter f,
}) {
  final t = StaffServicesTotals.of(rows);
  return ExportTableSection<StaffServiceExportRow>(
    title: 'Services by Staff',
    rows: [
      for (final row in rows)
        for (final service in row.services) (staff: row.name, service: service),
    ],
    columns: [
      ExportColumn(
        id: 'staff',
        label: 'Staff',
        value: (r) => r.staff,
        width: 1.6,
      ),
      ExportColumn(
        id: 'service',
        label: 'Service',
        value: (r) => r.service.name,
        width: 1.8,
      ),
      ExportColumn(
        id: 'count',
        label: 'Services',
        format: ExportFormat.integer,
        value: (r) => r.service.count,
      ),
      ExportColumn(
        id: 'quantity',
        label: 'Quantity',
        format: ExportFormat.quantity,
        value: (r) => r.service.quantity,
        display: (r) => r.service.quantityLabel,
      ),
      ExportColumn(
        id: 'value',
        label: 'Value',
        format: ExportFormat.money,
        value: (r) => r.service.value,
        width: 1.3,
      ),
      ExportColumn(
        id: 'unpaid',
        label: 'Unpaid',
        format: ExportFormat.money,
        value: (r) => r.service.unpaid,
        width: 1.3,
      ),
      ExportColumn(
        id: 'rollNote',
        label: 'Details',
        value:
            (r) => _rollNote(
              f,
              '${r.staff}, ${r.service.quantityLabel}',
              r.service.unpaid,
            ),
        inPdf: false,
        inExcel: false,
      ),
    ],
    totals: {
      'count': t.count,
      'quantity': t.quantity,
      'value': t.value,
      'unpaid': t.unpaid,
    },
    roll: const RollLayout(
      cols58: ['service', 'value'],
      cols80: ['service', 'count', 'value'],
      sub58: ['rollNote'],
      sub80: ['rollNote'],
      flex58: [1, 1],
      flex80: [18, 11, 16],
    ),
    emptyMessage: 'No services in this period.',
  );
}

/// [rows]: every filtered, sorted row. [filterLabels]: the filters set,
/// as the screen's chips word them.
ReportExportSpec staffServicesExportSpec({
  required List<StaffServicesRow> rows,
  required String search,
  required Map<String, String> filterLabels,
  required StaffServicesSortField sortField,
  required bool ascending,
  required ReceiptsReportPeriod period,
  required String currency,
}) {
  final f = ExportFormatter(currency: currency);
  return ReportExportSpec(
    reportName: 'Services by Staff',
    fileSlug: 'services_by_staff',
    period: staffExportPeriod(period),
    filters: [
      if (search.trim().isNotEmpty) ExportFilter('Search', search.trim()),
      for (final filter in filterLabels.entries)
        ExportFilter(filter.key, filter.value),
    ],
    sortedBy:
        '${staffServicesSortLabels[sortField]} '
        '(${ascending ? 'ascending' : 'descending'})',
    notes: staffServicesNotes(period: period),
    sections: [
      staffServicesPeopleSection(rows: rows, f: f),
      staffServicesDetailSection(rows: rows, f: f),
    ],
  );
}
