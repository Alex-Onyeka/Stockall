import 'package:intl/intl.dart';
import 'package:stockall/pages/report/business_sessions_report/class/session_report_logic.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';

ReportExportSpec sessionReportExportSpec({
  required List<SessionReportRow> rows,
  required List<SessionGroupRow> groups,
  required SessionGroupBy groupBy,
  required String periodLabel,
  DateTime? startDate,
  DateTime? endDate,
}) {
  final totals = SessionReportBuilder.computeTotals(rows);

  final summaryTable = ExportTableSection<({String label, String value})>(
    title: 'Summary',
    rows: [
      (label: 'Total Sessions', value: '${totals.sessionsCount}'),
      (label: 'Open / Closed', value: '${totals.openCount} / ${totals.closedCount}'),
      (label: 'Sales Count', value: '${totals.salesCount}'),
      (label: 'Sales Revenue', value: totals.salesRevenue.toStringAsFixed(2)),
      (label: 'Expenses', value: totals.expensesTotal.toStringAsFixed(2)),
      (label: 'Net Cash Flow', value: totals.netCashFlow.toStringAsFixed(2)),
      (
        label: 'Avg Duration',
        value: SessionReportBuilder.formatDuration(totals.avgDuration),
      ),
      (label: 'Total Records', value: '${totals.totalRecordsCount}'),
    ],
    columns: [
      ExportColumn(id: 'metric', label: 'Metric', value: (r) => r.label, width: 1.5),
      ExportColumn(id: 'value', label: 'Value', value: (r) => r.value, width: 1.5),
    ],
    roll: const RollLayout(
      cols58: ['metric', 'value'],
      cols80: ['metric', 'value'],
      flex58: [1, 1],
      flex80: [1, 1],
    ),
    emptyMessage: 'No summary available.',
  );

  if (groupBy != SessionGroupBy.off && groups.isNotEmpty) {
    return ReportExportSpec(
      reportName: 'Business Sessions Report (Grouped by ${groupBy.label})',
      fileSlug: 'business_sessions_grouped',
      period: ExportPeriod(label: periodLabel, start: startDate, end: endDate),
      gate: ReportPrintGate.salesReport,
      sections: [
        summaryTable,
        ExportTableSection<SessionGroupRow>(
          title: 'Grouped by ${groupBy.label}',
          rows: groups,
          columns: [
            ExportColumn<SessionGroupRow>(
              id: 'name',
              label: groupBy.label,
              value: (g) => g.name,
              width: 2,
            ),
            ExportColumn<SessionGroupRow>(
              id: 'sessions',
              label: 'Sessions',
              format: ExportFormat.integer,
              value: (g) => g.sessionsCount,
            ),
            ExportColumn<SessionGroupRow>(
              id: 'salesCount',
              label: 'Sales',
              format: ExportFormat.integer,
              value: (g) => g.salesCount,
            ),
            ExportColumn<SessionGroupRow>(
              id: 'revenue',
              label: 'Sales Revenue',
              format: ExportFormat.money,
              value: (g) => g.salesRevenue,
              width: 1.4,
            ),
            ExportColumn<SessionGroupRow>(
              id: 'expenses',
              label: 'Expenses',
              format: ExportFormat.money,
              value: (g) => g.expensesTotal,
              width: 1.2,
            ),
            ExportColumn<SessionGroupRow>(
              id: 'net',
              label: 'Net Cash',
              format: ExportFormat.money,
              value: (g) => g.netCashFlow,
              width: 1.3,
            ),
            ExportColumn<SessionGroupRow>(
              id: 'records',
              label: 'Records',
              format: ExportFormat.integer,
              value: (g) => g.totalRecordsCount,
            ),
          ],
          roll: const RollLayout(
            cols58: ['name', 'revenue'],
            cols80: ['name', 'sessions', 'revenue'],
            flex58: [2, 1],
            flex80: [2, 1, 1],
          ),
          emptyMessage: 'No grouped sessions.',
        ),
      ],
    );
  }

  return ReportExportSpec(
    reportName: 'Business Sessions Report',
    fileSlug: 'business_sessions_report',
    period: ExportPeriod(label: periodLabel, start: startDate, end: endDate),
    gate: ReportPrintGate.salesReport,
    sections: [
      summaryTable,
      ExportTableSection<SessionReportRow>(
        title: 'Business Sessions',
        rows: rows,
        columns: [
          ExportColumn<SessionReportRow>(
            id: 'dept',
            label: 'Department / Scope',
            value: (r) => r.scopeLabel,
            width: 1.6,
          ),
          ExportColumn<SessionReportRow>(
            id: 'status',
            label: 'Status',
            value: (r) => r.statusLabel,
          ),
          ExportColumn<SessionReportRow>(
            id: 'openedAt',
            label: 'Opened At',
            format: ExportFormat.dateTime,
            value: (r) => r.session.openedAt.toLocal(),
            width: 1.5,
          ),
          ExportColumn<SessionReportRow>(
            id: 'closedAt',
            label: 'Closed At',
            format: ExportFormat.dateTime,
            value: (r) => r.session.closedAt?.toLocal(),
            display:
                (r) =>
                    r.isOpen
                        ? 'Active'
                        : DateFormat('MMM d, y h:mm a').format(
                          r.session.closedAt!.toLocal(),
                        ),
            width: 1.5,
          ),
          ExportColumn<SessionReportRow>(
            id: 'duration',
            label: 'Duration',
            value: (r) => r.durationLabel,
          ),
          ExportColumn<SessionReportRow>(
            id: 'openedBy',
            label: 'Opened By',
            value: (r) => r.openedByLabel,
            width: 1.2,
          ),
          ExportColumn<SessionReportRow>(
            id: 'closedBy',
            label: 'Closed By',
            value: (r) => r.closedByLabel,
            width: 1.2,
          ),
          ExportColumn<SessionReportRow>(
            id: 'salesCount',
            label: 'Sales',
            format: ExportFormat.integer,
            value: (r) => r.receipts.length,
          ),
          ExportColumn<SessionReportRow>(
            id: 'revenue',
            label: 'Sales Revenue',
            format: ExportFormat.money,
            value: (r) => r.salesRevenue,
            width: 1.4,
          ),
          ExportColumn<SessionReportRow>(
            id: 'expenses',
            label: 'Expenses',
            format: ExportFormat.money,
            value: (r) => r.expensesTotal,
            width: 1.2,
          ),
          ExportColumn<SessionReportRow>(
            id: 'net',
            label: 'Net Cash',
            format: ExportFormat.money,
            value: (r) => r.netCashFlow,
            width: 1.3,
          ),
          ExportColumn<SessionReportRow>(
            id: 'records',
            label: 'Records',
            format: ExportFormat.integer,
            value: (r) => r.totalRecordsCount,
          ),
        ],
        roll: const RollLayout(
          cols58: ['dept', 'revenue'],
          cols80: ['dept', 'status', 'revenue'],
          flex58: [2, 1],
          flex80: [2, 1, 1],
        ),
        emptyMessage: 'No business sessions in this period.',
      ),
    ],
  );
}
