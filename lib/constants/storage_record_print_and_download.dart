import 'dart:io';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/temp_storage_records/storage_record.dart';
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
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/pos_printing/pos_print_dispatcher.dart';
import 'package:stockall/services/printing/app_printer_service.dart';

String _recordTitle(StorageRecord record) {
  switch (record.recordType) {
    case StorageRecordType.stockIn:
      return 'STORAGE STOCK-IN RECEIPT';
    case StorageRecordType.returnItem:
      return 'STORAGE RETURN RECEIPT';
    default:
      return 'STORAGE STOCK-OUT RECEIPT';
  }
}

DocBadgeTone _recordTone(StorageRecord record) {
  switch (record.recordType) {
    case StorageRecordType.stockIn:
      return DocBadgeTone.good;
    case StorageRecordType.returnItem:
      return DocBadgeTone.warning;
    default:
      return DocBadgeTone.good;
  }
}

String _qtyUnitLabel(StorageRecordItem item) {
  final qty = formatLargeNumberDouble(item.quantity);
  final unit = item.unitName.trim();
  final base = unit.isNotEmpty ? '$qty $unit' : qty;
  final pri = item.primaryUnit?.trim() ?? '';
  if (pri.isNotEmpty &&
      pri.toLowerCase() != unit.toLowerCase() &&
      item.actualQuantity > 0) {
    return '$base (${formatLargeNumberDouble(item.actualQuantity)} $pri)';
  }
  return base;
}

String _stockTransitionLabel(StorageRecordItem item) {
  final unit =
      item.primaryUnit?.trim().isNotEmpty == true
          ? ' ${item.primaryUnit!.trim()}'
          : '';
  return '${formatLargeNumberDouble(item.oldQuantity)} -> ${formatLargeNumberDouble(item.newQuantity)}$unit';
}

