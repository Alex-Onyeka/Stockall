import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/components/buttons/payment_type_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_payment_dialog.dart';
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_bookings_section.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_order_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_order_tile.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/sales_provider.dart';

import 'hotel_screen_harness.dart';

// Booking Details' Orders and the New Order dialog at phone width
// (360 x 740). Layout errors fail the test (takeException).
//
// Opening New Order saves the booking's cart to Hive, so the dialog is
// opened on the real clock (tester.runAsync); taps that would save the
// cart (type switch, clear, remove, checkout) stop at their message or
// confirmation. See hotel_pages_narrow_test.dart, Room Attendants. The
// saves are covered by booking_cart_session_test.dart.

final sales = SalesProvider();

final eachUnit = ProductUnitsClass(
  uuid: 'unit-each',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  conversion: 1,
  name: 'Each',
  isPrimary: true,
  productUuid: 'water-1',
);

final waterPrice = ProductPricesClass(
  uuid: 'price-water',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  priceValue: 1500,
  name: 'Retail',
  isPrimary: true,
  itemUuid: 'water-1',
);

TempProductClass water() => TempProductClass(
  uuid: 'water-1',
  name: 'Premium Sparkling Mineral Water 75cl',
  shopId: 1,
  unit: 'Each',
  isRefundable: false,
  costPrice: 800,
  sellingPrice: 1500,
  quantity: 100,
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
  pricesList: [waterPrice],
  widthDimension: null,
  heightDimension: null,
  manageSalesWastage: false,
);

var _line = 0;
TempCartItem waterLine(double quantity) => TempCartItem(
  item: water(),
  itemUuid: 'water-1',
  quantity: quantity,
  discount: null,
  addToStock: false,
  setTotalPrice: false,
  useWholeSalePrice: false,
  useGroupQuantity: false,
  qttyPerGroup: null,
  isVoid: false,
  uuid: 'water-line-${_line++}',
  unitUuid: eachUnit.uuid,
  priceUuid: waterPrice.uuid,
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: null,
  isPercentageWastage: null,
  wastageAmount: null,
);

Future<void> expectClean(WidgetTester tester) async {
  await scrollToEnd(tester);
  expect(tester.takeException(), isNull);
}

Future<void> showDetails(WidgetTester tester, String bookingUuid) async {
  await pumpHotel(tester, BookingDetailsPage(bookingUuid: bookingUuid));
  await tester.ensureVisible(find.text('Orders'));
  await settle(tester);
}

// A bare page to open New Order from. (Booking Details itself isn't used
// here: its on-open loading logs on the test's fake clock, and a log
// left unfinished there holds up every later log, so the real-clock saves
// below would never finish. See mainLocalLog's queue.)
Future<void> pumpHost(WidgetTester tester) =>
    pumpHotel(tester, dialogHost((context) async {}));

// Puts [items] (and [type]) in the booking's cart, as if added earlier,
// on the real clock.
Future<void> prefill(
  WidgetTester tester,
  String bookingUuid, {
  List<TempCartItem> items = const [],
  int type = 1,
}) async {
  await tester.runAsync(() async {
    final booking = hotel.booking(bookingUuid);
    await sales.startBookingCart(
      bookingUuid: bookingUuid,
      customerUuid: booking.customerUuid,
      customerName: booking.customerName,
    );
    sales.currentCart()
      ..cartItems.clear()
      ..cartItems.addAll(items)
      ..cartItemTypeIndex = type;
    await CartFunc().updateMainCart(sales.currentMainCart());
    sales.endBookingCart();
  });
  await tester.pump();
}

