import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/orders/order_page/components/order_item_list_tile_order_page.dart';
import 'package:stockall/pages/services/components/service_line_info.dart';
import 'package:stockall/pages/services/components/service_staff_picker.dart';
import 'package:stockall/pages/services/sell_service/service_sale_dialog.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/providers/orders_action_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Appointments Phase 2, selling: the sale dialog's time and staff, the
// staff picker, clashes, the plan rule for orders that hold only
// appointments, order line statuses (and what cancelling does to the
// order), and changing staff after the sale.
//
// Saves run on the real clock and come first (see
// service_sales_dialog_test.dart).

const braidsUuid = 'svc-braids';

// ₦8,000, fixed price, uses scheduling.
ServiceModel braids({bool scheduling = true}) => ServiceModel(
  uuid: braidsUuid,
  shopId: 1,
  name: 'Braids',
  price: 8000,
  pricingMethod: ServicePricingMethod.fixed.value,
  enableScheduling: scheduling,
  createdAt: created,
  updatedAt: created,
);

final tomorrow = DateTime.now().add(const Duration(days: 1));
final tenAm = DateTime(tomorrow.year, tomorrow.month, tomorrow.day, 10);

final tunde = ServiceStaffAssignment.subStaff(
  subStaffUuid: spareSubStaffUuid,
  staffName: 'Tunde Bello',
);