DocLayout storageRecordLayout({
  required StorageRecord record,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
}) {
  final ref = record.shortRef;
  final typeLabel = StorageRecordType.label(record.recordType);

  final infoFields = <DocField>[
    DocField('Receipt #', ref),
    DocField('Movement Type', typeLabel),
    DocField('Date & Time', formatDateWithTime(record.createdAt)),
    if (record.staffName != null && record.staffName!.trim().isNotEmpty)
      DocField('Storekeeper', record.staffName!.trim()),
    if (record.collectorName != null &&
        record.collectorName!.trim().isNotEmpty)
      DocField(
        record.recordType == StorageRecordType.returnItem
            ? 'Returned By'
            : record.recordType == StorageRecordType.stockIn
            ? 'Received From / Staff'
            : 'Collected By',
        record.collectorName!.trim(),
      ),
    if (record.departmentName != null &&
        record.departmentName!.trim().isNotEmpty)
      DocField('Department', record.departmentName!.trim()),
    DocField('Total Items', '${record.items.length}'),
  ];

  final hasDestinations = record.items.any(
    (i) =>
        (i.destinationProductName?.trim().isNotEmpty ?? false) ||
        (i.destinationDepartmentName?.trim().isNotEmpty ?? false),
  );

  final itemColumns = <DocColumn>[
    const DocColumn('#', flex: 1),
    const DocColumn('Storage Item', flex: 4),
    const DocColumn('Qty', flex: 2, align: DocAlign.right),
    const DocColumn('Stock Change', flex: 3, align: DocAlign.right),
    if (hasDestinations) const DocColumn('Destination', flex: 3),
  ];

  final itemRows = <DocRow>[
    for (int i = 0; i < record.items.length; i++)
      DocRow([
        '${i + 1}',
        record.items[i].storageProductName,
        _qtyUnitLabel(record.items[i]),
        _stockTransitionLabel(record.items[i]),
        if (hasDestinations)
          [
            if (record.items[i].destinationProductName?.trim().isNotEmpty ==
                true)
              record.items[i].destinationProductName!.trim(),
            if (record.items[i].destinationDepartmentName?.trim().isNotEmpty ==
                true)
              '(${record.items[i].destinationDepartmentName!.trim()})',
          ].join(' ').trim().isEmpty
              ? '-'
              : [
                if (record.items[i].destinationProductName?.trim().isNotEmpty ==
                    true)
                  record.items[i].destinationProductName!.trim(),
                if (record.items[i].destinationDepartmentName
                        ?.trim()
                        .isNotEmpty ==
                    true)
                  '(${record.items[i].destinationDepartmentName!.trim()})',
              ].join(' '),
      ]),
  ];

  final totalRows = <DocTotalRow>[
    DocTotalRow('Total Line Items', '${record.items.length}'),
    DocTotalRow(
      'Total Quantity (${StorageRecordType.verb(record.recordType)})',
      formatLargeNumberDouble(record.totalQuantity),
      emphasize: true,
    ),
  ];

  final remark = template.closingRemark?.trim();

  final sections = <DocSection>[
    DocHeaderSection(templateDocShop(shop, assets, template)),
    DocTitleSection(
      _recordTitle(record),
      subtitle: 'Ref #$ref · $typeLabel',
      note: 'Storage Record #$ref',
      badge: typeLabel.toUpperCase(),
      badgeTone: _recordTone(record),
    ),
    DocInfoBoxSection('RECORD DETAILS', infoFields),
    DocBandSection('ITEMS (${record.items.length})', dark: false),
    DocTableSection(
      itemColumns,
      itemRows,
      emptyText: 'No items recorded.',
    ),
    const DocBandSection('SUMMARY'),
    DocTotalsSection(totalRows),
    if (record.comment != null && record.comment!.trim().isNotEmpty)
      DocTextSection('Note: ${record.comment!.trim()}'),
    DocInfoBoxSection('SIGNATURES', [
      DocField(
        'Storekeeper',
        record.staffName?.trim().isNotEmpty == true
            ? '${record.staffName!.trim()}   ________________'
            : '________________________',
      ),
      DocField(
        record.recordType == StorageRecordType.returnItem
            ? 'Returned By'
            : 'Staff / Collector',
        record.collectorName?.trim().isNotEmpty == true
            ? '${record.collectorName!.trim()}   ________________'
            : '________________________',
      ),
    ]),
    if (remark != null && remark.isNotEmpty) DocRemarkSection(remark),
  ];

  return DocLayout(
    title: 'Storage Record #$ref',
    footer: DocFooter(left: 'Storage Record #$ref'),
    sections: sections,
  );
}

Future<Uint8List> buildStorageRecordA4Pdf({
  required StorageRecord record,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
  DocFonts? fonts,
}) async {
  final document = buildA4LayoutDocument(
    storageRecordLayout(
      record: record,
      shop: shop,
      assets: assets,
      template: template,
    ),
    fonts: fonts ?? await DocFonts.load(),
    theme: DocTheme.standard,
  );
  return document.save();
}

