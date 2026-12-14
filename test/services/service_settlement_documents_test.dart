import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart' show buildReceiptRollPdf;
import 'package:stockall/constants/invoice_print_and_download.dart'
    show buildInvoiceRollPdf;
import 'package:stockall/pages/customers/customer_details_page/components/customer_invoices_section.dart';
import 'package:stockall/pages/report/invoice_report/invoice_report_table/class/invoice_report_export_spec.dart';
import 'package:stockall/pages/report/invoice_report/invoice_report_table/class/invoice_report_table_logic.dart';
import 'package:stockall/pages/report/invoice_report/invoice_summary/class/invoice_summary_logic.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_report_main/class/item_sales_report_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_summary/class/receipts_report_summary_logic.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';
import 'package:stockall/services/printing/escpos_receipt.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';
import 'settlement_fixtures.dart';
import 'staff_services_fixtures.dart' show linesOf;

// What documents and reports say once the money on a cancelled service
// is settled: the rows add up to the saved total in every format, the
// refund has a document of its own, and reports show it as money given
// back, not as a sale.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpServiceSales();
    await loadServices([...allServices(), braiding(), nails()]);
  });
  tearDownAll(tearDownHotelHarness);

  final shop = docShopFrom(docs.shopOf(), reference: '00007');
  final fmt = docs.naira;

  // Cancels [name] on [invoice] (5,000 of it paid) and gives
  // [returned] of its deposit back; the shop keeps the rest.
  SettlementQuote settle(
    TempInvoice invoice,
    String name, {
    double paid = 5000,
    double? returned,
  }) {
    final line = lineOf(invoice.getItems(), name)
      ..serviceStatus = 'cancelled';
    final quote = invoiceSettlementQuote(invoice, line, paid: paid);
    final back = returned ?? quote.paid;
    settleInvoiceLine(
      invoice,
      line,
      ServiceSettlement(
        attempt: 1,
        choice: back > 0 ? SettlementChoice.refund : SettlementChoice.kept,
        onInvoice: true,
        full: quote.full,
        paid: quote.paid,
        returned: back,
        kept: quote.paid - back,
        bankShare: invoiceBankShare(invoice),
      ),
    );
    return quote;
  }

  TempMainReceipt refundOf(
    TempProductSaleRecord line, {
    TempMainReceipt? receipt,
    TempInvoice? invoice,
    double amount = 2500,
    SettlementQuote quote = const SettlementQuote(full: 10000, paid: 2500),
  }) => buildServiceRefundReceipt(
    line: line,
    receipt: receipt,
    invoice: invoice,
    number: '1042',
    choice: SettlementChoice.refund,
    quote: quote,
    amount: amount,
    method: PaymentMethods.cash,
    uuid: '70000000-0000-0000-0000-000000000001',
    createdAt: DateTime.now(),
    staffId: 'staff-a',
    staffName: 'Ada',
  );

  SalesDocument invoiceDoc(
    TempInvoice invoice, [
    List<TempMainReceipt> receipts = const [],
  ]) => invoiceDocument(
    invoice: invoice,
    records: invoice.getItems(),
    receipts: receipts,
    shop: shop,
    fmt: fmt,
  );
  SalesDocument receiptDoc(TempMainReceipt receipt) => receiptDocument(
    receipt: receipt,
    records: receipt.getItems(),
    staffName: 'Ada',
    shop: shop,
    fmt: fmt,
  );
  String roll(SalesDocument doc, PosPaper paper) =>
      buildRollEscPos(doc, fmt, paper: paper).preview;
  String field(SalesDocument doc, String label) =>
      doc.info.singleWhere((f) => f.label == label).value;
  String firstNote(SalesDocument doc) => doc.lines.first.notes.first;

  group('an invoice with a settled service', () {
    for (final vat in [0.0, 7.5]) {
      for (final discount in [0.0, 2000.0]) {
        for (final (label, returned) in [
          ('refunded', null),
          ('kept', 0.0),
          ('1,000 back', 1000.0),
        ]) {
          test('rows add up: $label, VAT $vat, discount $discount', () {
            final invoice = salonInvoice(
              'd-$vat-$discount-$label',
              vat: vat,
              discount: discount,
            );
            final quote = settle(invoice, 'Braiding', returned: returned);
            final doc = invoiceDoc(invoice);
            final t = doc.totals;
            expect(
              doc.lines.fold<double>(0, (sum, l) => sum + l.amount),
              closeTo(t.subtotal, 0.001),
            );
            expect(
              t.subtotal - t.itemDiscounts - t.discount + t.vat,
              closeTo(t.total, 0.001),
            );
            expect(
              t.total,
              closeTo(
                quote.full + quote.paid - (returned ?? quote.paid),
                0.001,
              ),
            );
            expect(doc.lines.first.unitPrice, 10000);
            // The invoice page, the roll PDF and ESC/POS read these.
            expect(
              invoice.getDiscountAmountForInvoice(),
              closeTo(t.discount, 0.001),
            );
            expect(invoice.getVATInvoice(), closeTo(t.vat, 0.001));
            expect(
              chargedInvoiceLines(
                invoice.getItems(),
              ).fold<double>(0, (sum, l) => sum + l.originalCost!),
              closeTo(invoice.getOriginalCostInvoice(), 0.001),
            );
          });
        }
      }
    }

    test('says what became of the money, in both papers too', () {
      final invoice = salonInvoice('say');
      settle(invoice, 'Braiding', returned: 1000);
      final doc = invoiceDoc(invoice);
      expect(
        firstNote(doc),
        'Cancelled - ₦1,000.00 refunded, ₦1,500.00 kept',
      );
      expect(doc.lines.first.amount, closeTo(1500, 0.001));
      expect(doc.lines.last.amount, 10000);
      for (final paper in PosPaper.values) {
        expect(roll(doc, paper), contains('Cancelled'));
      }
    });

    test('cancelled but not settled: marked, still charged', () {
      final invoice = salonInvoice('open');
      lineOf(invoice.getItems(), 'Braiding').serviceStatus = 'cancelled';
      final doc = invoiceDoc(invoice);
      expect(firstNote(doc), 'Cancelled');
      expect(doc.lines.first.amount, 10000);
      expect(doc.totals.total, 20000);
      expect(field(doc, 'Status'), 'Unpaid');
    });

    test('the saved lines are not changed by printing', () {
      final invoice = salonInvoice('same');
      settle(invoice, 'Braiding');
      chargedInvoiceLines(invoice.getItems());
      final line = lineOf(invoice.getItems(), 'Braiding');
      expect((line.originalCost, line.revenue), (10000, 10000));
    });
  });

  // Nothing charged any more: both services given back.
  TempInvoice cancelledInvoice(String uuid) {
    final invoice = salonInvoice(uuid);
    settle(invoice, 'Braiding');
    settle(invoice, 'Nails', paid: 2500);
    return invoice;
  }

  group('an invoice with everything cancelled reads Cancelled', () {
    test('on the document', () {
      final invoice = cancelledInvoice('all-off');
      final pay = paymentOn(salonInvoice('all-off'), 5000);
      final back = [
        for (final line in invoice.getItems())
          refundOf(line, invoice: invoice),
      ];
      final doc = invoiceDoc(invoice, [pay, ...back]);
      expect(doc.totals.total, 0);
      expect(doc.totals.paid, 0);
      expect(field(doc, 'Status'), 'Cancelled');
    });

    test('in the invoice report and its summary', () {
      final rows = InvoiceReportRowBuilder.buildAll(
        invoices: [
          cancelledInvoice('r-off'),
          salonInvoice('r-on'),
        ],
        allReceipts: const [],
        allProductSales: const [],
        customerMap: const {},
      );
      expect(rows.first.invoiceTotal, closeTo(0, 0.001));
      expect(rows.first.cost, closeTo(0, 0.001));
      expect(invoiceStatusLabel(rows.first.status), 'Cancelled');
      expect(invoiceStatusLabel(rows.last.status), 'Unpaid');
    });

    test('in the summary, as a status of its own', () {
      final r = InvoiceSummaryBuilder.build(
        allRows: InvoiceReportRowBuilder.buildAll(
          invoices: [cancelledInvoice('s-off'), salonInvoice('s-on')],
          allReceipts: const [],
          allProductSales: const [],
          customerMap: const {},
        ),
        allReceipts: const [],
        period: InvoiceSummaryPeriod.allTime,
        businessNow: DateTime.now(),
        departmentsEnabled: false,
        bulkSaleEnabled: false,
      );
      expect({
        for (final s in r.statusSummaries) s.statusName: s.invoiceCount,
      }, {
        'Fully Paid': 0,
        'Partially Paid': 0,
        'Unpaid': 1,
        'Cancelled': 1,
      });
    });
  });

  test('a paid receipt keeps its total and says what went back', () {
    final receipt = salonReceipt('paid-1');
    lineOf(receipt.items!, 'Braiding')
      ..serviceStatus = 'no_show'
      ..serviceSettlement =
          const ServiceSettlement(
            attempt: 1,
            choice: SettlementChoice.account,
            onInvoice: false,
            full: 10000,
            paid: 10000,
            returned: 4000,
            kept: 6000,
          ).toJson();
    final doc = receiptDoc(receipt);
    expect(doc.totals.total, 20000);
    expect(doc.lines.first.amount, 10000);
    expect(
      firstNote(doc),
      'No Show - ₦4,000.00 moved to account, ₦6,000.00 kept',
    );
  });

  test('the refund has a document of its own', () {
    final invoice = salonInvoice('ref-1');
    final refund = refundOf(
      lineOf(invoice.getItems(), 'Braiding'),
      invoice: invoice,
    );
    final doc = receiptDoc(refund);
    expect(doc.titleLine, 'Service Refund for Invoice #1042');
    expect(doc.totals.total, -2500);
    expect(doc.lines.single.name, 'Braiding');
    expect(
      [for (final row in salesDocumentTotalRows(doc, fmt)) row.label],
      ['Amount refunded'],
    );
    for (final paper in PosPaper.values) {
      final text = roll(doc, paper);
      expect(text, contains('Service Refund'));
      expect(text, contains('2,500'));
    }
  });

  group('reports', () {
    test('the receipts report: a Service Refund, netted, not a sale', () {
      final sale = salonReceipt('rep-1');
      final refund = refundOf(
        lineOf(sale.items!, 'Braiding'),
        receipt: sale,
        amount: 4000,
        quote: const SettlementQuote(full: 10000, paid: 10000),
      );
      final rows = ReceiptsReportRowBuilder.buildAll(
        receipts: [sale, refund],
        legacySales: const [],
      );
      final row = rows.last;
      expect(row.type, ReceiptType.serviceRefund);
      expect(row.type.label, 'Service Refund');
      expect(row.countsAsReceipt, isFalse);
      expect(row.hidesDocumentTotals, isTrue);
      expect(row.revenue, -4000);
      expect(row.items, 0);
      // 40% of the sale's cost (1,000) comes back with the money.
      expect(row.profit, closeTo(-3600, 0.001));
      expect(rows.fold<double>(0, (sum, r) => sum + r.revenue), 16000);

      final types = ReceiptsSummaryBuilder.types(rows);
      expect(
        {for (final t in types) t.type.label: t.value},
        {
          'Sales': 20000.0,
          'Invoice Payment': 0.0,
          'Order Delivery': 0.0,
          'Service Refund': -4000.0,
        },
      );
    });

    test('a room booking\'s refund is still a Booking Refund', () {
      final sale = salonReceipt('rep-2');
      final refund = refundOf(lineOf(sale.items!, 'Nails'), receipt: sale)
        ..bookingUuid = 'booking-1';
      expect(
        ReceiptsReportClassifier.type(refund),
        ReceiptType.bookingRefund,
      );
    });

    test('the item report takes it off the service, with no quantity', () {
      final sale = salonReceipt('rep-3');
      final rows = ItemSalesRowBuilder.buildAll(
        receipts: [
          sale,
          refundOf(
            lineOf(sale.items!, 'Braiding'),
            receipt: sale,
            amount: 4000,
            quote: const SettlementQuote(full: 10000, paid: 10000),
          ),
        ],
        legacySales: const [],
        productsByUuid: const {},
        categoryNameByUuid: const {},
      ).where((r) => r.itemName == 'Braiding');
      expect(rows.fold<double>(0, (sum, r) => sum + r.revenue), 6000);
      expect(rows.fold<double>(0, (sum, r) => sum + r.quantity), 1);
    });

    test('Services by Staff: kept money doesn\'t count for the others', () {
      // 5,000 paid, 2,500 of it kept for Braiding: 2,500 is paid on
      // Nails, and 7,500 is still owed.
      final invoice = salonInvoice('staff-1');
      final pay = paymentOn(invoice, 5000);
      settle(invoice, 'Braiding', returned: 0);
      final lines = linesOf(invoices: [invoice], receipts: [pay]);
      expect(lines.single.sold.serviceName, 'Nails');
      expect(lines.single.unpaid, closeTo(7500, 0.001));
    });

    test('Services by Staff: given back, the same 7,500 is owed', () {
      final invoice = salonInvoice('staff-2');
      final pay = paymentOn(invoice, 5000);
      final line = lineOf(invoice.getItems(), 'Braiding');
      settle(invoice, 'Braiding');
      final lines = linesOf(
        invoices: [invoice],
        receipts: [pay, refundOf(line, invoice: invoice)],
      );
      expect(lines.single.unpaid, closeTo(7500, 0.001));
    });
  });

  testWidgets('the roll PDFs and direct prints', (tester) async {
    late BuildContext context;
    await pumpSales(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    final printShop = ShopProvider().userShops.first;
    final invoice = salonInvoice('prints');
    settle(invoice, 'Braiding', returned: 1000);
    final refund = refundOf(
      lineOf(invoice.getItems(), 'Braiding'),
      invoice: invoice,
    );
    for (final type in [1, 2]) {
      final text =
          buildInvoiceEscPos(
            invoice: invoice,
            records: invoice.getItems(),
            staffName: 'Ada',
            shop: printShop,
            context: context,
            printerType: type,
            printLogo: false,
          ).preview.replaceAll(RegExp(r'\s+'), ' ');
      expect(text, contains('Cancelled - '));
      expect(text, contains('1,500'));
      expect(text, contains('11,500'));
      final pdfs = await tester.runAsync<List<Uint8List>>(
        () async => [
          await buildInvoiceRollPdf(
            invoice: invoice,
            receipts: const [],
            records: invoice.getItems(),
            staffName: 'Ada',
            shop: printShop,
            context: context,
            printerType: type,
          ),
          await buildReceiptRollPdf(
            receipt: refund,
            records: refund.getItems(),
            staffName: 'Ada',
            shop: printShop,
            context: context,
            printerType: type,
          ),
        ],
      );
      for (final pdf in pdfs!) {
        expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      }
    }
  });

  testWidgets('the customer\'s invoice list reads Cancelled', (tester) async {
    await pumpSales(
      tester,
      Column(
        children: [
          InvoicePaymentStatusWidget(
            invoice: cancelledInvoice('cust-off'),
          ),
        ],
      ),
    );
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Paid'), findsNothing);
  });
}
