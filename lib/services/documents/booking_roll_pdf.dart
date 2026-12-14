import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';

// The 58mm/80mm roll PDF of a booking payment or refund receipt.
// printerType: 1 = 58mm, otherwise 80mm.
Future<Uint8List> buildBookingRollPdf(
  SalesDocument doc,
  DocFormat fmt, {
  required int printerType,
  DocFonts? fonts,
}) async {
  final docFonts = fonts ?? await DocFonts.load();
  final narrow = printerType == 1;
  final size = narrow ? 7.5 : 8.5;

  pw.Widget text(
    String value, {
    bool bold = false,
    double? fontSize,
    pw.TextAlign align = pw.TextAlign.left,
    PdfColor? color,
  }) => pw.Text(
    value,
    textAlign: align,
    style: pw.TextStyle(
      fontSize: fontSize ?? size,
      font: bold ? docFonts.bold : docFonts.regular,
      color: color ?? PdfColors.black,
    ),
  );

  // Info rows use a 40/60 Expanded split so long dates or customer names
  // wrap cleanly on the right without ever crushing the left label.
  pw.Widget infoRow(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(flex: 4, child: text(label, bold: true)),
        pw.SizedBox(width: 4),
        pw.Expanded(
          flex: 6,
          child: text(value, align: pw.TextAlign.right),
        ),
      ],
    ),
  );

  // Amount rows keep the right-hand currency figure uncrushed while the
  // left label wraps if needed.
  pw.Widget amountRow(
    String left,
    String right, {
    bool bold = false,
    double? fontSize,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: text(left, bold: bold, fontSize: fontSize)),
        pw.SizedBox(width: 6),
        pw.Flexible(
          flex: 0,
          child: text(
            right,
            bold: bold,
            fontSize: fontSize,
            align: pw.TextAlign.right,
          ),
        ),
      ],
    ),
  );

  pw.Widget divider() => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Divider(height: 1, thickness: 0.6, color: PdfColors.grey600),
  );

  final shop = doc.shop;
  final pdf = pw.Document(theme: docFonts.theme);
  pdf.addPage(
    pw.Page(
      pageTheme: docPageTheme(
        pageFormat: narrow ? PdfPageFormat.roll57 : PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.fromLTRB(5, 6, 5, 12),
        theme: docFonts.theme,
      ),
      build:
          (_) => pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              rollPdfHeader(
                shop,
                regular: docFonts.regular,
                bold: docFonts.bold,
                narrow: narrow,
              ),
              divider(),
              text(
                doc.title.toUpperCase(),
                bold: true,
                fontSize: size + 2,
                align: pw.TextAlign.center,
              ),
              if (doc.titleLine != null) ...[
                pw.SizedBox(height: 2),
                text(
                  doc.titleLine!,
                  bold: true,
                  fontSize: size,
                  align: pw.TextAlign.center,
                ),
              ],
              divider(),
              for (final field in doc.info)
                infoRow('${field.label}:', field.value),
              divider(),
              for (final line in doc.lines) ...[
                text(line.name, bold: true),
                for (final note in line.notes)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(left: 4, top: 1),
                    child: text(
                      note,
                      fontSize: size - 0.5,
                      color: PdfColors.grey800,
                    ),
                  ),
                pw.SizedBox(height: 1),
                amountRow(
                  '${fmt.number(line.quantity)} ${line.unit}',
                  fmt.money(line.amount),
                ),
                pw.SizedBox(height: 3),
              ],
              divider(),
              for (final total in salesDocumentTotalRows(doc, fmt))
                amountRow(
                  total.label,
                  total.value,
                  bold: total.emphasize,
                  fontSize: total.emphasize ? size + 1 : size,
                ),
              if (doc.payments.isNotEmpty) ...[
                divider(),
                text('PAYMENTS', bold: true, fontSize: size),
                pw.SizedBox(height: 2),
                for (final payment in doc.payments)
                  amountRow(payment.method, fmt.money(payment.amount)),
              ],
              if (doc.notes != null) ...[
                divider(),
                text('NOTES', bold: true),
                pw.SizedBox(height: 2),
                text(doc.notes!),
              ],
              divider(),
              text(
                'Ref: ${doc.number}',
                align: pw.TextAlign.center,
                fontSize: size - 0.5,
              ),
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
