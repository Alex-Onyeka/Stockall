import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/components/major/drawer_widget/drawer_nav_items.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/appointment_documents.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/appointments/appointments_page.dart';
import 'package:stockall/pages/appointments/components/appointment_actions.dart';
import 'package:stockall/pages/appointments/components/appointment_days.dart';
import 'package:stockall/pages/services/sold_services/sold_services_view.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/orders_action_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Appointments Phase 3: loading by appointment date, the Appointments
// page (phone and desktop), who sees what, its actions, booking while
// the business is closed, and the ways into the page.
//
// Saves run on the real clock and come first: the page checks the
// connection when it opens, which logs, and a log on the fake clock
// hangs every later save.

const braidsUuid = 'svc-braids';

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

final now = DateTime.now();
final today = DateTime(now.year, now.month, now.day);
DateTime at(int days, int hour, [int minute = 0]) =>
    DateTime(today.year, today.month, today.day + days, hour, minute);

final tunde = ServiceStaffAssignment.subStaff(
  subStaffUuid: spareSubStaffUuid,
  staffName: 'Tunde Bello',
);
final ada = ServiceStaffAssignment.realUser(
  userId: 'staff-a',
  staffName: 'Ada',
);

TempCartItem booking(
  String uuid,
  DateTime start, {
  DateTime? end,
  ServiceStaffAssignment? staff,
  ServiceModel? service,
}) => serviceCartLine(
  service: service ?? braids(),
  quantity: 1,
  uuid: uuid,
  scheduledStart: start,
  scheduledEnd: end,
  assignedStaff: staff,
);

OrderItems orderLine(
  String uuid,
  DateTime? start, {
  DateTime? end,
  ServiceStaffAssignment? staff,
  String status = 'booked',
  double remaining = 1,
  String orderUuid = 'o',
}) => OrderItems(
  uuid: uuid,
  orderId: orderUuid,
  productName: 'Braids',
  productUuid: braidsUuid,
  createdAt: now,
  staffName: 'Ada',
  staffId: 'staff-a',
  costPrice: 0,
  customerName: null,
  customerUuid: null,
  departmentName: null,
  departmentUuid: null,
  qttyPerGroup: null,
  quantity: 1,
  revenue: 8000,
  unit: 'Service',
  useGroupQuantity: false,
  useWholeSalePrice: false,
  groupUnit: null,
  addToStock: false,
  customPriceSet: false,
  discount: null,
  discountedAmount: null,
  fixedDiscount: null,
  isProductManaged: false,
  originalCost: 8000,
  setTotalPrice: false,
  remainingQuantity: remaining,
  originalUseGroupQuantity: false,
  tempUseGroupQuantity: false,
  unitsList: null,
  unitUuid: null,
  pricesList: null,
  priceUuid: null,
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: null,
  isPercentageWastage: null,
  wastageAmount: null,
  serviceUuid: braidsUuid,
  serviceStatus: status,
  scheduledStart: start,
  scheduledEnd: end,
)..assignedStaff = staff;

Orders orderOf(
  String uuid,
  List<OrderItems> lines, {
  DateTime? createdAt,
  String staffId = 'other-staff',
  String? customer = longCustomerName,
  String? customerUuid = adaUuid,
}) => Orders(
  createdAt: createdAt ?? now,
  shopId: 1,
  uuid: uuid,
  staffId: staffId,
  staffName: 'Bisi',
  total: 8000.0 * lines.length,
  customerId: customerUuid,
  customerName: customer,
  orderItems: lines,
  updatedAt: null,
  barcode: '1001',
  vat: null,
  comment: null,
  originalCost: 8000.0 * lines.length,
  balance: 8000.0 * lines.length,
  cartName: null,
  fixedDiscount: null,
  generalDiscount: null,
  subStaffName: null,
  subStaffUuid: null,
);

List<TempProductSaleRecord> saleLines(
  List<TempCartItem> items, {
  String? receiptUuid,
  String? invoiceUuid,
}) => sales.buildSaleRecords(
  cartItems: items,
  createdAt: now,
  shopId: 1,
  staffId: 'other-staff',
  staffName: 'Bisi',
  customerUuid: bolaUuid,
  customerName: bolaName,
  departmentName: null,
  departmentUuid: null,
  receiptUuid: receiptUuid,
  invoiceUuid: invoiceUuid,
);

