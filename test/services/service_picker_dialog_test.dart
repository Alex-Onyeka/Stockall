import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/app_version/app_version.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_current_department/temp_current_department.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/department_current/current_department_func.dart';
import 'package:stockall/local_database/services_view_prefs/services_view_prefs.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/barcode_and_search_text_field.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/cart_sections.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/right_bar_section.dart';
import 'package:stockall/pages/services/sell_service/service_sale_dialog.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 3 picker and sale dialog, at a phone width (400) and a desktop
// width (1400): the Items/Services switch in the Add Item picker and
// on the desktop pane, the list and count following it, the
// department, unavailable services, the dialog (unit-based 2.5
// hours, price choice, custom price, discount, live total, edit) and
// the cart's Items/Services sections. The dialog's keypad, stepper,
// Set Custom Price and booking Order Service are in
// service_sales_dialog_test.dart.
//
// Saves (Hive) run on the real clock with tester.runAsync and come
// first: a log on the fake clock would hang every later save.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  const sizes = {'mobile': narrow, 'desktop': desktop};

  // A page with an "open" button that pushes [page], so a page that
  // pops itself (the picker after an add) has somewhere to go.
  Widget opener(Widget Function() page) => Scaffold(
    body: Center(
      child: Builder(
        builder:
            (context) => TextButton(
              onPressed:
                  () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => page())),
              child: const Text('open'),
            ),
      ),
    ),
  );

  Widget picker({String search = ''}) => Scaffold(
    body: CustomBottomPanel(
      searchController: TextEditingController(text: search),
      close: () {},
    ),
  );

  Future<void> openPicker(
    WidgetTester tester,
    Size size, {
    String search = '',
  }) async {
    await pumpSales(tester, opener(() => picker(search: search)), size: size);
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> showServices(WidgetTester tester, bool show) async {
    await real(
      tester,
      () => ServicesViewPrefs().setItemsShowsServices(1, show),
    );
  }

  Future<void> emptyCart(WidgetTester tester, String id) async {
    await real(tester, () => storeCart(cart(id)));
  }

  // Taps on the real clock, for taps that save.
  Future<void> tapReal(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await settle(tester);
  }

  Finder tile(String uuid) => find.byKey(ValueKey('serviceTile-$uuid'));
  final quantityField = find.byKey(const ValueKey('serviceQuantityField'));
  final saveButton = find.byKey(const ValueKey('serviceSaleSave'));

  String total(WidgetTester tester) =>
      tester
          .widget<Text>(find.byKey(const ValueKey('serviceLineTotal')))
          .data!;

  // The alert the dialog shows for [message], closed after.
  Future<void> expectError(WidgetTester tester, String message) async {
    final alert = find.byKey(const ValueKey('serviceSaleError'));
    expect(alert, findsOneWidget);
    expect(find.descendant(of: alert, matching: find.text(message)),
        findsOneWidget);
    await tester.tap(find.descendant(of: alert, matching: find.text('Close')));
    await settle(tester);
  }

  // The dialog's fields are the item dialog's (a title above a text
  // field), so their text is the inner field's.
  String fieldText(WidgetTester tester, Finder field) =>
      tester
          .widget<EditableText>(
            find.descendant(of: field, matching: find.byType(EditableText)),
          )
          .controller
          .text;

  bool hasTitle(Finder field, String title) =>
      find.descendant(of: field, matching: find.text(title)).evaluate()
          .isNotEmpty;

  Future<void> tapSave(WidgetTester tester) async {
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await settle(tester);
  }

  // Chooses [name] in the shared price menu.
  Future<void> choosePrice(WidgetTester tester, String name) async {
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('servicePriceSelection')),
        matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
      ),
    );
    await settle(tester);
    await tester.tap(find.textContaining('$name: ').last);
    await settle(tester);
  }

  List<TempCartItem> cartLines() => sales.currentCart().getCartItems();

  group('saves (real clock)', () {
    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('picker: Consultation for 2.5 hours goes into the cart '
          'and the picker closes ($where)', (tester) async {
        await emptyCart(tester, 'pick-add-$where');
        await showServices(tester, true);
        await openPicker(tester, size);

        expect(find.byKey(const ValueKey('itemsSwitchServices')),
            findsOneWidget);
        expect(find.text('Found 5 Service(s)'), findsOneWidget);
        final price = find.textContaining(' per Hour');
        expect(price, findsOneWidget);
        expect(tester.widget<Text>(price).data, contains('5,000'));
        await tester.tap(tile(consultUuid));
        await settle(tester);

        expect(find.text('Enter Service Sales'), findsOneWidget);
        expect(hasTitle(quantityField, 'Enter Quantity (Hour)'), isTrue);
        await tester.enterText(quantityField, '2.5');
        await tester.pump();
        expect(total(tester), contains('12,500'));

        await tester.ensureVisible(saveButton);
        await tapReal(tester, saveButton);
        final lines = cartLines();
        expect(lines, hasLength(1));
        expect(lines.single.serviceUuid, consultUuid);
        expect(lines.single.quantity, 2.5);
        expect(lines.single.revenue(), 12500);
        // The picker closed after the add.
        expect(find.text('open'), findsOneWidget);
        expect(find.byType(CustomBottomPanel), findsNothing);
      });
    }

    testWidgets('picker: the switch shows Items or Services and is '
        'remembered (desktop pane and picker share it)', (tester) async {
      await showServices(tester, false);
      await openPicker(tester, narrow);
      expect(find.textContaining('Service(s)'), findsNothing);

      await tapReal(tester, find.byKey(const ValueKey('itemsSwitchServices')));
      expect(ServicesViewPrefs().itemsShowsServicesNow(), isTrue);
      expect(find.text('Found 5 Service(s)'), findsOneWidget);

      await tapReal(tester, find.byKey(const ValueKey('itemsSwitchItems')));
      expect(ServicesViewPrefs().itemsShowsServicesNow(), isFalse);
      expect(find.textContaining('Service(s)'), findsNothing);
    });

    testWidgets('desktop pane: "Services Found", and the chosen price of '
        'Car Wash goes into the cart', (tester) async {
      // Choosing a price needs Select Multiple Price During Sales.
      final choose = Authorizations().selectMultiplePriceDuringSales;
      currentUser().access.add(choose);
      addTearDown(() => currentUser().access.remove(choose));
      await emptyCart(tester, 'pane-add');
      await showServices(tester, true);
      await pumpSales(
        tester,
        const Scaffold(
          body: Row(
            children: [
              Spacer(),
              SizedBox(width: 460, child: RightBarSection()),
            ],
          ),
        ),
        size: desktop,
      );
      expect(find.text('Services Found:'), findsOneWidget);
      expect(find.text('[ 5 ]'), findsOneWidget);
      expect(tile(washUuid), findsOneWidget);

      await tester.tap(tile(washUuid));
      await settle(tester);
      expect(hasTitle(quantityField, 'Enter Quantity'), isTrue);
      expect(find.byKey(const ValueKey('servicePriceSelection')),
          findsOneWidget);
      expect(total(tester), contains('3,000'));
      await choosePrice(tester, 'Express');
      expect(total(tester), contains('4,500'));

      await tester.ensureVisible(saveButton);
      await tapReal(tester, saveButton);
      final line = cartLines().single;
      expect(line.serviceUuid, washUuid);
      expect(line.priceUuid, 'wash-express');
      expect(line.revenue(), 4500);

      // The pane follows the switch.
      await tapReal(tester, find.byKey(const ValueKey('itemsSwitchItems')));
      expect(find.text('Items Found:'), findsOneWidget);
      expect(tile(washUuid), findsNothing);
    });

    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('editing a service line keeps its uuid ($where)', (
        tester,
      ) async {
        await real(
          tester,
          () => storeCart(
            cart(
              'edit-line-$where',
              items: [
                sodaLine(1),
                serviceCartLine(
                  service: consultation(),
                  quantity: 2.5,
                  uuid: 'line-edit-$where',
                ),
              ],
            ),
          ),
        );
        await pumpSales(
          tester,
          dialogHost(
            (context) => editServiceLine(
              context: context,
              line: sales.currentCart().getCartItems().singleWhere(
                (l) => l.isServiceLine,
              ),
            ),
          ),
          size: size,
        );
        await openDialog(tester);
        expect(find.text('Enter Service Sales'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
        expect(fieldText(tester, quantityField), '2.5');
        await tester.enterText(quantityField, '3');
        await tester.pump();
        expect(total(tester), contains('15,000'));

        await tester.ensureVisible(saveButton);
        await tapReal(tester, saveButton);
        final lines = cartLines();
        expect(lines, hasLength(2));
        final edited = lines.singleWhere((l) => l.serviceUuid != null);
        expect(edited.uuid, 'line-edit-$where');
        expect(edited.quantity, 3);
        expect(find.text('Enter Service Sales'), findsNothing);
      });
    }

    testWidgets('only the current department\'s services are listed', (
      tester,
    ) async {
      await showServices(tester, true);
      await real(tester, () async {
        ShopProvider().userShops.first.manageDepartments = true;
        DepartmentProvider().departments = [
          DepartmentClass(uuid: 'dept-a', createdAt: created, shopId: 1, name: 'A'),
          DepartmentClass(uuid: 'dept-b', createdAt: created, shopId: 1, name: 'B'),
        ];
        await CurrentDepartmentFunc().createCurrentDepartment(
          TempCurrentDepartment(currentDepartmentId: 'dept-a'),
        );
      });
      addTearDown(() {
        ShopProvider().userShops.first.manageDepartments = false;
      });
      await openPicker(tester, narrow);
      expect(find.text('Found 4 Service(s)'), findsOneWidget);
      expect(tile(deptBUuid), findsNothing);
      expect(tile(consultUuid), findsOneWidget);
      await real(tester, () => CurrentDepartmentFunc().clearCurrentDepartment());
    });
  });

  group('no saves', () {
    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('no switch and no services when Services is off ($where)', (
        tester,
      ) async {
        setServicesOn(false);
        addTearDown(() => setServicesOn(true));
        await openPicker(tester, size);
        expect(find.byKey(const ValueKey('itemsSwitchServices')), findsNothing);
        expect(find.textContaining('Service(s)'), findsNothing);
        expect(tile(consultUuid), findsNothing);
      });

      testWidgets('search and the count follow the switch ($where)', (
        tester,
      ) async {
        await openPicker(tester, size, search: 'car');
        expect(find.text('Found 1 Service(s)'), findsOneWidget);
        expect(tile(washUuid), findsOneWidget);
        expect(tile(consultUuid), findsNothing);
      });

      testWidgets('an unavailable service is shown but can\'t be added '
          '($where)', (tester) async {
        final before = sales.currentCart().getCartItems().length;
        await openPicker(tester, size);
        expect(tile(closedUuid), findsOneWidget);
        expect(find.text('Unavailable'), findsOneWidget);
        await tester.tap(tile(closedUuid));
        await settle(tester);
        expect(find.text(serviceUnavailableTitle), findsOneWidget);
        expect(find.text('Enter Service Sales'), findsNothing);
        expect(sales.currentCart().getCartItems().length, before);
      });

      testWidgets('an outdated device is asked to update ($where)', (
        tester,
      ) async {
        appVersionProvider.appVersion = AppVersion(
          id: 1,
          mobileVersion: '999.0.0',
          desktopVersion: '999.0.0',
        );
        addTearDown(() => appVersionProvider.appVersion = null);
        await openPicker(tester, size);
        await tester.tap(tile(consultUuid));
        await settle(tester);
        expect(find.text(serviceUpdateTitle), findsOneWidget);
        expect(find.text(serviceUpdateMessage), findsOneWidget);
        expect(find.text('Enter Service Sales'), findsNothing);
      });

      testWidgets('the dialog: whole numbers for a fixed price, a required '
          'price for Custom, discounts and the live total ($where)', (
        tester,
      ) async {
        Future<void> open(ServiceModel Function() service) async {
          // A fresh tree: the last dialog is still open in the old one.
          await tester.pumpWidget(const SizedBox());
          await pumpSales(
            tester,
            dialogHost(
              (context) => showDialog<bool>(
                context: context,
                builder: (_) => ServiceSaleDialog(service: service()),
              ),
            ),
            size: size,
          );
          await openDialog(tester);
        }

        // Fixed price: whole numbers only, starting at 1.
        await open(carWash);
        expect(fieldText(tester, quantityField), '1');
        await tester.enterText(quantityField, '1.5');
        await tester.pump();
        await tapSave(tester);
        await expectError(tester, 'Enter a whole number of services.');
        await tester.enterText(quantityField, '0');
        await tapSave(tester);
        await expectError(tester, 'Enter a quantity greater than 0.');
        // No stock, wastage, dimensions or pack units.
        expect(find.textContaining('Stock'), findsNothing);
        expect(find.textContaining('Wastage'), findsNothing);
        expect(find.textContaining('Width'), findsNothing);
        expect(find.byKey(const ValueKey('serviceCustomPriceField')),
            findsNothing);

        // Custom: the price is required.
        await open(repair);
        final priceField = find.byKey(
          const ValueKey('serviceCustomPriceField'),
        );
        expect(hasTitle(priceField, 'Individual Price'), isTrue);
        // Custom pricing always needs a price: no Cancel Custom Price.
        expect(find.byKey(const ValueKey('serviceCustomPriceToggle')),
            findsNothing);
        await tapSave(tester);
        await expectError(tester, 'Enter the price for this sale.');
        await tester.enterText(priceField, '7000');
        await tester.pump();
        expect(total(tester), contains('7,000'));

        // Unit-based with a discount.
        await open(consultation);
        await tester.enterText(quantityField, '2');
        await tester.enterText(
          find.byKey(const ValueKey('serviceDiscountField')),
          '10',
        );
        await tester.pump();
        expect(total(tester), contains('9,000'));
        await tester.ensureVisible(
          find.byKey(const ValueKey('serviceDiscountAmount')),
        );
        await tester.tap(find.byKey(const ValueKey('serviceDiscountAmount')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const ValueKey('serviceDiscountField')),
          '500',
        );
        await tester.pump();
        expect(total(tester), contains('9,500'));
        await tester.enterText(
          find.byKey(const ValueKey('serviceDiscountField')),
          '20000',
        );
        await tapSave(tester);
        await expectError(
          tester,
          'The discount can\'t be more than the line total.',
        );
      });
    }
  });

  group('desktop search', () {
    // Last of the widget tests: typing runs the barcode check, which
    // may log.
    testWidgets('the results follow the switch: services by name', (
      tester,
    ) async {
      // Left on Services by the department test above.
      expect(ServicesViewPrefs().itemsShowsServicesNow(), isTrue);
      final controller = TextEditingController();
      await pumpSales(
        tester,
        Scaffold(
          body: SizedBox(
            width: 460,
            child: BarcodeAndSearchTextField(
              theme: ThemeProvider(),
              searchController: controller,
              priceNode: FocusNode(),
              qtyNode: FocusNode(),
              quantityController: TextEditingController(),
              priceController: TextEditingController(),
              close: () {},
            ),
          ),
        ),
        size: desktop,
      );
      await tester.enterText(find.byType(TextField).first, 'cons');
      await settle(tester);
      expect(tile(consultUuid), findsOneWidget);
      expect(tile(washUuid), findsNothing);

      await tester.enterText(find.byType(TextField).first, 'zzz');
      await settle(tester);
      expect(find.text('No Service Found'), findsOneWidget);
    });
  });

  group('cart sections', () {
    final item = sodaLine(1, uuid: 'sec-item');
    final service = serviceCartLine(
      service: consultation(),
      quantity: 1,
      uuid: 'sec-svc',
    );

    test('headings only when the cart has items and services', () {
      final mixed = cartSectionEntries([service, item]);
      expect(mixed.map((e) => e.heading ?? e.line!.uuid), [
        'Items',
        'sec-item',
        'Services',
        'sec-svc',
      ]);
      expect(cartSectionEntries([item]).any((e) => e.isHeading), isFalse);
      expect(cartSectionEntries([service]).any((e) => e.isHeading), isFalse);
      expect(cartSectionEntries(const []), isEmpty);
    });

    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('the headings render ($where)', (tester) async {
        await pumpSales(
          tester,
          Scaffold(
            body: ListView(
              children:
                  cartSectionEntries([item, service])
                      .map(
                        (e) =>
                            e.isHeading
                                ? CartSectionHeading(
                                  title: e.heading!,
                                  theme: ThemeProvider(),
                                )
                                : Text(e.line!.item.name),
                      )
                      .toList(),
            ),
          ),
          size: size,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Items'), findsOneWidget);
        expect(find.text('Services'), findsOneWidget);
        expect(find.text('Consultation'), findsOneWidget);
      });
    }
  });
}

