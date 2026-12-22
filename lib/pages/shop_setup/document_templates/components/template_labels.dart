import 'package:flutter/material.dart';
import 'package:stockall/classes/document_templates/document_template.dart';

// Names, icons and one-line summaries for the template pages.

String templateDocTypeLabel(TemplateDocType type) => switch (type) {
  TemplateDocType.invoice => 'Invoice',
  TemplateDocType.purchase => 'Purchase',
  TemplateDocType.order => 'Order',
  TemplateDocType.receipt => 'Receipt',
  TemplateDocType.expense => 'Expenses',
  TemplateDocType.docket => 'Dockets',
  TemplateDocType.report => 'Reports',
  TemplateDocType.booking => 'Booking',
  TemplateDocType.service => 'Services',
};

String templateDocTypeDescription(TemplateDocType type) => switch (type) {
  TemplateDocType.invoice => 'Invoices and their payments',
  TemplateDocType.purchase => 'Purchase records and purchase payments',
  TemplateDocType.order => 'Sales orders and deliveries',
  TemplateDocType.receipt => 'Sales receipts',
  TemplateDocType.expense => 'Expense records',
  TemplateDocType.docket => 'Order dockets from the Sales page',
  TemplateDocType.report => 'Every report, customer and staff record',
  TemplateDocType.booking => 'Booking receipts and booking summaries',
  TemplateDocType.service => 'Service receipts and service record summaries',
};

IconData templateDocTypeIcon(TemplateDocType type) => switch (type) {
  TemplateDocType.invoice => Icons.request_quote_outlined,
  TemplateDocType.purchase => Icons.shopping_cart_outlined,
  TemplateDocType.order => Icons.assignment_outlined,
  TemplateDocType.receipt => Icons.receipt_long_outlined,
  TemplateDocType.expense => Icons.account_balance_wallet_outlined,
  TemplateDocType.docket => Icons.confirmation_number_outlined,
  TemplateDocType.report => Icons.bar_chart_outlined,
  TemplateDocType.booking => Icons.hotel_outlined,
  TemplateDocType.service => Icons.room_service_outlined,
};

String templateFormatLabel(TemplateFormat format) =>
    format == TemplateFormat.a4 ? 'A4' : 'Receipt roll';

String templateLayoutLabel(TemplateLayout layout) => switch (layout) {
  TemplateLayout.standard => 'Standard',
  TemplateLayout.centred => 'Centred',
  TemplateLayout.compact => 'Compact',
  TemplateLayout.left => 'Left-aligned',
};

String templateLayoutHint(TemplateLayout layout) => switch (layout) {
  TemplateLayout.standard => 'Logo left, contacts right',
  TemplateLayout.centred => 'Everything in the middle',
  TemplateLayout.compact => 'Logo and name side by side',
  TemplateLayout.left => 'Everything on the left',
};

String templateLogoSizeLabel(TemplateLogoSize size) => switch (size) {
  TemplateLogoSize.small => 'Small',
  TemplateLogoSize.medium => 'Medium',
  TemplateLogoSize.large => 'Large',
};

// e.g. "Logo + name · Standard".
String templateSummary(DocumentTemplate template) {
  final brand =
      template.showLogo && template.showName
          ? 'Logo + name'
          : template.showLogo
          ? 'Logo only'
          : 'Name only';
  return '$brand · ${templateLayoutLabel(template.templateLayout)}';
}

const List<String> closingRemarkSuggestions = [
  'Thank you for shopping with us',
  'No refund, please',
  'Goods sold are not returnable',
  'Thank you for your business',
];
