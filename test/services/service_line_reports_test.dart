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
import 'package:stockall/pages/report/items_report_/item_history_report/class/item_history_report_logic.dart';
import 'package:stockall/pages/report/sales_report_/item_sales/components/table_row_record_widget.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_analysis/class/item_sales_analysis_logic.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_report_main/class/item_sales_report_logic.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_desktop.dart'
    show ReceiptPageDesktop;
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart'
    show ReceiptPageMobile;
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 4 (service status on the documents) hasn't happened yet, so
// a service line on a receipt, invoice or order must neither crash
// nor open a product page, and the item reports must not crash on
// it (they may list it until the Phase 5 filter).
//
// This file saves nothing: the receipt and invoice pages log when
// they open, and a log on the fake clock would hang later saves.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The mixed lines as checkout saves them (2 Soda, 2 hours).
  List<TempProductSaleRecord> soldLines() => sales.buildSaleRecords(
    cartItems: [
      sodaLine(2, uuid: 'rep-soda'),
      serviceCartLine(service: consultation(), quantity: 2, uuid: 'rep-svc'),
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

  TempProductSaleRecord serviceRecord() =>
      soldLines().singleWhere((line) => line.isServiceLine);

  List<OrderItems> orderLines() {
    final product = serviceCartProduct(consultation());
    return [
      docs.orderLine(
        name: 'Managed Soda',
        quantity: 2,
        remaining: 2,
        originalCostPerBase: 500,
        units: [sodaUnit.copyWith()],
        unitUuid: sodaUnit.uuid,
      )..productUuid = sodaUuid,
      docs.orderLine(
          name: 'Consultation',
          quantity: 2,
          remaining: 2,
          originalCostPerBase: 5000,
          units: product.unitsList!,
          unitUuid: serviceUnitUuid(consultUuid),
        )
        ..productUuid = consultUuid
        ..serviceUuid = consultUuid
        ..isProductManaged = false,
    ];
  }

  Orders order() => docs.orderOf(
    items: orderLines(),
    total: 11000,
    originalCost: 11000,
  );

  Widget receiptPage(Size size) {
    final response = CheckoutResponse(
      receipt: docs.receiptOf(cash: 11000, originalCost: 11000)
        ..items = soldLines(),
    );
    return size == phone
        ? ReceiptPageMobile(response: response, isMain: false)
        : ReceiptPageDesktop(response: response, isMain: false);
  }

  Widget invoicePage(Size size) {
    final response = CheckoutResponse(
      invoice: docs.invoiceOf(total: 11000, originalCost: 11000)
        ..items = soldLines(),
    );
    return size == phone
        ? InvoicePageMobile(checkoutResponse: response)
        : InvoicePageDesktop(checkoutResponse: response);
  }

  Widget orderPage(Size size) {
    final response = CheckoutResponse(order: order());
    return size == phone
        ? OrderPageMobile(checkoutResponse: response)
        : OrderPageDesktop(checkoutResponse: response);
  }

  // Taps every "Consultation" text on the page: nothing opens, nothing
  // fails, and the page is still the current route.
  Future<void> tapServiceLine(WidgetTester tester, Type page) async {
    await scrollToEnd(tester);
    final names = find.textContaining('Consultation');
    expect(names, findsWidgets);
    for (final element in names.evaluate().toList()) {
      final widget = element.widget;
      await tester.tap(find.byWidget(widget), warnIfMissed: false);
      await settle(tester);
    }
    expect(tester.takeException(), isNull);
    final pageElement = tester.element(find.byType(page));
    expect(ModalRoute.of(pageElement)!.isCurrent, isTrue);
  }

  setUpAll(() async {
    await setUpServiceSales();
    // The order page shows the order as OrdersProvider has it, so
    // it is stored before any widget test runs.
    await OrdersFunc().createOrder(order());
    await OrdersProvider().loadOrdersOffline(1);
  });
  tearDownAll(tearDownHotelHarness);

  for (final size in [phone, desktop]) {
    final where = size == phone ? 'mobile' : 'desktop';

    testWidgets('the receipt page shows a service line; tapping it does '
        'nothing ($where)', (tester) async {
      await pumpHotel(tester, receiptPage(size), size: size);
      await tapServiceLine(
        tester,
        size == phone ? ReceiptPageMobile : ReceiptPageDesktop,
      );
    });

    testWidgets('the invoice page shows a service line; tapping it does '
        'nothing ($where)', (tester) async {
      await pumpHotel(tester, invoicePage(size), size: size);
      await tapServiceLine(
        tester,
        size == phone ? InvoicePageMobile : InvoicePageDesktop,
      );
    });

    testWidgets('the order page shows a service line; tapping it does '
        'nothing ($where)', (tester) async {
      await pumpHotel(tester, orderPage(size), size: size);
      await tapServiceLine(
        tester,
        size == phone ? OrderPageMobile : OrderPageDesktop,
      );
    });
  }

  group('item reports with a service line', () {
    List<ItemSalesRow> rows() => ItemSalesRowBuilder.buildAll(
      receipts: [
        docs.receiptOf(cash: 11000, originalCost: 11000)..items = soldLines(),
      ],
      // A service line in the old product_sales list, too.
      legacySales: [
        serviceRecord()
          ..uuid = 'legacy-svc'
          ..receiptUuid = 'legacy-receipt',
      ],
      productsByUuid: {sodaUuid: managedSoda()},
      categoryNameByUuid: const {},
    );

    test('the item sales report lists it without crashing', () {
      final built = rows();
      final services = built.where((r) => r.productKey == consultUuid);
      expect(services, isNotEmpty);
      expect(services.first.itemName, 'Consultation');
      expect(built.where((r) => r.productKey == sodaUuid), hasLength(1));
    });

    test('the item sales analysis adds it up without crashing', () {
      final built = rows();
      expect(() => ItemSalesAnalysisBuilder.stats(built), returnsNormally);
      final items = ItemSalesAnalysisBuilder.items(built);
      expect(items.map((g) => g.label), contains('Consultation'));
      expect(() => ItemSalesAnalysisBuilder.categories(built), returnsNormally);
      expect(() => ItemSalesAnalysisBuilder.channels(built), returnsNormally);
      expect(() => ItemSalesAnalysisBuilder.types(built), returnsNormally);
    });

    testWidgets('a product record row shows it', (tester) async {
      await pumpSales(
        tester,
        Scaffold(
          body: TableRowRecordWidget(
            theme: ThemeProvider(),
            recordIndex: 0,
            record: serviceRecord(),
            isSummary: false,
          ),
        ),
        size: desktop,
      );
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Consultation'), findsWidgets);
    });

    test('item history has nothing for a service, and filtering by it '
        'is empty, not an error', () {
      final filters = ItemHistoryReportFilters()..itemUuid = consultUuid;
      expect(
        ItemHistoryReportQuery.filterAndSort(
          rows: const [],
          filters: filters,
          sortField: ItemHistorySortField.createdAt,
          ascending: false,
          departmentsEnabled: false,
        ),
        isEmpty,
      );
    });
  });
}
