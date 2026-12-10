import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_quantity_label.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart' show buildReceiptRollPdf;
import 'package:stockall/constants/invoice_print_and_download.dart'
    show buildInvoiceRollPdf;
import 'package:stockall/constants/order_print_and_download.dart'
    show buildOrderRollPdf;
import 'package:stockall/constants/sales_docket_print_download.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/services/documents/a4_document_pdf.dart';
import 'package:stockall/services/documents/docket_document.dart';
import 'package:stockall/services/documents/document_line_groups.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/documents/template_preview_samples.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';
import 'package:stockall/services/printing/escpos_receipt.dart';
import 'package:stockall/services/printing/printer_service_mobile.dart'
    show generateStyledInvoice, generateStyledReceipt;

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 5: every printed document lists a document's items and
// services apart ("Items" and "Services" headings) when it has both,
// and one list otherwise. A service's quantity reads as on screen
// ("2.5 Hours"). Totals are unchanged; the status is never printed.
//
// The PDFs embed their fonts, so their text can't be read back: the
// A4 page is checked through its layout (the sections the PDF kit
// draws), and each roll PDF through its ESC/POS twin, which prints
// the same groups and labels; every PDF is also built.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 2 Soda (₦1,000) and 2.5 hours of Consultation (₦12,500).
  List<TempProductSaleRecord> soldLines({
    double soda = 2,
    double hours = 2.5,
    String? receiptUuid = docs.receiptUuid,
    String? invoiceUuid,
  }) => sales.buildSaleRecords(
    cartItems: [
      if (soda > 0) sodaLine(soda, uuid: 'doc-soda'),
      if (hours > 0)
        serviceCartLine(service: consultation(), quantity: hours, uuid: 'doc-svc'),
    ],
    createdAt: docs.soldAt,
    shopId: 1,
    staffId: 'staff-a',
    staffName: 'Ada',
    customerUuid: null,
    customerName: null,
    departmentName: null,
    departmentUuid: null,
    receiptUuid: invoiceUuid == null ? receiptUuid : null,
    invoiceUuid: invoiceUuid,
  );

  double total(List<TempProductSaleRecord> lines) =>
      lines.fold(0, (sum, l) => sum + l.revenue);

  TempMainReceipt receiptWith(List<TempProductSaleRecord> lines) =>
      docs.receiptOf(cash: total(lines), originalCost: total(lines))
        ..items = lines;

  TempInvoice invoiceWith(List<TempProductSaleRecord> lines) =>
      docs.invoiceOf(total: total(lines), originalCost: total(lines))
        ..items = lines;

  // 2 Soda delivered in full; 2.5 hours, 1 delivered.
  List<OrderItems> orderLines({bool soda = true, bool service = true}) => [
    if (soda)
      docs.orderLine(
          name: 'Managed Soda',
          quantity: 2,
          remaining: 0,
          originalCostPerBase: 500,
          units: [sodaUnit.copyWith()],
          unitUuid: sodaUnit.uuid,
        )
        ..productUuid = sodaUuid,
    if (service)
      docs.orderLine(
          name: 'Consultation',
          quantity: 2.5,
          remaining: 1.5,
          originalCostPerBase: 5000,
          units: serviceCartProduct(consultation()).unitsList!,
          unitUuid: serviceUnitUuid(consultUuid),
        )
        ..productUuid = consultUuid
        ..serviceUuid = consultUuid
        ..isProductManaged = false,
  ];

  Orders orderWith(List<OrderItems> items) => docs.orderOf(
    items: items,
    total: 13500,
    originalCost: 13500,
  );

  final shop = docShopFrom(docs.shopOf(), reference: '00007');
  final fmt = docs.naira;

  SalesDocument receiptDoc(List<TempProductSaleRecord> lines) =>
      receiptDocument(
        receipt: receiptWith(lines),
        records: lines,
        staffName: 'Ada',
        shop: shop,
        fmt: fmt,
      );

  SalesDocument invoiceDoc(List<TempProductSaleRecord> lines) =>
      invoiceDocument(
        invoice: invoiceWith(lines),
        records: lines,
        receipts: const [],
        shop: shop,
        fmt: fmt,
      );

  SalesDocument orderDoc(List<OrderItems> items) => orderDocument(
    order: orderWith(items),
    receipts: const [],
    shop: shop,
    fmt: fmt,
  );

  List<String> bands(DocLayout layout) => [
    for (final band in layout.sectionsOf<DocBandSection>()) band.text,
  ];

  // Every cell of the line tables, row by row.
  List<List<String>> lineRows(DocLayout layout) => [
    for (final table in layout.sectionsOf<DocTableSection>())
      if (table.emptyText == 'No items')
        for (final row in table.rows) row.cells,
  ];

  String totalOf(DocLayout layout, String label) => layout
      .sectionsOf<DocTotalsSection>()
      .single
      .rows
      .firstWhere((r) => r.label == label)
      .value;

  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  group('line groups', () {
    test('items then services, each headed, only with both', () {
      final groups = docLineGroups(['svc-1', 'a', 'svc-2', 'b'], (l) => l.startsWith('svc'));
      expect(groups.map((g) => g.heading), ['Items', 'Services']);
      expect(groups.first.lines, ['a', 'b']);
      expect(groups.last.lines, ['svc-1', 'svc-2']);
      expect(docLineGroups(['a', 'b'], (l) => false).single.heading, isNull);
      expect(docLineGroups(['svc'], (l) => true).single.heading, isNull);
    });

    test('the quantity label', () {
      expect(serviceQuantityLabel(1, 'Hour'), '1 Hour');
      expect(serviceQuantityLabel(2.5, 'Hour'), '2.5 Hours');
      expect(serviceQuantityLabel(1500, 'Hour'), '1,500 Hours');
      expect(serviceQuantityLabel(3, 'Others'), '3 Units');
    });
  });

  group('A4', () {
    test('a mixed receipt: Items and Services, "2.5 Hours", the totals', () {
      final layout = salesDocumentLayout(receiptDoc(soldLines()), fmt);
      expect(bands(layout), containsAllInOrder(['Items', 'Services']));
      final rows = lineRows(layout);
      expect(rows, hasLength(2));
      expect(rows.first[1], 'Managed Soda');
      expect(rows.last, ['2', 'Consultation', '2.5 Hours', '₦5,000.00', '₦12,500.00']);
      expect(totalOf(layout, 'Subtotal'), '₦13,500.00');
      expect(totalOf(layout, 'Total'), '₦13,500.00');
      // No status on a customer document.
      expect(rows.expand((r) => r).join(' '), isNot(contains('Pending')));
    });

    test('a mixed invoice', () {
      final layout = salesDocumentLayout(
        invoiceDoc(soldLines(invoiceUuid: docs.invoiceUuid)),
        fmt,
      );
      expect(bands(layout), containsAllInOrder(['Items', 'Services']));
      expect(lineRows(layout).last[2], '2.5 Hours');
      expect(totalOf(layout, 'Total'), '₦13,500.00');
    });

    test('a mixed order: ordered, delivered and outstanding', () {
      final layout = salesDocumentLayout(orderDoc(orderLines()), fmt);
      expect(bands(layout), containsAllInOrder(['Items', 'Services']));
      expect(lineRows(layout).last.sublist(1, 5), [
        'Consultation',
        '2.5 Hours',
        '1 Hour',
        '1.5 Hours',
      ]);
      expect(totalOf(layout, 'Total'), '₦13,500.00');
    });

    test('one kind: one Items band, no Services band', () {
      for (final layout in [
        salesDocumentLayout(receiptDoc(soldLines(hours: 0)), fmt),
        salesDocumentLayout(receiptDoc(soldLines(soda: 0)), fmt),
        salesDocumentLayout(orderDoc(orderLines(soda: false)), fmt),
      ]) {
        expect(bands(layout).where((b) => b == 'Items'), hasLength(1));
        expect(bands(layout), isNot(contains('Services')));
      }
      final services = salesDocumentLayout(receiptDoc(soldLines(soda: 0)), fmt);
      expect(lineRows(services).single[2], '2.5 Hours');
    });

    test('the PDFs build', () async {
      for (final doc in [
        receiptDoc(soldLines()),
        invoiceDoc(soldLines(invoiceUuid: docs.invoiceUuid)),
        orderDoc(orderLines()),
        receiptDoc(soldLines(hours: 0)),
      ]) {
        final bytes = await buildA4DocumentPdf(doc, fmt, fonts: docs.appFonts());
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }
    });
  });

  group('roll ESC/POS', () {
    for (final paper in PosPaper.values) {
      String print(SalesDocument doc) =>
          buildRollEscPos(doc, fmt, paper: paper).preview;

      test('receipt, invoice and order (${paper.name})', () {
        for (final doc in [
          receiptDoc(soldLines()),
          invoiceDoc(soldLines(invoiceUuid: docs.invoiceUuid)),
          orderDoc(orderLines()),
        ]) {
          final text = print(doc);
          expect(text, contains('ITEMS'), reason: doc.type.name);
          expect(text, contains('SERVICES'), reason: doc.type.name);
          expect(
            text.indexOf('ITEMS'),
            lessThan(text.indexOf('SERVICES')),
          );
          expect(text, contains('2.5 Hours'));
          expect(text, contains('13,500.00'));
          expect(text, isNot(contains('Pending')));
        }
        expect(
          print(orderDoc(orderLines())),
          contains('Delivered 1 Hour, outstanding 1.5 Hours'),
        );
      });

      test('one kind: no headings (${paper.name})', () {
        for (final doc in [
          receiptDoc(soldLines(hours: 0)),
          receiptDoc(soldLines(soda: 0)),
        ]) {
          final text = print(doc);
          expect(text, isNot(contains('ITEMS')));
          expect(text, isNot(contains('SERVICES')));
        }
        expect(print(receiptDoc(soldLines(soda: 0))), contains('2.5 Hours'));
      });
    }
  });

  group('template previews', () {
    test('receipts, invoices and orders show a service; purchases not', () {
      for (final type in [
        TemplateDocType.receipt,
        TemplateDocType.invoice,
        TemplateDocType.order,
      ]) {
        final doc = sampleSalesDocument(type, shop, fmt: fmt);
        final service = doc.lines.singleWhere((l) => l.isService);
        expect(service.quantityText(fmt), '2.5 Hours');
        expect(doc.totals.total, 143500, reason: type.name);
        final layout = sampleA4Layout(type, shop, fmt);
        expect(bands(layout), containsAllInOrder(['Items', 'Services']));
      }
      for (final type in [TemplateDocType.purchase, TemplateDocType.expense]) {
        final doc = sampleSalesDocument(type, shop, fmt: fmt);
        expect(doc.lines.where((l) => l.isService), isEmpty);
        expect(doc.totals.total, 133500);
        expect(bands(sampleA4Layout(type, shop, fmt)), isNot(contains('Services')));
      }
    });

    test('the roll previews build', () async {
      for (final type in [
        TemplateDocType.receipt,
        TemplateDocType.invoice,
        TemplateDocType.order,
      ]) {
        for (final paper in PosPaper.values) {
          final bytes = await sampleRollPdf(
            type,
            shop,
            fmt,
            paper: paper,
            fonts: docs.appFonts(),
          );
          expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        }
      }
    });
  });

  group('docket', () {
    List<TempCartItem> cartLines({bool soda = true, bool service = true}) => [
      if (soda) sodaLine(2, uuid: 'docket-soda'),
      if (service)
        serviceCartLine(service: consultation(), quantity: 2.5, uuid: 'docket-svc'),
    ];

    DocLayout docket(List<TempCartItem> items) => docketA4Layout(
      withTotals: true,
      shop: shop,
      info: DocketInfo(
        department: '',
        staff: 'Ada',
        waiter: '',
        table: 'T4',
        ticketNo: '3F2A1',
        date: docs.soldAt,
      ),
      lines: [for (final item in items) docketLineOf(item)],
      fmt: fmt,
    );

    test('a cart line: a service keeps its unit', () {
      final line = docketLineOf(cartLines(soda: false).single);
      expect(line.isService, isTrue);
      expect(line.quantityText(fmt), '2.5 Hours');
      expect(line.amount, 12500);
      expect(docketLineOf(cartLines(service: false).single).quantityText(fmt), '2');
    });

    test('A4: Items and Services, the service with its quantity', () {
      final layout = docket(cartLines());
      expect(bands(layout), ['Items', 'Services']);
      final rows = lineRows(layout);
      expect(rows.last, ['2', 'Consultation', '2.5 Hours', '₦12,500.00']);
      expect(bands(docket(cartLines(service: false))), ['Items']);
    });

    testWidgets('the A4 and roll PDFs build with a service', (tester) async {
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
      final items = cartLines();
      final docketCart = cart('docket-cart-0000-0000-0000-000000000001');
      await tester.runAsync(() async {
        await storeCart(docketCart);
        sales.currentCart().cartItems.addAll(items);
      });
      for (final paper in [null, ...PosPaper.values]) {
        final bytes = await tester.runAsync(
          () => buildDocketPdfForTesting(
            context: context,
            cart: docketCart,
            waiter: 'Ngozi',
            items: items,
            setTotal: true,
            paper: paper,
          ),
        );
        expect(String.fromCharCodes(bytes!.take(5)), '%PDF-', reason: '$paper');
      }
    });
  });

  // The older builders read the providers through a context.
  group('older builders', () {
    late BuildContext context;
    Future<void> pumpContext(WidgetTester tester) => pumpSales(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );

    testWidgets('Bluetooth ESC/POS: receipt, invoice and order', (tester) async {
      await pumpContext(tester);
      final appShop = ShopProvider().userShops.first;
      for (final printerType in [1, 2]) {
        final receiptLines = soldLines();
        final receipt = buildReceiptEscPos(
          receipt: receiptWith(receiptLines),
          records: receiptLines,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
          printLogo: false,
        ).preview;
        final invoiceLines = soldLines(invoiceUuid: docs.invoiceUuid);
        final invoice = buildInvoiceEscPos(
          invoice: invoiceWith(invoiceLines),
          records: invoiceLines,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
          printLogo: false,
        ).preview;
        final order = buildOrderEscPos(
          order: orderWith(orderLines()),
          records: orderLines(),
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
          printLogo: false,
        ).preview;
        // Receipts and invoices: the number in the narrow Qty column
        // and "2.5 Hours" under the name, as a wastage note.
        expect(receipt, contains('[2.5'));
        expect(receipt, contains('2.5 Hours'));
        expect(invoice, contains('(2.5'));
        expect(invoice, contains('2.5 Hours'));
        // Orders show the unit in the column, as for items: it wraps
        // as "(2.0 / Bottle)" does (and at 58mm inside the word, as
        // "Bott / le)" does).
        expect(order, contains('(2.5'));
        if (printerType == 2) expect(order, contains('Hours)'));
        expect(order, contains('Remaining: 1.5 Hours'));
        for (final text in [receipt, invoice, order]) {
          expect(text.indexOf('ITEMS'), greaterThan(-1));
          expect(text.indexOf('ITEMS'), lessThan(text.indexOf('SERVICES')));
          expect(text, contains('13,500'));
        }
        // One kind: no headings.
        final itemsOnly = soldLines(hours: 0);
        final plain = buildReceiptEscPos(
          receipt: receiptWith(itemsOnly),
          records: itemsOnly,
          staffName: 'Ada',
          shop: appShop,
          context: context,
          printerType: printerType,
          printLogo: false,
        ).preview;
        expect(plain, isNot(contains('SERVICES')));
        expect(plain, isNot(contains('ITEMS\n')));
      }
    });

    testWidgets('text mode: receipt and invoice', (tester) async {
      await pumpContext(tester);
      final appShop = ShopProvider().userShops.first;
      String text(Uint8List bytes) => latin1.decode(bytes, allowInvalid: true);
      final lines = soldLines();
      final receipt = text(
        generateStyledReceipt(
          receipt: receiptWith(lines),
          records: lines,
          shop: appShop,
          context: context,
        ),
      );
      final invoiceLines = soldLines(invoiceUuid: docs.invoiceUuid);
      final invoice = text(
        generateStyledInvoice(
          invoice: invoiceWith(invoiceLines),
          records: invoiceLines,
          shop: appShop,
          context: context,
        ),
      );
      for (final t in [receipt, invoice]) {
        expect(t.indexOf('ITEMS\n'), greaterThan(-1));
        expect(t.indexOf('ITEMS\n'), lessThan(t.indexOf('SERVICES')));
        expect(t, contains('  2.5 Hours'));
      }
      final plain = text(
        generateStyledReceipt(
          receipt: receiptWith(soldLines(hours: 0)),
          records: soldLines(hours: 0),
          shop: appShop,
          context: context,
        ),
      );
      expect(plain, isNot(contains('SERVICES')));
    });

    testWidgets('the roll PDFs build: mixed and one kind', (tester) async {
      await pumpContext(tester);
      final appShop = ShopProvider().userShops.first;
      for (final printerType in [1, 2]) {
        final builds = <Future<Uint8List> Function()>[
          for (final lines in [soldLines(), soldLines(hours: 0), soldLines(soda: 0)])
            () => buildReceiptRollPdf(
              receipt: receiptWith(lines),
              records: lines,
              staffName: 'Ada',
              shop: appShop,
              context: context,
              printerType: printerType,
            ),
          for (final lines in [
            soldLines(invoiceUuid: docs.invoiceUuid),
            soldLines(soda: 0, invoiceUuid: docs.invoiceUuid),
          ])
            () => buildInvoiceRollPdf(
              invoice: invoiceWith(lines),
              receipts: const [],
              records: lines,
              staffName: 'Ada',
              shop: appShop,
              context: context,
              printerType: printerType,
            ),
          for (final items in [orderLines(), orderLines(soda: false)])
            () => buildOrderRollPdf(
              order: orderWith(items),
              records: items,
              staffName: 'Ada',
              shop: appShop,
              context: context,
              printerType: printerType,
            ),
        ];
        for (final build in builds) {
          final bytes = await tester.runAsync(build);
          expect(String.fromCharCodes(bytes!.take(5)), '%PDF-');
        }
      }
      expect(tester.takeException(), isNull);
    });
  });
}
