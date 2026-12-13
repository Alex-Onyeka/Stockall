import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_item_history/item_history.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/local_database/item_history/item_histories_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/pages/report/items_report_/item_history_report/class/item_history_report_logic.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/drafts_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 3 checkout: a mixed cart (2 Managed Soda at ₦500, stock 50,
// and a 2-hour Consultation at ₦5,000 per Hour) through checkoutMain
// as a receipt, an invoice with part payment, an order and a draft.
// The item's stock moves as before; the service line takes no stock,
// writes no item history, keeps its serviceUuid and gets its status.
// Then the receipt is edited up and down, and deleted.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  TempCartItem consultLine(double hours, {String? uuid}) => serviceCartLine(
    service: consultation(),
    quantity: hours,
    uuid: uuid,
  );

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

  // Stock back to 50 and a fresh cart of [type] with the mixed lines.
  Future<void> start(
    WidgetTester tester,
    String cartId, {
    int type = 1,
  }) async {
    await real(tester, () async {
      await ProductsFunc().createProduct(managedSoda());
      await DataProvider().getProductsOffline(1);
      await storeCart(
        cart(
          cartId,
          type: type,
          items: [sodaLine(2), consultLine(2)],
          customerUuid: adaUuid,
          customerName: longCustomerName,
        ),
      );
    });
    expect(sodaStock(), 50);
  }

  Future<CheckoutResponse?> checkout(
    WidgetTester tester,
    BuildContext context, {
    List<PaymentEntry> payments = const [],
    double? partPayment,
  }) => real<CheckoutResponse?>(
    tester,
    () => sales.checkoutMain(
      context: context,
      salesCartItem: sales.currentCart(),
      shopId: 1,
      payments: payments,
      partPayment: partPayment,
    ),
  );

  TempProductSaleRecord serviceRecord(List<TempProductSaleRecord> lines) =>
      lines.singleWhere((line) => line.isServiceLine);

  // A real sale, to edit and delete.
  Future<TempMainReceipt> sell(
    WidgetTester tester,
    BuildContext context,
    String cartId,
  ) async {
    await start(tester, cartId);
    final res = await checkout(tester, context, payments: cash(11000));
    return res!.receipt!;
  }

  // The receipt as it is stored now (what an edit reads).
  TempMainReceipt stored(String uuid) =>
      ReceiptsProvider().receipts.where((r) => r.uuid == uuid).firstOrNull ??
      MainReceiptFunc().getSingleReceipt(uuid: uuid)!;

  // An edit cart for [receipt], as editReceipt builds it, with the
  // item at [soda] and the service at [hours].
  Future<void> startEdit(
    WidgetTester tester,
    BuildContext context,
    TempMainReceipt receipt, {
    required double soda,
    required double hours,
  }) async {
    List<TempCartItem> lines() => sales.convertReceiptToCartItems(
      receipt: receipt,
      saleRecords: receipt.getItems().map((r) => r.copy()).toList(),
      context: context,
    );
    final edited =
        lines().map((line) {
          return line.copyWith(quantity: line.isServiceLine ? hours : soda);
        }).toList();
    await real(
      tester,
      () => storeCart(
        TempCart(
          tempCartItems: lines(),
          orderUuidEdit: null,
          comment: null,
          timeOfDay: null,
          hasPrintedDocket: false,
          subStaffName: null,
          customDate: null,
          departmentName: null,
          departmentUuid: null,
          staffId: 'staff-a',
          staffName: 'Ada',
          id: 'edit-${receipt.uuid}',
          createdDate: receipt.createdAt,
          cartItems: edited,
          cartItemTypeIndex: 1,
          receiptUuidEdit: receipt.uuid,
          isReceiptEdit: true,
          selectedCustomer: receipt.customerUuid,
          selectedCustomerName: receipt.customerName,
        ),
      ),
    );
  }

  testWidgets('a receipt: the item stock drops; the service writes no '
      'history and starts at its starting status', (tester) async {
    final context = await host(tester);
    await start(tester, 'aaaa1111-0000-0000-0000-000000000001');
    final sodaHistory = historyCount(sodaUuid);
    final res = await checkout(tester, context, payments: cash(11000));

    final receipt = res!.receipt!;
    expect(sodaStock(), 48);
    expect(historyCount(sodaUuid), sodaHistory + 1);
    expect(historyCount(consultUuid), 0);
    final line = serviceRecord(receipt.getItems());
    expect(line.serviceUuid, consultUuid);
    expect(line.serviceStatus, 'pending');
    expect(line.productUuid, consultUuid);
    expect(line.isProductManaged, isFalse);
    expect(line.quantity, 2);
    expect(line.revenue, 10000);
    expect(line.unit, 'Hour');
    final item = receipt.getItems().singleWhere((l) => !l.isServiceLine);
    expect(item.serviceUuid, isNull);
    expect(item.serviceStatus, isNull);

    // The item history report over what was written: the item's
    // sale is there; filtering by the service is empty, not an error.
    List<ItemHistory> history(String? itemUuid) =>
        ItemHistoryReportQuery.filterAndSort(
          rows: ItemHistoriesFunc().getItemHistories(),
          filters: ItemHistoryReportFilters()..itemUuid = itemUuid,
          sortField: ItemHistorySortField.createdAt,
          ascending: false,
          departmentsEnabled: false,
        );
    expect(history(sodaUuid), isNotEmpty);
    expect(history(consultUuid), isEmpty);
    expect(history(null).where((h) => h.itemUuid == consultUuid), isEmpty);

    // Back into a cart (receipt edit): the line keeps its uuid and
    // service, and is never a custom item.
    final back = sales.convertReceiptToCartItems(
      receipt: receipt,
      saleRecords: receipt.getItems().map((r) => r.copy()).toList(),
      context: context,
    );
    final serviceBack = back.singleWhere((l) => l.isServiceLine);
    expect(serviceBack.uuid, line.uuid);
    expect(serviceBack.serviceUuid, consultUuid);
    expect(serviceBack.item.uuid, consultUuid);
    expect(serviceBack.item.isManaged, isFalse);
    expect(serviceBack.quantity, 2);
    expect(serviceBack.totalCost(), 10000);
  });

  testWidgets('an invoice with part payment: the item stock drops; the '
      'part-payment receipt keeps the service, not the status', (
    tester,
  ) async {
    final context = await host(tester);
    await start(tester, 'aaaa2222-0000-0000-0000-000000000002', type: 2);
    final res = await checkout(
      tester,
      context,
      payments: cash(3000),
      partPayment: 3000,
    );

    final invoice = res!.invoice!;
    expect(sodaStock(), 48);
    expect(historyCount(consultUuid), 0);
    final line = serviceRecord(invoice.getItems());
    expect(line.serviceUuid, consultUuid);
    expect(line.serviceStatus, 'pending');

    final paid = MainReceiptFunc().getReceipts().where(
      (r) => r.invoiceUuid == invoice.uuid,
    );
    expect(paid, isNotEmpty);
    final paidLine = serviceRecord(paid.first.getItems());
    expect(paidLine.serviceUuid, consultUuid);
    // The status lives on the invoice line only.
    expect(paidLine.serviceStatus, isNull);

    final back = InvoicesProvider().convertInvoiceToCartItems(
      invoice: invoice,
      saleRecords: invoice.getItems().map((r) => r.copy()).toList(),
      context: context,
    );
    final serviceBack = back.singleWhere((l) => l.isServiceLine);
    expect(serviceBack.uuid, line.uuid);
    expect(serviceBack.item.isManaged, isFalse);
  });

  testWidgets('an order: stock is not held (as for items); the service '
      'keeps its service and writes no history', (tester) async {
    final context = await host(tester);
    await start(tester, 'aaaa3333-0000-0000-0000-000000000003', type: 3);
    final res = await checkout(tester, context);

    final order = res!.order!;
    expect(sodaStock(), 50);
    expect(historyCount(consultUuid), 0);
    final line = order.orderItems.singleWhere((l) => l.isServiceLine);
    expect(line.serviceUuid, consultUuid);
    expect(line.quantity, 2);
    expect(line.isProductManaged, isFalse);
    expect(
      order.orderItems.singleWhere((l) => !l.isServiceLine).serviceUuid,
      isNull,
    );

    final back = OrdersProvider().convertOrderToCartItems(
      order: order,
      saleRecords: order.orderItems.map((r) => r.copyWith()).toList(),
      context: context,
    );
    final serviceBack = back.singleWhere((l) => l.isServiceLine);
    expect(serviceBack.uuid, line.uuid);
    expect(serviceBack.serviceUuid, consultUuid);
    expect(serviceBack.item.isManaged, isFalse);
  });

  testWidgets('a draft: no stock, no history; the service comes back as a '
      'service line', (tester) async {
    await host(tester);
    await start(tester, 'aaaa4444-0000-0000-0000-000000000004', type: 4);
    final saved = await real(tester, () => sales.saveDraft());

    expect(saved, isTrue);
    expect(sodaStock(), 50);
    expect(historyCount(consultUuid), 0);
    final draft = DraftsProvider().drafts.firstWhere(
      (d) => d.draftItems.any((i) => i.serviceUuid == consultUuid),
    );
    final item = draft.draftItems.singleWhere((i) => i.isServiceLine);
    expect(item.quantity, 2);

    final back = DraftsProvider().convertDraftToCartItems(draft: draft);
    final serviceBack = back.singleWhere((l) => l.isServiceLine);
    expect(serviceBack.uuid, item.uuid);
    expect(serviceBack.serviceUuid, consultUuid);
    expect(serviceBack.item.isManaged, isFalse);
    expect(serviceBack.totalCost(), 10000);
  });

  testWidgets('editing the receipt up and down moves only the item\'s '
      'stock; the service keeps its status', (tester) async {
    final context = await host(tester);
    final receipt = await sell(
      tester,
      context,
      'aaaa5555-0000-0000-0000-000000000005',
    );
    expect(sodaStock(), 48);
    // As Phase 4 will: the service line has moved on.
    serviceRecord(stored(receipt.uuid!).getItems()).serviceStatus =
        'completed';

    // Up: 5 Soda, 3 hours (₦2,500 + ₦15,000).
    await startEdit(tester, context, stored(receipt.uuid!), soda: 5, hours: 3);
    final up = await checkout(tester, context, payments: cash(17500));
    expect(up?.receipt, isNotNull);
    expect(sodaStock(), 45);
    expect(historyCount(consultUuid), 0);
    var line = serviceRecord(stored(receipt.uuid!).getItems());
    expect(line.quantity, 3);
    expect(line.serviceUuid, consultUuid);
    expect(line.serviceStatus, 'completed');

    // Down: 1 Soda, 1 hour (₦500 + ₦5,000).
    await startEdit(tester, context, stored(receipt.uuid!), soda: 1, hours: 1);
    final down = await checkout(tester, context, payments: cash(5500));
    expect(down?.receipt, isNotNull);
    expect(sodaStock(), 49);
    expect(historyCount(consultUuid), 0);
    line = serviceRecord(stored(receipt.uuid!).getItems());
    expect(line.quantity, 1);
    expect(line.serviceStatus, 'completed');
  });

  testWidgets('editing a receipt keeps its void lines\' reasons', (
    tester,
  ) async {
    final context = await host(tester);
    final sold = await sell(
      tester,
      context,
      'aaaa8888-0000-0000-0000-000000000008',
    );
    // A void line on the saved receipt, as a tracked cart leaves it.
    final voided = sold.getItems().firstWhere((l) => !l.isServiceLine).copy(
        uuid: 'void-line',
        isVoid: true,
      )..voidReason = 'Wrong drink';
    sold.items = [...sold.getItems(), voided];
    await real(tester, () => MainReceiptFunc().createReceipt(sold));

    await startEdit(tester, context, sold, soda: 2, hours: 3);
    final inCart = sales.currentCart().getCartItemsVoid().single;
    expect(inCart.uuid, 'void-line');
    expect(inCart.voidReason, 'Wrong drink');
    final res = await checkout(tester, context, payments: cash(16000));

    expect(res?.receipt?.uuid, sold.uuid);
    final after = stored(sold.uuid!).getItems();
    expect(serviceRecord(after).quantity, 3);
    final kept = after.singleWhere((l) => l.uuid == 'void-line');
    expect(kept.isVoid, isTrue);
    expect(kept.voidReason, 'Wrong drink');
  });

  testWidgets('an invoice line going back into a cart keeps its void '
      'reason', (tester) async {
    final context = await host(tester);
    await start(tester, 'aaaa9999-0000-0000-0000-000000000009', type: 2);
    final invoice = (await checkout(tester, context))!.invoice!;
    final voided = invoice.getItems().firstWhere((l) => !l.isServiceLine).copy(
        uuid: 'void-line',
        isVoid: true,
      )..voidReason = 'Wrong drink';
    final back = InvoicesProvider().convertInvoiceToCartItems(
      invoice: invoice,
      saleRecords: [...invoice.getItems(), voided],
      context: context,
    );
    final line = back.singleWhere((l) => l.uuid == 'void-line');
    expect(line.isVoid, isTrue);
    expect(line.voidReason, 'Wrong drink');
    expect(
      back.where((l) => l.uuid != 'void-line').map((l) => l.voidReason),
      everyElement(isNull),
    );
  });

  testWidgets('deleting the receipt restores the item\'s stock only', (
    tester,
  ) async {
    final context = await host(tester);
    final receipt = await sell(
      tester,
      context,
      'aaaa6666-0000-0000-0000-000000000006',
    );
    expect(sodaStock(), 48);
    await real(
      tester,
      () => ReceiptsProvider().deleteReceipt(stored(receipt.uuid!), [
        'Managed Soda',
        'Consultation',
      ]),
    );
    expect(sodaStock(), 50);
    expect(historyCount(consultUuid), 0);
  });

  group('stock guards', () {
    test('canAddProductToCart: a service line always fits', () {
      expect(
        sales.canAddProductToCart(
          isEdit: false,
          newCartItem: consultLine(1000),
          quantityToAdd: 1000,
        ),
        isTrue,
      );
    });

    testWidgets('checkoutStockConflict ignores service lines', (
      tester,
    ) async {
      await real(tester, () async {
        await ProductsFunc().createProduct(managedSoda());
        await DataProvider().getProductsOffline(1);
        await storeCart(
          cart(
            'aaaa7777-0000-0000-0000-000000000007',
            items: [sodaLine(2), consultLine(5000)],
          ),
        );
      });
      expect(sales.checkoutStockConflict(), isNull);
      // An item over its stock still blocks.
      await real(
        tester,
        () => storeCart(
          cart(
            'aaaa8888-0000-0000-0000-000000000008',
            items: [sodaLine(60), consultLine(1)],
          ),
        ),
      );
      expect(sales.checkoutStockConflict(), isNotNull);
    });
  });
}
