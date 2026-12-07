import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';

// The 58mm/80mm roll PDF of a booking payment or refund receipt, used
// when the roll is printed through the system print dialog (web, or after
// a POS printer fails). The hand-built sales roll in functions.dart has
// no booking or refund rows, so these are drawn from the shared
// SalesDocument instead: the same title line, information, line and
// totals rows as the A4 PDF and the ESC/POS roll. The header and the
// closing remark are the Booking roll template's (doc.shop and
// doc.footerText), drawn by the shared roll header.
// printerType: 1 = 58mm, otherwise 80mm.
Future<Uint8List> buildBookingRollPdf(
  SalesDocument doc,
  DocFormat fmt, {
  required int printerType,
  DocFonts? fonts,
}) async {
  final docFonts = fonts ?? await DocFonts.load();
  final narrow = printerType == 1;
  final size = narrow ? 7.0 : 9.0;

  pw.Widget text(
    String value, {
    bool bold = false,
    double? fontSize,
    pw.TextAlign align = pw.TextAlign.left,
  }) => pw.Text(
    value,
    textAlign: align,
    style: pw.TextStyle(
      fontSize: fontSize ?? size,
      font: bold ? docFonts.bold : docFonts.regular,
    ),
  );

  pw.Widget row(String left, String right, {bool bold = false}) => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Expanded(child: text(left, bold: bold)),
      pw.SizedBox(width: 4),
      text(right, bold: bold, align: pw.TextAlign.right),
    ],
  );

  pw.Widget divider() => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 3),
    child: pw.Divider(height: 1, thickness: 0.5, color: PdfColors.grey600),
  );

  final shop = doc.shop;
  final pdf = pw.Document(theme: docFonts.theme);
  pdf.addPage(
    pw.Page(
      pageTheme: docPageTheme(
        pageFormat: narrow ? PdfPageFormat.roll57 : PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.fromLTRB(4, 5, 4, 10),
        theme: docFonts.theme,
      ),
      build:
          (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // The Booking roll template's header: logo, name, contact
              // lines and shop ID, in its layout and logo size.
              rollPdfHeader(
                shop,
                regular: docFonts.regular,
                bold: docFonts.bold,
                narrow: narrow,
              ),
              divider(),
              text(doc.title, bold: true, fontSize: size + 2, align: pw.TextAlign.center),
              if (doc.titleLine != null)
                text(doc.titleLine!, bold: true, align: pw.TextAlign.center),
              divider(),
              for (final field in doc.info) row('${field.label}:', field.value),
              divider(),
              for (final line in doc.lines) ...[
                text(line.name, bold: true),
                for (final note in line.notes) text(note),
                row(
                  '${fmt.number(line.quantity)} ${line.unit}',
                  fmt.money(line.amount),
                ),
              ],
              divider(),
              for (final total in salesDocumentTotalRows(doc, fmt))
                row(total.label, total.value, bold: total.emphasize),
              if (doc.payments.isNotEmpty) ...[
                divider(),
                for (final payment in doc.payments)
                  row(payment.method, fmt.money(payment.amount)),
              ],
              if (doc.notes != null) ...[divider(), text(doc.notes!)],
              divider(),
              text(doc.number, align: pw.TextAlign.center),
              // The template's closing remark, in capitals as on every
              // roll.
              pw.SizedBox(height: 4),
              rollPdfRemark(
                doc.footerText,
                shop,
                bold: docFonts.bold,
                narrow: narrow,
              ),
            ],
          ),
    ),
  );
  return pdf.save();
}
