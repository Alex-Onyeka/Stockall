import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart'
    show ExportAlign;
import 'package:stockall/pages/report/components/export/report_roll_builder.dart'
    show
        RollDivider,
        RollGap,
        RollLine,
        RollPair,
        RollPaper,
        RollText,
        rollDocumentHeader,
        rollDocumentRemark;
import 'package:stockall/pages/services/components/intake_items_list_field.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/pos_printing/pos_print_dispatcher.dart';
import 'package:stockall/services/printing/app_printer_service.dart';

String _shortServiceRef(ServiceRecord record) {
  final head = record.uuid.split('-').first;
  return (head.length > 6 ? head.substring(0, 6) : head).toUpperCase();
}

ServiceTimingMode _serviceTimingModeOf(ServiceRecord record) {
  final svc =
      returnServicesProvider().services
          .where((s) => s.uuid == record.serviceUuid)
          .firstOrNull;
  return svc?.timingModeEnum ?? ServiceTimingMode.quick;
}

({String startLabel, String? endLabel, String? endValue}) _serviceDateLabels(
  ServiceRecord record,
  String Function(DateTime) fmt,
) {
  final mode = _serviceTimingModeOf(record);
  final startLabel = switch (mode) {
    ServiceTimingMode.quick => 'Date & Time',
    ServiceTimingMode.dropOff => 'Drop-off Date',
    ServiceTimingMode.scheduled => 'Start',
  };
  if (mode == ServiceTimingMode.quick &&
      record.endedAt == null &&
      record.end == null) {
    return (startLabel: startLabel, endLabel: null, endValue: null);
  }
  final endLabel = switch (mode) {
    ServiceTimingMode.quick => record.endedAt != null ? 'Completed' : 'End',
    ServiceTimingMode.dropOff =>
      record.endedAt != null
          ? 'Picked Up'
          : record.end != null
          ? 'Expected Pickup'
          : 'Pickup Date',
    ServiceTimingMode.scheduled =>
      record.endedAt != null
          ? 'Ended'
          : record.end != null
          ? 'Scheduled End'
          : 'End',
  };
  final endValue =
      record.endedAt != null
          ? fmt(record.endedAt!)
          : record.end != null
          ? fmt(record.end!)
          : (mode == ServiceTimingMode.dropOff ? 'Not Set' : 'Open-ended');
  return (startLabel: startLabel, endLabel: endLabel, endValue: endValue);
}

DocBadgeTone _serviceStateTone(ServiceRecord record) {
  switch (serviceRecordStateOf(record)) {
    case ServiceRecordState.cancelled:
    case ServiceRecordState.noShow:
      return DocBadgeTone.alert;
    case ServiceRecordState.upcoming:
      return DocBadgeTone.warning;
    case ServiceRecordState.active:
    case ServiceRecordState.ended:
      return DocBadgeTone.good;
  }
}

