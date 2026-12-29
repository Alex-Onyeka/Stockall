import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:stockall/services/documents/docket_document.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';

import 'document_fixtures.dart';

// The Sales page docket on A4 (docketA4Layout): a bill with the Dockets
// template's header, totals and remark, or a kitchen ticket with only
// the department and ticket details. And how the print buttons pick A4
// or the roll.

const _shop = DocShop(
  name: 'Mama Put',
  contactLines: ['0803 123 4567'],
  reference: 'Shop ID: 00007',
);

final _info = DocketInfo(
  department: 'Main Bar',
  staff: 'Tunde',
  waiter: 'Ngozi',
  table: 'TABLE 4',
  ticketNo: '3F2A1',
  date: DateTime(2026, 12, 4, 14, 35),
);

const _lines = [
  DocketLine(name: 'Jollof rice', quantity: 2, amount: 7000),
  DocketLine(name: 'Chapman', quantity: 3, amount: 4500),
];

DocLayout _docket({required bool withTotals, String? remark}) =>
    docketA4Layout(
      withTotals: withTotals,
      shop: _shop,
      info: _info,
      lines: _lines,
      fmt: naira,
      totals: [DocTotalRow('Total', naira.money(11500), emphasize: true)],
      remark: remark,
    );

void main() {
  test('a bill: header, details, amounts, totals, remark last', () {
    final layout = _docket(withTotals: true, remark: ' Thank you ');
    expect(layout.sections.first, isA<DocHeaderSection>());
    expect(
      layout.sectionsOf<DocTitleSection>().single.title,
      docketDocumentTitle,
    );
    final fields = layout.sectionsOf<DocInfoBoxSection>().single.fields;
    expect(fields.map((f) => f.label), [
      'Department',
      'Staff',
      'Waiter',
      'Table',
      'Ticket No.',
      'Date',
    ]);
    final table = layout.sectionsOf<DocTableSection>().single;
    expect(table.columns.map((c) => c.title), ['#', 'Item', 'Qty', 'Amount']);
    expect(table.rows.first.cells, ['1', 'Jollof rice', '2', '₦7,000.00']);
    expect(layout.sectionsOf<DocTotalsSection>(), hasLength(1));
    expect(layout.sections.last, isA<DocRemarkSection>());
    expect((layout.sections.last as DocRemarkSection).text, 'Thank you');
  });

  test('a kitchen ticket: department and ticket details only', () {
    final layout = _docket(withTotals: false, remark: 'Thank you');
    expect(layout.sectionsOf<DocHeaderSection>(), isEmpty);
    expect(layout.sectionsOf<DocRemarkSection>(), isEmpty);
    expect(layout.sectionsOf<DocTotalsSection>(), isEmpty);
    final fields = layout.sectionsOf<DocInfoBoxSection>().single.fields;
    expect(fields.map((f) => f.label), [
      'Department',
      'Waiter',
      'Ticket No.',
      'Date',
    ]);
    final table = layout.sectionsOf<DocTableSection>().single;
    expect(table.columns.map((c) => c.title), ['#', 'Item', 'Qty']);
    expect(table.rows.last.cells, ['2', 'Chapman', '3']);
  });

  test('no remark when the template has none', () {
    for (final remark in [null, '', '  ']) {
      expect(
        _docket(withTotals: true, remark: remark)
            .sectionsOf<DocRemarkSection>(),
        isEmpty,
      );
    }
  });

  test('draws one A4 page', () async {
    for (final withTotals in [true, false]) {
      final document = buildA4LayoutDocument(
        _docket(withTotals: withTotals, remark: 'Thank you'),
        fonts: appFonts(),
      );
      expect(await document.save(), isNotEmpty);
      final pages = document.document.pdfPageList.pages;
      expect(pages, hasLength(1));
      expect(pages.single.pageFormat, PdfPageFormat.a4);
    }
  });

  test('print picks A4 or roll from Printer Settings; the file is A4', () {
    final source = File(
      'lib/constants/sales_docket_print_download.dart',
    ).readAsStringSync();
    final code = source
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');
    expect(code, contains('AppPrinterService.loadSettings()'));
    expect(code, contains('AppPrintDocumentType.a4'));
    expect(code, contains('paper: settings.paper'));
    // The paper no longer comes from the shop's print type, nor the
    // remark from a fixed line.
    expect(code, isNot(contains('printType')));
    expect(code, isNot(contains("'Thank you for shopping with us'")));
    // Printer Settings' docket: built once, for the web print.
    expect('_buildDocketPdf('.allMatches(code).length, 2);
    // The file web saves with it is always the A4 docket.
    expect(
      code,
      matches(
        RegExp(r'saveA4Download\(\s*buildA4:\s*\(\) => _buildPdfA4Docket\('),
      ),
    );
  });
}
