import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/components/cart_queue/cart_queue_desktop.dart';
import 'package:stockall/components/cart_queue/cart_queue_mobile.dart';
import 'package:stockall/components/pin_code_widget/my_pin_code_widget.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import 'hotel_screen_harness.dart';

// Deleting the last cart on the Cart page: always allowed on the current
// cart (whether empty or with items), and a fresh empty cart is created at
// once to replace it. Same dialogs, PIN and Online Carts choice as any other
// cart.
//
// Hive writes run on the real clock (tester.runAsync), as in
// booking_cart_session_test.dart.

const _deleteBoxName = 'onlineCartsDeleteQueueBoxStockall';

final sales = SalesProvider();

final _each = ProductUnitsClass(
  uuid: 'unit-each',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  conversion: 1,
  name: 'Each',
  isPrimary: true,
  productUuid: 'soda-1',
);

final _price = ProductPricesClass(
  uuid: 'price-soda',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  priceValue: 500,
  name: 'Retail',
  isPrimary: true,
  itemUuid: 'soda-1',
);

TempCartItem _soda() => TempCartItem(
  item: TempProductClass(
    uuid: 'soda-1',
    name: 'Soda',
    shopId: 1,
    unit: 'Each',
    isRefundable: false,
    costPrice: 300,
    sellingPrice: 500,
    quantity: 50,
    setCustomPrice: false,
    departmentName: null,
    departmentUuid: null,
    isManaged: false,
    groupUnit: null,
    qttyPerGroup: null,
    wholeSalePrice: null,
    storageUuid: null,
    categories: [],
    useGroupUnit: false,
    unitsList: [_each],
    pricesList: [_price],
    widthDimension: null,
    heightDimension: null,
    manageSalesWastage: false,
  ),
  itemUuid: 'soda-1',
  quantity: 2,
  discount: null,
  addToStock: false,
  setTotalPrice: false,
  useWholeSalePrice: false,
  useGroupQuantity: false,
  qttyPerGroup: null,
  isVoid: false,
  uuid: 'line-1',
  unitUuid: _each.uuid,
  priceUuid: _price.uuid,
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: null,
  isPercentageWastage: null,
  wastageAmount: null,
);

TempCart _cart(String id, {bool withItems = false}) => TempCart(
  tempCartItems: null,
  comment: null,
  timeOfDay: null,
  hasPrintedDocket: false,
  subStaffName: null,
  customDate: null,
  departmentName: null,
  departmentUuid: null,
  staffId: 'staff-a',
  staffName: 'Ada',
  cartItems: withItems ? [_soda()] : [],
  cartItemTypeIndex: 1,
  id: id,
  orderUuidEdit: null,
);

Future<void> _store(
  List<TempCart> carts, {
  List<TempMainCart> others = const [],
}) async {
  await sales.deleteAllCarts();
  for (final c in [
    TempMainCart(mainCartId: 'm1', cartQueue: carts),
    ...others,
  ]) {
    await CartFunc().createMainCart(c);
  }
  await sales.fetchMainCart();
}

List<TempCart> _queue() => sales.currentMainCart().cartQueue;

Widget _app(Widget child) => MultiProvider(
  providers: [
    ChangeNotifierProvider<SalesProvider>.value(value: sales),
    ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
    ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
    ChangeNotifierProvider<SubscriptionProvider>.value(
      value: SubscriptionProvider(),
    ),
    // The bar's Online Carts button.
    ChangeNotifierProvider<ConnectivityProvider>.value(
      value: ConnectivityProvider(),
    ),
    ChangeNotifierProvider<OnlineCartsProvider>.value(
      value: OnlineCartsProvider(),
    ),
  ],
  child: MaterialApp(home: Scaffold(body: child)),
);

Widget _queueWidget(bool desktop) => _app(
  desktop
      ? SizedBox(
        height: 60,
        child: Row(children: [CartQueueDesktop(theme: ThemeProvider())]),
      )
      : const CartQueueMobile(isFirst: true),
);

Future<BuildContext> _pumpHost(WidgetTester tester) async {
  late BuildContext context;
  await tester.pumpWidget(
    _app(
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    ),
  );
  return context;
}

// Lets dialogs animate and Hive writes started by a tap finish.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
  }
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() => tester.tap(finder));
  await _settle(tester);
}

