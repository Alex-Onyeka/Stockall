import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/services/documents/booking_roll_pdf.dart';
import 'package:stockall/services/documents/docket_document.dart';
import 'package:stockall/services/documents/document_line_groups.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';

// The template editor's preview: a sample document of the template's
// kind, drawn with the same header, logo and remark builders the real
// documents use. Only the lines, totals and dates are made up.

final DateTime _sampleDate = DateTime(2026, 12, 4, 14, 35);

const String _sampleNumber = '000124';

const String expenseDocumentTitle = 'EXPENSE';

// [service]: receipts, invoices and orders also sell a service, so
// the preview shows the Items and Services sections.
List<DocLine> _sampleLines({bool order = false, bool service = false}) => [
  DocLine(
    name: 'Rice (50kg bag)',
    quantity: 2,
    unit: 'Bags',
    unitPrice: 45000,
    amount: 90000,
    delivered: order ? 1 : null,
    outstanding: order ? 1 : null,
  ),
  DocLine(
    name: 'Vegetable oil (5L)',
    quantity: 3,
    unit: 'Kegs',
    unitPrice: 12500,
    amount: 37500,
    delivered: order ? 3 : null,
    outstanding: order ? 0 : null,
  ),
  DocLine(
    name: 'Sugar',
    quantity: 4,
    unit: 'Packs',
    unitPrice: 1500,
    amount: 6000,
    delivered: order ? 0 : null,
    outstanding: order ? 4 : null,
  ),
  if (service)
    DocLine(
      name: 'Installation',
      quantity: 2.5,
      unit: 'Hour',
      unitPrice: 4000,
      amount: 10000,
      delivered: order ? 1 : null,
      outstanding: order ? 1.5 : null,
      isService: true,
    ),
];

const double _sampleItemsTotal = 133500;
const double _sampleServiceTotal = 10000;

// A sample booking payment receipt, built by the real mapper from a
// sample booking (Room 101, two nights, a part payment).
SalesDocument sampleBookingReceiptDocument(
  DocShop shop,
  DocFormat fmt, {
  String? remark,
}) {
  final booking = BookingRecord(
    uuid: '61112222-3333-4444-5555-666677778888',
    shopId: 0,
    roomUuid: 'sample-room',
    roomName: 'Room 101',
    customerName: 'Chioma Obi',
    start: DateTime(2026, 12, 4, 12),
    end: DateTime(2026, 12, 6, 12),
    bookingType: BookingType.fullTime,
    billedHours: 48,
    subtotal: 100000,
    amount: 100000,
    createdAt: _sampleDate,
    amountPaid: 0,
  );
  return receiptDocument(
    receipt: buildBookingPaymentReceipt(
      booking: booking,
      entries: [PaymentEntry(method: PaymentMethods.cash, amount: 60000)],
      uuid: '71112222-3333-4444-5555-666677778888',
      createdAt: _sampleDate,
      staffId: null,
      staffName: 'Tunde Bello',
    ),
    records: const [],
    staffName: 'Tunde Bello',
    shop: shop,
    fmt: fmt,
    footerText: remark,
  );
}

// A sample service payment receipt, built for the Services template preview.
SalesDocument sampleServiceReceiptDocument(
  DocShop shop,
  DocFormat fmt, {
  String? remark,
}) {
  return SalesDocument(
    type: DocType.receipt,
    receiptKind: DocReceiptKind.servicePayment,
    title: receiptDocumentTitle,
    titleLine: 'Payment for Service #7A2C1B',
    number: _sampleNumber,
    date: _sampleDate,
    shop: shop,
    info: const [
      DocField('Receipt No', _sampleNumber),
      DocField('Date', '4 Dec 2026, 02:35 PM'),
      DocField('Staff', 'Tunde Bello'),
      DocField('Service No', '7A2C1B'),
      DocField('Service', 'Full Spa Treatment'),
      DocField('Customer', 'Chioma Obi'),
    ],
    lines: const [
      DocLine(
        name: 'Full Spa Treatment',
        quantity: 1,
        unit: 'Service',
        unitPrice: 35000,
        amount: 35000,
        isService: true,
      ),
    ],
    totals: const DocTotals(
      subtotal: 35000,
      itemDiscounts: 0,
      discount: 0,
      discountLabel: 'Discount',
      vatRate: null,
      vat: 0,
      total: 35000,
      receiptBalance: 0,
    ),
    payments: [
      DocPayment(
        method: 'Cash',
        amount: 35000,
        date: _sampleDate,
        staff: 'Tunde Bello',
      ),
    ],
    footerText: remark,
  );
}

