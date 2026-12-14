import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/components/list_tiles/main_invoice_tile.dart';
import 'package:stockall/components/list_tiles/main_receipt_tile.dart';
import 'package:stockall/constants/functions.dart' show buildReceiptRollPdf;
import 'package:stockall/constants/invoice_print_and_download.dart'
    show buildInvoiceRollPdf;
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_mobile.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_desktop.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';
import 'package:stockall/services/printing/escpos_receipt.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';
import 'settlement_fixtures.dart';

// The cashier's name on receipts and invoices. The signed-in user here
// is Ada, with no last name: sales used to be saved as "Ada null". New
// ones are saved as "Ada", and those already saved read "Ada" on every
// page and print.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpServiceSales();
    await loadServices([...allServices(), braiding(), nails()]);
    await storeShopOffline();
  });
  tearDownAll(tearDownHotelHarness);

  Future<BuildContext> host(WidgetTester tester) async {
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
    return context;
  }

  Future<CheckoutResponse?> sell(
    WidgetTester tester,
    String cartId, {
    int type = 1,
    List<PaymentEntry> payments = const [],
    double? partPayment,
  }) async {
    final context = await host(tester);
    await real(tester, () async {
      await ProductsFunc().createProduct(managedSoda());
      await DataProvider().getProductsOffline(1);
      await storeCart(
        cart(
          cartId,
          type: type,
          items: [sodaLine(2)],
          customerUuid: adaUuid,
          customerName: longCustomerName,
        ),
      );
    });
    return real<CheckoutResponse?>(
      tester,
      () => sales.checkoutMain(
        context: context,
        salesCartItem: sales.currentCart()..staffName = null,
        shopId: 1,
        payments: payments,
        partPayment: partPayment,
      ),
    );
  }

  group('a new sale by someone with no last name', () {
    testWidgets('a receipt and its lines', (tester) async {
      expect(currentUser().lastName, isNull);
      final res = await sell(
        tester,
        'bbbb1111-0000-0000-0000-000000000001',
        payments: cash(1000),
      );
      final receipt = res!.receipt!;
      expect(receipt.staffName, 'Ada');
      expect(receipt.checkoutStaffName, 'Ada');
      expect(receipt.getItems().map((l) => l.staffName), everyElement('Ada'));
      expect(receipt.toJson()['staff_name'], 'Ada');
    });

    testWidgets('an invoice, its lines and its payment', (tester) async {
      final res = await sell(
        tester,
        'bbbb2222-0000-0000-0000-000000000002',
        type: 2,
        payments: cash(400),
        partPayment: 400,
      );
      final invoice = res!.invoice!;
      expect(invoice.staffName, 'Ada');
      expect(invoice.getItems().map((l) => l.staffName), everyElement('Ada'));
      final payment = MainReceiptFunc().getReceipts().singleWhere(
        (r) => r.invoiceUuid == invoice.uuid,
      );
      expect(payment.staffName, 'Ada');
      expect(payment.getItems().map((l) => l.staffName), everyElement('Ada'));
    });

    testWidgets('with a last name, both are saved', (tester) async {
      currentUser().lastName = 'Obi';
      addTearDown(() => currentUser().lastName = null);
      final res = await sell(
        tester,
        'bbbb4444-0000-0000-0000-000000000004',
        payments: cash(1000),
      );
      expect(res!.receipt!.staffName, 'Ada Obi');
    });
  });

  testWidgets('editing an invoice saved as "Ada null" keeps Ada', (
    tester,
  ) async {
    await real(
      tester,
      () => storeCart(
        cart('bbbb5555-0000-0000-0000-000000000005', type: 2)
          ..invoiceUuidEdit = 'some-invoice'
          ..staffName = 'Bisi null',
      ),
    );
    expect(sales.staffName(), 'Bisi');
  });

  // Saved the old way, on this device and on the server.
  TempMainReceipt oldReceipt(String uuid) {
    final receipt = salonReceipt(uuid)..staffName = 'Bisi null';
    for (final line in receipt.items!) {
      line.staffName = 'Bisi null';
    }
    return receipt;
  }

  TempInvoice oldInvoice(String uuid) {
    final invoice = salonInvoice(uuid)..staffName = 'Bisi null';
    for (final line in invoice.items!) {
      line.staffName = 'Bisi null';
    }
    return invoice;
  }

  group('already saved as "Bisi null"', () {
    test('it reads Bisi from this device and from the server', () async {
      Future<T> reopened<T>(String name, T value) async {
        final box = await Hive.openBox<T>(name);
        await box.put('a', value);
        await box.close();
        return (await Hive.openBox<T>(name)).get('a') as T;
      }

      final receipt = await reopened('old_receipt', oldReceipt('old-r'));
      final invoice = await reopened('old_invoice', oldInvoice('old-i'));
      final line = await reopened<TempProductSaleRecord>(
        'old_line',
        oldReceipt('old-l').items!.first,
      );
      expect(receipt.staffName, 'Bisi');
      expect(receipt.items!.map((l) => l.staffName), everyElement('Bisi'));
      expect(invoice.staffName, 'Bisi');
      expect(invoice.items!.map((l) => l.staffName), everyElement('Bisi'));
      expect(line.staffName, 'Bisi');

      Map<String, dynamic> json(Map<String, dynamic> raw) =>
          jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;
      expect(json(oldReceipt('j').toJson())['staff_name'], 'Bisi null');
      expect(
        TempMainReceipt.fromJson(json(oldReceipt('j').toJson())).staffName,
        'Bisi',
      );
      expect(
        TempInvoice.fromJson(json(oldInvoice('j').toJson())).staffName,
        'Bisi',
      );
    });

    test('other names, and none, are left alone', () {
      TempMainReceipt named(String? name) =>
          salonReceipt('n').copyWith(staffName: name);
      expect(named('Ada Obi').staffName, 'Ada Obi');
      expect(named('Ada Nullman').staffName, 'Ada Nullman');
      expect(named('').staffName, '');
    });
  });

  // As a page gets them: read back from the server's copy.
  TempMainReceipt readReceipt(String uuid) => TempMainReceipt.fromJson(
    jsonDecode(jsonEncode(oldReceipt(uuid).toJson())),
  );
  TempInvoice readInvoice(String uuid) => TempInvoice.fromJson(
    jsonDecode(jsonEncode(oldInvoice(uuid).toJson())),
  );

  for (final size in [phone, desktop]) {
    final on = size == phone ? 'phone' : 'desktop';

    Future<void> shows(WidgetTester tester, Widget page) async {
      await tester.runAsync(() async {
        await pumpSales(tester, page, size: size);
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await settle(tester);
      expect(find.textContaining('Bisi'), findsWidgets);
      expect(find.textContaining('null'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }

    testWidgets('$on: the receipt and invoice pages and their lists show '
        'Bisi', (tester) async {
      final receipt = readReceipt('page-r-$on');
      final invoice = readInvoice('page-i-$on');
      await real(tester, () async {
        await storeReceipt(receipt);
        await storeInvoice(invoice);
      });
      await shows(
        tester,
        size == phone
            ? ReceiptPageMobile(
              response: CheckoutResponse(receipt: receipt),
              isMain: false,
            )
            : ReceiptPageDesktop(
              response: CheckoutResponse(receipt: receipt),
              isMain: false,
            ),
      );
      await shows(
        tester,
        size == phone
            ? InvoicePageMobile(
              checkoutResponse: CheckoutResponse(invoice: invoice),
            )
            : InvoicePageDesktop(
              checkoutResponse: CheckoutResponse(invoice: invoice),
            ),
      );
      await shows(
        tester,
        Scaffold(
          body: ListView(
            children: [
              MainReceiptTile(mainReceipt: receipt, action: () {}),
              MainInvoiceTile(invoice: invoice, action: () {}),
            ],
          ),
        ),
      );
    });
  }

  testWidgets('every print says Bisi', (tester) async {
    final context = await host(tester);
    final shop = ShopProvider().userShops.first;
    final receipt = readReceipt('print-r');
    final invoice = readInvoice('print-i');
    final payment = TempMainReceipt.fromJson(
      jsonDecode(
        jsonEncode(
          (paymentOn(invoice, 5000)..staffName = 'Bisi null').toJson(),
        ),
      ),
    );
    final docShop = docShopFrom(docs.shopOf(), reference: '00007');
    final documents = <SalesDocument>[
      receiptDocument(
        receipt: receipt,
        records: receipt.getItems(),
        staffName: receipt.staffName!,
        shop: docShop,
        fmt: docs.naira,
      ),
      invoiceDocument(
        invoice: invoice,
        records: invoice.getItems(),
        receipts: [payment],
        shop: docShop,
        fmt: docs.naira,
      ),
    ];
    // A4, and the thermal roll made from the same document.
    for (final doc in documents) {
      expect(doc.info.singleWhere((f) => f.label == 'Staff').value, 'Bisi');
      for (final paper in PosPaper.values) {
        final text = buildRollEscPos(doc, docs.naira, paper: paper).preview;
        expect(text, contains('Bisi'));
        expect(text, isNot(contains('null')));
      }
    }
    expect(documents.last.payments.single.staff, 'Bisi');

    for (final type in [1, 2]) {
      for (final text in [
        buildReceiptEscPos(
          receipt: receipt,
          records: receipt.getItems(),
          staffName: receipt.staffName!,
          shop: shop,
          context: context,
          printerType: type,
          printLogo: false,
        ).preview,
        buildInvoiceEscPos(
          invoice: invoice,
          records: invoice.getItems(),
          staffName: invoice.staffName,
          shop: shop,
          context: context,
          printerType: type,
          printLogo: false,
        ).preview,
      ]) {
        expect(text, contains('Bisi'));
        expect(text, isNot(contains('null')));
      }
      final pdfs = await tester.runAsync<List<Uint8List>>(
        () async => [
          await buildReceiptRollPdf(
            receipt: receipt,
            records: receipt.getItems(),
            staffName: receipt.staffName!,
            shop: shop,
            context: context,
            printerType: type,
          ),
          await buildInvoiceRollPdf(
            invoice: invoice,
            receipts: const [],
            records: invoice.getItems(),
            staffName: invoice.staffName,
            shop: shop,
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

  // Last: the delivery logs after it returns, which holds up the saves of
  // a test after it.
  testWidgets('a new receipt for an order\'s delivery says Ada', (tester) async {
    final res = await sell(
      tester,
      'bbbb3333-0000-0000-0000-000000000003',
      type: 3,
    );
    final Orders order = res!.order!;
    expect(order.staffName, 'Ada');
    returnOrdersActionProvider().orderListItems
      ..clear()
      ..addAll(order.orderItems.map((i) => i.copyWith()));
    final context = tester.element(find.byType(SizedBox).first);
    await real(
      tester,
      () => returnOrdersProvider().makeOrderItemDelivery(
        order: order,
        context: context,
        cashAmount: 1000,
        bankAmount: 0,
        customerAmount: 0,
      ),
    );
    final receipt = MainReceiptFunc().getReceipts().singleWhere(
      (r) => r.orderUuid == order.uuid,
    );
    expect(receipt.staffName, 'Ada');
    expect(receipt.getItems().map((l) => l.staffName), everyElement('Ada'));
  });
}
