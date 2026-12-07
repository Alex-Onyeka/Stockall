import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/quantity_update/quantity_update_func.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_order_dialog.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/pages/products/compnents/group_product_badge.dart';
import 'package:stockall/pages/products/compnents/product_tile_cart_search.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/nav_provider.dart';
import 'package:stockall/providers/orders_action_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import 'hotel_screen_harness.dart';

// Group Products in a room booking's cart (Booking Details' New
// Order) and in an order's deliveries. "Food Basket" is 2 Bread
// + 1 Milk (managed) + 1 Wrapping (not managed).
//
// A booking's cart is a SalesProvider cart, so every path here
// is the one Make Sales uses: these tests run each of them from
// a booking. Hive writes run on the real clock (tester.runAsync),
// as in booking_cart_session_test.dart; the New Order dialog
// tests come last.

const desktop = Size(1400, 900);

final sales = SalesProvider();
final bookings = BookingRecordsProvider();

ProductUnitsClass unit(String productUuid) => ProductUnitsClass(
  uuid: '$productUuid-unit',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  conversion: 1,
  name: 'Unit(s)',
  isPrimary: true,
  productUuid: productUuid,
);

ProductPricesClass price(String productUuid, double value) =>
    ProductPricesClass(
      uuid: '$productUuid-price',
      staffUuid: null,
      createdAt: DateTime.utc(2026),
      staffName: null,
      priceValue: value,
      name: 'Price',
      isPrimary: true,
      itemUuid: productUuid,
    );

TempProductClass product({
  required String uuid,
  required String name,
  required double? quantity,
  required double costPrice,
  required double sellingPrice,
  bool isManaged = true,
  List<GroupProductItem>? groupProductItems,
}) => TempProductClass(
  uuid: uuid,
  name: name,
  shopId: 1,
  unit: 'Unit(s)',
  isRefundable: false,
  costPrice: costPrice,
  sellingPrice: sellingPrice,
  quantity: quantity,
  lowQtty: 0,
  createdAt: DateTime.utc(2026),
  setCustomPrice: false,
  departmentName: null,
  departmentUuid: null,
  isManaged: isManaged,
  groupUnit: null,
  qttyPerGroup: null,
  wholeSalePrice: null,
  storageUuid: null,
  categories: [],
  useGroupUnit: false,
  unitsList: [unit(uuid)],
  pricesList: [price(uuid, sellingPrice)],
  widthDimension: null,
  heightDimension: null,
  manageSalesWastage: false,
  isGroupProduct: groupProductItems == null ? null : true,
  groupProductItems: groupProductItems,
);

TempProductClass bread({double quantity = 20}) => product(
  uuid: 'bread',
  name: 'Bread',
  quantity: quantity,
  costPrice: 300,
  sellingPrice: 500,
);

TempProductClass milk({double quantity = 6}) => product(
  uuid: 'milk',
  name: 'Milk',
  quantity: quantity,
  costPrice: 800,
  sellingPrice: 1000,
);

TempProductClass wrapping() => product(
  uuid: 'wrapping',
  name: 'Wrapping',
  quantity: null,
  costPrice: 50,
  sellingPrice: 100,
  isManaged: false,
);

GroupProductItem item(String productUuid, double quantity) =>
    GroupProductItem(
      productUuid: productUuid,
      productName: productUuid,
      quantity: quantity,
      unitUuid: '$productUuid-unit',
      unitName: 'Unit(s)',
      unitConversion: 1,
    );

TempProductClass basket() => product(
  uuid: 'basket',
  name: 'Food Basket',
  quantity: 0,
  costPrice: 0,
  sellingPrice: 5000,
  isManaged: false,
  groupProductItems: [
    item('bread', 2),
    item('milk', 1),
    item('wrapping', 1),
  ],
);

var _line = 0;
TempCartItem lineOf(TempProductClass item, double quantity) =>
    TempCartItem.forProduct(item, quantity: quantity)
      ..uuid = 'gp-booking-line-${_line++}';

