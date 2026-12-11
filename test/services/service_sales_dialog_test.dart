import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_order_dialog.dart';
import 'package:stockall/pages/services/sell_service/service_sale_dialog.dart';
import 'package:stockall/providers/app_version_provider.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/categories_provider.dart';
import 'package:stockall/providers/comp_provider.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/document_template_provider.dart';
import 'package:stockall/providers/drafts_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/nav_provider.dart';
import 'package:stockall/providers/notifications_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/room_categories_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/sub_staff_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// The cart's service dialog in the item dialog's layout, at a phone
// width (400: fields only) and a desktop width (1400: fields on the
// left, the on-screen keypad on the right): unit quantity in Hours,
// the keypad and the −/+ stepper, price choice, Set / Cancel Custom
// Price, % and amount discounts, the live total, and booking Order
// Service opening the same dialog. Price choice by menu, the edit
// path and the error alerts are in service_picker_dialog_test.dart.
//
// Saves (Hive) run on the real clock and come first: a log on the
// fake clock would hang every later save.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);
  tearDown(() => sales.endBookingCart());

  const sizes = {'mobile': narrow, 'desktop': desktop};

  final quantityField = find.byKey(const ValueKey('serviceQuantityField'));
  final keypad = find.byKey(const ValueKey('serviceSaleKeypad'));
  final saveButton = find.byKey(const ValueKey('serviceSaleSave'));
  final customToggle = find.byKey(
    const ValueKey('serviceCustomPriceToggle'),
  );
  final customField = find.byKey(const ValueKey('serviceCustomPriceField'));
  final discountField = find.byKey(const ValueKey('serviceDiscountField'));

  String total(WidgetTester tester) =>
      tester
          .widget<Text>(find.byKey(const ValueKey('serviceLineTotal')))
          .data!;

  String fieldText(WidgetTester tester, Finder field) =>
      tester
          .widget<EditableText>(
            find.descendant(of: field, matching: find.byType(EditableText)),
          )
          .controller
          .text;

  Future<void> tapIn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  // Keypad keys: digits by text, '.' and backspace by icon.
  Future<void> press(WidgetTester tester, String keys) async {
    for (final key in keys.split('')) {
      final Finder button;
      if (key == '.') {
        button = find.descendant(of: keypad, matching: find.byIcon(Icons.square));
      } else if (key == '<') {
        button = find.descendant(
          of: keypad,
          matching: find.byIcon(Icons.backspace_outlined),
        );
      } else {
        button = find.descendant(of: keypad, matching: find.text(key));
      }
      await tester.tap(button);
      await tester.pump();
    }
  }

  Future<void> openDialogFor(
    WidgetTester tester,
    Size size,
    ServiceModel service,
  ) async {
    await pumpSales(
      tester,
      dialogHost(
        (context) => showDialog<bool>(
          context: context,
          builder: (_) => ServiceSaleDialog(service: service),
        ),
      ),
      size: size,
    );
    await openDialog(tester);
  }

  // Booking Order Service needs the hotel providers as well as the
  // sale ones (the app version check among them).
  Future<void> pumpBooking(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<CompProvider>(create: (_) => CompProvider()),
          ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
          ChangeNotifierProvider<NavProvider>.value(value: NavProvider()),
          ChangeNotifierProvider<UserProvider>.value(value: UserProvider()),
          ChangeNotifierProvider<DepartmentProvider>.value(
            value: DepartmentProvider(),
          ),
          ChangeNotifierProvider<CustomersProvider>.value(
            value: CustomersProvider(),
          ),
          ChangeNotifierProvider<SalesProvider>.value(value: sales),
          ChangeNotifierProvider<ReceiptsProvider>.value(
            value: ReceiptsProvider(),
          ),
          ChangeNotifierProvider<RoomsProvider>.value(value: RoomsProvider()),
          ChangeNotifierProvider<RoomCategoriesProvider>.value(
            value: RoomCategoriesProvider(),
          ),
          ChangeNotifierProvider<BookingRecordsProvider>.value(
            value: BookingRecordsProvider(),
          ),
          ChangeNotifierProvider<SubStaffProvider>.value(
            value: SubStaffProvider(),
          ),
          ChangeNotifierProvider<InvoicesProvider>.value(
            value: InvoicesProvider(),
          ),
          ChangeNotifierProvider<OrdersProvider>.value(
            value: OrdersProvider(),
          ),
          ChangeNotifierProvider<DraftsProvider>.value(
            value: DraftsProvider(),
          ),
          ChangeNotifierProvider<DataProvider>.value(value: DataProvider()),
          ChangeNotifierProvider<SubscriptionProvider>.value(
            value: SubscriptionProvider(),
          ),
          ChangeNotifierProvider<CategoriesProvider>.value(
            value: CategoriesProvider(),
          ),
          ChangeNotifierProvider<ServicesProvider>.value(
            value: ServicesProvider(),
          ),
          ChangeNotifierProvider<AppVersionProvider>.value(
            value: appVersionProvider,
          ),
          ChangeNotifierProvider<NotificationProvider>(
            create: (_) => NotificationProvider(),
          ),
          ChangeNotifierProvider<DocumentTemplateProvider>.value(
            value: DocumentTemplateProvider(),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            scaffoldBackgroundColor: Colors.white,
            fontFamily: appFontFamily,
          ),
          home: dialogHost((context) async {}),
        ),
      ),
    );
    await settle(tester);
  }

  group('saves (real clock)', () {
    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('booking Order Service opens the same dialog and adds '
          'the line to the booking\'s service cart ($where)', (tester) async {
        await pumpBooking(tester, size);
        final context = tester.element(find.text('open'));
        await tester.runAsync(() async {
          unawaited(
            showBookingOrderDialog(
              context: context,
              booking: hotel.booking(hotel.activeBookingUuid),
              services: true,
            ),
          );
          for (var i = 0; i < 20 && !sales.isBookingCartActive; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
          }
        });
        await settle(tester);
        expect(find.byType(BookingOrderDialog), findsOneWidget);
        expect(sales.isServiceBookingCartActive, isTrue);
        // The booking's service cart is kept between the two widths:
        // the same service adds to its line.
        double consultQuantity() => sales
            .currentCart()
            .getCartItems()
            .where((l) => l.serviceUuid == consultUuid)
            .fold(0.0, (sum, l) => sum + l.quantity);
        final before = consultQuantity();

        await tester.tap(find.text('Add Service'));
        await settle(tester);
        await tester.tap(find.byKey(const ValueKey('serviceTile-$consultUuid')));
        await settle(tester);

        expect(find.byType(ServiceSaleDialog), findsOneWidget);
        expect(find.text('Enter Service Sales'), findsOneWidget);
        expect(find.text('Enter Quantity (Hour)'), findsOneWidget);
        expect(keypad, size == desktop ? findsOneWidget : findsNothing);
        await tester.enterText(quantityField, '2.5');
        await tester.pump();
        expect(total(tester), contains('12,500'));

        await tester.ensureVisible(saveButton);
        await tester.runAsync(() async {
          await tester.tap(saveButton);
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await settle(tester);
        expect(find.byType(ServiceSaleDialog), findsNothing);
        expect(consultQuantity(), before + 2.5);
        expect(sales.currentCart().bookingUuid, hotel.activeBookingUuid);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('no saves', () {
    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('layout: the item dialog\'s, keypad only on a wide '
          'screen, no stock, wastage, dimensions or pack units ($where)', (
        tester,
      ) async {
        await openDialogFor(tester, size, consultation());
        expect(find.text('Enter Service Sales'), findsOneWidget);
        expect(find.text('Consultation'), findsOneWidget);
        expect(keypad, size == desktop ? findsOneWidget : findsNothing);
        expect(find.text('Total Price'), findsOneWidget);
        expect(find.text('Total Quantity:'), findsOneWidget);
        expect(find.text('Add To Cart'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        for (final absent in ['Stock', 'Wastage', 'Width', 'Height', 'Pack']) {
          expect(find.textContaining(absent), findsNothing);
        }
        // Not set up to allow a custom price: no Set Custom Price.
        expect(customToggle, findsNothing);
        expect(customField, findsNothing);
        expect(tester.takeException(), isNull);

        await tapIn(tester, find.byKey(const ValueKey('serviceSaleCancel')));
        await settle(tester);
        expect(find.byType(ServiceSaleDialog), findsNothing);
      });

      testWidgets('unit quantity: decimals, the stepper and the live total '
          '($where)', (tester) async {
        await openDialogFor(tester, size, consultation());
        expect(fieldText(tester, quantityField), '1');
        expect(total(tester), contains('5,000'));
        await tapIn(tester, find.byKey(const ValueKey('serviceQuantityPlus')));
        expect(fieldText(tester, quantityField), '2');
        expect(total(tester), contains('10,000'));
        await tester.enterText(quantityField, '2.5');
        await tester.pump();
        expect(find.text('2.5 Hour'), findsOneWidget);
        expect(total(tester), contains('12,500'));
        await tapIn(tester, find.byKey(const ValueKey('serviceQuantityMinus')));
        expect(fieldText(tester, quantityField), '1.5');
        expect(total(tester), contains('7,500'));
      });

      testWidgets('custom price: Set and Cancel Custom Price ($where)', (
        tester,
      ) async {
        await openDialogFor(
          tester,
          size,
          consultation()..setCustomPrice = true,
        );
        expect(find.text('Set Custom Price'), findsOneWidget);
        expect(customField, findsNothing);
        await tapIn(tester, customToggle);
        expect(find.text('Cancel Custom Price'), findsOneWidget);
        expect(customField, findsOneWidget);
        expect(find.text('Price per Hour'), findsOneWidget);
        await tester.enterText(quantityField, '2');
        await tester.enterText(customField, '6000');
        await tester.pump();
        expect(total(tester), contains('12,000'));

        await tapIn(tester, customToggle);
        expect(customField, findsNothing);
        expect(total(tester), contains('10,000'));
      });

      testWidgets('discount: percent and amount ($where)', (tester) async {
        await openDialogFor(tester, size, consultation());
        await tester.enterText(quantityField, '2');
        await tester.enterText(discountField, '10');
        await tester.pump();
        expect(total(tester), contains('9,000'));
        await tapIn(tester, find.byKey(const ValueKey('serviceDiscountAmount')));
        await tester.enterText(discountField, '500');
        await tester.pump();
        expect(total(tester), contains('9,500'));
        await tapIn(tester, find.byKey(const ValueKey('serviceDiscountPercent')));
        await tester.enterText(discountField, '20');
        await tester.pump();
        expect(total(tester), contains('8,000'));
      });
    }

    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('price choice needs Select Multiple Price During Sales, '
          'as on items: without it, the primary price ($where)', (
        tester,
      ) async {
        final choose = Authorizations().selectMultiplePriceDuringSales;
        expect(currentUser().access, isNot(contains(choose)));
        final menu = find.byKey(const ValueKey('servicePriceSelection'));

        // Without: no menu; a new line sells at Standard, the primary.
        await openDialogFor(tester, size, carWash());
        expect(menu, findsNothing);
        expect(find.textContaining('Express'), findsNothing);
        expect(total(tester), contains('3,000'));

        // Without, editing an Express line: it keeps its price.
        await tester.pumpWidget(const SizedBox());
        await pumpSales(
          tester,
          dialogHost(
            (context) => showDialog<bool>(
              context: context,
              builder:
                  (_) => ServiceSaleDialog(
                    service: carWash(),
                    editLine: serviceCartLine(
                      service: carWash(),
                      quantity: 1,
                      priceUuid: 'wash-express',
                    ),
                  ),
            ),
          ),
          size: size,
        );
        await openDialog(tester);
        expect(menu, findsNothing);
        expect(total(tester), contains('4,500'));

        // With: the menu, and the chosen price.
        currentUser().access.add(choose);
        addTearDown(() => currentUser().access.remove(choose));
        await tester.pumpWidget(const SizedBox());
        await openDialogFor(tester, size, carWash());
        expect(menu, findsOneWidget);
        expect(total(tester), contains('3,000'));
        await tester.tap(
          find.descendant(
            of: menu,
            matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
          ),
        );
        await settle(tester);
        await tester.tap(find.textContaining('Express: ').last);
        await settle(tester);
        expect(total(tester), contains('4,500'));
      });
    }

    testWidgets('desktop keypad: types into the field last tapped', (
      tester,
    ) async {
      await openDialogFor(
        tester,
        desktop,
        consultation()..setCustomPrice = true,
      );
      // The first key replaces the quantity, as in the item dialog.
      await press(tester, '2.5');
      expect(fieldText(tester, quantityField), '2.5');
      expect(total(tester), contains('12,500'));
      await press(tester, '<');
      expect(fieldText(tester, quantityField), '2.');
      await press(tester, '5');
      expect(fieldText(tester, quantityField), '2.5');

      // Set Custom Price points the keypad at the price.
      await tapIn(tester, customToggle);
      await press(tester, '6000');
      expect(fieldText(tester, customField), '6,000');
      expect(total(tester), contains('15,000'));

      // Tapping the discount field points it there.
      await tapIn(
        tester,
        find.descendant(of: discountField, matching: find.byType(EditableText)),
      );
      await press(tester, '10');
      expect(fieldText(tester, discountField), '10');
      expect(total(tester), contains('13,500'));
    });

    testWidgets('desktop keypad: whole services take no decimal point', (
      tester,
    ) async {
      await openDialogFor(tester, desktop, carWash());
      await press(tester, '3.');
      expect(fieldText(tester, quantityField), '3');
      expect(total(tester), contains('9,000'));
    });
  });
}
