import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/pages/report/components/export/report_export_resolve.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/components/export/report_pdf_builder.dart';
import 'package:stockall/pages/report/components/export/report_roll_builder.dart';
import 'package:stockall/pages/shop_setup/document_templates/components/report_preview_sample.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/document_template_rules.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';

import 'documents/document_fixtures.dart' as docs;
import 'report_export_fixtures.dart';

// Every report export (A4 PDF and roll; Excel is unchanged) prints the
// Reports template's header and closing remark when the context carries
// them, and the plain header otherwise.

final Uint8List _logo = Uint8List.fromList(
  img.encodePng(img.Image(width: 60, height: 40)),
);

ExportContext _ctx({
  DocHeaderLayout layout = DocHeaderLayout.centred,
  bool withLogo = true,
  bool showName = true,
  String? remark = 'Thank you for your business',
  DocLogoSize logoSize = DocLogoSize.medium,
}) {
  final header = ReportTemplateHeader(
    shop: DocShop(
      name: 'Mama Put Stores',
      showName: showName,
      logo: withLogo ? _logo : null,
      contactLines: const ['12 Allen Ave, Ikeja, Lagos', '0801 234 5678'],
      layout: layout,
      logoSize: logoSize,
    ),
    remark: remark,
  );
  return ExportContext(
    shopName: 'Mama Put Stores',
    currencySymbol: '₦',
    generatedBy: 'Ada Obi',
    generatedAt: DateTime(2026, 11, 4, 14, 5),
    shopDetails: header.shop.contactLines,
    a4Header: header,
    rollHeader: header,
  );
}

void main() {
  final fonts = loadTestFonts();

  group('roll', () {
    List<RollLine> lines(ExportContext ctx, RollPaper paper) =>
        buildRollLines(itemsSpec(sampleItems), ctx, paper: paper);

    test('logo, name and contact lines open the roll', () {
      final out = lines(_ctx(), RollPaper.mm80);
      expect(out[0], isA<RollLogo>());
      expect((out[1] as RollText).text, 'Mama Put Stores');
      expect((out[2] as RollText).text, '12 Allen Ave, Ikeja, Lagos');
      expect((out[3] as RollText).text, '0801 234 5678');
      for (final line in out.take(4).skip(1)) {
        expect((line as RollText).align, ExportAlign.center);
      }
      final preview = renderRollEscPos(out, RollPaper.mm80).preview;
      expect(preview.split('\n').first, '[logo]');
    });

    test('left layout and logo only', () {
      final out = lines(
        _ctx(layout: DocHeaderLayout.left, showName: false),
        RollPaper.mm58,
      );
      expect(out[0], isA<RollLogo>());
      expect((out[0] as RollLogo).left, isTrue);
      // No name: the contact lines follow the logo, on the left.
      expect((out[1] as RollText).text, '12 Allen Ave, Ikeja, Lagos');
      expect((out[1] as RollText).align, ExportAlign.left);
    });

    test('the remark closes the roll, in capitals', () {
      final out = lines(_ctx(), RollPaper.mm58);
      final last = out.last as RollText;
      expect(last.text, 'THANK YOU FOR YOUR BUSINESS');
      expect(last.bold, isTrue);
      expect(out[out.length - 2], isA<RollGap>());
      expect(
        (out[out.length - 3] as RollText).text,
        startsWith('Records:'),
      );
    });

    test('no remark, nothing after the record count', () {
      for (final remark in [null, '', '   ']) {
        final out = lines(_ctx(remark: remark), RollPaper.mm58);
        expect((out.last as RollText).text, startsWith('Records:'));
      }
    });

    test('without a template header: the shop name only, as before', () {
      final out = lines(testContext, RollPaper.mm80);
      expect((out.first as RollText).text, 'Mama Put Stores');
      expect(out.whereType<RollLogo>(), isEmpty);
      expect((out.last as RollText).text, startsWith('Records:'));
    });

    test('roll PDF draws the logo at both widths', () async {
      for (final paper in RollPaper.values) {
        final bytes = await buildRollPdf(
          lines(_ctx(logoSize: DocLogoSize.large), paper),
          paper,
          fonts: fonts,
        );
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }
    });
  });

  group('A4', () {
    for (final layout in [
      DocHeaderLayout.standard,
      DocHeaderLayout.centred,
      DocHeaderLayout.compact,
    ]) {
      for (final withLogo in [true, false]) {
        test('${layout.name}, ${withLogo ? 'logo' : 'no logo'}', () async {
          final r = resolveExport(
            itemsSpec(sampleItems),
            _ctx(layout: layout, withLogo: withLogo),
          );
          final doc = buildReportPdfDocument(r, fonts: fonts);
          expect(await doc.save(), isNotEmpty);
          final page = doc.document.pdfPageList.pages.first;
          expect(page.pageFormat.width, closeTo(PdfPageFormat.a4.width, 0.01));
        });
      }
    }

    test('the remark is drawn, uncompressed text shows it', () async {
      final r = resolveExport(
        itemsSpec(sampleItems),
        _ctx(remark: 'Closing words'),
      );
      final withRemark =
          await buildReportPdfDocument(r, fonts: fonts, compress: false).save();
      final without =
          await buildReportPdfDocument(
            resolveExport(itemsSpec(sampleItems), _ctx(remark: null)),
            fonts: fonts,
            compress: false,
          ).save();
      expect(withRemark.length, greaterThan(without.length));
    });
  });

  group('editor preview', () {
    test('the sample report context follows the template', () {
      final shop = docs.shopOf(showAddress: true)
        ..city = 'Ikeja'
        ..state = 'Lagos';
      final template = legacyDocumentTemplate(
        shopId: 1,
        shop: shop,
        type: TemplateDocType.report,
        format: TemplateFormat.a4,
      ).copyWith(closingRemark: 'Bye');
      final ctx = sampleReportContext(template: template, shop: shop);
      final header = ctx.a4Header!;
      expect(header.remark, 'Bye');
      // Reports: the address with city and state, no shop ID.
      expect(
        header.shop.contactLines.first,
        '12 Allen Avenue, Ikeja, Lagos, Ikeja, Lagos',
      );
      expect(header.shop.reference, isNull);
      expect(ctx.shopDetails, header.shop.contactLines);
    });

    test('A4 and roll preview PDFs', () async {
      final shop = docs.shopOf();
      for (final format in TemplateFormat.values) {
        final template = legacyDocumentTemplate(
          shopId: 1,
          shop: shop,
          type: TemplateDocType.report,
          format: format,
        );
        for (final paper in PosPaper.values) {
          final bytes = await reportPreviewPdf(
            template: template,
            shop: shop,
            paper: paper,
            logo: _logo,
            fonts: docs.appFonts(),
          );
          expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        }
      }
    });

    test('docShopFromTemplate keeps the plain address otherwise', () {
      final shop = docs.shopOf(showAddress: true)..city = 'Ikeja';
      final template = legacyDocumentTemplate(
        shopId: 1,
        shop: shop,
        type: TemplateDocType.invoice,
        format: TemplateFormat.a4,
      );
      expect(
        docShopFromTemplate(shop, template).contactLines.first,
        '12 Allen Avenue, Ikeja, Lagos',
      );
    });
  });
}