// A sample receipt, invoice, order, purchase or expense with the shop's
// header and the template's remark. A booking is a booking payment
// receipt (sampleBookingReceiptDocument); a service is a service payment
// receipt (sampleServiceReceiptDocument).
SalesDocument sampleSalesDocument(
  TemplateDocType type,
  DocShop shop, {
  String? remark,
  DocFormat? fmt,
}) {
  if (type == TemplateDocType.booking) {
    return sampleBookingReceiptDocument(
      shop,
      fmt ?? DocFormat(currency: ''),
      remark: remark,
    );
  }
  if (type == TemplateDocType.service) {
    return sampleServiceReceiptDocument(
      shop,
      fmt ?? DocFormat(currency: ''),
      remark: remark,
    );
  }
  final docType = switch (type) {
    TemplateDocType.invoice => DocType.invoice,
    TemplateDocType.order => DocType.order,
    TemplateDocType.purchase || TemplateDocType.expense => DocType.purchase,
    _ => DocType.receipt,
  };
  final title = switch (type) {
    TemplateDocType.invoice => invoiceDocumentTitle,
    TemplateDocType.order => orderDocumentTitle,
    TemplateDocType.purchase => purchaseDocumentTitle,
    TemplateDocType.expense => expenseDocumentTitle,
    _ => receiptDocumentTitle,
  };
  final numberLabel = switch (type) {
    TemplateDocType.invoice => 'Invoice No',
    TemplateDocType.order => 'Order No',
    TemplateDocType.purchase => 'Purchase No',
    TemplateDocType.expense => 'Expense No',
    _ => 'Receipt No',
  };
  final counterpart = switch (type) {
    TemplateDocType.purchase => const DocField('Supplier', 'Ade Wholesale'),
    TemplateDocType.expense => const DocField('Category', 'Supplies'),
    _ => const DocField('Customer', 'Chioma Obi'),
  };
  final partPaid =
      type == TemplateDocType.invoice || type == TemplateDocType.order;
  final withService = docType != DocType.purchase;
  final total =
      _sampleItemsTotal + (withService ? _sampleServiceTotal : 0);
  return SalesDocument(
    type: docType,
    title: title,
    number: _sampleNumber,
    date: _sampleDate,
    shop: shop,
    info: [
      DocField(numberLabel, _sampleNumber),
      const DocField('Date', '4 Dec 2026, 02:35 PM'),
      const DocField('Staff', 'Tunde Bello'),
      counterpart,
    ],
    status: partPaid ? DocPaymentStatus.partPaid : null,
    lines: _sampleLines(
      order: type == TemplateDocType.order,
      service: withService,
    ),
    totals: DocTotals(
      subtotal: total,
      itemDiscounts: 0,
      discount: 0,
      discountLabel: 'Discount',
      vatRate: null,
      vat: 0,
      total: total,
      paid: partPaid ? 50000 : null,
      balance: partPaid ? total - 50000 : null,
    ),
    payments: [
      DocPayment(
        method: 'Cash',
        amount: partPaid ? 50000 : total,
        date: _sampleDate,
        staff: 'Tunde Bello',
      ),
    ],
    footerText: remark,
  );
}