DocLayout serviceRecordLayout({
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
}) {
  final fmt = docFormatFor(shop);
  final ref = _shortServiceRef(record);
  final stateLabel = serviceRecordStateLabel(record);
  final customStatus =
      record.serviceStatus != null
          ? serviceStatusDefinition(
            record.serviceStatus!,
            record.serviceUuid,
          ).label
          : null;

  final dateLabels = _serviceDateLabels(record, formatDateWithTime);

  final infoFields = <DocField>[
    DocField('Service', record.serviceName),
    DocField(
      'Customer',
      record.customerName?.isNotEmpty == true
          ? record.customerName!
          : 'Walk-in Customer',
    ),
    if (record.customerAdditionalInfo != null &&
        record.customerAdditionalInfo!.trim().isNotEmpty)
      DocField('Additional Info', record.customerAdditionalInfo!.trim()),
    DocField('State', stateLabel),
    if (customStatus != null) DocField('Status', customStatus),
    DocField('Created', formatDateWithTime(record.createdAt)),
    DocField(dateLabels.startLabel, formatDateWithTime(record.start)),
    if (dateLabels.endLabel != null && dateLabels.endValue != null)
      DocField(dateLabels.endLabel!, dateLabels.endValue!),
    if (record.attendantLabel != null)
      DocField('Attendant', record.attendantLabel!),
    if (record.tagNumber != null && record.tagNumber!.trim().isNotEmpty)
      DocField('Claim Tag #', record.tagNumber!.trim()),
    if (record.intakeNotes != null && record.intakeNotes!.trim().isNotEmpty)
      DocField(
        'Intake Details',
        IntakeItemsListField.formatInline(record.intakeNotes!),
      ),
    if (record.staffName != null && record.staffName!.isNotEmpty)
      DocField('Staff', record.staffName!),
  ];

  final totalRows = <DocTotalRow>[
    DocTotalRow('Service Charge', fmt.money(money.serviceAmount)),
    if (money.extraServicesTotal > 0)
      DocTotalRow('Additional Services', fmt.money(money.extraServicesTotal)),
    if (money.itemsTotal > 0)
      DocTotalRow('Added Items', fmt.money(money.itemsTotal)),
    DocTotalRow('Grand Total', fmt.money(money.total), emphasize: true),
    DocTotalRow('Amount Paid', fmt.money(money.paid)),
    if (money.owed > 0.01)
      DocTotalRow('Balance Due', fmt.money(money.owed), emphasize: true)
    else
      const DocTotalRow('Balance', 'Settled'),
  ];

  final paymentRows = <DocRow>[
    for (final p in payments)
      DocRow([
        formatDateWithTime(p.createdAt),
        p.isServiceRecordRefund ? 'Refund' : 'Payment',
        p.displayPayments().map((e) => e.method).join(', '),
        p.staffName ?? '-',
        '${p.isServiceRecordRefund ? '- ' : ''}${fmt.money(p.getTotalRevenue().abs())}',
      ]),
  ];

  final orderRows = <DocRow>[
    for (final o in orders)
      DocRow([
        o.summary,
        fmt.money(o.total),
      ]),
  ];

  final remark = template.closingRemark?.trim();

  return DocLayout(
    title: 'Service Record #$ref',
    footer: DocFooter(left: 'Record #$ref'),
    sections: [
      DocHeaderSection(templateDocShop(shop, assets, template)),
      DocTitleSection(
        'SERVICE RECORD SUMMARY',
        subtitle: record.serviceName,
        note: 'Record #$ref',
        badge: stateLabel.toUpperCase(),
        badgeTone: _serviceStateTone(record),
      ),
      DocInfoBoxSection('SERVICE DETAILS', infoFields),
      if (record.extraServices.isNotEmpty) ...[
        const DocBandSection('ADDITIONAL SERVICES', dark: false),
        DocTableSection(
          const [
            DocColumn('Service', flex: 5),
            DocColumn('Qty', flex: 2, align: DocAlign.right),
            DocColumn('Amount', flex: 3, align: DocAlign.right),
          ],
          [
            for (final es in record.extraServices)
              DocRow([
                [
                  es.serviceName,
                  if (es.attendantName?.trim().isNotEmpty == true)
                    '(${es.attendantName!.trim()})',
                  if (es.tagNumber?.trim().isNotEmpty == true)
                    'Tag: ${es.tagNumber!.trim()}',
                ].join(' '),
                '${es.quantity == es.quantity.roundToDouble() ? es.quantity.toInt() : es.quantity}${es.unitName != null ? ' ${es.unitName}' : ''}',
                fmt.money(es.amount),
              ]),
          ],
        ),
      ],
      const DocBandSection('BILLING SUMMARY'),
      DocTotalsSection(totalRows),
      if (orderRows.isNotEmpty) ...[
        const DocBandSection('ADDED ITEMS', dark: false),
        DocTableSection(
          const [
            DocColumn('Item / Order', flex: 7),
            DocColumn('Amount', flex: 3, align: DocAlign.right),
          ],
          orderRows,
        ),
      ],
      if (paymentRows.isNotEmpty) ...[
        const DocBandSection('PAYMENTS & REFUNDS', dark: false),
        DocTableSection(
          const [
            DocColumn('Date', flex: 3),
            DocColumn('Type', flex: 2),
            DocColumn('Method', flex: 2),
            DocColumn('Staff', flex: 2),
            DocColumn('Amount', flex: 2, align: DocAlign.right),
          ],
          paymentRows,
        ),
      ],
      if (record.comment?.trim().isNotEmpty == true)
        DocTextSection('Note: ${record.comment!.trim()}'),
      if (remark != null && remark.isNotEmpty) DocRemarkSection(remark),
    ],
  );
}

