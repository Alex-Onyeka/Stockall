import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/pages/report/components/export/report_excel_builder.dart';
import 'package:stockall/pages/report/components/export/report_export_resolve.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/components/export/report_pdf_builder.dart';
import 'package:stockall/pages/report/components/export/report_roll_builder.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_export_spec.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_logic.dart';

import '../report_export_fixtures.dart' show loadTestFonts;
import '../item_history_export_fixtures.dart' show testCtx;
import '../staff_report_fixtures.dart' show allTime, testInvoice;
import 'staff_services_fixtures.dart';

// The Services by Staff export: the people, then each one's services,
// with the totals on screen.

void main() {
  final rows = StaffServices.rows(
    linesOf(
      receipts: [
        receipt('r1', [
          done('Braids', value: 8000, quantity: 2),
          done('Massage', value: 1250000, quantity: 1.5, unit: 'Hour'),
          done('Braids', staff: null, value: 500),
        ]),
      ],
      invoices: [
        testInvoice(
          uuid: 'i1',
          total: 4000,
          items: [done('Braids', staff: chi, value: 4000)],
        ),
      ],
    ),
  );

  ReportExportSpec spec({
    List<StaffServicesRow>? of,
    ReceiptsReportPeriod period = allTime,
    String search = '',
    Map<String, String> filters = const {},
  }) => staffServicesExportSpec(
    rows: of ?? rows,
    search: search,
    filterLabels: filters,
    sortField: StaffServicesSortField.name,
    ascending: true,
    period: period,
    currency: '₦',
  );

  List<List<String>> cells(ResolvedTable t, List<String> ids) => [
    for (final r in t.rows) [for (final id in ids) r[t.indexOf(id)].text],
  ];
  Map<String, Object?> totals(ResolvedTable t, List<String> ids) => {
    for (final id in ids) id: t.totals![t.indexOf(id)].raw,
  };

  test('people, then their services, with the same totals', () {
    final tables = resolveExport(spec(), testCtx).tables.toList();
    expect(tables.map((t) => t.title), ['Staff', 'Services by Staff']);
    expect(cells(tables.first, ['staff', 'count', 'quantity', 'value', 'unpaid']), [
      ['Ada Obi', '2', '3.5', '₦1,258,000.00', '₦0.00'],
      ['Chi', '1', '1', '₦4,000.00', '₦4,000.00'],
      ['Unassigned', '1', '1', '₦500.00', '₦0.00'],
    ]);
    expect(cells(tables.last, ['staff', 'service', 'quantity', 'value']), [
      ['Ada Obi', 'Massage', '1.5 Hours', '₦1,250,000.00'],
      ['Ada Obi', 'Braids', '2 Sessions', '₦8,000.00'],
      ['Chi', 'Braids', '1 Session', '₦4,000.00'],
      ['Unassigned', 'Braids', '1 Session', '₦500.00'],
    ]);
    final screen = StaffServicesTotals.of(rows);
    for (final t in tables) {
      expect(totals(t, ['count', 'quantity', 'value', 'unpaid']), {
        'count': screen.count,
        'quantity': screen.quantity,
        'value': screen.value,
        'unpaid': screen.unpaid,
      });
    }
  });

  test('filters, period, sort and notes', () {
    final s = spec(
      period: ReceiptsReportPeriod.day(DateTime(2026, 10, 17)),
      search: ' bra ',
      filters: {'Staff': 'Ada Obi', 'Status': 'Completed'},
    );
    expect(s.filters.map((f) => '${f.label}: ${f.value}'), [
      'Search: bra',
      'Staff: Ada Obi',
      'Status: Completed',
    ]);
    expect(s.sortedBy, 'Staff (ascending)');
    expect(s.notes.single, contains('Cancelled and No Show are left out'));
    expect(spec().notes.last, contains('All time covers'));
  });

  test('the roll: short columns, and what is owed underneath', () {
    for (final paper in RollPaper.values) {
      final text =
          renderRollEscPos(
            buildRollLines(spec(), testCtx, paper: paper),
            paper,
          ).preview;
      expect(text, contains('Ada Obi'));
      expect(text, contains('N1,258,000.00'));
      expect(text, contains('1 service, Unpaid N4,000.00'));
      expect(text, contains('Ada Obi, 1.5 Hours'));
      expect(text, isNot(contains('Unpaid N0.00')));
    }
  });

  test('every document builds, with rows or empty', () async {
    for (final s in [spec(), spec(of: const [])]) {
      final pdf = await buildReportPdf(
        resolveExport(s, testCtx),
        fonts: loadTestFonts(),
      );
      expect(pdf.take(4), '%PDF'.codeUnits);
      expect(buildReportWorkbook(resolveWorkbook(s, testCtx)), isNotEmpty);
    }
  });
}
