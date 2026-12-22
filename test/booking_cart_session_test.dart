import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/nav_provider.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/services/auth_service.dart';

import 'hotel_screen_harness.dart';
import 'services/service_sale_fixtures.dart' as fx;

// SalesProvider with booking carts (Booking Details' New Order).
//
// 1. Make Sales is unchanged when no booking cart exists: its tabs, the
//    current cart, stock across carts, and every checkout ending (sale,
//    invoice, order) deleting the cart and going back to the first tab.
// 2. A booking's cart is never one of Make Sales' tabs, is the current
//    cart only while its dialog is open, counts in stock across carts,
//    and after checkout is closed instead (nothing navigates) with what
//    was saved linked to the booking.
//
// Hive writes run in plain async (tester.runAsync in widget tests): see
// hotel_pages_narrow_test.dart, Room Attendants.

final sales = SalesProvider();

final eachUnit = ProductUnitsClass(
  uuid: 'unit-each',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  conversion: 1,
  name: 'Each',
  isPrimary: true,
  productUuid: 'soda-1',
);

final sodaPrice = ProductPricesClass(
  uuid: 'price-soda',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  priceValue: 500,
  name: 'Retail',
  isPrimary: true,
  itemUuid: 'soda-1',
);

TempProductClass soda() => TempProductClass(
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
  unitsList: [eachUnit],
  pricesList: [sodaPrice],
  widthDimension: null,
  heightDimension: null,
  manageSalesWastage: false,
);

var _line = 0;
TempCartItem sodaLine(double quantity) => TempCartItem(
  item: soda(),
  itemUuid: 'soda-1',
  quantity: quantity,
  discount: null,
  addToStock: false,
  setTotalPrice: false,
  useWholeSalePrice: false,
  useGroupQuantity: false,
  qttyPerGroup: null,
  isVoid: false,
  uuid: 'line-${_line++}',
  unitUuid: eachUnit.uuid,
  priceUuid: sodaPrice.uuid,
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: null,
  isPercentageWastage: null,
  wastageAmount: null,
);

TempCart cart(
  String id, {
  int type = 1,
  List<TempCartItem>? items,
  String? customerUuid,
  String? customerName,
}) => TempCart(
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
  cartItems: items ?? [],
  cartItemTypeIndex: type,
  id: id,
  orderUuidEdit: null,
  selectedCustomer: customerUuid,
  selectedCustomerName: customerName,
);

TempMainCart mainCart(String id, List<TempCart> carts) =>
    TempMainCart(mainCartId: id, cartQueue: carts);

// Replaces every stored cart with [carts] and loads them as Make Sales
// does (fetchMainCart), from a clean state.
Future<void> storeCarts(List<TempMainCart> carts) async {
  await sales.deleteAllCarts();
  for (final c in carts) {
    await CartFunc().createMainCart(c);
  }
  await sales.fetchMainCart();
}

// A booking's cart as startBookingCart saves it, stored directly.
// [kind]: BookingCartKind; null as saved before service orders.
TempMainCart storedBookingCart(
  String bookingUuid, {
  List<TempCartItem>? items,
  int? kind,
}) {
  final c = cart('bk-cart-$bookingUuid-$kind', items: items)
    ..bookingUuid = bookingUuid;
  return TempMainCart(
    mainCartId: 'bk-main-$bookingUuid-$kind',
    bookingUuid: bookingUuid,
    bookingCartKind: kind,
    cartQueue: [c],
  );
}

// A 1-hour Consultation (a service line).
TempCartItem serviceLine() => serviceCartLine(
  service: fx.consultation(),
  quantity: 1,
);

List<String?> tabIds() =>
    sales.mainCartQueue.map((m) => m.mainCartId).toList();