Future<Uint8List> buildStorageRecordRollPdf({
  required StorageRecord record,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
  required int printerType,
  DocFonts? fonts,
}) async {
  final docFonts = fonts ?? await DocFonts.load();
  final docShop = templateDocShop(shop, assets, template);
  final narrow = printerType == 1;
  final size = narrow ? 7.0 : 9.0;
  final ref = record.shortRef;
  final typeLabel = StorageRecordType.label(record.recordType);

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

  pw.Widget row(String left, String right, {bool bold = false}) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 2),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(child: text(left, bold: bold)),
        pw.SizedBox(width: 6),
        pw.Flexible(
          flex: 0,
          child: text(right, bold: bold, align: pw.TextAlign.right),
        ),
      ],
    ),
  );

  pw.Widget divider() => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Divider(height: 1, thickness: 0.6, color: PdfColors.grey600),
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
                _recordTitle(record),
                bold: true,
                fontSize: size + 1.5,
                align: pw.TextAlign.center,
              ),
              pw.SizedBox(height: 2),
              text(
                'Ref #$ref · $typeLabel',
                bold: true,
                align: pw.TextAlign.center,
              ),
              divider(),
              row('Date:', formatDateWithTime(record.createdAt)),
              if (record.staffName != null &&
                  record.staffName!.trim().isNotEmpty)
                row('Storekeeper:', record.staffName!.trim()),
              if (record.collectorName != null &&
                  record.collectorName!.trim().isNotEmpty)
                row(
                  record.recordType == StorageRecordType.returnItem
                      ? 'Returned By:'
                      : 'Staff:',
                  record.collectorName!.trim(),
                ),
              if (record.departmentName != null &&
                  record.departmentName!.trim().isNotEmpty)
                row('Department:', record.departmentName!.trim()),
              divider(),
              text('ITEMS (${record.items.length})', bold: true),
              pw.SizedBox(height: 2),
              for (int i = 0; i < record.items.length; i++) ...[
                row(
                  '${i + 1}. ${record.items[i].storageProductName}',
                  _qtyUnitLabel(record.items[i]),
                  bold: true,
                ),
                text(
                  '   Stock: ${_stockTransitionLabel(record.items[i])}',
                  fontSize: size - 0.5,
                ),
                if (record.items[i].destinationProductName?.trim().isNotEmpty ==
                    true)
                  text(
                    '   Dest: ${record.items[i].destinationProductName!.trim()}',
                    fontSize: size - 0.5,
                  ),
                pw.SizedBox(height: 2),
              ],
              divider(),
              row(
                'Total Items:',
                '${record.items.length}',
                bold: true,
              ),
              row(
                'Total Qty:',
                formatLargeNumberDouble(record.totalQuantity),
                bold: true,
              ),
              if (record.comment != null &&
                  record.comment!.trim().isNotEmpty) ...[
                divider(),
                text('Note: ${record.comment!.trim()}'),
              ],
              divider(),
              text('Storage Record #$ref', align: pw.TextAlign.center),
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

List<RollLine> storageRecordRollLines({
  required StorageRecord record,
  required TempShopClass shop,
  required DocShopAssets assets,
  required DocumentTemplate template,
  required RollPaper paper,
}) {
  final docShop = templateDocShop(shop, assets, template);
  final ref = record.shortRef;
  final typeLabel = StorageRecordType.label(record.recordType);

  return [
    ...rollDocumentHeader(docShop, paper),
    const RollDivider(),
    RollText(_recordTitle(record), align: ExportAlign.center, bold: true),
    RollText('Ref #$ref - $typeLabel', align: ExportAlign.center, bold: true),
    const RollDivider(),
    RollPair('Date:', formatDateWithTime(record.createdAt)),
    if (record.staffName != null && record.staffName!.trim().isNotEmpty)
      RollPair('Storekeeper:', record.staffName!.trim()),
    if (record.collectorName != null && record.collectorName!.trim().isNotEmpty)
      RollPair(
        record.recordType == StorageRecordType.returnItem
            ? 'Returned By:'
            : 'Staff:',
        record.collectorName!.trim(),
      ),
    if (record.departmentName != null &&
        record.departmentName!.trim().isNotEmpty)
      RollPair('Department:', record.departmentName!.trim()),
    const RollDivider(),
    RollText('ITEMS (${record.items.length})', bold: true),
    for (int i = 0; i < record.items.length; i++) ...[
      RollPair(
        '${i + 1}. ${record.items[i].storageProductName}',
        _qtyUnitLabel(record.items[i]),
        bold: true,
      ),
      RollText('  Stock: ${_stockTransitionLabel(record.items[i])}'),
      if (record.items[i].destinationProductName?.trim().isNotEmpty == true)
        RollText('  Dest: ${record.items[i].destinationProductName!.trim()}'),
    ],
    const RollDivider(),
    RollPair('Total Items:', '${record.items.length}', bold: true),
    RollPair(
      'Total Qty:',
      formatLargeNumberDouble(record.totalQuantity),
      bold: true,
    ),
    if (record.comment != null && record.comment!.trim().isNotEmpty) ...[
      const RollDivider(),
      RollText('Note: ${record.comment!.trim()}'),
    ],
    const RollDivider(),
    RollText('Storage Record #$ref', align: ExportAlign.center),
    const RollGap(),
    ...rollDocumentRemark(template.closingRemark, docShop),
  ];
}

