import 'package:pdf/widgets.dart' as pw;
import 'package:stockall/services/documents/document_sections.dart';

// The shop header and closing remark of a 58mm/80mm roll PDF, as the
// document template sets them. The roll PDFs (web and "Use system
// print"), the docket and the template preview all draw them here, in
// the same order as the ESC/POS roll: logo, name, contact lines, shop
// reference.

// The logo's box on the roll for the template's logo size. Medium is
// the size the roll had before templates (200pt wide; 25pt tall when
// the logo is more than 2:1, 75pt otherwise). The page width caps it.
({double width, double height}) rollLogoBox(DocShop shop) {
  switch (shop.logoSize) {
    case DocLogoSize.small:
      return (width: 120, height: shop.logoIsWide ? 18 : 50);
    case DocLogoSize.medium:
      return (width: 200, height: shop.logoIsWide ? 25 : 75);
    case DocLogoSize.large:
      return (width: 230, height: shop.logoIsWide ? 36 : 100);
  }
}

bool _left(DocShop shop) => shop.layout == DocHeaderLayout.left;

pw.CrossAxisAlignment _cross(DocShop shop) =>
    _left(shop) ? pw.CrossAxisAlignment.start : pw.CrossAxisAlignment.center;

pw.TextAlign _align(DocShop shop) =>
    _left(shop) ? pw.TextAlign.left : pw.TextAlign.center;

// narrow: 58mm paper (smaller text, as the roll PDFs had).
pw.Widget rollPdfHeader(
  DocShop shop, {
  required pw.Font regular,
  required pw.Font bold,
  required bool narrow,
}) {
  final headingSize = narrow ? 11.0 : 13.0;
  final textSize = narrow ? 7.0 : 9.0;
  final smallSize = narrow ? 6.0 : 7.5;
  final box = rollLogoBox(shop);
  final align = _align(shop);
  // Full width, so the left layout sits on the left of the paper.
  return pw.Container(
    width: double.infinity,
    child: pw.Column(
      crossAxisAlignment: _cross(shop),
      children: [
        if (shop.logo != null)
          pw.Container(
            height: box.height,
            width: box.width,
            alignment:
                _left(shop) ? pw.Alignment.centerLeft : pw.Alignment.center,
            child: pw.Image(
              pw.MemoryImage(shop.logo!),
              fit: pw.BoxFit.contain,
              alignment:
                  _left(shop) ? pw.Alignment.centerLeft : pw.Alignment.center,
            ),
          ),
        if (shop.printsName) ...[
          if (shop.logo != null) pw.SizedBox(height: 2),
          pw.Text(
            shop.name,
            textAlign: align,
            style: pw.TextStyle(font: bold, fontSize: headingSize),
          ),
        ],
        for (final line in shop.contactLines) ...[
          pw.SizedBox(height: 1),
          pw.Text(
            line,
            textAlign: align,
            style: pw.TextStyle(font: regular, fontSize: textSize),
          ),
        ],
        if (shop.reference != null) ...[
          pw.SizedBox(height: 1),
          pw.Text(
            shop.reference!,
            textAlign: align,
            style: pw.TextStyle(font: regular, fontSize: smallSize),
          ),
        ],
      ],
    ),
  );
}

// The closing remark in capitals, as the roll has always printed it.
// Nothing when there is no remark.
pw.Widget rollPdfRemark(
  String? remark,
  DocShop shop, {
  required pw.Font bold,
  required bool narrow,
}) {
  final text = remark?.trim();
  if (text == null || text.isEmpty) return pw.SizedBox();
  return pw.Container(
    width: double.infinity,
    child: pw.Text(
      text.toUpperCase(),
      textAlign: _align(shop),
      style: pw.TextStyle(font: bold, fontSize: narrow ? 8.0 : 10.0),
    ),
  );
}

// "ITEMS" or "SERVICES" above a group of lines, when a document has
// both (docLineGroups).
pw.Widget rollPdfLineHeading(
  String heading, {
  required pw.Font bold,
  required double fontSize,
}) {
  return pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.only(top: 3, bottom: 1),
    child: pw.Text(
      heading.toUpperCase(),
      style: pw.TextStyle(font: bold, fontSize: fontSize),
    ),
  );
}
