import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:stockall/services/documents/document_line_groups.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart'
    show rollLogoBox;
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/printing/escpos_builder.dart';
import 'package:stockall/services/printing/pdf_escpos_raster.dart'
    show rasterImageBands;

// The roll (58mm/80mm) version of a SalesDocument as ESC/POS. It uses the
// same document as the A4 page, so the lines, totals and payments match:
// one payment line per channel, and payment/delivery receipts show the
// amount paid and the invoice or order balance.
//
// Layout:
//   [logo] SHOP NAME, contact lines, shop ID
//   ---- TITLE, No., title line ----
//   label: value lines
//   ---- item name / "qty x unit price" ... amount, notes ----
//        (ITEMS, then SERVICES, each headed, when there are both)
//   totals (Total in double height)
//   ---- Payments ----  ---- Notes ----
//   barcode, footer text, feed, cut

EscPosBuilder buildRollEscPos(
  SalesDocument doc,
  DocFormat fmt, {
  required PosPaper paper,
  List<Uint8List>? logo,
  bool cut = false,
  int feedLines = 4,
}) {
  final b = EscPosBuilder(paperDots: paper.dots);
  final shop = doc.shop;
  // The template's layout: centred, or everything on the left.
  final headerAlign =
      shop.layout == DocHeaderLayout.left ? EscAlign.left : EscAlign.center;

  // Header.
  if (logo != null && logo.isNotEmpty) b.raster(logo);
  if (shop.showName || logo == null || logo.isEmpty) {
    b.text(
      shop.name,
      align: headerAlign,
      bold: true,
      doubleHeight: true,
      doubleWidth:
          escPosSafe(shop.name).length <= b.charsPerLine(doubleWidth: true),
    );
  }
  for (final line in shop.contactLines) {
    b.text(line, align: headerAlign);
  }
  if (shop.reference != null) {
    b.text(shop.reference!, align: headerAlign, small: true);
  }

  b.divider();
  b.text(doc.title, align: EscAlign.center, bold: true);
  b.text('No. ${doc.number}', align: EscAlign.center);
  if (doc.titleLine != null) {
    b.text(doc.titleLine!, align: EscAlign.center, bold: true);
  }
  b.divider();

  // Information, without the number (it is under the title). The label
  // column is as wide as the longest label.
  final info = doc.info.skip(1).toList();
  if (info.isNotEmpty) {
    final labelWidth = min(
      b.charsPerLine() ~/ 2,
      info.map((f) => escPosSafe(f.label).length + 2).reduce(max),
    );
    for (final field in info) {
      b.columns([
        EscCol('${field.label}:', flex: labelWidth),
        EscCol(
          field.value,
          flex: b.charsPerLine() - labelWidth,
          bold: true,
        ),
      ]);
    }
  }
  b.divider();

  // Lines: the name, then "qty x unit price" and the amount.
  for (final group in docLineGroups(doc.lines, (l) => l.isService)) {
    if (group.heading != null) {
      b.text(group.heading!.toUpperCase(), bold: true);
    }
    for (final line in group.lines) {
      b.text(line.name, bold: true);
      final quantity = line.quantityText(fmt);
      _leftRight(
        b,
        line.unitPrice == null
            ? quantity
            : '$quantity x ${fmt.money(line.unitPrice!)}',
        fmt.money(line.amount),
      );
      final notes = [
        if (doc.type == DocType.order)
          'Delivered ${line.quantityText(fmt, line.delivered ?? 0)}, '
              'outstanding ${line.quantityText(fmt, line.outstanding ?? line.quantity)}',
        ...line.notes,
        if (line.discount > 0)
          line.discountRate != null
              ? 'Less ${fmt.rate(line.discountRate!)} discount: ${fmt.minus(line.discount)}'
              : 'Less discount: ${fmt.minus(line.discount)}',
      ];
      for (final note in notes) {
        b.text(note, small: true, indent: 2);
      }
    }
  }
  if (doc.lines.isEmpty) b.text('No items', align: EscAlign.center);
  b.divider();

  // Totals, as on the A4 page.
  for (final row in salesDocumentTotalRows(doc, fmt)) {
    _leftRight(
      b,
      row.label,
      row.value,
      bold: row.emphasize,
      doubleHeight: row.label == 'Total' || row.label == 'Amount paid',
    );
  }

  // Payments: one line per channel.
  if (doc.payments.isNotEmpty) {
    b.divider();
    b.text('Payments', bold: true);
    for (final payment in doc.payments) {
      _leftRight(
        b,
        payment.date == null
            ? payment.method
            : '${fmt.date(payment.date!)} ${payment.method}',
        fmt.money(payment.amount),
      );
    }
  }

  if (doc.notes != null) {
    b.divider();
    b.text('Notes', bold: true);
    b.text(doc.notes!);
  }

  if (doc.barcode != null) {
    b.divider();
    b.ean13(doc.barcode!);
  }
  // The template's closing remark, in capitals.
  final remark = doc.footerText?.trim();
  if (remark != null && remark.isNotEmpty) {
    b.text(remark.toUpperCase(), align: headerAlign, bold: true);
  }
  b.feed(feedLines);
  if (cut) b.cut();
  return b;
}

// [left] and [right] on one line: the right text keeps its full width
// (an amount never wraps) and the left wraps in what is left.
void _leftRight(
  EscPosBuilder b,
  String left,
  String right, {
  bool bold = false,
  bool doubleHeight = false,
}) {
  final cpl = b.charsPerLine();
  final rightWidth = min(escPosSafe(right).length, cpl ~/ 2);
  b.columns([
    EscCol(left, flex: cpl - rightWidth, bold: bold),
    EscCol(right, flex: rightWidth, align: EscAlign.right, bold: bold),
  ], doubleHeight: doubleHeight);
}

// The shop logo as raster bands for the paper width, in the template's
// logo size (rollLogoBox: medium is 200pt wide and 25pt (wide logos) or
// 75pt tall, as before templates), centred or on the left. Null when
// the bytes aren't an image.
List<Uint8List>? rollLogoBands(
  Uint8List? logo,
  PosPaper paper, {
  DocLogoSize size = DocLogoSize.medium,
  bool left = false,
}) {
  if (logo == null || logo.isEmpty) return null;
  img.Image? decoded;
  try {
    decoded = img.decodeImage(logo);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null || decoded.width == 0 || decoded.height == 0) {
    return null;
  }
  const pointsToDots = 203 / 72;
  final box = rollLogoBox(
    DocShop(
      name: '',
      logoIsWide: decoded.width > 2 * decoded.height,
      logoSize: size,
    ),
  );
  final boxWidth = min(paper.dots, (box.width * pointsToDots).round());
  final boxHeight = (box.height * pointsToDots).round();
  final scale = min(
    boxWidth / decoded.width,
    boxHeight / decoded.height,
  );
  final resized = img.copyResize(
    decoded,
    width: max(1, (decoded.width * scale).round()),
    height: max(1, (decoded.height * scale).round()),
    interpolation: img.Interpolation.average,
  );
  // Pad with white on the left to centre it; not every printer applies
  // ESC a alignment to raster images.
  final padding = left ? 0 : (paper.dots - resized.width) ~/ 2;
  final canvas = img.Image(
    width: padding + resized.width,
    height: resized.height,
    numChannels: 4,
  );
  img.fill(canvas, color: img.ColorRgba8(255, 255, 255, 255));
  img.compositeImage(canvas, resized, dstX: padding);
  return rasterImageBands(canvas);
}
