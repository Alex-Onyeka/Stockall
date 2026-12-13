import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/providers/orders_action_provider.dart';
import 'package:stockall/providers/orders_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// An order with 2 Managed Soda (stock 50) and a 2-hour Consultation,
// delivered through makeOrderItemDelivery: first 1 Soda and 1.5 hours
// (as the item dialog adds them), then the rest (as "Deliver All
// Items" adds them). The service line never blocks a delivery; the
// item's stock drops only on delivery; the service writes no item
// history; each delivery receipt's service line keeps its service
// and starts at the starting status.
//
// The receipt page each delivery opens is never drawn: it logs when
// it opens, and a log on the fake clock would hang the next save.
// Looked up after setUpAll (OrdersProvider needs Supabase).
OrdersActionProvider get actions => OrdersActionProvider();
OrdersProvider get orders => OrdersProvider();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  // On the real clock, without drawing a frame after.
  Future<T?> quiet<T>(WidgetTester tester, Future<T> Function() body) async {
    final result = await tester.runAsync(body);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    return result;
  }

  Orders stored(String uuid) => orders.orders.singleWhere((o) => o.uuid == uuid);

  OrderItems serviceItem(Orders order) =>
      order.orderItems.singleWhere((item) => item.isServiceLine);

  OrderItems sodaItem(Orders order) =>
      order.orderItems.singleWhere((item) => !item.isServiceLine);

  List<TempMainReceipt> deliveries(String orderUuid) =>
      MainReceiptFunc().getReceipts().where((r) => r.orderUuid == orderUuid)
          .toList();

  TempProductSaleRecord serviceRecord(TempMainReceipt receipt) =>
      receipt.getItems().singleWhere((line) => line.isServiceLine);

  // As the item dialog adds a line: a copy of the order line at
  // [quantity].
  void pick(OrderItems orderItem, double quantity) {
    final item = orderItem.copyWith();
    item.useGroupQuantity = false;
    item.quantity = quantity;
    actions.addItemToList(item: item);
  }

  Future<void> deliver(
    WidgetTester tester,
    BuildContext context,
    Orders order,
  ) async {
    expect(orders.areOrderDeliveryQuantitiesValid(order), isTrue);
    await quiet(
      tester,
      () => orders.makeOrderItemDelivery(
        order: order,
        context: context,
        cashAmount: 0,
        bankAmount: actions.totalOrdersAmount(),
        customerAmount: 0,
      ),
    );
  }

  testWidgets('a part delivery, then the rest: only the item\'s stock '
      'drops; the service is delivered at its starting status', (
    tester,
  ) async {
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

    // The order: no stock taken.
    final placed = await quiet(tester, () async {
      await storeSoda();
      await storeCart(
        cart(
          'bbbb1111-0000-0000-0000-000000000001',
          type: 3,
          items: [
            sodaLine(2),
            serviceCartLine(service: consultation(), quantity: 2),
          ],
          customerUuid: adaUuid,
          customerName: longCustomerName,
        ),
      );
      return sales.checkoutMain(
        context: context,
        salesCartItem: sales.currentCart(),
        shopId: 1,
        payments: const [],
        partPayment: null,
      );
    });
    final orderUuid = placed!.order!.uuid!;
    expect(sodaStock(), 50);
    final sodaHistory = historyCount(sodaUuid);
    expect(historyCount(consultUuid), 0);
    expect(deliveries(orderUuid), isEmpty);

    // Part: 1 Soda and 1.5 hours.
    actions.clearAll();
    var order = stored(orderUuid);
    // Who checked the order out stays on it through the deliveries.
    final checkedOutBy = (order.checkoutStaffUuid, order.checkoutStaffName);
    expect(checkedOutBy.$1, isNotNull);
    expect(checkedOutBy.$2, isNotNull);
    pick(sodaItem(order), 1);
    pick(serviceItem(order), 1.5);
    expect(actions.totalOrdersAmount(), 500 + 7500);
    await deliver(tester, context, order);

    expect(actions.orderListItems, isEmpty, reason: 'delivery went through');
    expect(sodaStock(), 49);
    expect(historyCount(sodaUuid), sodaHistory + 1);
    expect(historyCount(consultUuid), 0);
    order = stored(orderUuid);
    expect(sodaItem(order).remainingQuantity, 1);
    expect(serviceItem(order).remainingQuantity, 0.5);
    expect((order.checkoutStaffUuid, order.checkoutStaffName), checkedOutBy);
    expect(deliveries(orderUuid), hasLength(1));
    final first = serviceRecord(deliveries(orderUuid).single);
    expect(first.serviceUuid, consultUuid);
    expect(first.serviceStatus, 'pending');
    expect(first.productUuid, consultUuid);
    expect(first.isProductManaged, isFalse);
    expect(first.quantity, 1.5);
    expect(first.revenue, 7500);

    // The rest, as "Deliver All Items" adds it: the service line is
    // not left out.
    expect(actions.addAllItemsToList(items: order.orderItems), 1);
    expect(actions.orderListItems, hasLength(2));
    expect(actions.totalOrdersAmount(), 500 + 2500);
    await deliver(tester, context, order);

    expect(actions.orderListItems, isEmpty, reason: 'delivery went through');
    expect(sodaStock(), 48);
    expect(historyCount(sodaUuid), sodaHistory + 2);
    expect(historyCount(consultUuid), 0);
    order = stored(orderUuid);
    expect(sodaItem(order).remainingQuantity, 0);
    expect(serviceItem(order).remainingQuantity, 0);
    final both = deliveries(orderUuid);
    expect(both, hasLength(2));
    final second = both
        .map(serviceRecord)
        .singleWhere((line) => line.uuid != first.uuid);
    expect(second.serviceUuid, consultUuid);
    expect(second.serviceStatus, 'pending');
    expect(second.quantity, 0.5);
    expect(second.revenue, 2500);
    for (final receipt in both) {
      final item = receipt.getItems().singleWhere((l) => !l.isServiceLine);
      expect(item.serviceUuid, isNull);
      expect(item.serviceStatus, isNull);
    }
  });
}