// A page whose context has what checkout and its ending read.
Widget host(void Function(BuildContext) onContext) =>
    MultiProvider(
      providers: [
        ChangeNotifierProvider<NavProvider>.value(
          value: NavProvider(),
        ),
        ChangeNotifierProvider<SubscriptionProvider>.value(
          value: SubscriptionProvider(),
        ),
        ChangeNotifierProvider<SalesProvider>.value(
          value: sales,
        ),
        ChangeNotifierProvider<ShopProvider>.value(
          value: ShopProvider(),
        ),
        ChangeNotifierProvider<ReceiptsProvider>.value(
          value: ReceiptsProvider(),
        ),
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

// Runs [body] on the real clock (Hive), then lets anything it started
// without waiting (e.g. addNewCart's action) finish.
Future<T?> real<T>(
  WidgetTester tester,
  Future<T> Function() body,
) async {
  final result = await tester.runAsync(body);
  await tester.runAsync(
    () => Future<void>.delayed(
      const Duration(milliseconds: 300),
    ),
  );
  await tester.pump();
  return result;
}

Future<CheckoutResponse?> checkout(
  WidgetTester tester,
  BuildContext context, {
  List<PaymentEntry> payments = const [],
}) {
  return real(
    tester,
    () => sales.checkoutMain(
      context: context,
      salesCartItem: sales.currentCart(),
      shopId: 1,
      payments: payments,
    ),
  ).then((r) => r);
}

List<PaymentEntry> cash(double amount) => [
  PaymentEntry(method: PaymentMethods.cash, amount: amount),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    // One screen, no customer display: the window calls do nothing.
    TestDefaultBinaryMessengerBinding
        .instance
        .defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('screen_retriever'),
          (call) async => {'displays': <Object>[]},
        );
    DataProvider().productListMain = [soda()];
  });
  tearDownAll(tearDownHotelHarness);

  group('Make Sales without booking carts (unchanged)', () {
    test(
      'every stored cart is a tab; the first is current',
      () async {
        await storeCarts([
          mainCart('m1', [cart('c1'), cart('c2')]),
          mainCart('m2', [cart('c3')]),
        ]);
        expect(tabIds(), ['m1', 'm2']);
        expect(sales.bookingMainCarts, isEmpty);
        expect(sales.isBookingCartActive, isFalse);
        expect(sales.currentMainCart().mainCartId, 'm1');
        expect(sales.currentCart().id, 'c1');
      },
    );

    test(
      'the current cart follows the selection, as before',
      () async {
        await storeCarts([
          mainCart('m1', [cart('c1')]),
          mainCart('m2', [cart('c2'), cart('c3')]),
        ]);
        await sales.jumpToCart(
          mainCartId: 'm2',
          cartId: 'c3',
        );
        expect(sales.currentMainCart().mainCartId, 'm2');
        expect(sales.currentCart().id, 'c3');
        // Fetching again keeps it.
        await sales.fetchMainCart();
        expect(sales.currentCart().id, 'c3');
      },
    );

    test(
      'stock across carts counts every sale cart, not orders',
      () async {
        await storeCarts([
          mainCart('m1', [
            cart('c1', items: [sodaLine(2)]),
            cart('c2', items: [sodaLine(3)]),
          ]),
          mainCart('m2', [
            cart('c3', items: [sodaLine(4)]),
            // An order doesn't hold stock.
            cart('c4', type: 3, items: [sodaLine(10)]),
          ]),
        ]);
        expect(
          sales.totalItemQuantityInAllCarts(
            product: soda(),
          ),
          9,
        );
        expect(
          sales.totalInAllCarts(
            newCartItem: sodaLine(1),
            isEdit: false,
          ),
          9,
        );
      },
    );

    testWidgets(
      'a checkout ending deletes the cart and goes to the first '
      'tab (one cart: a fresh one replaces it)',
      (tester) async {
        final context = await pumpHost(tester);
        await real(
          tester,
          () => storeCarts([
            mainCart('m1', [cart('c1')]),
          ]),
        );
        NavProvider().currentIndex = 3;
        NavProvider().currentPage = 3;
        var reloads = 0;
        await real(
          tester,
          () => sales.endCheckoutCart(
            context: context,
            reload: () async => reloads++,
          ),
        );
        expect(reloads, 1);
        expect(NavProvider().currentIndex, 0);
        final carts = sales.currentMainCart().cartQueue;
        expect(carts, hasLength(1));
        expect(carts.single.id, isNot('c1'));
        expect(sales.currentCart().id, carts.single.id);
        expect(tabIds(), ['m1']);
      },
    );

    testWidgets(
      'with two carts, the next one becomes current',
      (tester) async {
        final context = await pumpHost(tester);
        await real(
          tester,
          () => storeCarts([
            mainCart('m1', [cart('c1'), cart('c2')]),
          ]),
        );
        var reloads = 0;
        await real(
          tester,
          () => sales.endCheckoutCart(
            context: context,
            reload: () async => reloads++,
          ),
        );
        expect(reloads, 1);
        expect(
          sales.currentMainCart().cartQueue.map(
            (c) => c.id,
          ),
          ['c2'],
        );
        expect(sales.currentCart().id, 'c2');
      },
    );

    // checkoutMain itself, once per type: each ends as before.
    for (final (type, label) in [
      (1, 'sale'),
      (2, 'invoice'),
    ]) {
      testWidgets(
        'checkout of a $label: saved unlinked, cart deleted, '
        'first tab',
        (tester) async {
          final context = await pumpHost(tester);
          await real(
            tester,
            () => storeCarts([
              mainCart('m1', [
                cart(
                  'cart$type-0000-0000-0000-000000000000',
                  type: type,
                  items: [sodaLine(2)],
                  customerUuid: adaUuid,
                  customerName: longCustomerName,
                ),
              ]),
            ]),
          );
          NavProvider().currentIndex = 4;
          NavProvider().currentPage = 4;
          final res = await checkout(
            tester,
            context,
            payments: type == 1 ? cash(1000) : const [],
          );
          expect(res, isNotNull);
          expect(
            res!.receipt?.bookingUuid ??
                res.invoice?.bookingUuid ??
                res.order?.bookingUuid,
            isNull,
          );
          expect(
            type == 1
                ? res.receipt
                : type == 2
                ? res.invoice
                : res.order,
            isNotNull,
          );
          expect(NavProvider().currentIndex, 0);
          expect(
            sales.currentMainCart().cartQueue.map(
              (c) => c.id,
            ),
            isNot(
              contains(
                'cart$type-0000-0000-0000-000000000000',
              ),
            ),
          );
          expect(tabIds(), ['m1']);
        },
      );
    }
  });

  group('booking carts', () {
    const booking = 'bk-test-1';

    test(
      'a stored booking cart is never a tab, even if stored first',
      () async {
        await storeCarts([
          storedBookingCart(booking),
          mainCart('m1', [cart('c1')]),
        ]);
        expect(tabIds(), ['m1']);
        expect(
          sales.bookingMainCarts.single.bookingUuid,
          booking,
        );
        expect(sales.currentMainCart().mainCartId, 'm1');
        expect(sales.currentCart().id, 'c1');
        // Only booking carts stored: Make Sales starts its own cart.
        await storeCarts([storedBookingCart(booking)]);
        expect(sales.mainCartQueue, hasLength(1));
        expect(
          sales.mainCartQueue.single.isBookingCart,
          isFalse,
        );
        expect(
          sales.currentMainCart().isBookingCart,
          isFalse,
        );
      },
    );

    test(
      'start makes the booking cart current; end puts Make Sales back',
      () async {
        await storeCarts([
          mainCart('m1', [cart('c1')]),
          mainCart('m2', [cart('c2')]),
        ]);
        await sales.jumpToCart(
          mainCartId: 'm2',
          cartId: 'c2',
        );
        await sales.startBookingCart(
          bookingUuid: booking,
          customerUuid: adaUuid,
          customerName: longCustomerName,
        );
        expect(sales.isBookingCartActive, isTrue);
        expect(tabIds(), ['m1', 'm2']);
        final current = sales.currentCart();
        expect(current.bookingUuid, booking);
        expect(
          sales.currentMainCart().bookingUuid,
          booking,
        );
        expect(current.cartItemTypeIndex, 1);
        expect(current.selectedCustomer, adaUuid);
        expect(
          current.selectedCustomerName,
          longCustomerName,
        );
        expect(current.canUseDraft(), isFalse);
        // Stored, but not as a tab after a reload either.
        await sales.fetchMainCart();
        expect(tabIds(), ['m1', 'm2']);
        expect(sales.currentCart().bookingUuid, booking);
        sales.endBookingCart();
        expect(sales.isBookingCartActive, isFalse);
        expect(sales.currentMainCart().mainCartId, 'm2');
        expect(sales.currentCart().id, 'c2');
      },
    );

    test(
      'its items are kept for the next New Order; the customer is '
      'refreshed',
      () async {
        await storeCarts([
          mainCart('m1', [cart('c1')]),
        ]);
        await sales.startBookingCart(
          bookingUuid: booking,
          customerName: 'Old',
        );
        sales.currentCart().cartItems.add(sodaLine(2));
        final cartId = sales.currentCart().id;
        sales.endBookingCart();
        await sales.startBookingCart(
          bookingUuid: booking,
          customerUuid: adaUuid,
          customerName: longCustomerName,
        );
        expect(sales.currentCart().id, cartId);
        expect(sales.currentCart().cartItems, hasLength(1));
        expect(
          sales.currentCart().selectedCustomerName,
          longCustomerName,
        );
        expect(sales.bookingMainCarts, hasLength(1));
        sales.endBookingCart();
      },
    );

    test('its items count in stock across carts', () async {
      await storeCarts([
        mainCart('m1', [
          cart('c1', items: [sodaLine(2)]),
        ]),
        storedBookingCart(booking, items: [sodaLine(5)]),
      ]);
      expect(
        sales.totalItemQuantityInAllCarts(product: soda()),
        7,
      );
    });

    testWidgets(
      'a checkout ending closes it instead: deleted, Make Sales '
      'back, nothing navigates',
      (tester) async {
        final context = await pumpHost(tester);
        await real(
          tester,
          () => storeCarts([
            mainCart('m1', [cart('c1')]),
          ]),
        );
        await real(
          tester,
          () =>
              sales.startBookingCart(bookingUuid: booking),
        );
        NavProvider().currentIndex = 3;
        NavProvider().currentPage = 3;
        var reloads = 0;
        await real(
          tester,
          () => sales.endCheckoutCart(
            context: context,
            reload: () async => reloads++,
          ),
        );
        expect(reloads, 1);
        expect(NavProvider().currentIndex, 3);
        expect(sales.isBookingCartActive, isFalse);
        expect(sales.bookingMainCarts, isEmpty);
        expect(
          CartFunc().getMainCart().where(
            (c) => c.isBookingCart,
          ),
          isEmpty,
        );
        // Make Sales' cart is untouched and current again.
        expect(tabIds(), ['m1']);
        expect(sales.currentCart().id, 'c1');
      },
    );

    for (final (type, label) in [
      (1, 'sale'),
      (2, 'invoice'),
    ]) {
      testWidgets(
        'checkout of a $label from it: linked to the booking',
        (tester) async {
          final context = await pumpHost(tester);
          await real(
            tester,
            () => storeCarts([
              mainCart('m1', [cart('c1')]),
            ]),
          );
          await real(
            tester,
            () => sales.startBookingCart(
              bookingUuid: booking,
              customerUuid: adaUuid,
              customerName: longCustomerName,
            ),
          );
          sales.currentCart()
            ..cartItems.add(sodaLine(2))
            ..cartItemTypeIndex = type;
          NavProvider().currentIndex = 3;
          NavProvider().currentPage = 3;
          final res = await checkout(
            tester,
            context,
            payments: type == 1 ? cash(1000) : const [],
          );
          expect(res, isNotNull);
          if (type == 1) {
            expect(res!.receipt!.bookingUuid, booking);
            // A sale, not a booking payment.
            expect(res.receipt!.salesTypeIndex, 1);
            expect(res.receipt!.isBookingReceipt, isFalse);
          } else {
            expect(res!.invoice!.bookingUuid, booking);
            expect(
              InvoicesProvider().invoicesMain
                  .firstWhere(
                    (i) => i.uuid == res.invoice!.uuid,
                  )
                  .bookingUuid,
              booking,
            );
          }
          expect(NavProvider().currentIndex, 3);
          expect(sales.isBookingCartActive, isFalse);
          expect(sales.bookingMainCarts, isEmpty);
          expect(tabIds(), ['m1']);
          expect(sales.currentCart().id, 'c1');
        },
      );
    }
  });

  group('New Order clear and the logout check', () {
    test(
      'Clear in New Order keeps the booking\'s customer',
      () async {
        await storeCarts([
          mainCart('m1', [cart('c1')]),
        ]);
        await sales.startBookingCart(
          bookingUuid: 'bk-clear',
          customerUuid: adaUuid,
          customerName: longCustomerName,
        );
        sales.currentCart()
          ..cartItems.add(sodaLine(2))
          ..cartItemTypeIndex = 2;
        await sales.clearCart(keepCustomer: true);
        final c = sales.currentCart();
        expect(c.cartItems, isEmpty);
        expect(c.cartItemTypeIndex, 1);
        expect(c.selectedCustomer, adaUuid);
        expect(c.selectedCustomerName, longCustomerName);
        expect(c.bookingUuid, 'bk-clear');
        sales.endBookingCart();
      },
    );

    test(
      'Make Sales\' Clear still removes the customer',
      () async {
        await storeCarts([
          mainCart('m1', [
            cart(
              'c1',
              items: [sodaLine(1)],
              customerUuid: adaUuid,
              customerName: longCustomerName,
            ),
          ]),
        ]);
        await sales.clearCart();
        expect(sales.currentCart().cartItems, isEmpty);
        expect(
          sales.currentCart().selectedCustomer,
          isNull,
        );
        expect(
          sales.currentCart().selectedCustomerName,
          isNull,
        );
      },
    );

    test(
      'a booking cart with items blocks logout, like a Make Sales tab',
      () async {
        // Only booking carts matter here; Make Sales' cart is empty.
        await storeCarts([
          mainCart('m1', [cart('c1')]),
          storedBookingCart(
            hotel.activeBookingUuid,
            items: [sodaLine(1)],
          ),
        ]);
        expect(sales.isEmptyCart(), isTrue);
        expect(
          sales.firstNonEmptyBookingCart()?.bookingUuid,
          hotel.activeBookingUuid,
        );
        expect(
          AuthService().bookingWithUncheckedOrder()?.uuid,
          hotel.activeBookingUuid,
        );
      },
    );

    test(
      'an empty booking cart doesn\'t block logout',
      () async {
        await storeCarts([
          mainCart('m1', [cart('c1')]),
          storedBookingCart(hotel.activeBookingUuid),
        ]);
        expect(sales.firstNonEmptyBookingCart(), isNull);
        expect(
          AuthService().bookingWithUncheckedOrder(),
          isNull,
        );
      },
    );

    test(
      'a cart of a booking that no longer exists doesn\'t block it',
      () async {
        await storeCarts([
          mainCart('m1', [cart('c1')]),
          storedBookingCart(
            'bk-deleted',
            items: [sodaLine(1)],
          ),
        ]);
        expect(sales.firstNonEmptyBookingCart(), isNotNull);
        expect(
          AuthService().bookingWithUncheckedOrder(),
          isNull,
        );
      },
    );

    test(
      'without online carts, a Make Sales cart with items blocks logout',
      () {
        final carts = [
          mainCart('m1', [
            cart('c1', items: [sodaLine(1)]),
          ]),
        ];
        expect(
          AuthService.cartBlocksLogout(
            onlineCartsOn: false,
            cartsEmpty: false,
            mainCarts: carts,
          ),
          isTrue,
        );
        expect(
          AuthService.cartBlocksLogout(
            onlineCartsOn: false,
            cartsEmpty: true,
            mainCarts: [
              mainCart('m1', [cart('c1')]),
            ],
          ),
          isFalse,
        );
      },
    );

    test(
      'with online carts, a cart with items only has to sync; an edit cart '
      '(never online) still blocks as Cart Not Empty',
      () {
        expect(
          AuthService.cartBlocksLogout(
            onlineCartsOn: true,
            cartsEmpty: false,
            mainCarts: [
              mainCart('m1', [
                cart('c1', items: [sodaLine(1)]),
              ]),
            ],
          ),
          isFalse,
        );
        final edit = cart('c2', items: [sodaLine(1)])
          ..isReceiptEdit = true;
        expect(
          AuthService.cartBlocksLogout(
            onlineCartsOn: true,
            cartsEmpty: false,
            mainCarts: [
              mainCart('m1', [cart('c1'), edit]),
            ],
          ),
          isTrue,
        );
      },
    );

    test(
      'with online carts, a change still queued blocks logout, even an '
      'emptied cart\'s delete',
      () async {
        final online = OnlineCartsProvider();
        await online.clearAll();
        expect(await online.syncAllBeforeLeaving(), isTrue);

        // Online carts are off in this harness, so nothing is sent, as
        // when there is no connection.
        await online.enqueueDeleteCart('c-emptied');
        expect(online.hasUnsyncedOnlineCarts, isTrue);
        expect(
          await online.syncAllBeforeLeaving(),
          isFalse,
        );

        await online.clearAll();
        expect(await online.syncAllBeforeLeaving(), isTrue);
      },
    );
  });

  // Once a booking is checked out or cancelled, New Order can't be opened,
  // so items left in its cart would stay for good (holding stock and
  // blocking logout). Check Out and Cancel wait until it's checked out or
  // discarded.
  // Extra Services' Order Service: a second cart per booking, services
  // only (Pay Now or Add to Bill), with its own Open & Close type.
  group('Order Service carts', () {
    const booking = 'bk-test-2';

    test('a booking has a New Order cart and an Order Service cart, kept '
        'apart', () async {
      await storeCarts([
        mainCart('m1', [cart('c1')]),
      ]);
      await sales.startBookingCart(bookingUuid: booking);
      expect(sales.isServiceBookingCartActive, isFalse);
      sales.currentCart().cartItems.add(sodaLine(2));
      final itemsCartId = sales.currentCart().id;
      sales.endBookingCart();

      await sales.startBookingCart(
        bookingUuid: booking,
        customerUuid: adaUuid,
        kind: BookingCartKind.services,
      );
      expect(sales.isBookingCartActive, isTrue);
      expect(sales.isServiceBookingCartActive, isTrue);
      expect(sales.currentCart().id, isNot(itemsCartId));
      expect(sales.currentCart().cartItems, isEmpty);
      expect(sales.currentCart().bookingUuid, booking);
      expect(sales.currentCart().selectedCustomer, adaUuid);
      sales.currentCart().cartItems.add(serviceLine());
      sales.endBookingCart();
      expect(sales.isServiceBookingCartActive, isFalse);

      expect(sales.bookingMainCarts, hasLength(2));
      expect(sales.bookingCartItemCount(booking), 1);
      expect(
        sales.bookingCartItemCount(
          booking,
          kind: BookingCartKind.services,
        ),
        1,
      );
      // Both survive a reload, each still its own kind, never a tab.
      await sales.fetchMainCart();
      expect(tabIds(), ['m1']);
      expect(
        sales
            .bookingMainCartFor(booking)!
            .cartQueue
            .single
            .id,
        itemsCartId,
      );
      expect(
        sales
            .bookingMainCartFor(
              booking,
              kind: BookingCartKind.services,
            )!
            .bookingCartKind,
        BookingCartKind.services,
      );
      // New Order opens its own cart again, with its items.
      await sales.startBookingCart(bookingUuid: booking);
      expect(sales.currentCart().id, itemsCartId);
      expect(sales.currentCart().cartItems, hasLength(1));
      sales.endBookingCart();
    });

    test(
      'a booking cart saved before service orders is New Order\'s',
      () async {
        await storeCarts([
          mainCart('m1', [cart('c1')]),
          storedBookingCart(booking, items: [sodaLine(1)]),
        ]);
        expect(
          sales.bookingMainCartFor(booking),
          isNotNull,
        );
        expect(
          sales.bookingMainCartFor(
            booking,
            kind: BookingCartKind.services,
          ),
          isNull,
        );
        expect(sales.bookingCartItemCount(booking), 1);
      },
    );

    test('Delete Booking discards both carts', () async {
      await storeCarts([
        mainCart('m1', [cart('c1')]),
        storedBookingCart(booking, items: [sodaLine(1)]),
        storedBookingCart(
          booking,
          items: [serviceLine()],
          kind: BookingCartKind.services,
        ),
        storedBookingCart('bk-other', items: [sodaLine(1)]),
      ]);
      await sales.discardBookingCart(booking);
      expect(
        sales.bookingMainCarts.map((c) => c.bookingUuid),
        ['bk-other'],
      );
      expect(
        CartFunc().getMainCart().where(
          (c) => c.bookingUuid == booking,
        ),
        isEmpty,
      );
      expect(tabIds(), ['m1']);
    });

    testWidgets(
      'a checkout ending closes only the Order Service cart',
      (tester) async {
        final context = await pumpHost(tester);
        await real(
          tester,
          () => storeCarts([
            mainCart('m1', [cart('c1')]),
            storedBookingCart(
              booking,
              items: [sodaLine(1)],
            ),
          ]),
        );
        await real(
          tester,
          () => sales.startBookingCart(
            bookingUuid: booking,
            kind: BookingCartKind.services,
          ),
        );
        await real(
          tester,
          () => sales.endCheckoutCart(
            context: context,
            reload: () async {},
          ),
        );
        expect(sales.isBookingCartActive, isFalse);
        expect(
          sales.bookingMainCartFor(
            booking,
            kind: BookingCartKind.services,
          ),
          isNull,
        );
        expect(sales.bookingCartItemCount(booking), 1);
        expect(sales.currentCart().id, 'c1');
      },
    );

    test(
      'Check Out and Cancel are refused while Order Service has lines',
      () async {
        final uuid = hotel.activeBookingUuid;
        await storeCarts([
          mainCart('m1', [cart('c1')]),
          storedBookingCart(
            uuid,
            items: [serviceLine()],
            kind: BookingCartKind.services,
          ),
        ]);
        final provider = BookingRecordsProvider();
        final refused = await provider.checkOut(
          hotel.booking(uuid),
        );
        expect(refused.isOk, isFalse);
        expect(
          refused.error,
          'Finish or clear the Service Order first.',
        );
        final cancel = await provider.cancelWithRefund(
          booking: hotel.booking(uuid),
        );
        expect(
          cancel.error,
          'Finish or clear the Service Order first.',
        );
        // Both carts with lines.
        await storeCarts([
          mainCart('m1', [cart('c1')]),
          storedBookingCart(uuid, items: [sodaLine(1)]),
          storedBookingCart(
            uuid,
            items: [serviceLine()],
            kind: BookingCartKind.services,
          ),
        ]);
        final both = await provider.checkOut(
          hotel.booking(uuid),
        );
        expect(
          both.error,
          'Finish or clear the Order Items and Service Order first.',
        );
        expect(hotel.booking(uuid).holdsRoom, isTrue);
        await sales.discardBookingCart(uuid);
      },
    );

    // Starts [booking]'s cart of [kind] with [lines] as [type].
    Future<void> startWith(
      WidgetTester tester,
      int kind,
      List<TempCartItem> lines, {
      int type = 1,
    }) async {
      await real(
        tester,
        () => storeCarts([
          mainCart('m1', [cart('c1')]),
        ]),
      );
      await real(
        tester,
        () => sales.startBookingCart(
          bookingUuid: booking,
          customerUuid: adaUuid,
          customerName: longCustomerName,
          kind: kind,
        ),
      );
      sales.currentCart()
        ..cartItems.addAll(lines)
        ..cartItemTypeIndex = type;
    }

    for (final (kind, lines, type, why) in [
      (
        BookingCartKind.items,
        'service',
        1,
        'New Order with a service',
      ),
      (
        BookingCartKind.services,
        'item',
        1,
        'Order Service with an item',
      ),
      (
        BookingCartKind.services,
        'service',
        3,
        'Order Service as an Order',
      ),
    ]) {
      testWidgets('checkout refuses $why: nothing saved', (
        tester,
      ) async {
        final context = await pumpHost(tester);
        await startWith(tester, kind, [
          lines == 'service' ? serviceLine() : sodaLine(1),
        ], type: type);
        final receipts = ReceiptsProvider().receipts.length;
        final res = await checkout(
          tester,
          context,
          payments: cash(5000),
        );
        expect(res, isNull);
        expect(
          ReceiptsProvider().receipts.length,
          receipts,
        );
        // The cart is kept, still current.
        expect(sales.isBookingCartActive, isTrue);
        expect(sales.currentCart().cartItems, hasLength(1));
        sales.endBookingCart();
      });
    }

    for (final (type, label) in [
      (1, 'Pay Now'),
      (2, 'Add to Bill'),
    ]) {
      testWidgets(
        '$label: a service order linked to the booking',
        (tester) async {
          final context = await pumpHost(tester);
          await startWith(
            tester,
            BookingCartKind.services,
            [serviceLine()],
            type: type,
          );
          final res = await checkout(
            tester,
            context,
            payments: type == 1 ? cash(5000) : const [],
          );
          expect(res, isNotNull);
          final lines =
              type == 1
                  ? res!.receipt!.items
                  : res!.invoice!.items;
          expect(isServiceOrderLines(lines), isTrue);
          expect(lines!.single.serviceUuid, fx.consultUuid);
          expect(
            type == 1
                ? res.receipt!.bookingUuid
                : res.invoice!.bookingUuid,
            booking,
          );
          expect(sales.isBookingCartActive, isFalse);
          expect(
            sales.bookingMainCartFor(
              booking,
              kind: BookingCartKind.services,
            ),
            isNull,
          );
        },
      );
    }

    testWidgets(
      'who did the service: the cart\'s sub-staff, recorded on '
      'the sale',
      (tester) async {
        final context = await pumpHost(tester);
        await startWith(tester, BookingCartKind.services, [
          serviceLine(),
        ]);
        await real(
          tester,
          () => sales.setBookingCartSubStaff(
            TempSubStaff(
              uuid: 'sub-1',
              staffName: 'Chi',
              phone: '0801',
              createdAt: DateTime.utc(2026),
              shopId: 1,
              departmentName: null,
              departmentUuid: null,
            ),
          ),
        );
        expect(
          sales.currentMainCart().subStaff?.staffName,
          'Chi',
        );
        // Make Sales' carts are untouched.
        expect(sales.mainCartQueue.single.subStaff, isNull);
        final res = await checkout(
          tester,
          context,
          payments: cash(5000),
        );
        expect(res!.receipt!.subStaffName, 'Chi');
      },
    );

    group('Open & Close', () {
      // Read inside the tests: it needs Supabase, which setUpAll starts.
      BusinessSessionProvider sessions() =>
          BusinessSessionProvider();
      late bool? enabled;
      late List<String>? controlled;

      setUp(() {
        final shop = ShopProvider().userShops.first;
        enabled = shop.enableBusinessSessions;
        controlled = shop.sessionControlledRecords;
      });
      tearDown(() {
        ShopProvider().userShops.first
          ..enableBusinessSessions = enabled
          ..sessionControlledRecords = controlled;
        sessions().clearSessions();
      });

      void control(List<String> types) {
        ShopProvider().userShops.first
          ..enableBusinessSessions = true
          ..sessionControlledRecords = types;
      }

      // A context whose page is gone: the Open Business dialog can't be
      // shown, so only an open business lets checkout through.
      Future<BuildContext> goneContext(
        WidgetTester tester,
      ) async {
        final context = await pumpHost(tester);
        await tester.pumpWidget(const SizedBox());
        return context;
      }

      testWidgets(
        'closed for Extra Service Orders: a service order is not '
        'saved',
        (tester) async {
          control([
            BusinessSessionRecordTypes.extraServiceOrders,
          ]);
          final context = await goneContext(tester);
          await startWith(
            tester,
            BookingCartKind.services,
            [serviceLine()],
          );
          final receipts =
              ReceiptsProvider().receipts.length;
          expect(
            await checkout(
              tester,
              context,
              payments: cash(5000),
            ),
            isNull,
          );
          expect(
            ReceiptsProvider().receipts.length,
            receipts,
          );
          sales.endBookingCart();
        },
      );

      testWidgets(
        'booking orders need only their own type, not Sales & '
        'Receipts or Invoices',
        (tester) async {
          // Sales & Receipts and Invoices closed; the booking types not
          // controlled.
          control([
            BusinessSessionRecordTypes.receipts,
            BusinessSessionRecordTypes.invoices,
          ]);
          final context = await goneContext(tester);
          await startWith(
            tester,
            BookingCartKind.services,
            [serviceLine()],
          );
          final service = await checkout(
            tester,
            context,
            payments: cash(5000),
          );
          expect(service, isNotNull);
          expect(service!.receipt!.sessionUuid, isNull);
          await startWith(tester, BookingCartKind.items, [
            sodaLine(1),
          ], type: 2);
          final invoice = await checkout(tester, context);
          expect(invoice, isNotNull);
          expect(invoice!.invoice!.sessionUuid, isNull);
          // Room Booking Orders closed: New Order's sale is refused too,
          // not only its Orders.
          control([
            BusinessSessionRecordTypes.bookingOrders,
          ]);
          await startWith(tester, BookingCartKind.items, [
            sodaLine(1),
          ]);
          expect(
            await checkout(
              tester,
              context,
              payments: cash(500),
            ),
            isNull,
          );
          sales.endBookingCart();
        },
      );

      testWidgets(
        'open: each booking order is stamped with its own '
        'type\'s session',
        (tester) async {
          control([
            BusinessSessionRecordTypes.extraServiceOrders,
            BusinessSessionRecordTypes.bookingOrders,
          ]);
          final session = await real(
            tester,
            () => sessions().openSession(shopId: 1),
          );
          expect(session, isNotNull);
          final context = await goneContext(tester);
          await startWith(
            tester,
            BookingCartKind.services,
            [serviceLine()],
          );
          final service = await checkout(
            tester,
            context,
            payments: cash(5000),
          );
          expect(
            service!.receipt!.sessionUuid,
            session!.uuid,
          );
          await startWith(tester, BookingCartKind.items, [
            sodaLine(1),
          ], type: 2);
          final invoice = await checkout(tester, context);
          expect(
            invoice!.invoice!.sessionUuid,
            session.uuid,
          );
        },
      );
    });
  });

  group(
    'Check Out and Cancel with a New Order not checked out',
    () {
      const blocked =
          'Finish or clear the Order Items first.';
      // Read inside the tests: it needs Supabase, which setUpAll starts.
      BookingRecordsProvider provider() =>
          BookingRecordsProvider();

      test(
        'Check Out is refused while the cart has items, then works once '
        'it is discarded',
        () async {
          final uuid = hotel.activeBookingUuid;
          await storeCarts([
            mainCart('m1', [cart('c1')]),
            storedBookingCart(
              uuid,
              items: [sodaLine(1), sodaLine(2)],
            ),
          ]);
          expect(sales.bookingCartItemCount(uuid), 2);
          final refused = await provider().checkOut(
            hotel.booking(uuid),
          );
          expect(refused.isOk, isFalse);
          expect(refused.error, blocked);
          expect(hotel.booking(uuid).holdsRoom, isTrue);

          await sales.discardBookingCart(uuid);
          expect(sales.bookingCartItemCount(uuid), 0);
          final result = await provider().checkOut(
            hotel.booking(uuid),
          );
          expect(result.isOk, isTrue, reason: result.error);
          expect(
            hotel.booking(uuid).status,
            BookingStatus.checkedOut,
          );
        },
      );

      test(
        'Cancel is refused while the cart has items, then works once it '
        'is discarded',
        () async {
          final uuid = hotel.upcomingBookingUuid;
          await storeCarts([
            mainCart('m1', [cart('c1')]),
            storedBookingCart(uuid, items: [sodaLine(1)]),
          ]);
          final refused = await provider().cancelWithRefund(
            booking: hotel.booking(uuid),
          );
          expect(refused.isOk, isFalse);
          expect(refused.error, blocked);
          expect(hotel.booking(uuid).holdsRoom, isTrue);

          await sales.discardBookingCart(uuid);
          final result = await provider().cancelWithRefund(
            booking: hotel.booking(uuid),
          );
          expect(result.isOk, isTrue, reason: result.error);
          expect(hotel.booking(uuid).isCancelled, isTrue);
        },
      );

      test(
        'an empty New Order cart doesn\'t block them',
        () async {
          final uuid = hotel.noCustomerBookingUuid;
          await storeCarts([
            mainCart('m1', [cart('c1')]),
            storedBookingCart(uuid),
          ]);
          expect(sales.bookingCartItemCount(uuid), 0);
          final result = await provider().cancelWithRefund(
            booking: hotel.booking(uuid),
          );
          expect(result.isOk, isTrue, reason: result.error);
        },
      );

      test(
        'carts of bookings no longer on this device are discarded, the '
        'rest kept',
        () async {
          final kept = hotel.overpaidBookingUuid;
          await storeCarts([
            mainCart('m1', [cart('c1')]),
            storedBookingCart(
              'bk-deleted',
              items: [sodaLine(3)],
            ),
            storedBookingCart(kept, items: [sodaLine(1)]),
          ]);
          expect(
            sales.totalItemQuantityInAllCarts(
              product: soda(),
            ),
            4,
          );
          expect(
            await provider().discardOrphanBookingCarts(),
            1,
          );
          expect(
            sales.bookingMainCartFor('bk-deleted'),
            isNull,
          );
          expect(
            CartFunc().getMainCart().where(
              (m) => m.bookingUuid == 'bk-deleted',
            ),
            isEmpty,
          );
          expect(sales.bookingMainCartFor(kept), isNotNull);
          // Its items no longer hold stock in Make Sales.
          expect(
            sales.totalItemQuantityInAllCarts(
              product: soda(),
            ),
            1,
          );
          expect(tabIds(), ['m1']);
        },
      );
    },
  );
}