Future<Uint8List> buildServiceRecordA4Pdf({
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
  required TempShopClass shop,
  DocShopAssets? assets,
  DocumentTemplate? template,
  DocFonts? fonts,
}) async {
  final document = buildA4LayoutDocument(
    serviceRecordLayout(
      record: record,
      money: money,
      orders: orders,
      payments: payments,
      shop: shop,
      assets: assets ?? DocShopAssets.current(),
      template:
          template ??
          currentTemplate(TemplateDocType.service, TemplateFormat.a4),
    ),
    fonts: fonts ?? await DocFonts.load(),
    theme: DocTheme.standard,
  );
  return document.save();
}

Future<Uint8List> buildServiceRecordRollPdf({
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
  required TempShopClass shop,
  required int printerType,
  DocShopAssets? assets,
  DocumentTemplate? template,
  DocFonts? fonts,
}) async {
  final docFonts = fonts ?? await DocFonts.load();
  final narrow = printerType == 1;
  final size = narrow ? 7.5 : 8.5;
  final fmt = docFormatFor(shop);
  final resolvedTemplate =
      template ??
      currentTemplate(TemplateDocType.service, TemplateFormat.roll);
  final docShop = templateDocShop(
    shop,
    assets ?? DocShopAssets.current(),
    resolvedTemplate,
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
              if (record.customerAdditionalInfo != null &&
                  record.customerAdditionalInfo!.trim().isNotEmpty)
                infoRow(
                  'Additional Info:',
                  record.customerAdditionalInfo!.trim(),
                ),
              infoRow('Created:', dateFmt.format(record.createdAt)),
              ...(() {
                final dl = _serviceDateLabels(record, dateFmt.format);
                return [
                  infoRow('${dl.startLabel}:', dateFmt.format(record.start)),
                  if (dl.endLabel != null && dl.endValue != null)
                    infoRow('${dl.endLabel}:', dl.endValue!),
                ];
              })(),
              if (customStatus != null) infoRow('Status:', customStatus),
              if (record.attendantLabel != null)
                infoRow('Attendant:', record.attendantLabel!),
              if (record.tagNumber != null &&
                  record.tagNumber!.trim().isNotEmpty)
                infoRow('Claim Tag #:', record.tagNumber!.trim()),
              if (record.intakeNotes != null &&
                  record.intakeNotes!.trim().isNotEmpty)
                infoRow(
                  'Intake:',
                  IntakeItemsListField.formatInline(record.intakeNotes!),
                ),
              divider(),
              amountRow('Service Charge:', fmt.money(money.serviceAmount)),
              if (money.extraServicesTotal > 0)
                amountRow(
                  'Additional Services:',
                  fmt.money(money.extraServicesTotal),
                ),
              if (money.itemsTotal > 0)
                amountRow('Added Items:', fmt.money(money.itemsTotal)),
              amountRow('Total:', fmt.money(money.total), bold: true),
              amountRow('Paid:', fmt.money(money.paid)),
              amountRow(
                money.owed > 0.01 ? 'Balance Due:' : 'Balance:',
                money.owed > 0.01 ? fmt.money(money.owed) : 'Settled',
                bold: money.owed > 0.01,
              ),
              if (record.extraServices.isNotEmpty) ...[
                divider(),
                text('ADDITIONAL SERVICES', bold: true),
                for (final es in record.extraServices)
                  amountRow(
                    es.unitName != null
                        ? '${es.serviceName} (${es.quantity == es.quantity.roundToDouble() ? es.quantity.toInt() : es.quantity} ${es.unitName})'
                        : es.serviceName,
                    fmt.money(es.amount),
                  ),
              ],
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
                resolvedTemplate.closingRemark,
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

// The service record summary for the roll printer (ESC/POS): the same
// content, in the same order, as buildServiceRecordRollPdf, which web
// and "Use system print" print. A change to one goes in both.
List<RollLine> serviceRecordRollLines({
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
  required RollPaper paper,
}) {
  final fmt = docFormatFor(shop);
  final docShop = templateDocShop(shop, assets, template);
  final dateFmt = DateFormat('d MMM yyyy, h:mm a');
  final ref = _shortServiceRef(record);
  final stateLabel = switch (serviceRecordStateOf(record)) {
    ServiceRecordState.active => 'Active',
    ServiceRecordState.upcoming => 'Scheduled',
    ServiceRecordState.ended => 'Ended',
    ServiceRecordState.cancelled => 'Cancelled',
    ServiceRecordState.noShow => 'No-Show',
  };

  return [
    ...rollDocumentHeader(docShop, paper),
    const RollDivider(),
    const RollText('SERVICE RECORD', align: ExportAlign.center, bold: true),
    RollText(
      '${record.serviceName} - $stateLabel',
      align: ExportAlign.center,
      bold: true,
    ),
    const RollDivider(),
    RollPair('Record #:', ref),
    RollPair(
      'Customer:',
      record.customerName?.isNotEmpty == true
          ? record.customerName!
          : 'Walk-in Customer',
    ),
    if (record.customerAdditionalInfo != null &&
        record.customerAdditionalInfo!.trim().isNotEmpty)
      RollPair('Additional Info:', record.customerAdditionalInfo!.trim()),
    RollPair('Created:', dateFmt.format(record.createdAt)),
    ...(() {
      final dl = _serviceDateLabels(record, dateFmt.format);
      return [
        RollPair('${dl.startLabel}:', dateFmt.format(record.start)),
        if (dl.endLabel != null && dl.endValue != null)
          RollPair('${dl.endLabel}:', dl.endValue!),
      ];
    })(),
    if (record.serviceStatus != null)
      RollPair(
        'Status:',
        serviceStatusDefinition(
          record.serviceStatus!,
          record.serviceUuid,
        ).label,
      ),
    if (record.attendantLabel != null)
      RollPair('Attendant:', record.attendantLabel!),
    if (record.tagNumber != null && record.tagNumber!.trim().isNotEmpty)
      RollPair('Claim Tag #:', record.tagNumber!.trim()),
    if (record.intakeNotes != null && record.intakeNotes!.trim().isNotEmpty)
      RollPair(
        'Intake:',
        IntakeItemsListField.formatInline(record.intakeNotes!),
      ),
    const RollDivider(),
    RollPair('Service Charge:', fmt.money(money.serviceAmount)),
    if (money.extraServicesTotal > 0)
      RollPair('Additional Services:', fmt.money(money.extraServicesTotal)),
    if (money.itemsTotal > 0)
      RollPair('Added Items:', fmt.money(money.itemsTotal)),
    RollPair('Total:', fmt.money(money.total), bold: true),
    RollPair('Paid:', fmt.money(money.paid)),
    if (money.owed > 0.01)
      RollPair('Balance Due:', fmt.money(money.owed), bold: true)
    else
      const RollPair('Balance:', 'Settled'),
    if (record.extraServices.isNotEmpty) ...[
      const RollDivider(),
      const RollText('ADDITIONAL SERVICES', bold: true),
      for (final es in record.extraServices)
        RollPair(
          es.unitName != null
              ? '${es.serviceName} (${es.quantity == es.quantity.roundToDouble() ? es.quantity.toInt() : es.quantity} ${es.unitName})'
              : es.serviceName,
          fmt.money(es.amount),
        ),
    ],
    if (orders.isNotEmpty) ...[
      const RollDivider(),
      const RollText('ADDED ITEMS', bold: true),
      for (final o in orders) RollPair(o.summary, fmt.money(o.total)),
    ],
    if (payments.isNotEmpty) ...[
      const RollDivider(),
      const RollText('PAYMENTS', bold: true),
      for (final p in payments)
        RollPair(
          '${p.isServiceRecordRefund ? 'Refund' : 'Payment'} (${p.paymentMethod})',
          '${p.isServiceRecordRefund ? '-' : ''}${fmt.money(p.getTotalRevenue().abs())}',
        ),
    ],
    if (record.comment?.isNotEmpty == true) ...[
      const RollDivider(),
      RollText('Note: ${record.comment!}'),
    ],
    const RollDivider(),
    RollText('Ref: $ref', align: ExportAlign.center),
    const RollGap(),
    ...rollDocumentRemark(template.closingRemark, docShop),
  ];
}

// Builds the service record PDF for the user's chosen Printer Settings
// (A4 vs Receipt Roll 58mm/80mm) using the Services document template.
Future<Uint8List> buildServiceRecordPdfForSettings({
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
  required TempShopClass shop,
  required DocShopAssets assets,
  required AppPrinterSettings settings,
  DocumentTemplate? template,
  DocFonts? fonts,
}) {
  if (settings.documentType == AppPrintDocumentType.a4) {
    return buildServiceRecordA4Pdf(
      record: record,
      money: money,
      orders: orders,
      payments: payments,
      shop: shop,
      assets: assets,
      template:
          template ??
          currentTemplate(TemplateDocType.service, TemplateFormat.a4),
      fonts: fonts,
    );
  }
  return buildServiceRecordRollPdf(
    record: record,
    money: money,
    orders: orders,
    payments: payments,
    shop: shop,
    assets: assets,
    template:
        template ??
        currentTemplate(TemplateDocType.service, TemplateFormat.roll),
    printerType: settings.printerTypeInt,
    fonts: fonts,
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
  SalesAuthAction().downloadReceiptAction(
    context: context,
    action: () {
      showDialog(
        context: context,
        builder: (confirmDialog) {
          return ConfirmationAlert(
            theme: theme,
            title: 'Download Service Record PDF',
            message:
                'You are about to download this service record summary as PDF. Are you sure you want to proceed?',
            action: () async {
              Navigator.of(confirmDialog).pop();
              try {
                final activeSettings = await AppPrinterService.loadSettings();
                final shop = returnShopProvider().userShop();
                if (shop == null) return;
                final bytes = await buildServiceRecordPdfForSettings(
                  record: record,
                  money: money,
                  orders: orders,
                  payments: payments,
                  shop: shop,
                  assets: DocShopAssets.current(),
                  settings: activeSettings,
                );
                final now = DateTime.now();
                final ref = _shortServiceRef(record);
                final fileName =
                    'downloaded_service_${ref}_${now.millisecondsSinceEpoch}';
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
              } catch (e, s) {
                await mainLocalLog(
                  'Error downloading service record PDF: $e\n$s',
                );
              }
            },
          );
        },
      );
    },
  );
}

Future<void> printServiceRecord({
  required BuildContext context,
  required ThemeProvider theme,
  required ServiceRecord record,
  required ServiceRecordMoney money,
  required List<ServiceRecordOrderEntry> orders,
  required List<TempMainReceipt> payments,
}) async {
  SalesAuthAction().printReceiptAction(
    context: context,
    action: () async {
      final safeContext = context;
      final printerSettings = await AppPrinterService.loadSettings();
      if (!safeContext.mounted) return;
      if (!kIsWeb &&
          !printerSettings.hasPrinter &&
          returnShopProvider().userShop()?.printType == null) {
        final saved = await showPrinterSettingsDialog(safeContext);
        if (saved == null || !safeContext.mounted) return;
      }
      if (!safeContext.mounted) return;
      showDialog(
        context: safeContext,
        builder: (confirmDialog) {
          return ConfirmationAlert(
            theme: theme,
            title: 'Print Service Record',
            message:
                'You are about to print this service record summary. Are you sure you want to proceed?',
            action: () async {
              Navigator.of(confirmDialog).pop();
              try {
                final activeSettings = await AppPrinterService.loadSettings();
                final shop = returnShopProvider().userShop();
                if (shop == null) return;
                final assets = DocShopAssets.current();
                final ref = _shortServiceRef(record);
                if (activeSettings.documentType == AppPrintDocumentType.a4) {
                  final bytes = await buildServiceRecordA4Pdf(
                    record: record,
                    money: money,
                    orders: orders,
                    payments: payments,
                    shop: shop,
                    assets: assets,
                    template: currentTemplate(
                      TemplateDocType.service,
                      TemplateFormat.a4,
                    ),
                  );
                  await AppPrinterService.printPdf(
                    onLayout: (_) async => bytes,
                    name: 'ServiceRecord_$ref',
                    format: PdfPageFormat.a4,
                  );
                } else {
                  final template = currentTemplate(
                    TemplateDocType.service,
                    TemplateFormat.roll,
                  );
                  if (!safeContext.mounted) return;
                  await printRollLines(
                    context: safeContext,
                    shopPrintType: activeSettings.printerTypeInt,
                    lines:
                        (paper) => serviceRecordRollLines(
                          record: record,
                          money: money,
                          orders: orders,
                          payments: payments,
                          shop: shop,
                          assets: assets,
                          template: template,
                          paper: paper,
                        ),
                    rollPdf:
                        (type) => buildServiceRecordRollPdf(
                          record: record,
                          money: money,
                          orders: orders,
                          payments: payments,
                          shop: shop,
                          assets: assets,
                          template: template,
                          printerType: type,
                        ),
                  );
                }
              } catch (e, s) {
                await mainLocalLog('Error printing service record: $e\n$s');
              }
            },
          );
        },
      );
    },
  );
}
