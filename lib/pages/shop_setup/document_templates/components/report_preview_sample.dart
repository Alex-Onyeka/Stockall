import 'dart:typed_data';

import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/pages/report/components/export/report_document_parts.dart'
    as report;
import 'package:stockall/pages/report/components/export/report_export_resolve.dart';
import 'package:stockall/pages/report/components/export/report_export_spec.dart';
import 'package:stockall/pages/report/components/export/report_pdf_builder.dart';
import 'package:stockall/pages/report/components/export/report_roll_builder.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';

// The Reports template preview: a small sample report drawn by the real
// report builders (A4 PDF and roll PDF), with the header and remark the
// template gives, as every report export prints them.

final DateTime _sampleDate = DateTime(2026, 12, 4, 14, 35);

ReportExportSpec sampleReportSpec() => ReportExportSpec(
  reportName: 'General Report',
  fileSlug: 'general_report',
  period: const ExportPeriod(label: '1 Dec 2026 - 4 Dec 2026'),
  sections: [
    ExportSummarySection(
      title: 'Summary',
      metrics: const [
        ExportMetric(label: 'Total sales', value: 1250000),
        ExportMetric(label: 'Total expenses', value: 310000),
        ExportMetric(
          label: 'Receipts',
          value: 86,
          format: ExportFormat.integer,
        ),
        ExportMetric(
          label: 'Items sold',
          value: 412,
          format: ExportFormat.integer,
        ),
      ],
    ),
  ],
);

// The context the export button builds (exportContext), with the
// template's header: address with city and state, no shop ID.
ExportContext sampleReportContext({
  required DocumentTemplate template,
  required TempShopClass shop,
  Uint8List? logo,
  bool logoIsWide = false,
}) {
  final header = ReportTemplateHeader(
    shop: docShopFromTemplate(
      shop,
      template,
      logo: logo,
      logoIsWide: logoIsWide,
      addressWithCityAndState: true,
    ),
    remark: template.closingRemark,
  );
  return ExportContext(
    shopName: shop.name.trim(),
    currencySymbol: shop.currency,
    generatedBy: 'Tunde Bello',
    generatedAt: _sampleDate,
    shopDetails: header.shop.contactLines,
    a4Header: header,
    rollHeader: header,
  );
}

Future<Uint8List> reportPreviewPdf({
  required DocumentTemplate template,
  required TempShopClass shop,
  required PosPaper paper,
  Uint8List? logo,
  bool logoIsWide = false,
  DocFonts? fonts,
}) async {
  final loaded = fonts ?? await DocFonts.load();
  final reportFonts = report.DocFonts(
    regular: loaded.regular,
    bold: loaded.bold,
  );
  final spec = sampleReportSpec();
  final ctx = sampleReportContext(
    template: template,
    shop: shop,
    logo: logo,
    logoIsWide: logoIsWide,
  );
  if (template.templateFormat == TemplateFormat.roll) {
    final rollPaper =
        paper == PosPaper.mm58 ? RollPaper.mm58 : RollPaper.mm80;
    return buildRollPdf(
      buildRollLines(spec, ctx, paper: rollPaper),
      rollPaper,
      fonts: reportFonts,
    );
  }
  return buildReportPdf(resolveExport(spec, ctx), fonts: reportFonts);
}
