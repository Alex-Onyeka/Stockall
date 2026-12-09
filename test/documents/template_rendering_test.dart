import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/document_template_rules.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/documents/template_preview_samples.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';

import 'document_fixtures.dart';

// Phase 2 of document templates: the template -> header mapping, the A4
// header layouts and logo sizes, the roll header, and the editor's
// preview PDF for every document type and format.

final Uint8List _logo = Uint8List.fromList(
  img.encodePng(img.Image(width: 60, height: 40)),
);

DocumentTemplate _template({
  TemplateDocType type = TemplateDocType.invoice,
  TemplateFormat format = TemplateFormat.a4,
}) {
  final shop = shopOf(showPhone: true, showAddress: true);
  return legacyDocumentTemplate(
    shopId: 7,
    shop: shop,
    type: type,
    format: format,
  );
}

void main() {
  final shop =
      shopOf(showPhone: true, showAddress: true)
        ..faceBookHandle = 'mamaput'
        ..instaHandle = 'mamaput.ng';

  group('docShopFromTemplate', () {
    test('contact lines follow the template, in a fixed order', () {
      final t = _template().copyWith(
        showAddress: true,
        showPhone: true,
        showEmail: true,
        showFacebook: true,
        showInstagram: true,
      );
      final docShop = docShopFromTemplate(shop, t, reference: '00007');
      expect(docShop.contactLines, [
        '12 Allen Avenue, Ikeja, Lagos',
        '0803 123 4567',
        'hello@mamaput.ng',
        'Facebook: mamaput',
        'Instagram: mamaput.ng',
      ]);
      expect(docShop.reference, 'Shop ID: 00007');

      final none = docShopFromTemplate(
        shop,
        t.copyWith(
          showAddress: false,
          showPhone: false,
          showEmail: false,
          showFacebook: false,
          showInstagram: false,
        ),
      );
      expect(none.contactLines, isEmpty);
    });

    test('details the shop has not set are left out', () {
      final bare =
          shopOf(email: null, phone: null, address: '  ')
            ..faceBookHandle = null;
      final t = _template().copyWith(
        showAddress: true,
        showPhone: true,
        showEmail: true,
        showFacebook: true,
      );
      expect(docShopFromTemplate(bare, t).contactLines, isEmpty);
    });

    test('the logo only when shown and there is one; name stands in', () {
      final logoOnly = _template().copyWith(showLogo: true, showName: false);
      final withLogo = docShopFromTemplate(shop, logoOnly, logo: _logo);
      expect(withLogo.logo, _logo);
      expect(withLogo.printsName, isFalse);

      final noLogoYet = docShopFromTemplate(shop, logoOnly);
      expect(noLogoYet.logo, isNull);
      expect(noLogoYet.printsName, isTrue);

      final nameOnly = docShopFromTemplate(
        shop,
        _template().copyWith(showLogo: false, showName: true),
        logo: _logo,
      );
      expect(nameOnly.logo, isNull);
      expect(nameOnly.printsName, isTrue);
    });

    test('layout and logo size carry over', () {
      final t = _template().copyWith(layout: 'compact', logoSize: 'large');
      final docShop = docShopFromTemplate(shop, t);
      expect(docShop.layout, DocHeaderLayout.compact);
      expect(docShop.logoSize, DocLogoSize.large);
    });
  });

  group('logo sizes', () {
    test('medium is the size documents had before templates', () {
      const tall = DocShop(name: 'Shop');
      const wide = DocShop(name: 'Shop', logoIsWide: true);
      expect(docLogoBox(tall), (width: 200.0, height: 64.0));
      expect(docLogoBox(wide), (width: 200.0, height: 40.0));
      expect(rollLogoBox(tall), (width: 200.0, height: 75.0));
      expect(rollLogoBox(wide), (width: 200.0, height: 25.0));
    });

    test('small < medium < large', () {
      for (final wide in [false, true]) {
        final boxes = [
          for (final size in DocLogoSize.values)
            docLogoBox(DocShop(name: 'S', logoIsWide: wide, logoSize: size)),
        ];
        final rolls = [
          for (final size in DocLogoSize.values)
            rollLogoBox(DocShop(name: 'S', logoIsWide: wide, logoSize: size)),
        ];
        for (final list in [boxes, rolls]) {
          expect(list[0].height < list[1].height, isTrue);
          expect(list[1].height < list[2].height, isTrue);
          expect(list[0].width < list[1].width, isTrue);
          expect(list[1].width < list[2].width, isTrue);
        }
      }
    });
  });

  group('A4 header', () {
    final fonts = appFonts();

    for (final layout in [
      DocHeaderLayout.standard,
      DocHeaderLayout.centred,
      DocHeaderLayout.compact,
    ]) {
      for (final size in DocLogoSize.values) {
        for (final withLogo in [true, false]) {
          test('${layout.name}, ${size.name}, '
              '${withLogo ? 'logo' : 'no logo'}: one A4 page', () async {
            final docShop = DocShop(
              name: 'Mama Put Supermarket',
              showName: false,
              logo: withLogo ? _logo : null,
              contactLines: const ['12 Allen Avenue', '0803 123 4567'],
              reference: 'Shop ID: 00007',
              layout: layout,
              logoSize: size,
            );
            final document = buildA4LayoutDocument(
              DocLayout(
                title: 'INVOICE',
                sections: [
                  DocHeaderSection(docShop),
                  const DocTitleSection('INVOICE'),
                  const DocRemarkSection('No refund, please'),
                ],
                footer: const DocFooter(left: 'Invoice No. 1'),
              ),
              fonts: fonts,
            );
            final bytes = await document.save();
            expect(bytes, isNotEmpty);
            final pages = document.document.pdfPageList.pages;
            expect(pages, hasLength(1));
            expect(pages.single.pageFormat, PdfPageFormat.a4);
          });
        }
      }
    }
  });

  group('roll header', () {
    test('logo, name, contacts and reference; remark in capitals', () async {
      final fonts = appFonts();
      for (final layout in [DocHeaderLayout.centred, DocHeaderLayout.left]) {
        final docShop = DocShop(
          name: 'Mama Put Supermarket',
          logo: _logo,
          contactLines: const ['0803 123 4567'],
          reference: 'Shop ID: 00007',
          layout: layout,
        );
        final document = pw.Document(theme: fonts.theme);
        document.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.roll80,
            build:
                (context) => pw.Column(
                  children: [
                    rollPdfHeader(
                      docShop,
                      regular: fonts.regular,
                      bold: fonts.bold,
                      narrow: false,
                    ),
                    rollPdfRemark(
                      'Thank you',
                      docShop,
                      bold: fonts.bold,
                      narrow: false,
                    ),
                  ],
                ),
          ),
        );
        expect(await document.save(), isNotEmpty);
      }
    });

    test('no remark draws nothing', () {
      const docShop = DocShop(name: 'S');
      final fonts = appFonts();
      for (final remark in [null, '', '   ']) {
        expect(
          rollPdfRemark(remark, docShop, bold: fonts.bold, narrow: true),
          isA<pw.SizedBox>(),
        );
      }
    });
  });

  group('preview', () {
    final fonts = appFonts();

    test('A4 sample ends with the remark section', () {
      final docShop = docShopFromTemplate(shop, _template());
      final fmt = DocFormat(currency: '₦');
      for (final type in TemplateDocType.values) {
        final layout = sampleA4Layout(type, docShop, fmt, remark: 'Bye now');
        expect(layout.sections.first, isA<DocHeaderSection>(), reason: type.name);
        final last = layout.sections.last;
        expect(last, isA<DocRemarkSection>(), reason: type.name);
        expect((last as DocRemarkSection).text, 'Bye now');
        // The remark is drawn once, not in the page footer as well.
        expect(layout.footer.message, isNull, reason: type.name);
      }
    });

    test('no remark, no remark section', () {
      final docShop = docShopFromTemplate(shop, _template());
      final fmt = DocFormat(currency: '₦');
      for (final remark in [null, '  ']) {
        final layout = sampleA4Layout(
          TemplateDocType.receipt,
          docShop,
          fmt,
          remark: remark,
        );
        expect(layout.sectionsOf<DocRemarkSection>(), isEmpty);
      }
    });

    for (final format in TemplateFormat.values) {
      for (final type in TemplateDocType.values) {
        test('${type.name} ${format.name} preview PDF', () async {
          final t = _template(type: type, format: format).copyWith(
            closingRemark: 'Thank you for shopping with us',
          );
          for (final paper in PosPaper.values) {
            final bytes = await templatePreviewPdf(
              template: t,
              shop: shop,
              paper: paper,
              logo: _logo,
              reference: '00007',
              fonts: fonts,
            );
            expect(bytes.length, greaterThan(1000));
            expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
          }
        });
      }
    }
  });
}
