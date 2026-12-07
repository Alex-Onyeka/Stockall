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
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/local_database/item_history/item_histories_func.dart';
import 'package:stockall/local_database/product_record_func.dart/product_record_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/quantity_update/quantity_update_func.dart';
import 'package:stockall/pages/orders/order_page/components/order_item_list_tile_order_page.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/drafts_provider.dart';
import 'package:stockall/providers/nav_provider.dart';
import 'package:stockall/providers/orders_action_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/printing/escpos_receipt.dart';

import 'hotel_screen_harness.dart';

// Group Products through the real stock paths: checkout of a
// sale, an invoice and an order, editing and deleting a receipt,
// and stock shared between carts. "Food Basket" is made of Bread
// and Milk (managed) and Wrapping (not managed).
//
// Hive writes run in plain async (tester.runAsync), as in
// booking_cart_session_test.dart.

final sales = SalesProvider();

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

TempProductClass basket(List<GroupProductItem> items) => product(
  uuid: 'basket',
  name: 'Food Basket',
  quantity: null,
  costPrice: 0,
  sellingPrice: 5000,
  isManaged: false,
  groupProductItems: items,
);

var _line = 0;
TempCartItem lineOf(TempProductClass item, double quantity) =>
    TempCartItem(
      item: item,
      itemUuid: item.uuid,
      quantity: quantity,
      discount: null,
      addToStock: false,
      setTotalPrice: false,
      useWholeSalePrice: false,
      useGroupQuantity: false,
      qttyPerGroup: null,
      isVoid: false,
      uuid: 'gp-line-${_line++}',
      unitUuid: '${item.uuid}-unit',
      priceUuid: '${item.uuid}-price',
      widthDimension: null,
      heightDimension: null,
      quantityType: 1,
      manageSalesWastage: null,
      isPercentageWastage: null,
      wastageAmount: null,
    );

var _cart = 0;
String nextCartId() =>
    'aaaaaaaa-0000-0000-0000-${(_cart++).toString().padLeft(12, '0')}';

TempCart cart({
  String? id,
  int type = 1,
  List<TempCartItem>? items,
  List<TempCartItem>? oldItems,
  String? receiptUuidEdit,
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
  id: id ?? nextCartId(),
  orderUuidEdit: null,
  receiptUuidEdit: receiptUuidEdit,
);

Future<void> storeCarts(List<TempCart> carts) async {
  await sales.deleteAllCarts();
  await CartFunc().createMainCart(
    TempMainCart(mainCartId: 'gp-main', cartQueue: carts),
  );
  await sales.fetchMainCart();
}

// Replaces the items in stock with [products].
Future<void> seed(List<TempProductClass> products) async {
  await ProductsFunc().clearProducts();
  for (final item in products) {
    await ProductsFunc().createProduct(item);
  }
  await DataProvider().getProductsOffline(1);
}

double? stock(String uuid) =>
    ProductsFunc().getSingleProduct(uuid: uuid)?.quantity;

Widget host(void Function(BuildContext) onContext) => MultiProvider(
  providers: [
    ChangeNotifierProvider<NavProvider>.value(value: NavProvider()),
    ChangeNotifierProvider<SubscriptionProvider>.value(
      value: SubscriptionProvider(),
    ),
    ChangeNotifierProvider<SalesProvider>.value(value: sales),
    ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
    ChangeNotifierProvider<ReceiptsProvider>.value(value: ReceiptsProvider()),
  ],
  child: MaterialApp(
    home: Builder(
      builder: (context) {
        onContext(context);
        return const SizedBox();
      },
    ),
  ),
);

Future<BuildContext> pumpHost(WidgetTester tester) async {
  late BuildContext context;
  await tester.pumpWidget(host((c) => context = c));
  return context;
}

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

// Sells [lines] from a fresh cart of [type] (1 sale, 2 invoice,
// 3 order), paid in cash when it is a sale.
Future<CheckoutResponse?> sell(
  WidgetTester tester,
  BuildContext context,
  List<TempCartItem> lines, {
  int type = 1,
}) async {
  await real(
    tester,
    () => storeCarts([cart(type: type, items: lines)]),
  );
  return checkoutCurrent(tester, context);
}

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
              ? [
                PaymentEntry(
                  method: PaymentMethods.cash,
                  amount: total,
                ),
              ]
              : const [],
    ),
  ).then((response) => response);
}

