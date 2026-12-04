import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';

// Pure rules for document templates: which layouts each format offers,
// the default remark, and the template a shop gets before it has saved
// one. legacyDocumentTemplate follows the same rules as the backfill in
// supabase/migrations/20261205120000_add_document_templates.sql, so a
// shop looks the same whether its row came from the backfill or not.

const String defaultClosingRemark = 'Thank you for shopping with us';

const List<TemplateLayout> a4Layouts = [
  TemplateLayout.standard,
  TemplateLayout.centred,
  TemplateLayout.compact,
];

const List<TemplateLayout> rollLayouts = [
  TemplateLayout.centred,
  TemplateLayout.left,
];

List<TemplateLayout> layoutsFor(TemplateFormat format) =>
    format == TemplateFormat.a4 ? a4Layouts : rollLayouts;

TemplateLayout defaultLayoutFor(TemplateFormat format) =>
    format == TemplateFormat.a4
        ? TemplateLayout.standard
        : TemplateLayout.centred;

// Dockets and reports never showed a logo, contacts or social handles
// the way the sales documents did.
bool _isDocketOrReport(TemplateDocType type) =>
    type == TemplateDocType.docket || type == TemplateDocType.report;

String? _text(String? value) {
  final trimmed = value?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

// The template a shop prints with before it has saved one, from the
// receipt settings on its shop row:
// - receipt, invoice, order, purchase, expense: the shop's logo, name,
//   contact and social switches;
// - docket: name only, as the docket printed it;
// - report: name, address, phone and email (shown when unset, as the
//   report exports did), no logo;
// - remark: the shop's footer text, or the usual thank-you line for
//   receipts, invoices, orders and dockets; none for reports.
DocumentTemplate legacyDocumentTemplate({
  required int shopId,
  required TempShopClass? shop,
  required TemplateDocType type,
  required TemplateFormat format,
}) {
  final docketOrReport = _isDocketOrReport(type);
  final docket = type == TemplateDocType.docket;
  final report = type == TemplateDocType.report;

  final bool showAddress;
  final bool showPhone;
  if (docket) {
    showAddress = false;
    showPhone = false;
  } else if (report) {
    showAddress = shop?.showAddress ?? true;
    showPhone = shop?.showPhone ?? true;
  } else {
    showAddress = shop?.showAddress ?? false;
    showPhone = shop?.showPhone ?? false;
  }

  final bottomText = _text(shop?.bottomText);
  final String? remark = switch (type) {
    TemplateDocType.receipt ||
    TemplateDocType.invoice ||
    TemplateDocType.order ||
    TemplateDocType.docket => bottomText ?? defaultClosingRemark,
    TemplateDocType.purchase || TemplateDocType.expense => bottomText,
    TemplateDocType.report => null,
  };

  return DocumentTemplate(
    shopId: shopId,
    documentType: type.name,
    format: format.name,
    layout: defaultLayoutFor(format).name,
    showLogo: !docketOrReport,
    showName: docketOrReport ? true : (shop?.showShopName ?? true),
    logoSize: TemplateLogoSize.medium.name,
    showAddress: showAddress,
    showPhone: showPhone,
    showEmail: docket ? false : (shop?.showEmail ?? true),
    showFacebook: !docketOrReport && (shop?.showFacebookTop ?? false),
    showInstagram: !docketOrReport && (shop?.showInstaTop ?? false),
    closingRemark: remark,
  );
}

// A template made safe to print and store: a layout its format offers,
// the logo or the name on (never neither), and a trimmed remark.
DocumentTemplate normalizedTemplate(DocumentTemplate template) {
  final format = template.templateFormat;
  final layout =
      layoutsFor(format).contains(template.templateLayout)
          ? template.templateLayout
          : defaultLayoutFor(format);
  return template.copyWith(
    layout: layout.name,
    logoSize: template.templateLogoSize.name,
    showName: template.showLogo ? template.showName : true,
    closingRemark: _text(template.closingRemark),
    clearClosingRemark: _text(template.closingRemark) == null,
  );
}