TempCartItem appointment({
  String? uuid,
  DateTime? start,
  DateTime? end,
  ServiceStaffAssignment? staff,
  ServiceModel? service,
}) => serviceCartLine(
  service: service ?? braids(),
  quantity: 1,
  uuid: uuid,
  scheduledStart: start ?? tenAm,
  scheduledEnd: end,
  assignedStaff: staff,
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
        (p) => [
          ...servicesPermissions(),
          auth.manageOrders,
        ].contains(p),
      )
      ..addAll(permissions);
  }

  final everything = [
    auth.updateServiceStatus,
    auth.manageAppointments,
    auth.assignServiceStaff,
    auth.manageOrders,
  ];

  setUp(() => grant(everything));
  tearDown(() => SubscriptionProvider().subscription = null);

  void setPlan(int plan) =>
      SubscriptionProvider().subscription = SubscriptionClass(
        plan: plan,
        oldPlan: plan,
        email: '',
      );

  Future<BuildContext> host(WidgetTester tester, {Size size = narrow}) async {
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
      size: size,
    );
    return context;
  }

  Future<T?> quiet<T>(WidgetTester tester, Future<T> Function() body) async {
    final result = await tester.runAsync(body);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    return result;
  }

  Future<CheckoutResponse?> checkout(
    WidgetTester tester,
    BuildContext context,
    TempCart c,
  ) => quiet<CheckoutResponse?>(tester, () async {
    await storeSoda();
    await storeCart(c);
    return sales.checkoutMain(
      context: context,
      salesCartItem: sales.currentCart(),
      shopId: 1,
      payments: const [],
    );
  });

  Orders storedOrder(String uuid) =>
      OrdersFunc().getOrders().singleWhere((o) => o.uuid == uuid);

  Finder byKey(String key) => find.byKey(ValueKey(key));

  Future<void> tapIn(
    WidgetTester tester,
    Finder finder, {
    bool onRealClock = false,
  }) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    if (onRealClock) {
      await tester.runAsync(() async {
        await tester.tap(finder);
        await Future<void>.delayed(const Duration(milliseconds: 600));
      });
    } else {
      await tester.tap(finder);
    }
    await settle(tester);
  }

  Future<void> openDialog(
    WidgetTester tester, {
    ServiceModel? service,
    TempCartItem? line,
    Size size = narrow,
  }) async {
    final context = await host(tester, size: size);
    showDialog<bool>(
      context: context,
      builder:
          (_) => ServiceSaleDialog(
            service: service ?? (line == null ? braids() : findService(line.serviceUuid)),
            editLine: line,
          ),
    );
    await settle(tester);
  }

  // Picks today and the time the picker opens on. Choosing a day looks
  // for other devices' bookings, which logs, so it runs on the real
  // clock.
  Future<void> chooseDateAndTime(WidgetTester tester) async {
    await tapIn(tester, byKey('appointmentDate'), onRealClock: true);
    await tapIn(tester, find.text('Select'), onRealClock: true);
    await tapIn(tester, byKey('appointmentTime'));
    await tester.tap(find.text('Select'));
    await settle(tester);
  }

  group('saves', () {
    testWidgets('booking a service: date, time, length and staff; asks for '
        'a customer and can go on without one', (tester) async {
      await quiet(tester, () => storeCart(cart('sell-1')));
      setPlan(5);
      await openDialog(tester);
      expect(find.text('Unassigned'), findsOneWidget);
      await chooseDateAndTime(tester);
      await tapIn(tester, byKey('appointmentLength-90'));
      await tapIn(tester, byKey('serviceStaffField'));
      await tapIn(tester, byKey('serviceStaff-$spareSubStaffUuid'));
      expect(find.text('Tunde Bello'), findsOneWidget);
      expect(byKey('appointmentOrderHint'), findsOneWidget);

      await tapIn(tester, byKey('serviceSaleSave'), onRealClock: true);
      expect(byKey('appointmentCustomerPrompt'), findsOneWidget);
      await tapIn(tester, find.text('Continue Without'), onRealClock: true);
      expect(find.byType(ServiceSaleDialog), findsNothing);

      final line = sales.currentCart().cartItems.single;
      expect(line.isAppointment, isTrue);
      expect(
        line.scheduledEnd!.difference(line.scheduledStart!),
        const Duration(minutes: 90),
      );
      expect(line.assignedStaffId, spareSubStaffUuid);
      expect(line.assignedStaffName, 'Tunde Bello');
    });

    testWidgets('a walk-in with no one chosen stays unassigned, and asks for '
        'no customer', (tester) async {
      await quiet(tester, () => storeCart(cart('sell-2')));
      setPlan(5);
      await openDialog(tester);
      await tapIn(tester, byKey('serviceSaleSave'), onRealClock: true);
      expect(byKey('appointmentCustomerPrompt'), findsNothing);
      final line = sales.currentCart().cartItems.single;
      expect(line.isAppointment, isFalse);
      expect(line.assignedStaff, isNull);
    });

    testWidgets('editing a line keeps its time and staff; Clear and '
        'Unassigned take them off', (tester) async {
      await quiet(
        tester,
        () => storeCart(
          cart(
            'sell-3',
            items: [
              appointment(
                uuid: 'line-3',
                end: tenAm.add(const Duration(hours: 1)),
                staff: tunde,
              ),
            ],
          ),
        ),
      );
      TempCartItem line() => sales.currentCart().cartItems.single;
      await openDialog(tester, line: line());
      await tapIn(tester, byKey('serviceQuantityPlus'));
      await tapIn(tester, byKey('serviceSaleSave'), onRealClock: true);
      expect(line().quantity, 2);
      expect(line().scheduledStart, tenAm);
      expect(line().scheduledEnd, tenAm.add(const Duration(hours: 1)));
      expect(line().assignedStaffId, spareSubStaffUuid);

      await openDialog(tester, line: line());
      await tapIn(tester, byKey('appointmentClear'));
      await tapIn(tester, byKey('serviceStaffField'));
      await tapIn(tester, byKey('serviceStaff-none'));
      await tapIn(tester, byKey('serviceSaleSave'), onRealClock: true);
      expect(line().isAppointment, isFalse);
      expect(line().scheduledEnd, isNull);
      expect(line().assignedStaff, isNull);
    });

    testWidgets('plans: without the Orders plan, an order may hold only '
        'appointments', (tester) async {
      final context = await host(tester);
      setPlan(1); // Services, no Orders.
      final booked = await checkout(
        tester,
        context,
        cart('plan1-0000', type: 3, items: [appointment()]),
      );
      expect(booked?.order, isNotNull);

      for (final items in [
        [appointment(), sodaLine(1)],
        [appointment(), serviceCartLine(service: braids(), quantity: 1)],
      ]) {
        final mixed = await checkout(
          tester,
          context,
          cart('plan2-${items.last.uuid}', type: 3, items: items),
        );
        expect(mixed, isNull);
      }
      expect(
        OrdersFunc().getOrders().where(
          (o) => o.uuid!.startsWith('plan2'),
        ),
        isEmpty,
      );

      // With the Orders plan it saves.
      setPlan(3);
      final allowed = await checkout(
        tester,
        context,
        cart('plan3-0000', type: 3, items: [appointment(), sodaLine(1)]),
      );
      expect(allowed?.order, isNotNull);

      // An order that already held an item is edited as before.
      setPlan(1);
      final saved = storedOrder(allowed!.order!.uuid!);
      final lines = OrdersProvider().convertOrderToCartItems(
        order: saved,
        saleRecords: saved.orderItems,
        context: context,
      );
      final edited = await checkout(
        tester,
        context,
        cart('plan4-0000', type: 3, items: lines)
          ..orderUuidEdit = saved.uuid
          ..isReceiptEdit = true
          ..createdDate = saved.createdAt,
      );
      expect(edited?.order, isNotNull);
    });

    testWidgets('an order line: every status, cancelling takes it out of the '
        'order, booking again brings it back', (tester) async {
      final context = await host(tester);
      final placed = await checkout(
        tester,
        context,
        cart(
          'stat1-0000',
          type: 3,
          items: [
            appointment(uuid: 'st-a', staff: tunde),
            sodaLine(2, uuid: 'st-soda'),
          ],
        ),
      );
      final uuid = placed!.order!.uuid!;
      OrderItems line() =>
          storedOrder(uuid).orderItems.singleWhere((l) => l.uuid == 'st-a');
      expect(line().serviceStatus, 'booked');
      expect(storedOrder(uuid).total, 9000);

      Future<ServiceStatusChange> set(String key) async =>
          (await quiet(
            tester,
            () => ServicesProvider().setServiceLineStatus(
              orderUuid: uuid,
              lineUuid: 'st-a',
              statusKey: key,
            ),
          ))!;

      // Braids lists no statuses of its own: these are always allowed.
      for (final key in ['in_progress', 'completed', 'booked']) {
        expect((await set(key)).error, isNull, reason: key);
        expect(line().serviceStatus, key);
        expect(storedOrder(uuid).total, 9000);
      }
      expect((await set('delivered')).saved, isFalse);

      for (final key in ['cancelled', 'no_show']) {
        final change = await set(key);
        expect(change.saved, isTrue);
        expect(change.log!.tableName, 'orders');
        expect(change.log!.message, contains('Braids'));
        final order = storedOrder(uuid);
        expect(order.total, 1000, reason: key);
        expect(order.originalCost, 1000);
        expect(order.balance, 1000);
        expect(order.isCancelled, isFalse);
        expect(line().outstandingQuantity, 0);
        expect(line().remainingQuantity, 1);
        final actions = OrdersActionProvider()..clearAll();
        actions.addAllItemsToList(items: order.orderItems);
        expect(actions.orderListItems.map((l) => l.uuid), ['st-soda']);
        // Added to a delivery another way, it is refused.
        actions.addItemToList(item: line().copyWith());
        expect(
          OrdersProvider().areOrderDeliveryQuantitiesValid(order),
          isFalse,
        );
        actions.clearAll();
      }

      // Cancelling, or undoing it, needs Manage Appointments.
      await set('cancelled');
      grant([auth.updateServiceStatus]);
      expect((await set('booked')).error, contains('Manage Appointments'));
      grant(everything);

      // Moving it books it again, and the money comes back.
      final moved = await quiet(
        tester,
        () => ServicesProvider().rescheduleAppointment(
          orderUuid: uuid,
          lineUuid: 'st-a',
          start: tenAm.add(const Duration(days: 1)),
        ),
      );
      expect(moved!.saved, isTrue);
      expect(moved.log!.message, contains('Appointment Rescheduled: Braids'));
      expect(line().serviceStatus, 'booked');
      expect(line().scheduledStart, tenAm.add(const Duration(days: 1)));
      expect(line().assignedStaffId, spareSubStaffUuid);
      expect(storedOrder(uuid).total, 9000);
      expect(storedOrder(uuid).originalCost, 9000);

      // An edit keeps a cancelled line out of the total.
      await set('cancelled');
      final saved = storedOrder(uuid);
      final lines = OrdersProvider().convertOrderToCartItems(
        order: saved,
        saleRecords: saved.orderItems,
        context: context,
      );
      await checkout(
        tester,
        context,
        cart('stat1-edit', type: 3, items: lines)
          ..orderUuidEdit = uuid
          ..isReceiptEdit = true
          ..createdDate = saved.createdAt,
      );
      expect(line().serviceStatus, 'cancelled');
      expect(storedOrder(uuid).total, 1000);
    });

    testWidgets('with every line cancelled the order reads Cancelled, and '
        'one booked again restores its money', (tester) async {
      final context = await host(tester);
      final placed = await checkout(
        tester,
        context,
        cart('stat2-0000', type: 3, items: [appointment(uuid: 'only-a')]),
      );
      final uuid = placed!.order!.uuid!;
      Future<void> set(String key) async => quiet(
        tester,
        () => ServicesProvider().setServiceLineStatus(
          orderUuid: uuid,
          lineUuid: 'only-a',
          statusKey: key,
        ),
      );
      await set('cancelled');
      expect(storedOrder(uuid).isCancelled, isTrue);
      expect(storedOrder(uuid).total, 0);
      await set('booked');
      expect(storedOrder(uuid).isCancelled, isFalse);
      expect(storedOrder(uuid).total, 8000);
    });

    testWidgets('staff after the sale: saved and logged; refused without the '
        'permission, once delivered, and on an invoice payment', (
      tester,
    ) async {
      final context = await host(tester);
      final placed = await checkout(
        tester,
        context,
        cart('staff1-0000', type: 3, items: [appointment(uuid: 'sf-a')]),
      );
      final uuid = placed!.order!.uuid!;
      Future<ServiceStatusChange> assign(
        ServiceStaffAssignment? staff, {
        String? order,
        String? receipt,
        String line = 'sf-a',
      }) async =>
          (await quiet(
            tester,
            () => ServicesProvider().setServiceLineStaff(
              orderUuid: order,
              receiptUuid: receipt,
              lineUuid: line,
              staff: staff,
            ),
          ))!;
      final change = await assign(tunde, order: uuid);
      expect(change.saved, isTrue);
      expect(
        change.log!.message,
        startsWith('Service Staff Changed: Braids, Unassigned → Tunde Bello'),
      );
      expect(
        storedOrder(uuid).orderItems.single.assignedStaffId,
        spareSubStaffUuid,
      );
      grant([auth.updateServiceStatus]);
      expect((await assign(null, order: uuid)).saved, isFalse);
      grant(everything);

      // The app always has a cart; delivery reads its bank.
      await quiet(tester, () => storeCart(cart('empty-1')));
      OrdersActionProvider()
        ..clearAll()
        ..addAllItemsToList(items: storedOrder(uuid).orderItems);
      await quiet(
        tester,
        () => OrdersProvider().makeOrderItemDelivery(
          order: storedOrder(uuid),
          context: context,
          cashAmount: 8000,
          bankAmount: 0,
          customerAmount: 0,
        ),
      );
      expect(
        (await assign(null, order: uuid)).error,
        contains('Change it on its receipt'),
      );
      final receipt = MainReceiptFunc().getReceipts().singleWhere(
        (r) => r.orderUuid == uuid,
      );
      final sold = receipt.getItems().single;
      expect(sold.assignedStaffId, spareSubStaffUuid);
      final removed = await assign(
        null,
        receipt: receipt.uuid,
        line: sold.uuid!,
      );
      expect(removed.saved, isTrue);
      expect(
        MainReceiptFunc()
            .getSingleReceipt(uuid: receipt.uuid!)!
            .getItems()
            .single
            .assignedStaff,
        isNull,
      );

      final payment =
          receipt.copyWith(
              uuid: 'pay-1',
              items: [sold.copy(uuid: 'pay-line')],
            )
            ..orderUuid = null
            ..invoiceUuid = 'inv-1'
            ..salesTypeIndex = 2;
      await quiet(tester, () => MainReceiptFunc().createReceipt(payment));
      expect(
        (await assign(tunde, receipt: 'pay-1', line: 'pay-line')).error,
        'Change the staff on the invoice.',
      );
    });
  });

  test('clashes: same person, overlapping; no length counts as an hour; '
      'back to back is fine', () {
    DateTime at(int hour, [int minute = 0]) =>
        DateTime(tenAm.year, tenAm.month, tenAm.day, hour, minute);
    final ten = appointment(staff: tunde);
    bool clashes(TempCartItem other) => appointmentsClash(ten, other);
    expect(clashes(appointment(start: at(10, 30), staff: tunde)), isTrue);
    expect(clashes(appointment(start: at(11), staff: tunde)), isFalse);
    expect(clashes(appointment(start: at(9, 30), staff: tunde)), isTrue);
    expect(
      clashes(appointment(start: at(9, 30), end: at(10), staff: tunde)),
      isFalse,
    );
    expect(
      clashes(appointment(start: at(8), end: at(12), staff: tunde)),
      isTrue,
    );
    expect(clashes(appointment()), isFalse);
    expect(
      clashes(
        appointment(
          // The same id, but a login user.
          staff: ServiceStaffAssignment.realUser(userId: spareSubStaffUuid),
        ),
      ),
      isFalse,
    );
    expect(
      clashes(serviceCartLine(service: braids(), quantity: 1)),
      isFalse,
    );
  });

  test('a walk-in keeps its own statuses; an appointment always has five '
      'more', () {
    expect(serviceStatusChoices(consultUuid)!.map((s) => s.key), [
      'pending',
      'completed',
    ]);
    expect(
      serviceStatusChoices(consultUuid, isAppointment: true)!.map(
        (s) => s.key,
      ),
      [
        'booked',
        'pending',
        'in_progress',
        'completed',
        'cancelled',
        'no_show',
      ],
    );
    // A deleted service: only appointments can still be changed.
    expect(serviceStatusChoices('svc-gone'), isNull);
    expect(
      serviceStatusChoices('svc-gone', isAppointment: true),
      hasLength(5),
    );
  });

  for (final (name, size) in [
    ('mobile', narrow),
    ('360px', const Size(360, 740)),
    ('desktop', desktop),
  ]) {
    group('on $name', () {
      testWidgets('no appointment fields when scheduling is off; staff '
          'always, with the permission', (tester) async {
        await openDialog(tester, service: carWash(), size: size);
        expect(byKey('appointmentDate'), findsNothing);
        expect(byKey('serviceStaffField'), findsOneWidget);
        expect(tester.takeException(), isNull);

        grant(const []);
        await openDialog(tester, service: carWash(), size: size);
        expect(byKey('serviceStaffField'), findsNothing);
      });

      testWidgets('the fields fit, a half-set time is stopped, and notes '
          'warn about a past time and a clash', (tester) async {
        final clashing = appointment(uuid: 'in-cart', staff: tunde);
        await quiet(
          tester,
          () => storeCart(cart('notes-$name', items: [clashing])),
        );
        await openDialog(tester, size: size);
        await tapIn(tester, byKey('appointmentDate'));
        await tester.tap(find.text('Select'));
        await settle(tester);
        expect(tester.takeException(), isNull);
        await tapIn(tester, byKey('serviceSaleSave'));
        expect(find.text('Appointment Not Complete'), findsOneWidget);

        // Another line at the cart line's time.
        await openDialog(
          tester,
          line: appointment(uuid: 'new', staff: tunde),
          size: size,
        );
        expect(byKey('appointmentClashNote'), findsOneWidget);
        expect(
          find.textContaining('Tunde Bello already has Braids'),
          findsOneWidget,
        );
        expect(byKey('appointmentPastNote'), findsNothing);
        expect(byKey('appointmentOrderHint'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await openDialog(
          tester,
          line: appointment(uuid: 'past', start: DateTime(2026, 1, 5, 9)),
          size: size,
        );
        expect(byKey('appointmentPastNote'), findsOneWidget);
      });

      testWidgets('the staff picker lists sub-staff and login users', (
        tester,
      ) async {
        final context = await host(tester, size: size);
        ({ServiceStaffAssignment? staff})? picked;
        showServiceStaffPicker(
          context: context,
          current: tunde,
        ).then((value) => picked = value);
        await settle(tester);
        expect(find.text('Unassigned'), findsOneWidget);
        expect(find.text('Sub-Staff'), findsOneWidget);
        expect(find.text('Tunde Bello'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.enterText(byKey('serviceStaffSearch'), 'tun');
        await settle(tester);
        expect(find.text('Unassigned'), findsNothing);
        await tapIn(tester, byKey('serviceStaff-$spareSubStaffUuid'));
        expect(picked?.staff?.effectiveId, spareSubStaffUuid);
        expect(picked?.staff?.isSubStaff, isTrue);
      });

      testWidgets('the cart line and the order line say when and who', (
        tester,
      ) async {
        final text = '${appointmentTimeText(tenAm)} · Tunde Bello';
        final order = OrderItems.fromJson({
            'uuid': 'tile-line',
            'order_id': 'order-1',
            'created_at': DateTime.utc(2026).toIso8601String(),
            'product_name': 'Braids',
            'product_uuid': braidsUuid,
            'staff_name': 'Ada',
            'staff_uuid': 'staff-a',
            'quantity': 1,
            'remaining_quantity': 1,
            'revenue': 8000,
            'custom_price_set': false,
            'is_product_managed': false,
            'set_total_price': false,
            'service_uuid': braidsUuid,
          })
          ..serviceStatus = 'booked'
          ..setServiceDetailsFrom(appointment(staff: tunde));
        await pumpSales(
          tester,
          Scaffold(
            body: Builder(
              builder:
                  (context) => ListView(
                    children: [
                      CartItemMain(
                        theme: ThemeProvider(),
                        cartItem: appointment(staff: tunde),
                      ),
                      OrderItemListTileOrderPage(
                        theme: ThemeProvider(),
                        record: order,
                        orderUuid: 'order-1',
                      ),
                    ],
                  ),
            ),
          ),
          size: size,
        );
        expect(find.textContaining(text, findRichText: true), findsWidgets);
        expect(find.byType(ServiceLineInfo), findsOneWidget);
        expect(find.text('Booked'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('the order hint: only on a sale\'s cart the user can make an '
      'order, never a booking\'s', (tester) async {
    Future<void> expectHint(Matcher matcher) async {
      await openDialog(tester, line: appointment(uuid: 'hint'));
      expect(byKey('appointmentOrderHint'), matcher);
    }

    await quiet(tester, () => storeCart(cart('hints')));
    final current = sales.currentCart();
    await expectHint(findsOneWidget);
    current.cartItemTypeIndex = 2;
    await expectHint(findsNothing);
    current.cartItemTypeIndex = 3;
    await expectHint(findsNothing);
    current
      ..cartItemTypeIndex = 1
      ..bookingUuid = 'booking-1';
    await expectHint(findsNothing);
    current.bookingUuid = null;
    grant([auth.assignServiceStaff]);
    await expectHint(findsNothing);
  });
}