// The A4 page of a sample document.
DocLayout sampleA4Layout(
  TemplateDocType type,
  DocShop shop,
  DocFormat fmt, {
  String? remark,
}) {
  final text = remark?.trim();
  final remarkSections = [
    if (text != null && text.isNotEmpty) DocRemarkSection(text),
  ];
  switch (type) {
    case TemplateDocType.docket:
      // The real A4 docket (a bill) with sample items.
      return docketA4Layout(
        withTotals: true,
        shop: shop,
        info: DocketInfo(
          department: 'Main Bar',
          staff: 'Tunde Bello',
          waiter: 'Ngozi',
          table: 'TABLE 4',
          ticketNo: '3F2A1',
          date: _sampleDate,
        ),
        lines: const [
          DocketLine(name: 'Jollof rice', quantity: 2, amount: 7000),
          DocketLine(name: 'Grilled chicken', quantity: 2, amount: 9000),
          DocketLine(name: 'Chapman', quantity: 3, amount: 4500),
        ],
        totals: [
          DocTotalRow('Subtotal', fmt.money(20500)),
          DocTotalRow('Total', fmt.money(20500), emphasize: true),
        ],
        remark: remark,
        fmt: fmt,
      );
    case TemplateDocType.report:
      return DocLayout(
        title: 'GENERAL REPORT',
        sections: [
          DocHeaderSection(shop),
          const DocTitleSection(
            'GENERAL REPORT',
            subtitle: '1 Dec 2026 - 4 Dec 2026',
          ),
          const DocInfoBoxSection('Report Details', [
            DocField('Period', '1 Dec 2026 - 4 Dec 2026'),
            DocField('Generated by', 'Tunde Bello'),
          ]),
          const DocBandSection('Summary'),
          DocTableSection(
            const [
              DocColumn('Item', flex: 6),
              DocColumn('Value', flex: 4, align: DocAlign.right),
            ],
            [
              DocRow(['Total sales', fmt.money(1250000)]),
              DocRow(['Total expenses', fmt.money(310000)]),
              DocRow(['Receipts', '86']),
              DocRow(['Items sold', '412']),
            ],
          ),
          ...remarkSections,
        ],
        footer: const DocFooter(left: 'Generated: 4 Dec 2026, 02:35 PM'),
      );
    default:
      // The real sales layout, which ends with the remark.
      return salesDocumentLayout(
        sampleSalesDocument(type, shop, remark: remark, fmt: fmt),
        fmt,
      );
  }
}

