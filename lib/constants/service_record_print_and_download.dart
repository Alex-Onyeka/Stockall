import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/printing/app_printer_service.dart';

String _shortServiceRef(ServiceRecord record) {
  final head = record.uuid.split('-').first;
  return (head.length > 6 ? head.substring(0, 6) : head)
      .toUpperCase();
}

Future<Uint8List> buildServiceRecordRollPdf({
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
  required TempShopClass shop,
  required int printerType,
  DocFonts? fonts,
}) async {
  final docFonts = fonts ?? await DocFonts.load();
  final narrow = printerType == 1;
  final size = narrow ? 7.5 : 8.5;
  final fmt = docFormatFor(shop);
  final template = currentTemplate(
    TemplateDocType.receipt,
    TemplateFormat.roll,
  );
  final docShop = templateDocShop(
    shop,
    DocShopAssets.current(),
    template,
  );
  final dateFmt = DateFormat('d MMM yyyy, h:mm a');
  final ref = _shortServiceRef(record);
  final stateLabel = serviceRecordStateLabel(record);
  final customStatus =
      record.serviceStatus != null
          ? serviceStatusDefinition(
            record.serviceStatus!,
            record.serviceUuid,
          ).label
          : null;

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

  pw.Widget infoRow(String label, String value) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 2),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              flex: 4,
              child: text(label, bold: true),
            ),
            pw.SizedBox(width: 4),
            pw.Expanded(
              flex: 6,
              child: text(value, align: pw.TextAlign.right),
            ),
          ],
        ),
      );

  pw.Widget amountRow(
    String left,
    String right, {
    bool bold = false,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: text(left, bold: bold)),
        pw.SizedBox(width: 6),
        pw.Flexible(
          flex: 0,
          child: text(
            right,
            bold: bold,
            align: pw.TextAlign.right,
          ),
        ),
      ],
    ),
  );

  pw.Widget divider() => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Divider(
      height: 1,
      thickness: 0.6,
      color: PdfColors.grey600,
    ),
  );

  final pdf = pw.Document(theme: docFonts.theme);
  pdf.addPage(
    pw.Page(
      pageTheme: docPageTheme(
        pageFormat:
            narrow
                ? PdfPageFormat.roll57
                : PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.fromLTRB(5, 6, 5, 12),
        theme: docFonts.theme,
      ),
      build:
          (_) => pw.Column(
            mainAxisSize: pw.MainAxisSize.min,
            crossAxisAlignment:
                pw.CrossAxisAlignment.stretch,
            children: [
              rollPdfHeader(
                docShop,
                regular: docFonts.regular,
                bold: docFonts.bold,
                narrow: narrow,
              ),
              divider(),
              text(
                'SERVICE RECORD',
                bold: true,
                fontSize: size + 2,
                align: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 2),
              text(
                '${record.serviceName} · $stateLabel',
                bold: true,
                align: pw.TextAlign.center,
              ),
              divider(),
              infoRow('Record #:', ref),
              infoRow(
                'Customer:',
                record.customerName?.isNotEmpty == true
                    ? record.customerName!
                    : 'Walk-in Customer',
              ),
              infoRow(
                'Start:',
                dateFmt.format(record.start),
              ),
              if (record.endedAt != null)
                infoRow(
                  'Ended:',
                  dateFmt.format(record.endedAt!),
                )
              else if (record.end != null)
                infoRow(
                  'Scheduled End:',
                  dateFmt.format(record.end!),
                ),
              if (customStatus != null)
                infoRow('Status:', customStatus),
              if (record.attendantLabel != null)
                infoRow(
                  'Attendant:',
                  record.attendantLabel!,
                ),
              divider(),
              amountRow(
                'Service Charge:',
                fmt.money(money.serviceAmount),
              ),
              if (money.itemsTotal > 0)
                amountRow(
                  'Added Items:',
                  fmt.money(money.itemsTotal),
                ),
              amountRow(
                'Total:',
                fmt.money(money.total),
                bold: true,
              ),
              amountRow('Paid:', fmt.money(money.paid)),
              amountRow(
                money.owed > 0.01
                    ? 'Balance Due:'
                    : 'Balance:',
                money.owed > 0.01
                    ? fmt.money(money.owed)
                    : 'Settled',
                bold: money.owed > 0.01,
              ),
              if (orders.isNotEmpty) ...[
                divider(),
                text('ADDED ITEMS', bold: true),
                for (final o in orders)
                  amountRow(o.summary, fmt.money(o.total)),
              ],
              if (payments.isNotEmpty) ...[
                divider(),
                text('PAYMENTS', bold: true),
                for (final p in payments)
                  amountRow(
                    '${p.isServiceRecordRefund ? 'Refund' : 'Payment'} (${p.paymentMethod})',
                    '${p.isServiceRecordRefund ? '-' : ''}${fmt.money(p.getTotalRevenue().abs())}',
                  ),
              ],
              if (record.comment?.isNotEmpty == true) ...[
                divider(),
                text('Note: ${record.comment!}'),
              ],
              divider(),
              text('Ref: $ref', align: pw.TextAlign.center),
              pw.SizedBox(height: 4),
              rollPdfRemark(
                template.closingRemark,
                docShop,
                bold: docFonts.bold,
                narrow: narrow,
              ),
            ],
          ),
    ),
  );
  return pdf.save();
}

