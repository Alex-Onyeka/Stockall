import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_mobile.dart';
import 'package:stockall/pages/orders/order_page/order_page_desktop.dart';
import 'package:stockall/pages/orders/order_page/order_page_mobile.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_desktop.dart'
    show ReceiptPageDesktop;
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart'
    show ReceiptPageMobile;
import 'package:stockall/pages/services/components/service_status_control.dart';
import 'package:stockall/providers/orders_provider.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 4: on the receipt, invoice and order pages, a document with
// items and services shows an Items and a Services section; one with
// a single kind shows one list with no headings. A service line shows
// its quantity with the unit (2.5 Hours) and, on receipts and
// invoices, its status. An invoice payment receipt shows no status;
// orders show none.
//
// This file saves nothing: the receipt and invoice pages log when
// they open, and a log on the fake clock would hang later saves.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // [soda] Soda and [hours] of Consultation (from Pending).
  List<TempProductSaleRecord> soldLines({
    double soda = 2,
    double hours = 2.5,
  }) => sales.buildSaleRecords(
    cartItems: [
      if (soda > 0) sodaLine(soda, uuid: 'sec-soda'),
      if (hours > 0)
        serviceCartLine(
          service: consultation(),
          quantity: hours,
          uuid: 'sec-svc',
        ),
    ],
    createdAt: docs.soldAt,
    shopId: 1,
    staffId: 'staff-a',
    staffName: 'Ada',
    customerUuid: null,
    customerName: null,
    departmentName: null,
    departmentUuid: null,
    receiptUuid: docs.receiptUuid,
  );

  OrderItems sodaOrderLine() =>
      docs.orderLine(
          name: 'Managed Soda',
          quantity: 2,
          remaining: 2,
          originalCostPerBase: 500,
          units: [sodaUnit.copyWith()],
          unitUuid: sodaUnit.uuid,
        )
        ..productUuid = sodaUuid;

  // 2 hours ordered, 0.5 still to deliver.
  OrderItems serviceOrderLine() {
    final product = serviceCartProduct(consultation());
    return docs.orderLine(
        name: 'Consultation',
        quantity: 2,
        remaining: 0.5,
        originalCostPerBase: 5000,
        units: product.unitsList!,
        unitUuid: serviceUnitUuid(consultUuid),
      )
      ..productUuid = consultUuid
      ..serviceUuid = consultUuid
      ..isProductManaged = false;
  }

  Orders orderWith(String uuid, {bool soda = true, bool service = true}) =>
      docs.orderOf(
        items: [
          if (soda) sodaOrderLine(),
          if (service) serviceOrderLine(),
        ],
        total: 11000,
        originalCost: 11000,
      )..uuid = uuid;

  Widget receiptPage(
    Size size,
    List<TempProductSaleRecord> lines, {
    int salesTypeIndex = 1,
    String? invoiceUuid,
  }) {
    final response = CheckoutResponse(
      receipt: docs.receiptOf(
        cash: 11000,
        originalCost: 11000,
        salesTypeIndex: salesTypeIndex,
        invoiceUuid: invoiceUuid,
      )..items = lines,
    );
    return size == phone
        ? ReceiptPageMobile(response: response, isMain: false)
        : ReceiptPageDesktop(response: response, isMain: false);
  }

  Widget invoicePage(Size size, List<TempProductSaleRecord> lines) {
    final response = CheckoutResponse(
      invoice: docs.invoiceOf(total: 11000, originalCost: 11000)
        ..items = lines,
    );
    return size == phone
        ? InvoicePageMobile(checkoutResponse: response)
        : InvoicePageDesktop(checkoutResponse: response);
  }

  Widget orderPage(Size size, String uuid) {
    final order = OrdersProvider().orders.firstWhere((o) => o.uuid == uuid);
    final response = CheckoutResponse(order: order);
    return size == phone
        ? OrderPageMobile(checkoutResponse: response)
        : OrderPageDesktop(checkoutResponse: response);
  }

  final itemsHeading = find.byKey(const ValueKey('documentSectionItems'));
  final servicesHeading = find.byKey(
    const ValueKey('documentSectionServices'),
  );
  final statusChip = find.byKey(const ValueKey('serviceStatus-sec-svc'));

  void expectSections() {
    expect(itemsHeading, findsOneWidget);
    expect(servicesHeading, findsOneWidget);
  }

  void expectNoHeadings() {
    expect(itemsHeading, findsNothing);
    expect(servicesHeading, findsNothing);
  }

  setUpAll(() async {
    await setUpServiceSales();
    // The order page shows the order as OrdersProvider has it.
    for (final order in [
      orderWith('sec-order-mixed'),
      orderWith('sec-order-items', service: false),
      orderWith('sec-order-services', soda: false),
    ]) {
      await OrdersFunc().createOrder(order);
    }
    await OrdersProvider().loadOrdersOffline(1);
  });
  tearDownAll(tearDownHotelHarness);

  for (final size in [phone, desktop]) {
    final where = size == phone ? 'mobile' : 'desktop';

    group('receipt page ($where)', () {
      testWidgets('items and services: two sections, the quantity with '
          'its unit and the status', (tester) async {
        await pumpHotel(tester, receiptPage(size, soldLines()), size: size);
        expectSections();
        expect(
          tester.getTopLeft(itemsHeading).dy,
          lessThan(tester.getTopLeft(servicesHeading).dy),
        );
        expect(find.text('Qty: 2.5 Hours'), findsOneWidget);
        expect(statusChip, findsOneWidget);
        expect(
          find.descendant(of: statusChip, matching: find.text('Pending')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('items only: one list, no headings', (tester) async {
        await pumpHotel(
          tester,
          receiptPage(size, soldLines(hours: 0)),
          size: size,
        );
        expectNoHeadings();
        expect(find.byType(ServiceStatusControl), findsNothing);
      });

      testWidgets('services only: one list, no headings', (tester) async {
        await pumpHotel(
          tester,
          receiptPage(size, soldLines(soda: 0)),
          size: size,
        );
        expectNoHeadings();
        expect(find.text('Qty: 2.5 Hours'), findsOneWidget);
        expect(statusChip, findsOneWidget);
      });

      testWidgets('an invoice payment receipt shows the service line, '
          'with no status', (tester) async {
        await pumpHotel(
          tester,
          receiptPage(
            size,
            soldLines()
                .map((l) => l.copy()..serviceStatus = null)
                .toList(),
            salesTypeIndex: 2,
            invoiceUuid: 'sec-invoice',
          ),
          size: size,
        );
        expectSections();
        expect(find.text('Qty: 2.5 Hours'), findsOneWidget);
        expect(find.byType(ServiceStatusControl), findsNothing);
      });
    });

    group('invoice page ($where)', () {
      testWidgets('items and services: two sections, the unit and the '
          'status', (tester) async {
        await pumpHotel(tester, invoicePage(size, soldLines()), size: size);
        expectSections();
        expect(
          tester.getTopLeft(itemsHeading).dy,
          lessThan(tester.getTopLeft(servicesHeading).dy),
        );
        expect(find.text('Hours'), findsOneWidget);
        expect(
          find.descendant(of: statusChip, matching: find.text('Pending')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('items only: one list, no headings', (tester) async {
        await pumpHotel(
          tester,
          invoicePage(size, soldLines(hours: 0)),
          size: size,
        );
        expectNoHeadings();
        expect(find.byType(ServiceStatusControl), findsNothing);
      });

      testWidgets('services only: one list, no headings', (tester) async {
        await pumpHotel(
          tester,
          invoicePage(size, soldLines(soda: 0)),
          size: size,
        );
        expectNoHeadings();
        expect(statusChip, findsOneWidget);
      });
    });

    group('order page ($where)', () {
      testWidgets('items and services: two sections, the quantities '
          'with their unit, no status', (tester) async {
        await pumpHotel(
          tester,
          orderPage(size, 'sec-order-mixed'),
          size: size,
        );
        expectSections();
        expect(
          tester.getTopLeft(itemsHeading).dy,
          lessThan(tester.getTopLeft(servicesHeading).dy),
        );
        expect(find.text('2 Hours'), findsOneWidget);
        expect(find.text('0.5 Hours'), findsOneWidget);
        expect(find.byType(ServiceStatusControl), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('items only: one list, no headings', (tester) async {
        await pumpHotel(
          tester,
          orderPage(size, 'sec-order-items'),
          size: size,
        );
        expectNoHeadings();
      });

      testWidgets('services only: one list, no headings', (tester) async {
        await pumpHotel(
          tester,
          orderPage(size, 'sec-order-services'),
          size: size,
        );
        expectNoHeadings();
        expect(find.text('2 Hours'), findsOneWidget);
      });
    });
  }
}