// A sample document's roll PDF at [paper] width.
Future<Uint8List> sampleRollPdf(
  TemplateDocType type,
  DocShop shop,
  DocFormat fmt, {
  required PosPaper paper,
  required DocFonts fonts,
  String? remark,
}) {
  final narrow = paper == PosPaper.mm58;
  // Booking and service receipt rolls use the real roll PDF builder.
  if (type == TemplateDocType.booking) {
    return buildBookingRollPdf(
      sampleBookingReceiptDocument(shop, fmt, remark: remark),
      fmt,
      printerType: narrow ? 1 : 2,
      fonts: fonts,
    );
  }
  if (type == TemplateDocType.service) {
    return buildBookingRollPdf(
      sampleServiceReceiptDocument(shop, fmt, remark: remark),
      fmt,
      printerType: narrow ? 1 : 2,
      fonts: fonts,
    );
  }
  final textSize = narrow ? 7.0 : 9.0;
  final regular = pw.TextStyle(font: fonts.regular, fontSize: textSize);
  final boldStyle = pw.TextStyle(font: fonts.bold, fontSize: textSize);
  final totalStyle = pw.TextStyle(
    font: fonts.bold,
    fontSize: narrow ? 8.0 : 10.0,
  );

  pw.Widget row(String left, String right, {pw.TextStyle? style}) =>
      pw.Row(
        children: [
          pw.Expanded(child: pw.Text(left, style: style ?? regular)),
          pw.Text(right, style: style ?? regular),
        ],
      );
  pw.Widget divider() => pw.Divider(thickness: 0.5, height: 6);

  final List<pw.Widget> body;
  final String title;
  switch (type) {
    case TemplateDocType.docket:
      title = 'DOCKET';
      body = [
        pw.Text('MAIN BAR', style: boldStyle),
        row('Waiter', 'Ngozi'),
        row('Table', 'Table 4'),
        row('Ticket No.', '3F2A1'),
        row('Date', '4 Dec 2026, 02:35 PM'),
        divider(),
        row('2 x Jollof rice', fmt.money(7000)),
        row('2 x Grilled chicken', fmt.money(9000)),
        row('3 x Chapman', fmt.money(4500)),
        divider(),
        row('TOTAL', fmt.money(20500), style: totalStyle),
      ];
    case TemplateDocType.report:
      title = 'GENERAL REPORT';
      body = [
        pw.Text('1 Dec 2026 - 4 Dec 2026', style: regular),
        row('By', 'Tunde Bello'),
        divider(),
        row('Total sales', fmt.money(1250000)),
        row('Total expenses', fmt.money(310000)),
        row('Receipts', '86'),
        row('Items sold', '412'),
      ];
    default:
      final doc = sampleSalesDocument(type, shop);
      title = doc.title;
      body = [
        pw.Text('No. ${doc.number}', style: regular),
        for (final field in doc.info.skip(1))
          row(field.label, field.value),
        divider(),
        for (final group in docLineGroups(doc.lines, (l) => l.isService)) ...[
          if (group.heading != null)
            pw.Text(group.heading!.toUpperCase(), style: boldStyle),
          for (final line in group.lines) ...[
            pw.Text(line.name, style: boldStyle),
            row(
              '${line.isService ? line.quantityText(fmt) : fmt.number(line.quantity)} x ${fmt.money(line.unitPrice ?? 0)}',
              fmt.money(line.amount),
            ),
          ],
        ],
        divider(),
        for (final total in salesDocumentTotalRows(doc, fmt))
          row(
            total.label,
            total.value,
            style: total.emphasize ? totalStyle : regular,
          ),
      ];
  }

  final document = pw.Document(theme: fonts.theme);
  document.addPage(
    pw.Page(
      pageTheme: docPageTheme(
        pageFormat:
            narrow ? PdfPageFormat.roll57 : PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.fromLTRB(6, 8, 6, 12),
      ),
      build:
          (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              rollPdfHeader(
                shop,
                regular: fonts.regular,
                bold: fonts.bold,
                narrow: narrow,
              ),
              divider(),
              pw.Center(child: pw.Text(title, style: totalStyle)),
              pw.SizedBox(height: 3),
              ...body,
              pw.SizedBox(height: 8),
              rollPdfRemark(
                remark,
                shop,
                bold: fonts.bold,
                narrow: narrow,
              ),
            ],
          ),
    ),
  );
  return document.save();
}

// The preview PDF for [template]: an A4 page or a roll.
Future<Uint8List> templatePreviewPdf({
  required DocumentTemplate template,
  required TempShopClass shop,
  required PosPaper paper,
  Uint8List? logo,
  bool logoIsWide = false,
  String? reference,
  DocFonts? fonts,
}) async {
  final loaded = fonts ?? await DocFonts.load();
  final docShop = docShopFromTemplate(
    shop,
    template,
    logo: logo,
    logoIsWide: logoIsWide,
    reference: reference,
  );
  final fmt = DocFormat(currency: shop.currency);
  if (template.templateFormat == TemplateFormat.roll) {
    return sampleRollPdf(
      template.type,
      docShop,
      fmt,
      paper: paper,
      fonts: loaded,
      remark: template.closingRemark,
    );
  }
  final layout = sampleA4Layout(
    template.type,
    docShop,
    fmt,
    remark: template.closingRemark,
  );
  return buildA4LayoutDocument(layout, fonts: loaded).save();
}