// Waits for a delete started by a tap: the tab's cart is gone and the
// dialog has closed.
Future<void> _deleted(WidgetTester tester, String cartId) async {
  for (var i = 0; i < 50; i++) {
    await _settle(tester);
    if (sales.currentCart().id != cartId &&
        find.byType(AlertDialog).evaluate().isEmpty) {
      return;
    }
  }
  fail('$cartId was not deleted, or its dialog stayed open');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final plan = SubscriptionClass(plan: 5, oldPlan: 5, email: '');
  final closeIcon = find.byIcon(Icons.clear);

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

  setUp(() {
    SubscriptionProvider().subscription = plan;
    ShopProvider().userShop()!
      ..trackCart = false
      ..manageOnlineCart = false;
  });

  testWidgets('deleting the last cart: there is a current cart at every '
      'moment, and it ends as one new empty cart', (tester) async {
    final context = await _pumpHost(tester);
    await tester.runAsync(() async {
      await _store([_cart('c1', withItems: true)]);
      final seen = <String?>[];
      void check() {
        expect(_queue(), hasLength(1));
        seen.add(sales.currentCart().id);
      }

      sales.addListener(check);
      // As the cloud delete reports while it is still running.
      OnlineCartsProvider().addListener(check);
      addTearDown(() {
        sales.removeListener(check);
        OnlineCartsProvider().removeListener(check);
      });
      final deleting = sales.deleteCart(cartId: 'c1', context: context);
      // Before anything it waits for has finished.
      check();
      await deleting;

      final fresh = _queue().single;
      expect(fresh.id, isNot('c1'));
      expect(fresh.cartItems, isEmpty);
      expect(fresh.staffId, 'staff-a');
      expect(seen.length, greaterThan(2));
      expect(seen.toSet(), {fresh.id});
      // Saved: the same cart after a restart.
      expect(
        CartFunc().getMainCart().single.cartQueue.map((c) => c.id),
        [fresh.id],
      );
    });
  });

  testWidgets('works with no plan loaded, without an upgrade message',
      (tester) async {
    final context = await _pumpHost(tester);
    SubscriptionProvider().subscription = null;
    await tester.runAsync(() async {
      await _store([_cart('c1', withItems: true)]);
      await sales.deleteCart(cartId: 'c1', context: context);
    });
    await tester.pump();
    expect(_queue(), hasLength(1));
    expect(sales.currentCart().id, isNot('c1'));
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('a booking\'s cart is untouched', (tester) async {
    final context = await _pumpHost(tester);
    await tester.runAsync(() async {
      await _store(
        [_cart('c1', withItems: true)],
        others: [
          TempMainCart(
            mainCartId: 'bk-main',
            bookingUuid: 'bk-1',
            cartQueue: [
              _cart('bk-cart', withItems: true)..bookingUuid = 'bk-1',
            ],
          ),
        ],
      );
      await sales.deleteCart(cartId: 'c1', context: context);
    });
    final bookingCart = sales.bookingMainCarts.single.cartQueue.single;
    expect(bookingCart.id, 'bk-cart');
    expect(bookingCart.cartItems, hasLength(1));
    expect(_queue(), hasLength(1));
  });

  for (final desktop in [false, true]) {
    final where = desktop ? 'desktop' : 'mobile';

    testWidgets('$where: the delete button', (tester) async {
      await tester.runAsync(() => _store([_cart('c1')]));
      await tester.pumpWidget(_queueWidget(desktop));
      expect(closeIcon, findsOneWidget, reason: 'an empty last cart');

      await tester.runAsync(() => _store([_cart('c1', withItems: true)]));
      await tester.pump();
      expect(closeIcon, findsOneWidget, reason: 'a last cart with items');

      // Two carts: the current one only, empty or not, as before.
      await tester.runAsync(() => _store([_cart('c1'), _cart('c2')]));
      await tester.pump();
      expect(closeIcon, findsOneWidget);
    });

    testWidgets('$where: confirm, and the last cart is replaced',
        (tester) async {
      await tester.runAsync(() => _store([_cart('c1', withItems: true)]));
      await tester.pumpWidget(_queueWidget(desktop));
      await _tap(tester, closeIcon);
      expect(find.text('Are you sure?'), findsOneWidget);
      await _tap(tester, find.text('Cancel'));
      expect(sales.currentCart().id, 'c1');

      await _tap(tester, closeIcon);
      await _tap(tester, find.text('Proceed'));
      await _deleted(tester, 'c1');
      expect(find.byType(MyPinCodeWidget), findsNothing);
      expect(_queue(), hasLength(1));
      expect(closeIcon, findsOneWidget);
      expect(find.text('Cart 1'), findsOneWidget);
    });

    testWidgets('$where: with Track Cart on, the PIN is asked first',
        (tester) async {
      ShopProvider().userShop()!.trackCart = true;
      await tester.runAsync(() => _store([_cart('c1', withItems: true)]));
      await tester.pumpWidget(_queueWidget(desktop));
      await _tap(tester, closeIcon);
      await _tap(tester, find.text('Proceed'));
      expect(find.byType(MyPinCodeWidget), findsOneWidget);
      expect(sales.currentCart().id, 'c1');
    });
  }

  for (final fromCloud in [false, true]) {
    final choice =
        fromCloud
            ? 'Delete from Cloud & Queue queues the server delete'
            : 'My Queue Only keeps the server copy';

    testWidgets('Online Carts: $choice', (tester) async {
      ShopProvider().userShop()!.manageOnlineCart = true;
      final id = 'online-$fromCloud';
      await tester.runAsync(() => _store([_cart(id, withItems: true)]));
      await tester.pumpWidget(_queueWidget(false));
      await _tap(tester, closeIcon);
      expect(find.text('Close Cart'), findsOneWidget);
      if (fromCloud) {
        await _tap(tester, find.text('Delete from Cloud & Queue'));
      }
      await _tap(tester, find.text('Proceed'));
      await _tap(tester, find.text('Proceed').last);
      await _deleted(tester, id);
      expect(_queue(), hasLength(1));
      final deletes = await tester.runAsync(
        () => Hive.openBox<String>(_deleteBoxName),
      );
      expect(deletes!.containsKey(id), fromCloud);
      await tester.runAsync(
        () => OnlineCartsProvider().flushPendingDebounces(),
      );
    });
  }
}