Future<Uint8List> buildStorageRecordPdfForSettings({
  required StorageRecord record,
  required TempShopClass shop,
  required DocShopAssets assets,
  required AppPrinterSettings settings,
  DocumentTemplate? template,
  DocFonts? fonts,
}) {
  if (settings.documentType == AppPrintDocumentType.a4) {
    return buildStorageRecordA4Pdf(
      record: record,
      shop: shop,
      assets: assets,
      template:
          template ??
          currentTemplate(TemplateDocType.receipt, TemplateFormat.a4),
      fonts: fonts,
    );
  }
  return buildStorageRecordRollPdf(
    record: record,
    shop: shop,
    assets: assets,
    template:
        template ??
        currentTemplate(TemplateDocType.receipt, TemplateFormat.roll),
    printerType: settings.printerTypeInt,
    fonts: fonts,
  );
}

Future<void> downloadStorageRecordPdf({
  required BuildContext context,
  required ThemeProvider theme,
  required StorageRecord record,
}) async {
  SalesAuthAction().downloadReceiptAction(
    context: context,
    action: () {
      showDialog(
        context: context,
        builder: (confirmDialog) {
          return ConfirmationAlert(
            theme: theme,
            title: 'Download Storage Record PDF',
            message:
                'You are about to download this storage record as a PDF. Are you sure you want to proceed?',
            action: () async {
              Navigator.of(confirmDialog).pop();
              try {
                final activeSettings = await AppPrinterService.loadSettings();
                final shop = returnShopProvider().userShop()!;
                final bytes = await buildStorageRecordPdfForSettings(
                  record: record,
                  shop: shop,
                  assets: DocShopAssets.current(),
                  settings: activeSettings,
                );
                final now = DateTime.now();
                final ref = record.shortRef;
                final fileName =
                    'storage_record_${ref}_${now.millisecondsSinceEpoch}';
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
                  'Error downloading storage record PDF: $e\n$s',
                );
              }
            },
          );
        },
      );
    },
  );
}

Future<void> printStorageRecord({
  required BuildContext context,
  required ThemeProvider theme,
  required StorageRecord record,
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
            title: 'Print Storage Record',
            message:
                'You are about to print this storage record receipt. Are you sure you want to proceed?',
            action: () async {
              Navigator.of(confirmDialog).pop();
              try {
                final activeSettings = await AppPrinterService.loadSettings();
                final shop = returnShopProvider().userShop()!;
                final assets = DocShopAssets.current();
                final ref = record.shortRef;
                if (activeSettings.documentType == AppPrintDocumentType.a4) {
                  final bytes = await buildStorageRecordA4Pdf(
                    record: record,
                    shop: shop,
                    assets: assets,
                    template: currentTemplate(
                      TemplateDocType.receipt,
                      TemplateFormat.a4,
                    ),
                  );
                  await AppPrinterService.printPdf(
                    onLayout: (_) async => bytes,
                    name: 'StorageRecord_$ref',
                    format: PdfPageFormat.a4,
                  );
                } else {
                  final template = currentTemplate(
                    TemplateDocType.receipt,
                    TemplateFormat.roll,
                  );
                  if (!safeContext.mounted) return;
                  await printRollLines(
                    context: safeContext,
                    shopPrintType: activeSettings.printerTypeInt,
                    lines:
                        (paper) => storageRecordRollLines(
                          record: record,
                          shop: shop,
                          assets: assets,
                          template: template,
                          paper: paper,
                        ),
                    rollPdf:
                        (type) => buildStorageRecordRollPdf(
                          record: record,
                          shop: shop,
                          assets: assets,
                          template: template,
                          printerType: type,
                        ),
                  );
                }
              } catch (e, s) {
                await mainLocalLog('Error printing storage record: $e\n$s');
              }
            },
          );
        },
      );
    },
  );
}
