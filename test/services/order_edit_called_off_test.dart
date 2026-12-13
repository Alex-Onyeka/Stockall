import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/make_sales_desktop.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/make_sales_mobile.dart';
import 'package:stockall/pages/services/components/service_status_control.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Editing an order with a service that was cancelled (or No Show): the
// cart shows it as such and leaves it out of the total, so the cart's
// total is the total that is saved. Booking it again brings it back.
//
// Saves run on the real clock and come first (see
// service_sales_dialog_test.dart).

const braidsUuid = 'svc-braids';

// ₦8,000.
ServiceModel braids() => ServiceModel(
  uuid: braidsUuid,
  shopId: 1,
  name: 'Braids',
  price: 8000,
  pricingMethod: ServicePricingMethod.fixed.value,
  enableScheduling: true,
  createdAt: created,
  updatedAt: created,
);

final tomorrow = DateTime.now().add(const Duration(days: 1));
final tenAm = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10);

TempCartItem braidsLine({double quantity = 1}) => serviceCartLine(
  service: braids(),
  quantity: quantity,
  uuid: 'braids-line',
  scheduledStart: tenAm,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpServiceSales();
    await loadServices([...allServices(), braids()]);
  });
  tearDownAll(tearDownHotelHarness);

  final auth = Authorizations();
  void grant(List<String> permissions) {
    currentUser().access
      ..removeWhere(
        (p) => [...servicesPermissions(), auth.manageOrders].contains(p),
      )
      ..addAll(permissions);
  }

  setUp(
    () => grant([
      auth.updateServiceStatus,
      auth.manageAppointments,
      auth.assignServiceStaff,
      auth.manageOrders,
    ]),
  );
  tearDown(() => ShopProvider().userShops.first.applyVAT = false);

  Future<BuildContext> host(WidgetTester tester) async {
    late BuildContext context;
    await pumpSales(
      tester,
      Scaffold(
        body: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    return context;
  }

  Future<void> onRealClock(
    WidgetTester tester,
    Future<void> Function() body,
  ) async {
    await tester.runAsync(() async {
      await body();
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await settle(tester);
  }

  Orders stored(String uuid) =>
      OrdersFunc().getOrders().singleWhere((o) => o.uuid == uuid);

  Future<void> save(WidgetTester tester, BuildContext context) =>
      real(tester, () async {
        await storeSoda();
        final placed = await sales.checkoutMain(
          context: context,
          salesCartItem: sales.currentCart(),
          shopId: 1,
          payments: const [],
        );
        expect(placed?.order, isNotNull);
      });

  Future<void> setStatus(WidgetTester tester, String uuid, String key) =>
      real(tester, () async {
        final change = await ServicesProvider().setServiceLineStatus(
          orderUuid: uuid,
          lineUuid: 'braids-line',
          statusKey: key,
        );
        expect(change.error, isNull);
      });

  // Opens the saved order in a cart, as Edit Order does.
  Future<void> edit(
    WidgetTester tester,
    BuildContext context,
    String uuid,
  ) async {
    final saved = stored(uuid);
    final lines = OrdersProvider().convertOrderToCartItems(
      order: saved,
      saleRecords: saved.orderItems,
      context: context,
    );
    await real(
      tester,
      () => storeCart(
        cart('edit-$uuid', type: 3, items: lines)
          ..orderUuidEdit = uuid
          ..isReceiptEdit = true
          ..discount = saved.generalDiscount
          ..fixedDiscount = saved.fixedDiscount
          ..createdDate = saved.createdAt,
      ),
    );
  }

  // Braids (₦8,000 each) and two bottles of soda (₦1,000), saved as an
  // order.
  Future<BuildContext> placeOrder(
    WidgetTester tester,
    String uuid, {
    double quantity = 1,
    double? percent,
    double? fixed,
  }) async {
    final context = await host(tester);
    await real(tester, () async {
      await storeCart(
        cart(
          uuid,
          type: 3,
          items: [braidsLine(quantity: quantity), sodaLine(2, uuid: 'soda')],
        ),
      );
      if (percent != null) sales.addPercentageDiscount(percent);
      if (fixed != null) sales.addFixedDiscount(fixed);
    });
    await save(tester, context);
    return context;
  }

  TempCartItem cartLine() => sales.currentCart().cartItems.singleWhere(
    (l) => l.uuid == 'braids-line',
  );
  OrderItems savedLine(String uuid) =>
      stored(uuid).orderItems.singleWhere((l) => l.uuid == 'braids-line');

  void expectTotals(double sub, double discount, double total) {
    expect(sales.calcSubTotal(), closeTo(sub, 0.001), reason: 'subtotal');
    expect(
      sales.calcDiscountMain(),
      closeTo(discount, 0.001),
      reason: 'discount',
    );
    expect(sales.calcFinalTotal(), closeTo(total, 0.001), reason: 'total');
  }

  for (final status in ['cancelled', 'no_show']) {
    testWidgets('$status: out of the cart total, which is what saves; booked '
        'again elsewhere, it is back in the open cart', (tester) async {
      final uuid = 'off-$status';
      final context = await placeOrder(tester, uuid);
      await edit(tester, context, uuid);
      expectTotals(9000, 0, 9000);

      // Called off while its order is open in a cart.
      var told = 0;
      void listener() => told++;
      sales.addListener(listener);
      addTearDown(() => sales.removeListener(listener));
      await setStatus(tester, uuid, status);
      expect(told, greaterThan(0));
      expect(sales.isCalledOffLine(sales.currentCart(), cartLine()), isTrue);
      expectTotals(1000, 0, 1000);
      expect(stored(uuid).total, 1000);

      // Saved as it is, nothing moves.
      await save(tester, context);
      expect(stored(uuid).total, 1000);
      expect(stored(uuid).originalCost, 1000);
      expect(stored(uuid).balance, 1000);
      expect(savedLine(uuid).serviceStatus, status);

      // More soda: the cart's total is what saves.
      await edit(tester, context, uuid);
      sales.currentCart().cartItems
          .singleWhere((l) => l.uuid == 'soda')
          .quantity = 4;
      expectTotals(2000, 0, 2000);
      await save(tester, context);
      expect(stored(uuid).total, 2000);

      await edit(tester, context, uuid);
      await setStatus(tester, uuid, 'booked');
      expectTotals(10000, 0, 10000);
      expect(stored(uuid).total, 10000);
      await save(tester, context);
      expect(stored(uuid).total, 10000);
      expect(savedLine(uuid).serviceStatus, 'booked');
    });
  }

  testWidgets('a percentage discount and VAT are on the lines charged', (
    tester,
  ) async {
    ShopProvider().userShops.first.applyVAT = true;
    final vat = ShopProvider().getVat();
    expect(vat, greaterThan(0));
    final context = await placeOrder(tester, 'pct-0000', percent: 10);
    expect(stored('pct-0000').total, closeTo(8100 * (1 + vat / 100), 0.001));
    await setStatus(tester, 'pct-0000', 'cancelled');
    await edit(tester, context, 'pct-0000');
    expectTotals(1000, 100, 900 * (1 + vat / 100));
    expect(sales.calcVatAmount(), closeTo(9 * vat, 0.001));
    expect(stored('pct-0000').total, closeTo(sales.calcFinalTotal(), 0.001));
    await save(tester, context);
    expect(stored('pct-0000').total, closeTo(900 * (1 + vat / 100), 0.001));
  });

  testWidgets('a fixed discount: the line\'s part leaves and comes back with '
      'it; a new discount is all on the lines charged', (tester) async {
    const uuid = 'fix-0000';
    final context = await placeOrder(tester, uuid, fixed: 900);
    expect(stored(uuid).total, 8100);
    await setStatus(tester, uuid, 'cancelled');
    expect(stored(uuid).total, closeTo(900, 0.001));

    await edit(tester, context, uuid);
    expectTotals(1000, 100, 900);
    // The page does this when it opens, and after every cart change.
    await real(tester, () async => sales.addAnyDiscount());
    expectTotals(1000, 100, 900);
    await save(tester, context);
    expect(stored(uuid).total, closeTo(900, 0.001));

    await edit(tester, context, uuid);
    await setStatus(tester, uuid, 'booked');
    expectTotals(9000, 900, 8100);
    expect(stored(uuid).total, closeTo(8100, 0.001));

    await setStatus(tester, uuid, 'cancelled');
    await real(tester, () async => sales.addFixedDiscount(300));
    expectTotals(1000, 300, 700);
    await real(tester, () async => sales.addAnyDiscount());
    expectTotals(1000, 300, 700);
    await save(tester, context);
    expect(stored(uuid).total, closeTo(700, 0.001));
    await setStatus(tester, uuid, 'booked');
    expect(stored(uuid).total, closeTo(8700, 0.001));
    await edit(tester, context, uuid);
    expectTotals(9000, 300, 8700);
  });

  testWidgets('a new time in the cart books it again', (tester) async {
    final context = await placeOrder(tester, 'move-0000');
    await setStatus(tester, 'move-0000', 'cancelled');
    await edit(tester, context, 'move-0000');
    expectTotals(1000, 0, 1000);
    cartLine().scheduledStart = tenAm.add(const Duration(hours: 2));
    expectTotals(9000, 0, 9000);
    await save(tester, context);
    expect(stored('move-0000').total, 9000);
    expect(savedLine('move-0000').serviceStatus, 'booked');
  });

  testWidgets('every line called off: the cart is at 0 and still saves', (
    tester,
  ) async {
    const uuid = 'none-0000';
    final context = await host(tester);
    await real(
      tester,
      () => storeCart(cart(uuid, type: 3, items: [braidsLine()])),
    );
    await save(tester, context);
    await setStatus(tester, uuid, 'cancelled');
    await edit(tester, context, uuid);
    expectTotals(0, 0, 0);
    await save(tester, context);
    expect(stored(uuid).total, 0);
    expect(stored(uuid).isCancelled, isTrue);
    await setStatus(tester, uuid, 'booked');
    expect(stored(uuid).total, 8000);
  });

  testWidgets('partly delivered, then called off: only what was delivered is '
      'charged', (tester) async {
    const uuid = 'part-0000';
    final context = await placeOrder(tester, uuid, quantity: 2);
    await real(tester, () async {
      final order = stored(uuid);
      order.orderItems
          .singleWhere((l) => l.uuid == 'braids-line')
          .remainingQuantity = 1;
      await OrdersProvider().updateOrder(order: order);
    });
    await setStatus(tester, uuid, 'cancelled');
    await edit(tester, context, uuid);
    expectTotals(9000, 0, 9000);
    expect(stored(uuid).total, 9000);
    // The customer display and the bill list the one delivered.
    final bill = sales.chargedLines(
      sales.currentCart(),
      sales.currentCart().getCartItems(),
    );
    expect(bill.map((l) => l.quantity), [1, 2]);
    expect(bill.fold(0.0, (sum, l) => sum + l.totalCost()), 9000);
    await save(tester, context);
    expect(stored(uuid).total, 9000);
    expect(savedLine(uuid).remainingQuantity, 1);
  });

  testWidgets('only an order being edited has called off lines', (
    tester,
  ) async {
    final context = await placeOrder(tester, 'other-0000');
    await setStatus(tester, 'other-0000', 'cancelled');
    await edit(tester, context, 'other-0000');
    final TempCart current = sales.currentCart();
    expect(
      sales.chargedLines(current, current.getCartItems()).map((l) => l.uuid),
      ['soda'],
    );
    current.cartItemTypeIndex = 1;
    expectTotals(9000, 0, 9000);
    current
      ..cartItemTypeIndex = 3
      ..orderUuidEdit = null;
    expectTotals(9000, 0, 9000);
    expect(sales.chargedLines(current, current.getCartItems()).length, 2);
  });

  // The whole sales page, as Edit Order opens it.
  for (final (name, size) in [
    ('mobile 360', const Size(360, 780)),
    ('mobile', narrow),
    ('desktop', desktop),
    ('desktop 1000', const Size(1000, 800)),
  ]) {
    testWidgets('$name cart: reads Cancelled, struck through and out of the '
        'total; booked again from the cart', (tester) async {
      final uuid = 'page-${size.width.toInt()}';
      final context = await placeOrder(tester, uuid);
      await setStatus(tester, uuid, 'cancelled');
      await edit(tester, context, uuid);

      final search = TextEditingController();
      addTearDown(search.dispose);
      // The page logs as it opens, so it opens on the real clock.
      await onRealClock(
        tester,
        () => pumpSales(
          tester,
          ChangeNotifierProvider<OnlineCartsProvider>.value(
            value: OnlineCartsProvider(),
            child:
                size.width < 650
                    ? MakeSalesMobile(isMain: true, searchController: search)
                    : MakeSalesDesktop(isMain: true, searchController: search),
          ),
          size: size,
        ),
      );
      final tile = find.ancestor(
        of: find.text('Braids'),
        matching: find.byType(CartItemMain),
      );
      Finder inTile(Finder finder) =>
          find.descendant(of: tile, matching: finder);
      TextDecoration? lineOn(Finder text) =>
          tester.widget<Text>(text).style?.decoration;

      expect(tile, findsOneWidget);
      expect(inTile(find.text('Cancelled')), findsOneWidget);
      expect(lineOn(inTile(find.text('Braids'))), TextDecoration.lineThrough);
      expect(
        lineOn(inTile(find.textContaining('8,000'))),
        TextDecoration.lineThrough,
      );
      // The soda has no status.
      expect(find.byType(ServiceStatusControl), findsOneWidget);
      expect(find.textContaining('9,000'), findsNothing);

      await tester.ensureVisible(inTile(find.text('Cancelled')));
      await onRealClock(
        tester,
        () => tester.tap(inTile(find.text('Cancelled'))),
      );
      await onRealClock(
        tester,
        () => tester.tap(
          find.byKey(const ValueKey('serviceStatusChoice-booked')),
        ),
      );

      expect(stored(uuid).total, 9000);
      expectTotals(9000, 0, 9000);
      expect(inTile(find.text('Booked')), findsOneWidget);
      expect(lineOn(inTile(find.text('Braids'))), isNull);
      expect(lineOn(inTile(find.textContaining('8,000'))), isNull);
      expect(find.textContaining('9,000'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }
}