var _cart = 0;
String nextCartId() =>
    'bbbbbbbb-0000-0000-0000-${(_cart++).toString().padLeft(12, '0')}';

TempCart cart({
  int type = 1,
  List<TempCartItem>? items,
  List<TempCartItem>? oldItems,
  String? receiptUuidEdit,
  String? bookingUuid,
}) => TempCart(
  tempCartItems: oldItems,
  comment: null,
  timeOfDay: null,
  hasPrintedDocket: false,
  subStaffName: null,
  customDate: null,
  departmentName: null,
  departmentUuid: null,
  staffId: 'staff-a',
  staffName: 'Ada',
  cartItems: items ?? [],
  cartItemTypeIndex: type,
  id: nextCartId(),
  orderUuidEdit: null,
  receiptUuidEdit: receiptUuidEdit,
  bookingUuid: bookingUuid,
);

// Make Sales' carts become [carts]; every booking's cart goes.
Future<void> storeCarts(List<TempCart> carts) async {
  await sales.deleteAllCarts();
  await CartFunc().createMainCart(
    TempMainCart(mainCartId: 'gp-booking-main', cartQueue: carts),
  );
  await sales.fetchMainCart();
}

// Replaces the items in stock with [products].
Future<void> seed(List<TempProductClass> products) async {
  await ProductsFunc().clearProducts();
  for (final entry in products) {
    await ProductsFunc().createProduct(entry);
  }
  await DataProvider().getProductsOffline(1);
}

double? stock(String uuid) =>
    ProductsFunc().getSingleProduct(uuid: uuid)?.quantity;

// Runs [body] on the real clock (Hive), then lets anything it
// started without waiting finish.
Future<T?> real<T>(WidgetTester tester, Future<T> Function() body) async {
  final result = await tester.runAsync(body);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  return result;
}

// The routes pushed on the test page's Navigator.
class PushLog extends NavigatorObserver {
  final pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
  }
}

// A bare page: its context, and what gets pushed from it.
Future<(BuildContext, PushLog)> pumpHost(WidgetTester tester) async {
  final log = PushLog();
  late BuildContext context;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<NavProvider>.value(value: NavProvider()),
        ChangeNotifierProvider<SubscriptionProvider>.value(
          value: SubscriptionProvider(),
        ),
        ChangeNotifierProvider<SalesProvider>.value(value: sales),
        ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
        ChangeNotifierProvider<ReceiptsProvider>.value(
          value: ReceiptsProvider(),
        ),
      ],
      child: MaterialApp(
        navigatorObservers: [log],
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    ),
  );
  return (context, log);
}

// Makes [bookingUuid]'s cart the current cart with [lines] in
// it, as New Order does while its dialog is open.
Future<void> openBookingCart(
  WidgetTester tester,
  String bookingUuid,
  List<TempCartItem> lines, {
  int type = 1,
}) => real(tester, () async {
  final booking = hotel.booking(bookingUuid);
  await sales.startBookingCart(
    bookingUuid: bookingUuid,
    customerUuid: booking.customerUuid,
    customerName: booking.customerName,
  );
  sales.currentCart()
    ..cartItems.clear()
    ..cartItems.addAll(lines)
    ..cartItemTypeIndex = type;
  await CartFunc().updateMainCart(sales.currentMainCart());
});

// Checks out the current cart, paid in cash when it is a sale.
Future<CheckoutResponse?> checkoutCurrent(
  WidgetTester tester,
  BuildContext context,
) {
  final total = sales.calcFinalTotal();
  return real<CheckoutResponse?>(
    tester,
    () => sales.checkoutMain(
      context: context,
      salesCartItem: sales.currentCart(),
      shopId: 1,
      payments:
          sales.currentCart().cartItemTypeIndex == 1
              ? [PaymentEntry(method: PaymentMethods.cash, amount: total)]
              : const [],
    ),
  );
}