TempMainReceipt receiptOf(
  String uuid,
  List<TempProductSaleRecord> items, {
  double paid = 8000,
  int salesTypeIndex = 1,
  String? invoiceUuid,
}) =>
    docs.receiptOf(
        cash: paid,
        originalCost: paid,
        uuid: uuid,
        createdAt: now,
        customerName: bolaName,
        salesTypeIndex: salesTypeIndex,
        invoiceUuid: invoiceUuid,
      )
      ..shopId = 1
      ..staffId = 'other-staff'
      ..items = items;

TempInvoice invoiceOf(String uuid, List<TempProductSaleRecord> items) =>
    docs.invoiceOf(total: 8000, originalCost: 8000)
      ..uuid = uuid
      ..shopId = 1
      ..createdAt = now
      ..staffId = 'other-staff'
      ..customerName = bolaName
      ..cashAlt = 8000
      ..items = items;

// Answers each request with the next of [answers] and keeps the urls.
class _Server extends http.BaseClient {
  final List<List<Map<String, dynamic>>> answers;
  final List<Uri> asked = [];
  _Server(this.answers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    asked.add(request.url);
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(answers.removeAt(0)))),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpServiceSales();
    await storeShopOffline();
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
          auth.viewInvoices,
          auth.viewDate,
        ].contains(p),
      )
      ..addAll(permissions);
  }

  final everything = [
    auth.updateServiceStatus,
    auth.manageAppointments,
    auth.assignServiceStaff,
    auth.manageOrders,
    auth.viewInvoices,
    auth.viewDate,
  ];
  setUp(() => grant(everything));

  Finder byKey(String key) => find.byKey(ValueKey(key));
  Finder tile(String uuid) => byKey('appointment-$uuid');
  Finder dayCell(DateTime day) =>
      byKey('appointmentDay-${DateFormat('yyyy-MM-dd').format(day)}');

  Future<void> onRealClock(
    WidgetTester tester,
    Future<void> Function() body,
  ) async {
    await tester.runAsync(() async {
      await body();
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
  }

  Future<void> tapIn(
    WidgetTester tester,
    Finder finder, {
    bool real = false,
  }) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    real
        ? await onRealClock(tester, () => tester.tap(finder))
        : await tester.tap(finder);
    await settle(tester);
  }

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

  Future<CheckoutResponse?> checkout(
    WidgetTester tester,
    BuildContext context,
    TempCart c,
  ) async {
    CheckoutResponse? response;
    await onRealClock(tester, () async {
      await storeSoda();
      await storeCart(c);
      response = await sales.checkoutMain(
        context: context,
        salesCartItem: sales.currentCart(),
        shopId: 1,
        payments: const [],
      );
    });
    return response;
  }

  Orders storedOrder(String uuid) =>
      OrdersFunc().getOrders().singleWhere((o) => o.uuid == uuid);

  group('saves', () {
    testWidgets('a delivered order\'s appointment is listed once, by its '
        'receipt', (tester) async {
      final context = await host(tester);
      final placed = await checkout(
        tester,
        context,
        cart(
          'page1-0000',
          type: 3,
          items: [
            booking('one-a', at(1, 10), staff: tunde),
            booking('one-b', at(1, 12)),
          ],
        ),
      );
      final uuid = placed!.order!.uuid!;
      List<Appointment> listed() =>
          ServicesProvider()
              .appointments()
              .where(
                (a) =>
                    a.order?.uuid == uuid || a.receipt?.orderUuid == uuid,
              )
              .toList();
      expect(listed().map((a) => (a.documentLabel, a.payment)), [
        ('Order', AppointmentPayment.unpaid),
        ('Order', AppointmentPayment.unpaid),
      ]);

      // One of the two, then the other.
      for (final line in ['one-a', 'one-b']) {
        final order = storedOrder(uuid);
        OrdersActionProvider()
          ..clearAll()
          ..addItemToList(
            item:
                order.orderItems.singleWhere((l) => l.uuid == line).copyWith()
                  ..useGroupQuantity = false,
          );
        await onRealClock(
          tester,
          () => OrdersProvider().makeOrderItemDelivery(
            order: order,
            context: context,
            cashAmount: 8000,
            bankAmount: 0,
            customerAmount: 0,
          ),
        );
        expect(listed(), hasLength(2), reason: line);
        if (line == 'one-a') {
          expect(listed().map((a) => (a.documentLabel, a.payment)), [
            ('Receipt', AppointmentPayment.paid),
            ('Order', AppointmentPayment.deposit),
          ]);
          expect(listed().first.line.assignedStaffName, 'Tunde Bello');
        }
      }
      expect(listed().map((a) => a.documentLabel), ['Receipt', 'Receipt']);
    });

    testWidgets('while the business is closed an appointment can be booked, '
        'anything else on the order or a payment can\'t', (tester) async {
      final shop = ShopProvider().userShops.first;
      shop.enableBusinessSessions = true;
      addTearDown(() => shop.enableBusinessSessions = false);
      final sessions = BusinessSessionProvider();
      const types = [
        BusinessSessionRecordTypes.orders,
        BusinessSessionRecordTypes.invoices,
        BusinessSessionRecordTypes.receipts,
      ];
      for (final type in types) {
        expect(sessions.canCreateRecord(type, null), isFalse, reason: type);
      }

      final context = await host(tester);
      final placed = await checkout(
        tester,
        context,
        cart('page2-0000', type: 3, items: [booking('closed-a', at(2, 10))]),
      );
      expect(placed?.order, isNotNull);
      expect(storedOrder(placed!.order!.uuid!).orderItems.single.uuid,
          'closed-a');

      // With an item it is an ordinary order: asked to open first.
      final before = OrdersFunc().getOrders().length;
      await onRealClock(tester, () async {
        await storeCart(
          cart(
            'page3-0000',
            type: 3,
            items: [booking('closed-b', at(2, 12)), sodaLine(1)],
          ),
        );
        unawaited(
          sales.checkoutMain(
            context: context,
            salesCartItem: sales.currentCart(),
            shopId: 1,
            payments: const [],
          ),
        );
      });
      await settle(tester);
      expect(find.text('Business is Closed'), findsOneWidget);
      expect(OrdersFunc().getOrders(), hasLength(before));
      await onRealClock(tester, () async {
        Navigator.of(tester.element(find.text('Business is Closed'))).pop(
          false,
        );
      });
      await settle(tester);

      // Ticked for this shop, booking waits for the business too.
      shop.sessionControlledRecords = [
        BusinessSessionRecordTypes.serviceAppointments,
      ];
      addTearDown(() => shop.sessionControlledRecords = null);
      expect(
        sessions.canCreateRecord(
          BusinessSessionRecordTypes.serviceAppointments,
          null,
        ),
        isFalse,
      );
    });

    testWidgets('on the page: reschedule, cancel and book again, saved and '
        'shown', (tester) async {
      final context = await host(tester);
      final placed = await checkout(
        tester,
        context,
        cart(
          'page4-0000',
          type: 3,
          items: [
            booking('act-a', at(3, 10), end: at(3, 11), staff: tunde),
            booking('act-b', at(3, 14)),
          ],
          customerUuid: adaUuid,
          customerName: longCustomerName,
        ),
      );
      final uuid = placed!.order!.uuid!;
      OrderItems line() =>
          storedOrder(uuid).orderItems.singleWhere((l) => l.uuid == 'act-a');
      await onRealClock(
        tester,
        () => pumpSales(tester, const AppointmentsPage()),
      );
      await settle(tester);

      // The day's own list, so the tile is on screen.
      Future<void> showDay(DateTime day) async {
        while (dayCell(day).evaluate().isEmpty) {
          await tapIn(tester, byKey('appointments-week-next'), real: true);
        }
        await tapIn(tester, dayCell(day), real: true);
      }

      await showDay(today.add(const Duration(days: 3)));
      Future<void> menu(String item) async {
        await tapIn(tester, byKey('appointmentMenu-act-a'), real: true);
        await tapIn(tester, find.text(item).last, real: true);
      }

      // Two hours instead of one.
      await menu('Reschedule');
      expect(find.text('Save New Time'), findsOneWidget);
      expect(byKey('appointmentClear'), findsNothing);
      await tapIn(tester, byKey('appointmentLength-120'), real: true);
      await tapIn(tester, find.text('Save New Time'), real: true);
      expect(find.text('Save New Time'), findsNothing);
      expect(line().scheduledStart, at(3, 10));
      expect(line().scheduledEnd, at(3, 12));
      expect(
        find.descendant(of: tile('act-a'), matching: find.text('2 hr')),
        findsOneWidget,
      );

      // Kept, then cancelled: out of the order's total.
      await menu('Cancel Appointment');
      expect(find.textContaining('left out of the order\'s total'),
          findsOneWidget);
      await tapIn(tester, find.text('Keep It'), real: true);
      expect(line().serviceStatus, 'booked');
      await menu('Cancel Appointment');
      await tapIn(tester, find.text('Cancel It'), real: true);
      expect(line().serviceStatus, 'cancelled');
      expect(storedOrder(uuid).total, 8000);
      expect(
        find.descendant(of: tile('act-a'), matching: find.text('Cancelled')),
        findsOneWidget,
      );
      // Called off: nothing to pay or cancel, but it can be moved.
      await tapIn(tester, byKey('appointmentMenu-act-a'), real: true);
      expect(find.text('Take Payment'), findsNothing);
      expect(find.text('Cancel Appointment'), findsNothing);
      await tapIn(tester, find.text('Reschedule'), real: true);
      await tapIn(tester, find.text('Save New Time'), real: true);
      expect(line().serviceStatus, 'booked');
      expect(storedOrder(uuid).total, 16000);
      expect(tester.takeException(), isNull);
    });
  });

  group('loading by appointment date', () {
    Future<AppointmentDocuments> fetch(
      _Server server, {
      DateTime? to,
      List<String> known = const [],
    }) => fetchAppointmentDocuments(
      supabase: SupabaseClient('http://localhost', 'key', httpClient: server),
      table: 'orders',
      shopId: 1,
      from: DateTime(2026, 12, 14, 15),
      to: to,
      known: known,
      pageSize: 2,
    );

    test('asks by local day, page by page', () async {
      final server = _Server([
        [
          {'uuid': 'a'},
          {'uuid': 'b'},
        ],
        [
          {'uuid': 'c'},
        ],
      ]);
      final found = await fetch(server, to: DateTime(2026, 12, 14));
      expect(found.rows.map((r) => r['uuid']), ['a', 'b', 'c']);
      expect(found.gone, isEmpty);
      final asked = server.asked.first.queryParameters;
      expect(asked['shop_id'], 'eq.1');
      expect(
        asked['appointment_to'],
        'gte.${DateTime(2026, 12, 14).toUtc().toIso8601String()}',
      );
      expect(
        asked['appointment_from'],
        'lt.${DateTime(2026, 12, 15).toUtc().toIso8601String()}',
      );
      expect(server.asked.map((u) => u.queryParameters['offset']), ['0', '2']);
    });

    test('one on this device that didn\'t come back was moved or deleted', () async {
      final server = _Server([
        [
          {'uuid': 'a'},
        ],
        [
          {'uuid': 'moved'},
        ],
      ]);
      final found = await fetch(server, known: ['a', 'moved', 'deleted']);
      expect(
        server.asked.first.queryParameters.containsKey('appointment_from'),
        isFalse,
      );
      expect(server.asked.last.queryParameters['uuid'], contains('moved'));
      expect(found.rows.map((r) => r['uuid']), ['a', 'moved']);
      expect(found.gone, {'deleted'});
    });

    test('merging keeps the rest, and what changed here meanwhile', () {
      Orders order(String uuid, int day, {String? comment}) => orderOf(
        uuid,
        [orderLine('l-$uuid', at(1, 10))],
        createdAt: DateTime(2026, 12, day),
      )..comment = comment;
      final merged = mergeAppointmentDocuments(
        local: [
          order('mine', 3, comment: 'here'),
          order('old', 2),
          order('gone', 1),
        ],
        fetched: [
          order('old', 2, comment: 'server'),
          order('mine', 3, comment: 'server'),
          order('new', 4),
        ],
        gone: {'gone', 'mine'},
        uuidOf: (o) => o.uuid,
        createdAtOf: (o) => o.createdAt,
        changed: {'mine'},
      );
      expect(merged.all.map((o) => (o.uuid, o.comment)), [
        ('new', null),
        ('mine', 'here'),
        ('old', 'server'),
      ]);
      expect(merged.saved.map((o) => o.uuid), ['old', 'new']);
      expect(merged.removed, {'gone'});
    });

    test('which documents count as on those days', () {
      bool on(List<DateTime?> starts, DateTime from, DateTime? to) =>
          hasAppointmentInDays(
            [for (final s in starts) orderLine('x', s)],
            from: from,
            to: to,
          );
      final monday = DateTime(2026, 12, 14);
      expect(on([null], monday, monday), isFalse);
      expect(on([DateTime(2026, 12, 14)], monday, monday), isTrue);
      expect(on([DateTime(2026, 12, 14, 23, 59)], monday, monday), isTrue);
      expect(on([DateTime(2026, 12, 15)], monday, monday), isFalse);
      expect(on([DateTime(2026, 12, 15)], monday, null), isTrue);
      expect(on([DateTime(2026, 12, 13, 23)], monday, null), isFalse);
    });
  });

  // Today 9:00 Tunde (unpaid order), tomorrow 10:00 Ada (deposit), in
  // two days 11:00 no one (paid), cancelled tomorrow, and yesterday.
  void seed() {
    OrdersProvider().orders
      ..clear()
      ..addAll([
        orderOf('o-today', [
          orderLine('today', at(0, 9), end: at(0, 10, 30), staff: tunde),
        ]),
        orderOf('o-off', [
          orderLine('off', at(1, 16), staff: tunde, status: 'cancelled'),
        ], staffId: 'staff-a'),
        orderOf('o-past', [orderLine('past', at(-1, 9), staff: ada)]),
      ]);
    InvoicesProvider().invoicesMain
      ..clear()
      ..add(
        invoiceOf(
          'i-dep',
          saleLines([
            booking('deposit', at(1, 10), staff: ada),
          ], invoiceUuid: 'i-dep'),
        ),
      );
    ReceiptsProvider().receipts
      ..clear()
      ..addAll([
        receiptOf(
          'r-paid',
          saleLines([
            booking('paid', at(2, 11), service: consultation()),
          ], receiptUuid: 'r-paid'),
        ),
        // The deposit: copies the invoice's line.
        receiptOf(
          'r-dep',
          saleLines([booking('dep-copy', at(1, 10))], receiptUuid: 'r-dep'),
          paid: 3000,
          salesTypeIndex: 2,
          invoiceUuid: 'i-dep',
        ),
      ]);
  }

  test('what is listed, and who sees it', () {
    seed();
    final all = ServicesProvider().appointments();
    expect(all.map((a) => a.lineUuid), [
      'past',
      'today',
      'deposit',
      'off',
      'paid',
    ]);
    final byUuid = {for (final a in all) a.lineUuid: a};
    expect(byUuid['today']!.payment, AppointmentPayment.unpaid);
    expect(byUuid['deposit']!.payment, AppointmentPayment.deposit);
    expect(byUuid['deposit']!.amountPaid, 3000);
    expect(byUuid['paid']!.payment, AppointmentPayment.paid);

    Iterable<String?> seen(String? user, {bool canManage = false}) =>
        appointmentsVisibleTo(user, all, canManage: canManage)
            .map((a) => a.lineUuid);
    expect(seen('staff-a', canManage: true), hasLength(5));
    // Assigned to Ada, or booked by Ada.
    expect(seen('staff-a'), ['past', 'deposit', 'off']);
    expect(seen('nobody'), isEmpty);
    expect(seen(null), isEmpty);

    // Those called off aren't counted.
    final counts = appointmentCounts(all);
    expect(counts[at(0, 0)], 1);
    expect(counts[at(1, 0)], 1);
    expect(counts[at(2, 0)], 1);

    Iterable<String?> filtered({
      DateTime? from,
      DateTime? to,
      String? staffKey,
      String? statusKey,
      String? search,
    }) => filterAppointments(
      all,
      from: from,
      to: to,
      staffKey: staffKey,
      statusKey: statusKey,
      search: search,
    ).map((a) => a.lineUuid);
    expect(filtered(from: today), ['today', 'deposit', 'off', 'paid']);
    expect(filtered(to: today), ['past', 'today']);
    expect(filtered(from: at(1, 0), to: at(1, 0)), ['deposit', 'off']);
    expect(filtered(staffKey: unassignedStaffFilter), ['paid']);
    expect(filtered(statusKey: 'cancelled'), ['off']);
    expect(filtered(search: 'bolanle'), ['deposit', 'paid']);
    expect(filtered(search: 'CONSULT'), ['paid']);

    // What the cancel question says about the money.
    expect(
      cancelAppointmentText(byUuid['today']!, '₦0'),
      'It is marked Cancelled and left out of the order\'s total.',
    );
    expect(
      cancelAppointmentText(byUuid['deposit']!, '₦3,000'),
      contains('₦3,000 has been paid on this invoice'),
    );
    expect(
      cancelAppointmentText(byUuid['paid']!, '₦8,000'),
      contains('₦8,000 has been paid on this receipt'),
    );
  });

  test('calendar pages are whole weeks from Monday', () {
    expect(weekStart(DateTime(2026, 12, 13)), DateTime(2026, 12, 7));
    expect(calendarStart(DateTime(2026, 12, 13)), DateTime(2026, 11, 30));
    expect(calendarEnd(DateTime(2026, 12, 13)), DateTime(2027, 1, 3));
  });

  Future<void> openPage(
    WidgetTester tester,
    Size size, {
    bool fromMenu = false,
  }) async {
    seed();
    await pumpSales(
      tester,
      AppointmentsPage(fromMenu: fromMenu),
      size: size,
    );
    await settle(tester);
    expect(tester.takeException(), isNull);
  }

  for (final (name, size, fromMenu) in [
    ('360px', const Size(360, 800), false),
    ('400px', narrow, true),
    ('700px', const Size(700, 900), false),
    ('desktop', desktop, false),
    ('desktop from the menu', desktop, true),
  ]) {
    testWidgets('the page on $name: today first, days, filters and search', (
      tester,
    ) async {
      await openPage(tester, size, fromMenu: fromMenu);
      final hasCalendar = byKey('appointments-month-next').evaluate().isNotEmpty;
      expect(hasCalendar, name.startsWith('desktop'));
      expect(hasCalendar, isNot(byKey('appointments-week-next').evaluate().isNotEmpty));

      expect(find.text('Upcoming'), findsOneWidget);
      expect(
        find.text('Today · ${DateFormat('EEE d MMM').format(today)}'),
        findsOneWidget,
      );
      expect(tile('past'), findsNothing);
      Finder inToday(String text) =>
          find.descendant(of: tile('today'), matching: find.textContaining(text));
      expect(inToday('9:00 AM'), findsOneWidget);
      expect(inToday('1 hr 30 min'), findsOneWidget);
      expect(inToday('Braids'), findsOneWidget);
      expect(inToday(longCustomerName), findsOneWidget);
      expect(inToday('08000000000'), findsOneWidget);
      expect(inToday('Tunde Bello'), findsOneWidget);
      expect(inToday('Booked'), findsOneWidget);
      expect(inToday('Unpaid'), findsOneWidget);

      // Nothing booked three weeks on; tapping the day again goes back.
      final empty = DateTime(today.year, today.month, today.day + 21);
      while (dayCell(empty).evaluate().isEmpty) {
        await tapIn(
          tester,
          byKey('appointments-${hasCalendar ? 'month' : 'week'}-next'),
        );
      }
      await tapIn(tester, dayCell(empty));
      expect(find.text('Nothing is booked for these days.'), findsOneWidget);
      await tapIn(tester, dayCell(empty));
      expect(find.text('Upcoming'), findsOneWidget);
      await tapIn(tester, dayCell(today));
      expect(tile('today'), findsOneWidget);
      expect(tile('deposit'), findsNothing);
      await tapIn(tester, byKey('appointmentsDays'));
      expect(find.text('Upcoming'), findsOneWidget);

      Future<void> choose(String filter, String choice) async {
        await tapIn(tester, byKey('appointments$filter'));
        await tester.tap(find.text(choice).last);
        await settle(tester);
      }

      await choose('Staff', 'Unassigned');
      expect(tile('today'), findsNothing);
      expect(tile('paid'), findsOneWidget);
      expect(find.text('Staff: Unassigned'), findsOneWidget);
      await choose('Staff', 'All');
      await choose('Status', 'Cancelled');
      expect(tile('off'), findsOneWidget);
      expect(tile('today'), findsNothing);
      await choose('Status', 'All');
      await tester.enterText(find.byType(TextField).first, 'consult');
      await settle(tester);
      expect(tile('paid'), findsOneWidget);
      expect(tile('today'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'no such thing');
      await settle(tester);
      expect(
        find.text('No appointment matches this search or filter.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the menu on each kind of appointment, and the reschedule '
      'dialog at 360px', (tester) async {
    await openPage(tester, const Size(360, 800));
    Future<List<String>> menuOf(String uuid) async {
      // Each alone on its day, so its tile is on screen.
      await tapIn(tester, byKey('appointmentMenu-$uuid'));
      final items = [
        for (final label in [
          'Reschedule',
          'Take Payment',
          'Open Order',
          'Open Invoice',
          'Open Receipt',
          'Cancel Appointment',
        ])
          if (find.text(label).evaluate().isNotEmpty) label,
      ];
      await tester.tapAt(const Offset(5, 5));
      await settle(tester);
      return items;
    }

    expect(await menuOf('today'), [
      'Reschedule',
      'Take Payment',
      'Open Order',
      'Cancel Appointment',
    ]);
    expect(await menuOf('deposit'), [
      'Reschedule',
      'Take Payment',
      'Open Invoice',
      'Cancel Appointment',
    ]);

    // Cancelled from the status asks too. (Money on an invoice or
    // receipt: service_settlement_screens_test.dart.)
    await tapIn(tester, byKey('serviceStatus-today'));
    await tapIn(tester, byKey('serviceStatusChoice-cancelled'));
    expect(find.text('Cancel Appointment?'), findsOneWidget);
    expect(find.textContaining('left out of the order'), findsOneWidget);
    await tapIn(tester, find.text('Keep It'));
    expect(
      find.descendant(of: tile('today'), matching: find.text('Booked')),
      findsOneWidget,
    );

    await tapIn(tester, byKey('appointmentMenu-today'));
    await tester.tap(find.text('Reschedule'));
    await settle(tester);
    expect(find.textContaining('Now: '), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without Manage Appointments: only their own, no reschedule '
      'or cancel; without Manage Orders the order stays closed', (
    tester,
  ) async {
    grant([auth.updateServiceStatus, auth.viewInvoices]);
    await openPage(tester, narrow);
    expect(tile('today'), findsNothing);
    expect(tile('paid'), findsNothing);
    expect(tile('deposit'), findsOneWidget);
    await tapIn(tester, byKey('appointmentMenu-deposit'));
    expect(find.text('Reschedule'), findsNothing);
    expect(find.text('Cancel Appointment'), findsNothing);
    expect(find.text('Open Invoice'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await settle(tester);
    // Ada booked it, but it is on an order.
    expect(tile('off'), findsOneWidget);
    expect(byKey('appointmentMenu-off'), findsNothing);
    // No View Date: nothing before today.
    expect(
      tester.widget<IconButton>(byKey('appointments-week-back')).onPressed,
      isNull,
    );
  });

  testWidgets('the side menu has Appointments only when Services is on', (
    tester,
  ) async {
    Future<void> pumpMenu() => pumpSales(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: DrawerNavItems(
            mode: DrawerMode.desktop,
            theme: ThemeProvider(),
            notifications: const [],
            buildTile:
                ({
                  itemIndex,
                  required height,
                  required action,
                  required title,
                  icon,
                  svg,
                }) => TextButton(onPressed: action, child: Text(title)),
          ),
        ),
      ),
      size: desktop,
    );
    addTearDown(() => setServicesOn(true));
    setServicesOn(false);
    await pumpMenu();
    expect(find.text('Appointments'), findsNothing);
    setServicesOn(true);
    seed();
    await pumpMenu();
    await tapIn(tester, find.text('Appointments'));
    expect(find.byType(AppointmentsPage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (name, size, invoicesOnly) in [
    ('Sales, 360px', const Size(360, 800), false),
    ('Invoices, 360px', const Size(360, 800), true),
    ('Sales, desktop', desktop, false),
    ('Invoices, desktop', desktop, true),
  ]) {
    testWidgets('the Services view\'s button opens the page ($name)', (
      tester,
    ) async {
      seed();
      await pumpSales(
        tester,
        Scaffold(
          body: SoldServicesView(
            theme: ThemeProvider(),
            isDesktop: size == desktop,
            invoicesOnly: invoicesOnly,
          ),
        ),
        size: size,
      );
      expect(tester.takeException(), isNull);
      await tapIn(tester, byKey('openAppointments'));
      expect(find.byType(AppointmentsPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