// Opens New Order on the real clock (it saves the booking's cart first).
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
    DataProvider().productListMain = [water()];
  });
  tearDownAll(tearDownHotelHarness);
  // A dialog left open ends its booking cart session here.
  tearDown(() => sales.endBookingCart());

  // First: the Orders tests open Booking Details, whose on-open logging
  // on the fake clock would hold up these tests' real-clock saves.
  group('New Order dialog at 360px', () {
    testWidgets('empty: the types, Add Item, nothing to check out', (
      tester,
    ) async {
      await pumpHost(tester);
      await prefill(tester, hotel.activeBookingUuid);
      await openNewOrder(tester, hotel.activeBookingUuid);
      expect(inDialog(find.text('New Order')), findsOneWidget);
      for (final label in ['Real Sale', 'Invoice', 'Order']) {
        expect(inDialog(find.text(label)), findsOneWidget);
      }
      expect(inDialog(find.text('Draft')), findsNothing);
      expect(inDialog(find.text('No items yet')), findsOneWidget);
      expect(inDialog(find.text('Add Item')), findsOneWidget);
      expect(sales.isBookingCartActive, isTrue);
      expect(sales.currentCart().bookingUuid, hotel.activeBookingUuid);
      expect(tester.takeException(), isNull);
      // Closing puts Make Sales' cart back.
      await tester.tap(inDialog(find.byTooltip('Close')));
      await settle(tester);
      expect(find.byType(BookingOrderDialog), findsNothing);
    });

    testWidgets('with items: rows and totals; Check Out goes to payment', (
      tester,
    ) async {
      await pumpHost(tester);
      await prefill(
        tester,
        hotel.activeBookingUuid,
        items: [waterLine(2), waterLine(1)],
      );
      await openNewOrder(tester, hotel.activeBookingUuid);
      expect(inDialog(find.byType(CartItemMain)), findsNWidgets(2));
      expect(inDialog(find.text('Total')), findsOneWidget);
      expect(inDialog(find.text('Clear')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(inDialog(find.text('Check Out')));
      await settle(tester);
      expect(inDialog(find.text('Select Payment Method')), findsOneWidget);
      expect(inDialog(find.byType(PaymentTypeDropdown)), findsOneWidget);
      // No customer picker or date on this step.
      expect(inDialog(find.text('Select Customer')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.tap(inDialog(find.byTooltip('Back')));
      await settle(tester);
      expect(inDialog(find.text('New Order')), findsOneWidget);
    });

    testWidgets('Clear asks first', (tester) async {
      await pumpHost(tester);
      await prefill(tester, hotel.activeBookingUuid, items: [waterLine(1)]);
      await openNewOrder(tester, hotel.activeBookingUuid);
      await tester.tap(inDialog(find.text('Clear')));
      await settle(tester);
      expect(find.text('Clear Order?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel').last);
      await settle(tester);
      expect(inDialog(find.byType(CartItemMain)), findsOneWidget);
    });

    testWidgets('an invoice confirms before saving', (tester) async {
      await pumpHost(tester);
      await prefill(
        tester,
        hotel.activeBookingUuid,
        items: [waterLine(1)],
        type: 2,
      );
      await openNewOrder(tester, hotel.activeBookingUuid);
      await tester.tap(inDialog(find.text('Create Invoice')));
      await settle(tester);
      expect(find.text('Create Invoice?'), findsOneWidget);
      expect(find.textContaining(longCustomerName), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel').last);
      await settle(tester);
      expect(find.text('Create Invoice?'), findsNothing);
    });

    testWidgets('no saved customer: Invoice and Order explain why not', (
      tester,
    ) async {
      await pumpHost(tester);
      await prefill(tester, hotel.noCustomerBookingUuid);
      await openNewOrder(tester, hotel.noCustomerBookingUuid);
      for (final label in ['Invoice', 'Order']) {
        await tester.tap(inDialog(find.text(label)));
        await settle(tester);
        expect(find.text('Saved Customer Needed'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Close').last);
        await settle(tester);
      }
      // Still a Real Sale.
      expect(sales.currentCart().cartItemTypeIndex, 1);
    });
  });

  // Booking Details' Check Out and Cancel wait while the New Order has
  // items. The cart is filled on the real clock first (the last save in
  // this file); the dialog is closed with Cancel, so nothing else saves.
  group('Check Out and Cancel with a New Order at 360px', () {
    testWidgets('both ask to finish or discard it first', (tester) async {
      final uuid = hotel.activeBookingUuid;
      await pumpHost(tester);
      await prefill(tester, uuid, items: [waterLine(1), waterLine(2)]);
      addTearDown(
        // Back to empty in memory, so later tests see no items.
        () => sales.bookingMainCartFor(uuid)?.cartQueue.first.cartItems.clear(),
      );
      await pumpHotel(tester, BookingDetailsPage(bookingUuid: uuid));
      for (final action in ['Check Out', 'Cancel']) {
        final button = find.text(action).last;
        await tester.ensureVisible(button);
        await settle(tester);
        await tester.tap(button);
        await settle(tester);
        expect(
          find.text('Finish or clear the New Order first'),
          findsOneWidget,
          reason: action,
        );
        expect(
          find.text(
            'This booking\'s New Order has 2 items not checked out. Check it out from New Order, or discard it to continue.',
          ),
          findsOneWidget,
        );
        expect(find.text('Discard Order'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Cancel').last);
        await settle(tester);
        expect(find.text('Finish or clear the New Order first'), findsNothing);
        // Nothing changed: still active, the items still there.
        expect(hotel.booking(uuid).holdsRoom, isTrue);
        expect(sales.bookingCartItemCount(uuid), 2);
      }
    });
  });

  group('Orders section at 360px', () {
    testWidgets('the booking\'s sale, invoice and order, newest first', (
      tester,
    ) async {
      await showDetails(tester, hotel.activeBookingUuid);
      final tiles = find.byType(BookingOrderTile);
      expect(tiles, findsNWidgets(3));
      final kinds =
          tester
              .widgetList<BookingOrderTile>(tiles)
              .map((t) => t.entry.kind.label)
              .toList();
      expect(kinds, ['Order', 'Invoice', 'Sale']);
      expect(find.text('Sale  #A5A1E'), findsOneWidget);
      // (The Payment section has a Paid row too.)
      expect(
        find.descendant(of: tiles, matching: find.text('Paid')),
        findsOneWidget,
      );
      expect(find.textContaining('Balance'), findsWidgets);
      expect(find.textContaining('Delivered'), findsOneWidget);
      expect(find.text('New Order'), findsOneWidget);
      await expectClean(tester);
    });

    testWidgets('none: says so; still open for New Order', (tester) async {
      await showDetails(tester, hotel.upcomingBookingUuid);
      expect(find.text('No orders yet.'), findsOneWidget);
      expect(find.text('New Order'), findsOneWidget);
      await expectClean(tester);
    });

    testWidgets('checked out or cancelled: no New Order', (tester) async {
      for (final uuid in [
        hotel.checkedOutBookingUuid,
        hotel.cancelledBookingUuid,
      ]) {
        await showDetails(tester, uuid);
        expect(find.text('No orders yet.'), findsOneWidget);
        expect(find.text('New Order'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('a tile opens its page', (tester) async {
      await showDetails(tester, hotel.activeBookingUuid);
      await tester.tap(find.text('Sale  #A5A1E'));
      await settle(tester);
      final page = tester.widget<ReceiptPage>(find.byType(ReceiptPage));
      expect(page.response.receipt?.uuid, hotel.bookingSaleUuid);
      expect(page.isMain, isFalse);
    });
  });

  // The active booking: room 90,000 with 45,000 paid; a 12,000 sale; a
  // 30,000 invoice with 10,000 paid; a 20,000 order with 5,000 delivered.
  //
  // Amounts are matched by their digits (the currency symbol depends on
  // the test font and locale).
  group('Room plus orders money at 360px', () {
    testWidgets('Booking Details: Room, Items, Total, Paid and Balance', (
      tester,
    ) async {
      await showDetails(tester, hotel.activeBookingUuid);
      for (final (label, amount) in [
        ('Room', '90,000'),
        ('Items', '47,000'),
        ('Total', '137,000'),
        ('Paid', '72,000'),
        ('Balance', '65,000'),
      ]) {
        final row = find.ancestor(
          of: find.text(label).first,
          matching: find.byType(Row),
        );
        expect(
          find.descendant(of: row.first, matching: find.textContaining(amount)),
          findsOneWidget,
          reason: label,
        );
      }
      expect(find.text('Part Payment'), findsWidgets);
      // The invoice's payment is listed with the booking's own.
      expect(find.text('Invoice payment  |  Cash'), findsOneWidget);
      expect(find.text('Add Payment'), findsOneWidget);
      await expectClean(tester);
    });

    testWidgets('Add Payment: the combined balance, invoices first', (
      tester,
    ) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => showAddBookingPaymentDialog(
            context: context,
            booking: hotel.booking(hotel.activeBookingUuid),
          ),
        ),
      );
      await openDialog(tester);
      expect(
        find.textContaining(RegExp(r'^Balance on this booking: \D*65,000')),
        findsOneWidget,
      );
      expect(
        find.textContaining('Invoices are paid first, oldest first'),
        findsOneWidget,
      );
      // The amount starts at the combined balance.
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        startsWith('65,000'),
      );
      await expectClean(tester);
      await tester.tap(find.text('Save Payment'));
      await settle(tester);
      expect(find.text('Add Payment?'), findsOneWidget);
      expect(
        find.textContaining(
          RegExp(r'Invoice #B1E0C: \D*20,000[.0]*\nRoom: \D*45,000'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel').last);
      await settle(tester);
      expect(find.text('Add Payment?'), findsNothing);
    });

    testWidgets('Bookings list: the tile\'s total and balance', (tester) async {
      await pumpHotel(tester, BookingsPage(roomUuid: hotel.suiteUuid));
      expect(
        find.textContaining(RegExp(r'137,000[.0]*   Balance \D*65,000')),
        findsOneWidget,
      );
      await expectClean(tester);
    });

    testWidgets('Customer Details: the row\'s total and balance', (
      tester,
    ) async {
      await pumpHotel(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(15),
            child: CustomerBookingsSection(
              customer: customerFixture(uuid: adaUuid),
            ),
          ),
        ),
      );
      expect(find.textContaining(RegExp(r'^\D*137,000')), findsOneWidget);
      expect(
        find.textContaining(RegExp(r'^Balance \D*65,000')),
        findsOneWidget,
      );
      await expectClean(tester);
    });

    testWidgets('Room Details: the Active Booking card', (tester) async {
      await pumpHotel(tester, RoomDetailsPage(roomUuid: hotel.suiteUuid));
      await tester.ensureVisible(find.text('Active Booking'));
      await settle(tester);
      expect(
        find.textContaining(RegExp(r'137,000[.0]*   Balance \D*65,000')),
        findsOneWidget,
      );
      await expectClean(tester);
    });
  });

  group('Delete Booking at 360px', () {
    testWidgets('while it holds the room: grey, and says why', (tester) async {
      await showDetails(tester, hotel.activeBookingUuid);
      await tester.ensureVisible(find.text('Delete Booking'));
      await settle(tester);
      await tester.tap(find.text('Delete Booking'));
      await settle(tester);
      expect(find.text('Can\'t Delete Yet'), findsOneWidget);
      expect(
        find.text(
          'Cancel or check out the booking first, so its payments are settled.',
        ),
        findsOneWidget,
      );
      await expectClean(tester);
    });

    // The harness's staff can make sales but not delete them.
    Future<Finder> openDelete(WidgetTester tester) async {
      await showDetails(tester, hotel.cancelledBookingUuid);
      await tester.ensureVisible(find.text('Delete Booking'));
      await settle(tester);
      await tester.tap(find.text('Delete Booking'));
      await settle(tester);
      expect(find.text('Delete Booking?'), findsOneWidget);
      expect(find.text('Also delete payments and orders'), findsOneWidget);
      return find.byType(CheckboxListTile);
    }

    Future<void> cancelDelete(WidgetTester tester) async {
      await tester.tap(find.text('Cancel').last);
      await settle(tester);
      expect(find.text('Delete Booking?'), findsNothing);
      // Nothing was deleted.
      expect(hotel.booking(hotel.cancelledBookingUuid), isNotNull);
    }

    testWidgets('cancelled, without delete permissions: "Also delete" '
        'is off and says why', (tester) async {
      final box = await openDelete(tester);
      final tile = tester.widget<CheckboxListTile>(box);
      expect(tile.value, isFalse);
      expect(tile.onChanged, isNull);
      // Its payment and its refund.
      expect(
        find.textContaining(
          'Its 2 payments and refunds stay. Deleting them too needs the '
          'Delete Sales, Delete Invoice and Delete Orders permissions.',
        ),
        findsOneWidget,
      );
      await expectClean(tester);
      await cancelDelete(tester);
    });

    testWidgets('cancelled, with them: "Also delete" can be ticked', (
      tester,
    ) async {
      final granted = [
        Authorizations().deleteSale,
        Authorizations().deleteInvoice,
        Authorizations().deleteOrders,
      ];
      currentUser().access.addAll(granted);
      addTearDown(() => currentUser().access.removeWhere(granted.contains));
      final box = await openDelete(tester);
      expect(tester.widget<CheckboxListTile>(box).value, isFalse);
      expect(
        find.textContaining('Deletes its 2 payments and refunds.'),
        findsOneWidget,
      );
      await expectClean(tester);
      await tester.tap(box);
      await settle(tester);
      expect(tester.widget<CheckboxListTile>(box).value, isTrue);
      await cancelDelete(tester);
    });
  });
}