// Opens [receipt] for editing, as onEditReceipt does: a Make
// Sales cart that stays linked to the receipt's booking.
Future<void> reopen(
  WidgetTester tester,
  BuildContext context,
  TempMainReceipt receipt,
) async {
  List<TempCartItem> lines() => sales.convertReceiptToCartItems(
    receipt: receipt,
    saleRecords: receipt.getItems().map((item) => item.copy()).toList(),
    context: context,
  );
  await real(
    tester,
    () => storeCarts([
      cart(
        items: lines(),
        oldItems: lines(),
        receiptUuidEdit: receipt.uuid,
        bookingUuid: receipt.bookingUuid,
      ),
    ]),
  );
}

bool canAdd(TempCartItem line) => sales.canAddProductToCart(
  isEdit: false,
  newCartItem: line,
  quantityToAdd: line.quantity,
);

Orders storedOrder(String? orderUuid) =>
    OrdersProvider().orders.firstWhere((order) => order.uuid == orderUuid);

List<TempMainReceipt> deliveriesOf(String? orderUuid) =>
    ReceiptsProvider().receipts
        .where((receipt) => receipt.orderUuid == orderUuid)
        .toList();

// Delivers [quantity] of [orderUuid]'s only line through
// OrdersProvider.makeOrderItemDelivery, as the Deliver page
// does, paid in cash. True when a delivery receipt was made:
// its Receipt page is pushed, and the test page is replaced
// before that page builds. False when the delivery was refused:
// the alert saying so is left on screen.
Future<bool> deliver(
  WidgetTester tester,
  String? orderUuid,
  double quantity,
) async {
  final (context, log) = await pumpHost(tester);
  final pushedBefore = log.pushed.length;
  final action = OrdersActionProvider();
  await tester.runAsync(() async {
    await OrdersProvider().loadOrdersOffline(1);
    final order = storedOrder(orderUuid);
    action.clearAll();
    action.orderListItems = [
      order.orderItems.single.copyWith(quantity: quantity),
    ];
    await OrdersProvider().makeOrderItemDelivery(
      order: order,
      context: context,
      cashAmount: action.totalOrdersAmount(),
      bankAmount: 0,
      customerAmount: 0,
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await OrdersProvider().loadOrdersOffline(1);
    await ReceiptsProvider().loadReceiptsOffline(1);
  });
  final delivered = log.pushed
      .skip(pushedBefore)
      .any((route) => route is MaterialPageRoute);
  if (delivered) {
    await tester.pumpWidget(const SizedBox());
  } else {
    await tester.pump();
  }
  action.clearAll();
  return delivered;
}

// The New Order dialog, as hotel_booking_orders_narrow_test.dart
// opens it.
Future<void> prefill(
  WidgetTester tester,
  String bookingUuid, {
  List<TempCartItem> items = const [],
}) async {
  await openBookingCart(tester, bookingUuid, items);
  sales.endBookingCart();
  await tester.pump();
}

Future<void> openNewOrder(WidgetTester tester, String bookingUuid) async {
  final context = tester.element(find.text('open'));
  await tester.runAsync(() async {
    unawaited(
      showBookingOrderDialog(
        context: context,
        booking: hotel.booking(bookingUuid),
      ),
    );
    for (var i = 0; i < 20 && !sales.isBookingCartActive; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  });
  await settle(tester);
  expect(find.byType(BookingOrderDialog), findsOneWidget);
}

Finder inDialog(Finder finder) =>
    find.descendant(of: find.byType(BookingOrderDialog), matching: finder);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    // One screen, no customer display: the window calls do nothing.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('screen_retriever'),
          (call) async => {'displays': <Object>[]},
        );
    UserProvider().currentUserMain!.access = [
      Authorizations().makeSale,
      Authorizations().viewItemQuantity,
      Authorizations().editSellingPrice,
    ];
  });
  tearDownAll(tearDownHotelHarness);
  // A cart session or dialog left open ends here.
  tearDown(() => sales.endBookingCart());

  group('a booking\'s cart', () {
    testWidgets('holds a group\'s items against Make Sales, and Make '
        'Sales\' against it', (tester) async {
      final booking = hotel.activeBookingUuid;
      final (context, _) = await pumpHost(tester);
      await real(tester, () async {
        await seed([bread(), milk(), wrapping(), basket()]);
        await storeCarts([cart()]);
      });

      // 2 baskets wait in the booking's New Order (dialog closed).
      await openBookingCart(tester, booking, [lineOf(basket(), 2)]);
      sales.endBookingCart();
      expect(sales.bookingCartItemCount(booking), 1);
      expect(sales.itemStockHeldInCarts('bread'), 4);
      expect(sales.itemStockHeldInCarts('milk'), 2);
      // Make Sales: 6 − 2 milk leaves 4 baskets; 20 − 4 bread
      // leaves 16 loaves.
      expect(
        basket().groupProductQuantityText(afterCarts: true),
        '4 available',
      );
      await real(tester, () async {
        expect(canAdd(lineOf(basket(), 4)), true);
        expect(canAdd(lineOf(basket(), 5)), false);
        expect(canAdd(lineOf(bread(), 16)), true);
        expect(canAdd(lineOf(bread(), 17)), false);
        // Wrapping is not managed: nothing limits it.
        expect(canAdd(lineOf(wrapping(), 1000)), true);
      });

      // The other way round: Make Sales holds 5 baskets, so the
      // booking can take 1.
      await real(
        tester,
        () => storeCarts([
          cart(items: [lineOf(basket(), 5)]),
        ]),
      );
      await openBookingCart(tester, booking, []);
      expect(sales.currentCart().bookingUuid, booking);
      await real(tester, () async {
        expect(canAdd(lineOf(basket(), 2)), false);
        expect(canAdd(lineOf(basket(), 1)), true);
      });

      // Added as the sale dialog adds it, then edited and removed.
      await real(
        tester,
        () => sales.addItemToCart(
          context: context,
          newItem: lineOf(basket(), 1),
          isCustomEdit: false,
        ),
      );
      final line = sales.currentCart().getCartItems().single;
      expect(line.item.isGroupProduct, true);
      expect(line.quantity, 1);
      expect(sales.itemStockHeldInCarts('milk'), 6);
      // No milk is left for a second basket.
      final edited = await real(
        tester,
        () => sales.editCartItemQuantity(
          cartItem: line,
          number: 2,
          setTotalPrice: false,
          setCustomPrice: false,
        ),
      );
      expect(edited, false);
      expect(sales.currentCart().getCartItems().single.quantity, 1);
      await real(
        tester,
        () => sales.removeItemFromCart(
          sales.currentCart().getCartItems().single,
          context,
        ),
      );
      expect(sales.currentCart().getCartItems(), isEmpty);
      expect(sales.itemStockHeldInCarts('milk'), 5);
      // Nothing left stock: carts only hold it.
      expect(stock('bread'), 20);
      expect(stock('milk'), 6);
    });

    testWidgets('a Real Sale takes the items and belongs to the booking; '
        'editing and deleting it move them back', (tester) async {
      final booking = hotel.activeBookingUuid;
      final (context, _) = await pumpHost(tester);
      await real(tester, () async {
        await seed([bread(), milk(), wrapping(), basket()]);
        await storeCarts([cart()]);
      });
      final updatesBefore =
          QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .map((update) => update.uuid)
              .toSet();

      await openBookingCart(tester, booking, [lineOf(basket(), 2)]);
      final sold = await checkoutCurrent(tester, context);

      final receipt = sold!.receipt!;
      expect(receipt.bookingUuid, booking);
      expect(stock('bread'), 16);
      expect(stock('milk'), 4);
      expect(stock('wrapping'), isNull);
      expect(stock('basket'), 0);
      // One line, with what it was sold with.
      final record = receipt.getItems().single;
      expect(record.productUuid, 'basket');
      expect(record.quantity, 2);
      expect(record.groupProductItems?.length, 3);
      // Queued for the server: bread and milk only.
      final updates =
          QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .where((update) => !updatesBefore.contains(update.uuid))
              .toList();
      expect(updates.map((update) => update.productUuid).toSet(), {
        'bread',
        'milk',
      });
      // The booking's cart is gone; Make Sales' is current again.
      expect(sales.isBookingCartActive, false);
      expect(sales.bookingMainCartFor(booking), isNull);

      // 2 → 3 baskets: one more set.
      await reopen(tester, context, receipt);
      expect(sales.currentCart().bookingUuid, booking);
      sales.currentCart().getCartItems().single.quantity = 3;
      final more = await checkoutCurrent(tester, context);
      expect(more?.receipt?.uuid, receipt.uuid);
      expect(more?.receipt?.bookingUuid, booking);
      expect(stock('bread'), 14);
      expect(stock('milk'), 3);

      // 3 → 1 basket: two sets back.
      await reopen(tester, context, more!.receipt!);
      sales.currentCart().getCartItems().single.quantity = 1;
      final fewer = await checkoutCurrent(tester, context);
      expect(stock('bread'), 18);
      expect(stock('milk'), 5);

      final deleted = await real(
        tester,
        () => ReceiptsProvider().deleteReceipt(fewer!.receipt!, []),
      );
      expect(deleted, 1);
      expect(stock('bread'), 20);
      expect(stock('milk'), 6);
    });

    testWidgets('a sale, an invoice and a part-delivered order; cancel and '
        'refund leave stock alone; Delete Booking with its orders puts it '
        'all back', (tester) async {
      // Bola's booking, which the test cancels and deletes.
      final booking = hotel.accountPaidBookingUuid;
      final (context, _) = await pumpHost(tester);
      await real(tester, () async {
        await seed([bread(), milk(), wrapping(), basket()]);
        await storeCarts([cart()]);
      });

      await openBookingCart(tester, booking, [lineOf(basket(), 2)]);
      final sale = await checkoutCurrent(tester, context);
      expect(sale?.receipt?.bookingUuid, booking);
      expect(stock('bread'), 16);
      expect(stock('milk'), 4);

      await openBookingCart(tester, booking, [lineOf(basket(), 1)], type: 2);
      final invoiced = await checkoutCurrent(tester, context);
      expect(invoiced?.invoice?.bookingUuid, booking);
      expect(stock('bread'), 14);
      expect(stock('milk'), 3);

      // An order holds nothing until it is delivered.
      await openBookingCart(tester, booking, [lineOf(basket(), 3)], type: 3);
      final ordered = await checkoutCurrent(tester, context);
      final order = ordered!.order!;
      expect(order.bookingUuid, booking);
      expect(order.orderItems.single.groupProductItems?.length, 3);
      expect(stock('bread'), 14);
      expect(stock('milk'), 3);

      expect(await deliver(tester, order.uuid, 1), true);
      expect(stock('bread'), 12);
      expect(stock('milk'), 2);
      expect(storedOrder(order.uuid).orderItems.single.remainingQuantity, 2);

      // Cancelled with a refund: a receipt with no items.
      final cancelled = await real(
        tester,
        () => bookings.cancelWithRefund(
          booking: hotel.booking(booking),
          refundAmount: 1000,
        ),
      );
      expect(cancelled?.isOk, true, reason: cancelled?.error);
      expect(stock('bread'), 12);
      expect(stock('milk'), 2);

      final result = await real(tester, () async {
        await ReceiptsProvider().loadReceiptsOffline(1);
        await InvoicesProvider().loadInvoicesOffline(1);
        await OrdersProvider().loadOrdersOffline(1);
        expect(
          bookings.deleteRecordsFor(booking).orders.length,
          3,
          reason: 'the sale, the invoice and the order',
        );
        return bookings.deleteBooking(
          hotel.booking(booking),
          withRecords: true,
        );
      });
      expect(result?.isOk, true, reason: result?.error);
      expect(bookings.bookingByUuid(booking), isNull);
      expect(bookings.ordersForBooking(booking), isEmpty);
      expect(stock('bread'), 20);
      expect(stock('milk'), 6);
      expect(stock('wrapping'), isNull);
      expect(stock('basket'), 0);
    });
  });

  group('order delivery', () {
    testWidgets('3 baskets ordered: delivered 1, then 2, by whole groups '
        'and within stock; deleting a delivery puts it back', (tester) async {
      final (context, _) = await pumpHost(tester);
      await real(tester, () async {
        await seed([bread(), milk(), wrapping(), basket()]);
        await storeCarts([
          cart(type: 3, items: [lineOf(basket(), 3)]),
        ]);
      });
      final order = (await checkoutCurrent(tester, context))!.order!;
      final orderLine = order.orderItems.single;
      expect(orderLine.productUuid, 'basket');
      expect(orderLine.groupProductItems?.map((entry) => entry.productUuid), [
        'bread',
        'milk',
        'wrapping',
      ]);
      expect(stock('bread'), 20);
      expect(stock('milk'), 6);

      // Half a basket is refused.
      expect(await deliver(tester, order.uuid, 1.5), false);
      expect(find.text('Delivery Quantity Changed'), findsOneWidget);
      expect(stock('bread'), 20);
      expect(deliveriesOf(order.uuid), isEmpty);
      expect(storedOrder(order.uuid).orderItems.single.remainingQuantity, 3);

      // 1 of 3.
      final updatesBefore =
          QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .map((update) => update.uuid)
              .toSet();
      expect(await deliver(tester, order.uuid, 1), true);
      expect(stock('bread'), 18);
      expect(stock('milk'), 5);
      expect(stock('wrapping'), isNull);
      expect(stock('basket'), 0);
      expect(storedOrder(order.uuid).orderItems.single.remainingQuantity, 2);
      final first = deliveriesOf(order.uuid).single;
      expect(first.salesTypeIndex, 3);
      final delivered = first.getItems().single;
      expect(delivered.productUuid, 'basket');
      expect(delivered.quantity, 1);
      expect(delivered.groupProductItems?.length, 3);
      final updates =
          QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .where((update) => !updatesBefore.contains(update.uuid))
              .toList();
      expect(updates.map((update) => update.productUuid).toSet(), {
        'bread',
        'milk',
      });
      expect(
        updates
            .firstWhere((update) => update.productUuid == 'bread')
            .quantity,
        2,
      );
      expect(updates.every((update) => !update.isIncrement), true);

      // The other 2 need 2 milk; with 1 in stock it is refused.
      await real(
        tester,
        () => seed([
          bread(quantity: 18),
          milk(quantity: 1),
          wrapping(),
          basket(),
        ]),
      );
      expect(await deliver(tester, order.uuid, 2), false);
      expect(find.text('Delivery Quantity Changed'), findsOneWidget);
      expect(stock('bread'), 18);
      expect(stock('milk'), 1);
      expect(deliveriesOf(order.uuid).length, 1);

      // Milk restocked: the last 2.
      await real(
        tester,
        () => seed([
          bread(quantity: 18),
          milk(quantity: 5),
          wrapping(),
          basket(),
        ]),
      );
      expect(await deliver(tester, order.uuid, 2), true);
      expect(stock('bread'), 14);
      expect(stock('milk'), 3);
      expect(storedOrder(order.uuid).orderItems.single.remainingQuantity, 0);
      expect(deliveriesOf(order.uuid).length, 2);

      // Nothing is left to deliver.
      expect(await deliver(tester, order.uuid, 1), false);
      expect(stock('bread'), 14);
      expect(deliveriesOf(order.uuid).length, 2);

      // Deleting the first delivery: its basket is owed again
      // and its items are back.
      final removed = await real(
        tester,
        () => OrdersProvider().deleteDeliveryReceipt(
          receipt: first,
          records: first.getItemsNoVoid(),
          orderUuid: order.uuid,
        ),
      );
      expect(removed, 1);
      await real(tester, () => OrdersProvider().loadOrdersOffline(1));
      expect(stock('bread'), 16);
      expect(stock('milk'), 4);
      expect(storedOrder(order.uuid).orderItems.single.remainingQuantity, 1);
    });

    testWidgets('a delivery uses the items the group was ordered with', (
      tester,
    ) async {
      final (context, _) = await pumpHost(tester);
      await real(tester, () async {
        await seed([bread(), milk(), wrapping(), basket()]);
        await storeCarts([
          cart(type: 3, items: [lineOf(basket(), 2)]),
        ]);
      });
      final order = (await checkoutCurrent(tester, context))!.order!;

      // The basket is changed to 5 breads only.
      await real(
        tester,
        () => seed([
          bread(),
          milk(),
          wrapping(),
          product(
            uuid: 'basket',
            name: 'Food Basket',
            quantity: 0,
            costPrice: 0,
            sellingPrice: 5000,
            isManaged: false,
            groupProductItems: [item('bread', 5)],
          ),
        ]),
      );

      expect(await deliver(tester, order.uuid, 2), true);
      // 2 × (2 bread + 1 milk), as ordered.
      expect(stock('bread'), 16);
      expect(stock('milk'), 4);
    });
  });

  // Last: these build the Make Sales pieces on the test's clock.
  group('New Order dialog', () {
    for (final size in [phone, desktop]) {
      final where = size == phone ? 'mobile' : 'desktop';

      testWidgets('shows a group\'s line and what it is made of, and stops '
          'a checkout its items cannot cover ($where)', (tester) async {
        final booking = hotel.activeBookingUuid;
        await real(tester, () async {
          await seed([bread(), milk(quantity: 1), wrapping(), basket()]);
          await storeCarts([cart()]);
        });
        await pumpHotel(tester, dialogHost((context) async {}), size: size);
        await prefill(tester, booking, items: [lineOf(basket(), 2)]);
        await openNewOrder(tester, booking);

        expect(inDialog(find.byType(CartItemMain)), findsOneWidget);
        expect(inDialog(find.textContaining('Food Basket')), findsWidgets);
        expect(
          inDialog(find.text('2 Bread, 1 Milk, 1 Wrapping')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // 2 baskets need 2 milk; 1 is in stock.
        await tester.tap(inDialog(find.text('Check Out')));
        await settle(tester);
        expect(find.text('Check the Order'), findsOneWidget);
        expect(
          find.textContaining('Not enough stock for Milk'),
          findsOneWidget,
        );
        expect(inDialog(find.text('Select Payment Method')), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Add Item offers the group and opens its sale dialog '
          '($where)', (tester) async {
        final booking = hotel.activeBookingUuid;
        await real(tester, () async {
          await seed([bread(), milk(), wrapping(), basket()]);
          await storeCarts([cart()]);
        });
        await pumpHotel(tester, dialogHost((context) async {}), size: size);
        await prefill(tester, booking);
        await openNewOrder(tester, booking);

        await tester.tap(inDialog(find.text('Add Item')));
        await settle(tester);
        final tile = find.ancestor(
          of: find.byType(GroupProductBadge),
          matching: find.byType(ProductTileCartSearch),
        );
        expect(tile, findsOneWidget);
        expect(
          find.descendant(of: tile, matching: find.text('6 available')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(tile);
        await settle(tester);
        expect(find.text('Enter Item Sales'), findsOneWidget);
        expect(find.text('One Food Basket is:'), findsOneWidget);
        expect(find.text('2 Bread, 1 Milk, 1 Wrapping'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