Future<Uint8List> buildServiceRecordA4Pdf({
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
  required TempShopClass shop,
  DocFonts? fonts,
}) async {
  final docFonts = fonts ?? await DocFonts.load();
  final fmt = docFormatFor(shop);
  final dateFmt = DateFormat('EEE, d MMM yyyy · h:mm a');
  final ref = _shortServiceRef(record);
  final stateLabel = serviceRecordStateLabel(record);

  pw.Widget infoLine(String label, String value) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Row(
          children: [
            pw.SizedBox(
              width: 120,
              child: pw.Text(
                label,
                style: pw.TextStyle(
                  font: docFonts.bold,
                  fontSize: 10,
                ),
              ),
            ),
            pw.Expanded(
              child: pw.Text(
                value,
                style: pw.TextStyle(
                  font: docFonts.regular,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      );

  final pdf = pw.Document(theme: docFonts.theme);
  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build:
          (_) => [
            pw.Text(
              shop.name,
              style: pw.TextStyle(
                font: docFonts.bold,
                fontSize: 18,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'SERVICE RECORD SUMMARY  #$ref',
              style: pw.TextStyle(
                font: docFonts.bold,
                fontSize: 13,
                color: PdfColors.grey700,
              ),
            ),
            pw.Divider(height: 20),
            infoLine('Service:', record.serviceName),
            infoLine(
              'Customer:',
              record.customerName?.isNotEmpty == true
                  ? record.customerName!
                  : 'Walk-in Customer',
            ),
            infoLine('State:', stateLabel),
            infoLine(
              'Start:',
              dateFmt.format(record.start),
            ),
            infoLine(
              'End:',
              record.endedAt != null
                  ? dateFmt.format(record.endedAt!)
                  : record.end != null
                  ? dateFmt.format(record.end!)
                  : 'Open-ended',
            ),
            if (record.attendantLabel != null)
              infoLine(
                'Attendant:',
                record.attendantLabel!,
              ),
            if (record.comment?.isNotEmpty == true)
              infoLine('Notes:', record.comment!),
            pw.Divider(height: 20),
            pw.Text(
              'Billing Summary',
              style: pw.TextStyle(
                font: docFonts.bold,
                fontSize: 12,
              ),
            ),
            pw.SizedBox(height: 6),
            infoLine(
              'Service Charge:',
              fmt.money(money.serviceAmount),
            ),
            if (money.itemsTotal > 0)
              infoLine(
                'Added Items:',
                fmt.money(money.itemsTotal),
              ),
            infoLine('Total:', fmt.money(money.total)),
            infoLine('Paid:', fmt.money(money.paid)),
            infoLine(
              'Balance Due:',
              money.owed > 0.01
                  ? fmt.money(money.owed)
                  : 'Settled',
            ),
            if (orders.isNotEmpty) ...[
              pw.Divider(height: 20),
              pw.Text(
                'Added Items (${orders.length})',
                style: pw.TextStyle(
                  font: docFonts.bold,
                  fontSize: 12,
                ),
              ),
              pw.SizedBox(height: 6),
              for (final o in orders)
                infoLine(o.summary, fmt.money(o.total)),
            ],
            if (payments.isNotEmpty) ...[
              pw.Divider(height: 20),
              pw.Text(
                'Payments & Refunds (${payments.length})',
                style: pw.TextStyle(
                  font: docFonts.bold,
                  fontSize: 12,
                ),
              ),
              pw.SizedBox(height: 6),
              for (final p in payments)
                infoLine(
                  '${p.isServiceRecordRefund ? 'Refund' : 'Payment'} (${p.paymentMethod})',
                  '${p.isServiceRecordRefund ? '-' : ''}${fmt.money(p.getTotalRevenue().abs())}',
                ),
            ],
          ],
    ),
  );
  return pdf.save();
}

Future<void> printServiceRecord({
  required BuildContext context,
  required ThemeProvider theme,
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => ConfirmationAlert(
          theme: theme,
          title: 'Print Service Record?',
          message:
              'Print the summary for "${record.serviceName}" using your configured printer?',
          actionButtonText: 'Print',
          action: () => Navigator.of(ctx).pop(true),
        ),
  );
  if (ok != true || !context.mounted) return;
  final shop = returnShopProvider().userShop();
  if (shop == null) return;
  final activeSettings =
      await AppPrinterService.loadSettings();
  final bytes =
      activeSettings.documentType == AppPrintDocumentType.a4
          ? await buildServiceRecordA4Pdf(
            record: record,
            money: money,
            orders: orders,
            payments: payments,
            shop: shop,
          )
          : await buildServiceRecordRollPdf(
            record: record,
            money: money,
            orders: orders,
            payments: payments,
            shop: shop,
            printerType: activeSettings.printerTypeInt,
          );
  await AppPrinterService.printPdf(
    onLayout: (_) async => bytes,
    name: 'service_record_${_shortServiceRef(record)}',
  );
}

Future<void> downloadServiceRecordPdf({
  required BuildContext context,
  required ThemeProvider theme,
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => ConfirmationAlert(
          theme: theme,
          title: 'Download Service Record PDF?',
          message:
              'Download the A4 PDF summary for "${record.serviceName}"?',
          actionButtonText: 'Download',
          action: () => Navigator.of(ctx).pop(true),
        ),
  );
  if (ok != true || !context.mounted) return;
  final shop = returnShopProvider().userShop();
  if (shop == null) return;
  final bytes = await buildServiceRecordA4Pdf(
    record: record,
    money: money,
    orders: orders,
    payments: payments,
    shop: shop,
  );
  final ref = _shortServiceRef(record);
  final fileName =
      'service_record_${ref}_${DateTime.now().millisecondsSinceEpoch}';
  if (kIsWeb) {
    downloadPdfBytesWeb(bytes, '$fileName.pdf');
    return;
  }
  if (Platform.isAndroid || Platform.isIOS) {
    await Printing.sharePdf(
      bytes: bytes,
      filename: '$fileName.pdf',
    );
  } else {
    await FileSaver.instance.saveFile(
      name: fileName,
      fileExtension: 'pdf',
      bytes: bytes,
      mimeType: MimeType.pdf,
    );
  }
}