// Opens [receipt] for editing, as onEditReceipt does.
Future<void> reopen(
  WidgetTester tester,
  BuildContext context,
  TempMainReceipt receipt,
) async {
  List<TempCartItem> lines() => sales.convertReceiptToCartItems(
    receipt: receipt,
    saleRecords:
        receipt.getItems().map((item) => item.copy()).toList(),
    context: context,
  );
  await real(
    tester,
    () => storeCarts([
      cart(
        items: lines(),
        oldItems: lines(),
        receiptUuidEdit: receipt.uuid,
      ),
    ]),
  );
}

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
  });
  tearDownAll(tearDownHotelHarness);

  group('selling a group', () {
    testWidgets('2 baskets with 1 bread each take 2 breads', (tester) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 1)]);
      await real(tester, () => seed([bread(), group]));

      final res = await sell(tester, context, [lineOf(group, 2)]);

      expect(res?.receipt, isNotNull);
      expect(stock('bread'), 18);
      expect(stock('basket'), isNull);
    });

    testWidgets('2 baskets with 2 breads each take 4 breads', (tester) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2)]);
      await real(tester, () => seed([bread(), group]));

      await sell(tester, context, [lineOf(group, 2)]);

      expect(stock('bread'), 16);
    });

    testWidgets('managed items are deducted, unmanaged ones only add cost', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([
        item('bread', 2),
        item('milk', 1),
        item('wrapping', 1),
      ]);
      await real(
        tester,
        () => seed([bread(), milk(), wrapping(), group]),
      );
      // The queue is keyed by uuid, so it has no stable order.
      final updatesBefore =
          QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .map((update) => update.uuid)
              .toSet();

      final res = await sell(tester, context, [lineOf(group, 2)]);

      expect(stock('bread'), 16);
      expect(stock('milk'), 4);
      expect(stock('wrapping'), isNull);
      // One queued stock change per managed item, none for the
      // basket or the wrapping.
      final updates =
          QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .where(
                (update) => !updatesBefore.contains(update.uuid),
              )
              .toList();
      expect(
        updates.map((update) => update.productUuid).toSet(),
        {'bread', 'milk'},
      );
      expect(
        updates
            .firstWhere((update) => update.productUuid == 'bread')
            .quantity,
        4,
      );
      expect(updates.every((update) => !update.isIncrement), true);

      // One line on the receipt, with what it was sold with.
      final record = res!.receipt!.getItems().single;
      expect(record.productUuid, 'basket');
      expect(record.quantity, 2);
      expect(record.revenue, 10000);
      // (2 × 300 + 800 + 50) × 2 baskets.
      expect(record.costPrice, 2900);
      expect(record.isProductManaged, false);
      final snapshot = record.groupProductItems!;
      expect(snapshot.map((entry) => entry.productUuid), [
        'bread',
        'milk',
        'wrapping',
      ]);
      expect(snapshot[0].productName, 'Bread');
      expect(snapshot[0].costPrice, 300);
      expect(snapshot[0].isManaged, true);
      expect(snapshot[2].isManaged, false);
    });

    testWidgets('a basket and bread on its own line add up', (tester) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2)]);
      await real(tester, () => seed([bread(), group]));

      final res = await sell(tester, context, [
        lineOf(group, 2),
        lineOf(bread(), 3),
      ]);

      expect(stock('bread'), 13);
      expect(res!.receipt!.getItems().length, 2);
    });

    testWidgets('an invoice deducts, and deleting it restores', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2), item('milk', 1)]);
      await real(tester, () => seed([bread(), milk(), group]));

      final res = await sell(tester, context, [
        lineOf(group, 3),
      ], type: 2);

      expect(res?.invoice, isNotNull);
      expect(stock('bread'), 14);
      expect(stock('milk'), 3);

      await real(
        tester,
        () => ProductRecordFunc().deleteRecordsInInvoice(
          invoice: res!.invoice!,
        ),
      );
      expect(stock('bread'), 20);
      expect(stock('milk'), 6);
    });

    testWidgets('an order holds no stock and keeps its items', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2), item('wrapping', 1)]);
      await real(tester, () => seed([bread(), wrapping(), group]));

      final res = await sell(tester, context, [
        lineOf(group, 3),
      ], type: 3);

      final order = res!.order!;
      expect(stock('bread'), 20);
      final orderLine = order.orderItems.single;
      expect(orderLine.groupProductItems?.length, 2);
      expect(orderLine.groupProductItems?.first.isManaged, true);
      // Cost per basket: 2 × 300 + 50.
      expect(orderLine.costPrice, 650);

      // Delivery: whole baskets, limited by the bread in stock.
      OrdersActionProvider().orderListItems = [
        orderLine.copyWith(quantity: 2),
      ];
      expect(
        OrdersProvider().areOrderDeliveryQuantitiesValid(order),
        true,
      );
      OrdersActionProvider().orderListItems = [
        orderLine.copyWith(quantity: 1.5),
      ];
      expect(
        OrdersProvider().areOrderDeliveryQuantitiesValid(order),
        false,
      );
      await real(
        tester,
        () => seed([bread(quantity: 3), wrapping(), group]),
      );
      OrdersActionProvider().orderListItems = [
        orderLine.copyWith(quantity: 2),
      ];
      expect(
        OrdersProvider().areOrderDeliveryQuantitiesValid(order),
        false,
      );
      OrdersActionProvider().orderListItems = [];
    });
  });

  group('after the sale', () {
    testWidgets('deleting the receipt restores the managed items', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([
        item('bread', 2),
        item('milk', 1),
        item('wrapping', 1),
      ]);
      await real(
        tester,
        () => seed([bread(), milk(), wrapping(), group]),
      );
      final res = await sell(tester, context, [lineOf(group, 2)]);
      expect(stock('bread'), 16);
      expect(stock('milk'), 4);

      final deleted = await real(
        tester,
        () => ReceiptsProvider().deleteReceipt(res!.receipt!, []),
      );

      expect(deleted, 1);
      expect(stock('bread'), 20);
      expect(stock('milk'), 6);
      expect(stock('wrapping'), isNull);
    });

    testWidgets('a delete restores what was sold, not the group as it is now', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2)]);
      await real(tester, () => seed([bread(), milk(), group]));
      final res = await sell(tester, context, [lineOf(group, 2)]);
      expect(stock('bread'), 16);

      // The basket is edited to 5 breads and 1 milk.
      await real(
        tester,
        () => seed([
          bread(quantity: 16),
          milk(),
          basket([item('bread', 5), item('milk', 1)]),
        ]),
      );
      await real(
        tester,
        () => ReceiptsProvider().deleteReceipt(res!.receipt!, []),
      );

      expect(stock('bread'), 20);
      expect(stock('milk'), 6);
    });

    testWidgets('editing the quantity up deducts the difference', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2), item('milk', 1)]);
      await real(tester, () => seed([bread(), milk(), group]));
      final sold = await sell(tester, context, [lineOf(group, 2)]);
      expect(stock('bread'), 16);
      expect(stock('milk'), 4);

      await reopen(tester, context, sold!.receipt!);
      final reopened = sales.currentCart().getCartItems().single;
      expect(reopened.groupProductItems?.length, 2);
      reopened.quantity = 3;
      final res = await checkoutCurrent(tester, context);

      expect(res?.receipt?.uuid, sold.receipt!.uuid);
      expect(stock('bread'), 14);
      expect(stock('milk'), 3);
      expect(res!.receipt!.getItems().single.quantity, 3);
    });

    testWidgets('editing the quantity down restores the difference', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2), item('milk', 1)]);
      await real(tester, () => seed([bread(), milk(), group]));
      final sold = await sell(tester, context, [lineOf(group, 3)]);
      expect(stock('bread'), 14);
      expect(stock('milk'), 3);

      await reopen(tester, context, sold!.receipt!);
      sales.currentCart().getCartItems().single.quantity = 1;
      await checkoutCurrent(tester, context);

      expect(stock('bread'), 18);
      expect(stock('milk'), 5);
    });

    testWidgets('an edit uses the items the line was sold with', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2)]);
      await real(tester, () => seed([bread(), milk(), group]));
      final sold = await sell(tester, context, [lineOf(group, 2)]);
      expect(stock('bread'), 16);

      // The basket now holds 5 breads and 1 milk.
      await real(
        tester,
        () => seed([
          bread(quantity: 16),
          milk(),
          basket([item('bread', 5), item('milk', 1)]),
        ]),
      );
      await reopen(tester, context, sold!.receipt!);
      sales.currentCart().getCartItems().single.quantity = 1;
      final res = await checkoutCurrent(tester, context);

      // One basket of 2 breads came back; milk was never sold.
      expect(stock('bread'), 18);
      expect(stock('milk'), 6);
      expect(
        res!.receipt!.getItems().single.groupProductItems?.single
            .quantity,
        2,
      );
    });

    testWidgets('removing the line from the receipt restores it all', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2)]);
      await real(tester, () => seed([bread(), group]));
      final sold = await sell(tester, context, [
        lineOf(group, 2),
        lineOf(bread(), 1),
      ]);
      expect(stock('bread'), 15);

      await reopen(tester, context, sold!.receipt!);
      sales.currentCart().cartItems.removeWhere(
        (line) => line.itemUuid == 'basket',
      );
      await checkoutCurrent(tester, context);

      expect(stock('bread'), 19);
    });
  });

  group('stock shared between carts', () {
    Future<void> carts(List<TempCart> carts) async {
      await storeCarts(carts);
    }

    test('a basket in one cart holds its bread from another', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(), group]);
      // 8 baskets hold 16 of the 20 breads.
      await carts([
        cart(id: 'gp-c1'),
        cart(id: 'gp-c2', items: [lineOf(group, 8)]),
      ]);

      expect(sales.itemStockHeldInCarts('bread'), 16);
      expect(
        sales.remainingItemQttyInAllCarts(product: bread()),
        4,
      );
      // Bread on its own line: 4 fit, 5 do not.
      expect(
        sales.canAddProductToCart(
          newCartItem: lineOf(bread(), 4),
          quantityToAdd: 4,
          isEdit: false,
        ),
        true,
      );
      expect(
        sales.canAddProductToCart(
          newCartItem: lineOf(bread(), 5),
          quantityToAdd: 5,
          isEdit: false,
        ),
        false,
      );
      // Another basket line: 2 more fit, 3 do not.
      expect(
        sales
            .groupProductAvailabilityOf(
              items: group.groupProductItems,
            )
            .maxGroups,
        2,
      );
      expect(
        sales.canAddProductToCart(
          newCartItem: lineOf(group, 2),
          quantityToAdd: 2,
          isEdit: false,
        ),
        true,
      );
      expect(
        sales.canAddProductToCart(
          newCartItem: lineOf(group, 3),
          quantityToAdd: 3,
          isEdit: false,
        ),
        false,
      );
    });

    test('bread on its own line limits the baskets', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(), group]);
      await carts([
        cart(id: 'gp-c1', items: [lineOf(bread(), 15)]),
      ]);

      // 5 breads left: 2 baskets.
      final availability = sales.groupProductAvailabilityOf(
        items: group.groupProductItems,
      );
      expect(availability.maxGroups, 2);
      expect(availability.shortest?.uuid, 'bread');
    });

    test('editing a basket line does not count the line itself', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(), group]);
      final groupLine = lineOf(group, 8);
      await carts([
        cart(id: 'gp-c1', items: [groupLine]),
      ]);
      final stored = sales.currentCart().getCartItems().single;

      expect(
        sales.canAddProductToCart(
          newCartItem: stored,
          quantityToAdd: 10,
          isEdit: true,
        ),
        true,
      );
      expect(
        sales.canAddProductToCart(
          newCartItem: stored,
          quantityToAdd: 11,
          isEdit: true,
        ),
        false,
      );
    });

    test('order and draft carts hold nothing', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(), group]);
      await carts([
        cart(id: 'gp-c1'),
        cart(id: 'gp-c2', type: 3, items: [lineOf(group, 8)]),
        cart(id: 'gp-c3', type: 4, items: [lineOf(group, 8)]),
      ]);

      expect(sales.itemStockHeldInCarts('bread'), 0);
    });

    test('part of a basket cannot be added', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(), group]);
      await carts([cart(id: 'gp-c1')]);

      expect(
        sales.canAddProductToCart(
          newCartItem: lineOf(group, 0.5),
          quantityToAdd: 0.5,
          isEdit: false,
        ),
        false,
      );
    });

    test('a basket of unmanaged items only is never limited', () async {
      final group = basket([item('wrapping', 3)]);
      await seed([wrapping(), group]);
      await carts([cart(id: 'gp-c1')]);

      expect(
        sales.canAddProductToCart(
          newCartItem: lineOf(group, 500),
          quantityToAdd: 500,
          isEdit: false,
        ),
        true,
      );
    });

    test('an item out of stock stops the basket', () async {
      final group = basket([item('bread', 2), item('milk', 1)]);
      await seed([bread(), milk(quantity: 0), group]);
      await carts([cart(id: 'gp-c1')]);
      final line = lineOf(group, 1);

      expect(
        sales.canAddProductToCart(
          newCartItem: line,
          quantityToAdd: 1,
          isEdit: false,
        ),
        false,
      );
      expect(
        sales.quantityLimitMessage(line),
        'Food Basket is out of stock: there is not enough Milk.',
      );
    });
  });

  group('checked again at checkout', () {
    test('stock that dropped after the line was added', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(), group]);
      await storeCarts([
        cart(id: 'gp-c1', items: [lineOf(group, 5)]),
      ]);
      expect(sales.checkoutStockConflict(), isNull);

      await seed([bread(quantity: 6), group]);

      expect(
        sales.checkoutStockConflict(),
        startsWith('Not enough stock for Bread.'),
      );
    });

    test('a basket and bread together needing more than is in stock', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(quantity: 10), group]);
      await storeCarts([
        cart(
          id: 'gp-c1',
          items: [lineOf(group, 4), lineOf(bread(), 3)],
        ),
      ]);

      expect(
        sales.checkoutStockConflict(),
        startsWith('Not enough stock for Bread.'),
      );
    });

    test('an item deleted from stock blocks the basket', () async {
      final group = basket([item('bread', 2), item('milk', 1)]);
      await seed([bread(), group]);
      await storeCarts([
        cart(id: 'gp-c1', items: [lineOf(group, 1)]),
      ]);

      expect(
        sales.checkoutStockConflict(),
        'milk was deleted but is still part of Food Basket. Edit Food Basket, or remove it before checking out.',
      );
      expect(
        sales.canAddProductToCart(
          newCartItem: lineOf(group, 1),
          quantityToAdd: 1,
          isEdit: false,
        ),
        false,
      );
    });

    test('the switch from an order to a sale names the short item', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(quantity: 6), group]);
      await storeCarts([
        cart(id: 'gp-c1', type: 3, items: [lineOf(group, 5)]),
      ]);

      expect(sales.getStockConflictForCartSwitch()?.uuid, 'bread');
    });
  });

  group('drafts', () {
    test('a draft keeps the items for display and reopens live', () async {
      final group = basket([item('bread', 2)]);
      await seed([bread(), group]);
      await storeCarts([cart(id: 'gp-c1', type: 4)]);

      final draftItems = DraftsProvider().cartItemsToDraftItems(
        cartItems: [lineOf(group, 2)],
        draftId: 'draft-1',
      );
      expect(
        draftItems.single.groupProductItems?.single.productUuid,
        'bread',
      );

      // The basket changes before the draft is reopened.
      await seed([
        bread(),
        basket([item('bread', 3)]),
      ]);
      final lines = sales.withGroupItemLines([
        lineOf(
          DataProvider().productListMain.firstWhere(
            (entry) => entry.uuid == 'basket',
          ),
          2,
        ),
      ]);
      expect(lines.last.itemUuid, 'bread');
      expect(lines.last.getStockQuantity(), 6);
    });
  });

  group('history and documents', () {
    // What the item's history says about the newest change to it.
    String? lastHistory(String itemUuid, Set<String?> before) =>
        ItemHistoriesFunc()
            .getItemHistories()
            .where(
              (entry) =>
                  entry.itemUuid == itemUuid &&
                  !before.contains(entry.uuid),
            )
            .lastOrNull
            ?.desc;
    Set<String?> historyIds() =>
        ItemHistoriesFunc()
            .getItemHistories()
            .map((entry) => entry.uuid)
            .toSet();

    testWidgets('an item\'s history says it was sold as part of the group', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2), item('wrapping', 1)]);
      await real(
        tester,
        () => seed([bread(), milk(), wrapping(), group]),
      );

      // 2 baskets, and milk on its own.
      var before = historyIds();
      final res = await sell(tester, context, [
        lineOf(group, 2),
        lineOf(milk(), 1),
      ]);
      expect(stock('bread'), 16);
      expect(
        lastHistory('bread', before),
        endsWith(' (as part of Food Basket)'),
      );
      // Not managed: nothing deducted, still said to be in the group.
      expect(
        lastHistory('wrapping', before),
        endsWith(' (as part of Food Basket)'),
      );
      // The group's own entry, and an item sold on its own, say
      // nothing more than before.
      expect(lastHistory('basket', before), isNotNull);
      expect(lastHistory('basket', before), isNot(contains('as part of')));
      expect(lastHistory('milk', before), isNotNull);
      expect(lastHistory('milk', before), isNot(contains('as part of')));

      // Deleting the receipt puts the bread back, and says why.
      before = historyIds();
      await real(
        tester,
        () => ReceiptsProvider().deleteReceipt(res!.receipt!, []),
      );
      expect(stock('bread'), 20);
      expect(
        lastHistory('bread', before),
        endsWith(' (as part of Food Basket)'),
      );
      expect(lastHistory('milk', before), isNot(contains('as part of')));
    });

    testWidgets('bread sold on its own and in a basket is "some as part of"', (
      tester,
    ) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2)]);
      await real(tester, () => seed([bread(), group]));

      final before = historyIds();
      await sell(tester, context, [lineOf(group, 1), lineOf(bread(), 3)]);
      expect(stock('bread'), 15);
      expect(
        lastHistory('bread', before),
        endsWith(' (some as part of Food Basket)'),
      );
    });

    testWidgets('editing a receipt says so for the difference', (tester) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2)]);
      await real(tester, () => seed([bread(), group]));
      final res = await sell(tester, context, [lineOf(group, 1)]);
      expect(stock('bread'), 18);

      // 1 basket becomes 3.
      await reopen(tester, context, res!.receipt!);
      sales.currentCart().cartItems.single.quantity = 3;
      var before = historyIds();
      final edited = await checkoutCurrent(tester, context);
      expect(stock('bread'), 14);
      expect(
        lastHistory('bread', before),
        endsWith(' (as part of Food Basket)'),
      );

      // And back to 1.
      await reopen(tester, context, edited!.receipt!);
      sales.currentCart().cartItems.single.quantity = 1;
      before = historyIds();
      await checkoutCurrent(tester, context);
      expect(stock('bread'), 18);
      expect(
        lastHistory('bread', before),
        endsWith(' (as part of Food Basket)'),
      );
    });

    testWidgets('a delivered order says so too', (tester) async {
      final context = await pumpHost(tester);
      final group = basket([item('bread', 2)]);
      await real(tester, () => seed([bread(), group]));
      final res = await sell(tester, context, [lineOf(group, 2)], type: 3);
      final order = res!.order!;
      expect(stock('bread'), 20);

      final before = historyIds();
      final action = OrdersActionProvider();
      await tester.runAsync(() async {
        await OrdersProvider().loadOrdersOffline(1);
        action.clearAll();
        // 1 of the 2 baskets.
        action.orderListItems = [
          order.orderItems.single.copyWith(quantity: 1),
        ];
        await OrdersProvider().makeOrderItemDelivery(
          order: OrdersProvider().orders.firstWhere(
            (entry) => entry.uuid == order.uuid,
          ),
          context: context,
          cashAmount: action.totalOrdersAmount(),
          bankAmount: 0,
          customerAmount: 0,
        );
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      action.clearAll();
      // Leave before the Receipt page it opens is built.
      await tester.pumpWidget(const SizedBox());
      expect(stock('bread'), 18);
      expect(
        lastHistory('bread', before),
        endsWith(' (as part of Food Basket)'),
      );
    });

    testWidgets('a line lists its items only when the group is set to show '
        'them; the docket always does', (tester) async {
      final context = await pumpHost(tester);
      final items = [item('bread', 2), item('wrapping', 1)];
      await real(
        tester,
        () => seed([bread(), wrapping(), basket(items)]),
      );
      final res = await sell(tester, context, [lineOf(basket(items), 2)]);
      final record = res!.receipt!.getItems().single;
      const note = 'Each contains: 2 Bread, 1 Wrapping';

      // "Show items on receipt" is off.
      expect(sales.groupProductsListingItems(), isEmpty);
      expect(sales.saleRecordGroupNote(record), '');
      // The docket is for whoever puts the order together.
      expect(sales.docketGroupNote(lineOf(basket(items), 2)), note);
      expect(sales.docketGroupNote(lineOf(bread(), 2)), '');

      String printed() =>
          buildReceiptEscPos(
            receipt: res.receipt!,
            records: res.receipt!.getItems(),
            staffName: 'Ada',
            shop: ShopProvider().userShop()!,
            context: context,
            printerType: 1,
            printLogo: false,
          ).preview.replaceAll(RegExp(r'\s+'), ' ');
      expect(printed(), contains('Food Basket'));
      expect(printed(), isNot(contains('contains')));

      // Turned on for the group: receipts already made list them
      // too.
      await real(
        tester,
        () => seed([
          bread(),
          wrapping(),
          basket(items)..groupProductShowItems = true,
        ]),
      );
      expect(sales.groupProductsListingItems(), {'basket'});
      expect(sales.saleRecordGroupNote(record), note);
      expect(printed(), contains(note));

      // The group is deleted: its old receipts stop listing them.
      await real(tester, () => seed([bread(), wrapping()]));
      expect(sales.saleRecordGroupNote(record), '');
      expect(printed(), isNot(contains('contains')));
    });

    // (The Receipt page is not built here: it loads on the fake
    // clock, which leaves later saves waiting. Its rows, and the
    // Invoice page's, are in group_product_screens_test.dart.)
    for (final size in [phone, const Size(1400, 900)]) {
      final where = size == phone ? 'mobile' : 'desktop';
      testWidgets('the order page lists them when the group shows its items '
          '($where)', (tester) async {
        final context = await pumpHost(tester);
        final items = [item('bread', 2), item('wrapping', 1)];
        final shown = basket(items)..groupProductShowItems = true;
        await real(tester, () => seed([bread(), wrapping(), shown]));
        final order = await sell(
          tester,
          context,
          [lineOf(shown, 2)],
          type: 3,
        );
        Widget tile() => Scaffold(
          body: OrderItemListTileOrderPage(
            theme: ThemeProvider(),
            record: order!.order!.orderItems.single,
          ),
        );

        await pumpHotel(tester, tile(), size: size);
        expect(find.textContaining('Food Basket'), findsOneWidget);
        expect(
          find.text('Each contains: 2 Bread, 1 Wrapping'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Not shown for a group that keeps its items to itself.
        await real(
          tester,
          () => seed([bread(), wrapping(), basket(items)]),
        );
        await pumpHotel(tester, tile(), size: size);
        expect(find.textContaining('Food Basket'), findsOneWidget);
        expect(find.textContaining('contains'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
