import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_drafts/drafts.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/cart_queue/cart_queue_mobile.dart';
import 'package:stockall/components/list_tiles/main_order_tile.dart';
import 'package:stockall/constants/order_print_and_download.dart'
    show buildOrderRollPdf;
import 'package:stockall/constants/sales_docket_print_download.dart'
    show buildDocketPdfForTesting;
import 'package:stockall/local_database/business_session/business_session_func.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/business_sessions/business_sessions_control_page.dart';
import 'package:stockall/pages/dashboard/components/dashboard_business_session_card.dart';
import 'package:stockall/pages/expenses/components/expense_staff_selector.dart';
import 'package:stockall/pages/orders/order_page/order_page_desktop.dart';
import 'package:stockall/pages/orders/order_page/order_page_mobile.dart';
import 'package:stockall/pages/report/business_sessions_report/class/session_report_logic.dart';
import 'package:stockall/pages/report/business_sessions_report/components/session_detail_page.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/class/staff_report_table_logic.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/customer_account_receipts_provider.dart';
import 'package:stockall/providers/expenses_provider.dart';
import 'package:stockall/providers/inventory_updates_provider.dart';
import 'package:stockall/providers/production_folder/materials_item_history_provider.dart';
import 'package:stockall/providers/production_folder/materials_usage_provider.dart';
import 'package:stockall/providers/production_folder/production_item_history_provider.dart';
import 'package:stockall/providers/production_folder/production_record_provider.dart';
import 'package:stockall/providers/purchase_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';
import 'package:stockall/services/printing/escpos_receipt.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Staff names on dockets, orders and Open & Close records, for a person
// with no last name. Here that is Ada, who is signed in, and Bisi, whose
// records were saved as "Bisi null".

// The text of a PDF, read with the character maps saved in it. A string
// is read with every font's map, as it doesn't say which one it uses.
String pdfText(Uint8List bytes) {
  final raw = latin1.decode(bytes);
  final streams = [
    for (final m in RegExp(r'stream\r?\n').allMatches(raw))
      if (raw.substring(m.start - 3 < 0 ? 0 : m.start - 3, m.start) != 'end')
        () {
          final end = raw.indexOf('endstream', m.end);
          try {
            return latin1.decode(zlib.decode(bytes.sublist(m.end, end)));
          } catch (_) {
            return raw.substring(m.end, end);
          }
        }(),
  ];
  final maps = [
    for (final s in streams.where((s) => s.contains('beginbfchar')))
      {
        for (final m in RegExp(
          r'<([0-9A-Fa-f]{4})> <([0-9A-Fa-f]{4})>',
        ).allMatches(s.substring(s.indexOf('beginbfchar'))))
          m[1]!.toLowerCase(): String.fromCharCode(int.parse(m[2]!, radix: 16)),
      },
  ];
  final out = StringBuffer();
  for (final map in maps) {
    for (final s in streams.where((s) => s.contains('TJ'))) {
      for (final m in RegExp(r'\[(.*?)\]\s*TJ').allMatches(s)) {
        for (final hex in RegExp('<([0-9A-Fa-f]+)>').allMatches(m[1]!)) {
          for (var i = 0; i + 4 <= hex[1]!.length; i += 4) {
            out.write(map[hex[1]!.substring(i, i + 4).toLowerCase()] ?? '?');
          }
        }
        out.write(' ');
      }
      out.writeln();
    }
  }
  return out.toString();
}

// A record as the old version wrote it. The names can't be set after the
// record is made, so this one gives the old ones when it is saved.
class _OldSession extends BusinessSession {
  _OldSession()
    : super(
        uuid: 'old-session-device',
        shopId: 1,
        openedAt: DateTime(2026, 12, 1, 8),
        closedAt: DateTime(2026, 12, 1, 20),
        status: BusinessSessionStatus.closed,
      );

  @override
  String? get openedByName => 'Bisi null';

  @override
  String? get closedByName => 'Chidi null';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpServiceSales();
    await storeShopOffline();
  });
  tearDownAll(tearDownHotelHarness);

  Map<String, dynamic> json(Map<String, dynamic> raw) =>
      jsonDecode(jsonEncode(raw)) as Map<String, dynamic>;

  // Saved to this device and read back, as after a restart.
  Future<T> reopened<T>(String name, T value) async {
    final box = await Hive.openBox<T>(name);
    await box.put('a', value);
    await box.close();
    return (await Hive.openBox<T>(name)).get('a') as T;
  }

  Future<BuildContext> host(WidgetTester tester) async {
    late BuildContext context;
    await pumpSales(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    return context;
  }

  group('dockets', () {
    Future<List<String>> docketTexts(WidgetTester tester, TempCart c) async {
      final context = await host(tester);
      final pdfs = await tester.runAsync(
        () async => [
          for (final paper in [null, ...PosPaper.values])
            await buildDocketPdfForTesting(
              context: context,
              cart: c,
              waiter: '',
              items: [sodaLine(2)],
              setTotal: true,
              paper: paper,
            ),
        ],
      );
      return [for (final pdf in pdfs!) pdfText(pdf)];
    }

    testWidgets('a new cart has "Ada", and so do its A4 and roll dockets', (
      tester,
    ) async {
      expect(currentUser().lastName, isNull);
      await host(tester);
      await real(tester, () async {
        await sales.deleteAllCarts();
        await sales.initCart();
        await sales.fetchMainCart();
      });
      expect(sales.currentCart().staffName, 'Ada');
      for (final text in await docketTexts(tester, sales.currentCart())) {
        expect(text, contains('Ada'));
        expect(text, isNot(contains('null')));
      }
    });

    testWidgets('so does a room booking\'s cart', (tester) async {
      await host(tester);
      await real(tester, () => sales.startBookingCart(bookingUuid: 'b-docket'));
      expect(sales.currentCart().staffName, 'Ada');
      await real(tester, () => sales.closeBookingCart());
    });

    testWidgets('with a last name, both are there', (tester) async {
      currentUser().lastName = 'Obi';
      addTearDown(() => currentUser().lastName = null);
      await host(tester);
      await real(tester, () async {
        await sales.deleteAllCarts();
        await sales.initCart();
        await sales.fetchMainCart();
      });
      expect(sales.currentCart().staffName, 'Ada Obi');
    });

    testWidgets('a cart or a draft saved as "Bisi null" reads Bisi', (
      tester,
    ) async {
      final old = cart('cart-old')..staffName = 'Bisi null';
      expect(
        old.toJson()['staffName'] ?? old.toJson()['staff_name'],
        'Bisi null',
      );
      expect(TempCart.fromJson(json(old.toJson())).staffName, 'Bisi');
      final draft = Drafts(
        uuid: 'draft-old',
        createdAt: created,
        updatedAt: created,
        shopId: 1,
        staffId: 'staff-b',
        staffName: null,
        subStaffUuid: null,
        subStaffName: null,
        customerUuid: null,
        customerName: null,
        departmentUuid: null,
        departmentName: null,
        cartName: null,
        comment: null,
        generalDiscount: null,
        fixedDiscount: null,
        total: 0,
        draftItems: [],
      )..staffName = 'Bisi null';
      expect(Drafts.fromJson(json(draft.toJson())).staffName, 'Bisi');
      final (savedCart, savedDraft) =
          (await tester.runAsync(
            () async => (
              await reopened('old_cart', old),
              await reopened('old_draft', draft),
            ),
          ))!;
      expect(savedCart.staffName, 'Bisi');
      expect(savedDraft.staffName, 'Bisi');
      for (final text in await docketTexts(tester, savedCart)) {
        expect(text, contains('Bisi'));
        expect(text, isNot(contains('null')));
      }
    });

    testWidgets('the New Cart button on a phone makes a cart for "Ada"', (
      tester,
    ) async {
      await real(tester, () => storeCart(cart('cart-first')));
      await tester.runAsync(
        () => pumpSales(
          tester,
          const Scaffold(body: CartQueueMobile(isFirst: true)),
          size: phone,
        ),
      );
      final add = find.byIcon(Icons.add);
      expect(add, findsWidgets);
      await real(tester, () async {
        await tester.tap(add.first);
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      final carts = sales.currentMainCart().cartQueue;
      expect(carts, hasLength(2));
      expect(carts.map((c) => c.staffName), everyElement('Ada'));
    });
  });

  group('orders saved as "Bisi null"', () {
    // As the old version saved one.
    Orders oldOrder(String uuid) {
      final order =
          docs.orderOf(
              items: [
                docs.orderLine(
                    name: 'Managed Soda',
                    quantity: 2,
                    remaining: 2,
                    originalCostPerBase: 500,
                    units: [sodaUnit.copyWith()],
                    unitUuid: sodaUnit.uuid,
                  )
                  ..productUuid = sodaUuid
                  ..staffName = 'Bisi null',
              ],
              total: 1000,
              originalCost: 1000,
            )
            ..uuid = uuid
            ..shopId = 1
            ..staffName = 'Bisi null'
            ..checkoutStaffName = 'Bisi null';
      expect(order.toJson()['staff_name'], 'Bisi null');
      return order;
    }

    Orders readOrder(String uuid) =>
        Orders.fromJson(json(oldOrder(uuid).toJson()));

    void readsBisi(Orders order) {
      expect(order.staffName, 'Bisi');
      expect(order.checkoutStaffName, 'Bisi');
      expect(order.orderItems.map((l) => l.staffName), everyElement('Bisi'));
      expect(order.orderItems, isNotEmpty);
    }

    test('they read Bisi from this device and from the server', () async {
      readsBisi(readOrder('old-json'));
      readsBisi(await reopened('old_order', oldOrder('old-hive')));
    });

    test('other names are left alone', () {
      Orders named(String? name) => oldOrder('n').copyWith(staffName: name);
      expect(named('Ada Obi').staffName, 'Ada Obi');
      expect(named('Ada Nullman').staffName, 'Ada Nullman');
      expect(named('').staffName, '');
    });

    for (final size in [phone, desktop]) {
      final on = size == phone ? 'phone' : 'desktop';
      testWidgets('$on: the order page and the list show Bisi', (tester) async {
        final uuid = 'order-page-$on';
        await real(tester, () async {
          await OrdersFunc().createOrder(oldOrder(uuid));
          // Close and open the box, so it is read from the disk.
          await OrdersFunc().orderBox.close();
          await OrdersFunc().init();
          await OrdersProvider().loadOrdersOffline(1);
        });
        final order = OrdersProvider().orders.singleWhere(
          (o) => o.uuid == uuid,
        );
        readsBisi(order);
        final response = CheckoutResponse(order: order);
        for (final page in <Widget>[
          size == phone
              ? OrderPageMobile(checkoutResponse: response)
              : OrderPageDesktop(checkoutResponse: response),
          Scaffold(
            body: ListView(
              children: [MainOrderTile(order: order, action: () {})],
            ),
          ),
        ]) {
          await pumpSales(tester, page, size: size);
          expect(find.textContaining('Bisi'), findsWidgets);
          expect(find.textContaining('null'), findsNothing);
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('every print says Bisi', (tester) async {
      final context = await host(tester);
      final shop = ShopProvider().userShops.first;
      final order = readOrder('order-print');
      // A4, and the thermal roll made from the same document.
      final doc = orderDocument(
        order: order,
        receipts: const [],
        shop: docShopFrom(docs.shopOf(), reference: '00007'),
        fmt: docs.naira,
      );
      expect(doc.info.singleWhere((f) => f.label == 'Staff').value, 'Bisi');
      final texts = [
        for (final paper in PosPaper.values)
          buildRollEscPos(doc, docs.naira, paper: paper).preview,
      ];
      for (final type in [1, 2]) {
        texts.add(
          buildOrderEscPos(
            order: order,
            records: order.orderItems,
            staffName: order.staffName!,
            shop: shop,
            context: context,
            printerType: type,
            printLogo: false,
          ).preview,
        );
        final pdf = await tester.runAsync(
          () => buildOrderRollPdf(
            order: order,
            records: order.orderItems,
            staffName: order.staffName!,
            shop: shop,
            context: context,
            printerType: type,
          ),
        );
        texts.add(pdfText(pdf!));
      }
      for (final text in texts) {
        expect(text, contains('Bisi'));
        expect(text, isNot(contains('null')));
      }
    });
  });

  group('Open & Close records', () {
    late final sessions = BusinessSessionProvider();
    tearDown(() => sessions.clearSessions());

    BusinessSession saved({bool closed = true}) => BusinessSession.fromJson({
      'uuid': 'old-session-$closed',
      'shop_id': 1,
      'opened_at': DateTime(2026, 12, 1, 8).toIso8601String(),
      'opened_by_user_id': 'staff-b',
      'opened_by_name': 'Bisi null',
      if (closed) 'closed_at': DateTime(2026, 12, 1, 20).toIso8601String(),
      if (closed) 'closed_by_user_id': 'staff-b',
      if (closed) 'closed_by_name': 'Chidi null',
      'status':
          closed ? BusinessSessionStatus.closed : BusinessSessionStatus.open,
    });

    testWidgets('opening and closing saves "Ada"', (tester) async {
      await host(tester);
      final opened = await real(tester, () => sessions.openSession(shopId: 1));
      expect(opened!.openedByName, 'Ada');
      final closed = await real(
        tester,
        () => sessions.closeSession(
          session: opened,
          allowAutoImmediateOpen: false,
        ),
      );
      expect(closed!.openedByName, 'Ada');
      expect(closed.closedByName, 'Ada');
      expect(closed.toJson()['closed_by_name'], 'Ada');
      final stored = BusinessSessionFunc()
          .getSessions(1)
          .singleWhere((s) => s.uuid == opened.uuid);
      expect(stored.closedByName, 'Ada');
    });

    testWidgets('the scheduled names are kept, and no name reads Staff', (
      tester,
    ) async {
      await host(tester);
      final opened = await real(
        tester,
        () => sessions.openSession(
          shopId: 1,
          actorNameOverride: 'Auto (Scheduled)',
        ),
      );
      expect(opened!.openedByName, 'Auto (Scheduled)');
      // A name with nothing in it falls back to the page's "Staff".
      final nameless = BusinessSession.fromJson({
        ...saved().toJson(),
        'opened_by_name': 'null',
      });
      expect(nameless.openedByName, isNull);
    });

    test('saved ones read right from the server and this device', () async {
      expect(saved().openedByName, 'Bisi');
      expect(saved().closedByName, 'Chidi');

      final box = await Hive.openBox<BusinessSession>('old_session');
      await box.put('a', _OldSession());
      final path = box.path!;
      await box.close();
      expect(
        latin1.decode(await File(path).readAsBytes()),
        allOf(contains('Bisi null'), contains('Chidi null')),
      );
      final read =
          (await Hive.openBox<BusinessSession>('old_session')).get('a')!;
      expect(read.openedByName, 'Bisi');
      expect(read.closedByName, 'Chidi');
    });

    for (final size in [phone, desktop]) {
      final on = size == phone ? 'phone' : 'desktop';

      testWidgets('$on: the dashboard, the Open & Close page and the report '
          'show the names', (tester) async {
        final shop = ShopProvider().userShops.first;
        final before = shop.enableBusinessSessions;
        shop.enableBusinessSessions = true;
        addTearDown(() => shop.enableBusinessSessions = before);

        Future<void> shows(Widget page, List<String> names) async {
          await pumpSales(
            tester,
            MultiProvider(
              // Those the session report reads besides the usual ones.
              providers: [
                ChangeNotifierProvider<BookingRecordsProvider>.value(
                  value: BookingRecordsProvider(),
                ),
                ChangeNotifierProvider<BusinessSessionProvider>.value(
                  value: sessions,
                ),
                ChangeNotifierProvider<CustomerAccountReceiptsProvider>.value(
                  value: CustomerAccountReceiptsProvider(),
                ),
                ChangeNotifierProvider<ExpensesProvider>.value(
                  value: ExpensesProvider(),
                ),
                ChangeNotifierProvider<InventoryUpdatesProvider>.value(
                  value: InventoryUpdatesProvider(),
                ),
                ChangeNotifierProvider<MaterialsItemHistoryProvider>.value(
                  value: MaterialsItemHistoryProvider(),
                ),
                ChangeNotifierProvider<MaterialsUsageProvider>.value(
                  value: MaterialsUsageProvider(),
                ),
                ChangeNotifierProvider<ProductionItemHistoryProvider>.value(
                  value: ProductionItemHistoryProvider(),
                ),
                ChangeNotifierProvider<ProductionRecordsProvider>.value(
                  value: ProductionRecordsProvider(),
                ),
                ChangeNotifierProvider<PurchaseProvider>.value(
                  value: PurchaseProvider(),
                ),
              ],
              child: page,
            ),
            size: size,
          );
          for (final name in names) {
            expect(find.textContaining(name), findsWidgets, reason: '$page');
          }
          expect(find.textContaining('null'), findsNothing, reason: '$page');
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        }

        Future<void> load(BusinessSession session) => real(tester, () async {
          sessions.clearSessions();
          await BusinessSessionFunc().sessionBox.clear();
          await BusinessSessionFunc().upsertSession(session);
          await sessions.loadSessions(1);
        });

        await load(saved(closed: false));
        await shows(const Scaffold(body: DashboardBusinessSessionCard()), [
          'Bisi',
        ]);
        await shows(const BusinessSessionsControlPage(), ['Bisi']);
        await load(saved());
        await shows(const BusinessSessionsControlPage(), ['Chidi']);
        await shows(
          SessionDetailReportPage(
            session: sessions.lastClosedSessionForDepartment(null)!,
          ),
          ['Bisi', 'Chidi'],
        );
      });
    }

    test('the report\'s table and export use the same names', () {
      final row =
          SessionReportBuilder.buildRows(
            sessions: [saved()],
            manageDepartments: false,
            perDepartmentSessions: false,
            receipts: const [],
            invoices: const [],
            orders: const [],
            expenses: const [],
            purchases: const [],
            bookings: const [],
            productions: const [],
            usages: const [],
            drafts: const [],
            customerReceipts: const [],
            inventoryUpdates: const [],
            materialHistories: const [],
            productionHistories: const [],
          ).single;
      expect(row.openedByLabel, 'Bisi');
      expect(row.closedByLabel, 'Chidi');
    });
  });

  group('the rest of the app', () {
    TempUserClass person(String name, [String? last]) => TempUserClass(
      userId: 'p-$name',
      password: '',
      name: name,
      lastName: last,
      email: '',
      role: 'Staff',
      departmentUuids: const [],
      access: const [],
    );

    test('the Staff Report names people the same way', () {
      expect(StaffReportRow.nameOf(person('Bisi')), 'Bisi');
      expect(StaffReportRow.nameOf(person('Bisi', ' Ade ')), 'Bisi Ade');
      expect(StaffReportRow.nameOf(person(' ')), 'Not Set');
    });

    test('a service with nobody picked goes to "Ada"', () {
      expect(ServicesProvider().resolveStaffAssignment()!.staffName, 'Ada');
    });

    testWidgets('the expense staff picker shows "Bisi"', (tester) async {
      await pumpSales(
        tester,
        Scaffold(
          body: ExpenseStaffSelector(
            theme: ThemeProvider(),
            staffList: [person('Bisi'), person('Chidi', 'Eze')],
            selectedStaff: person('Bisi'),
            onSelected: (_) {},
          ),
        ),
      );
      expect(find.text('Bisi'), findsWidgets);
      expect(find.textContaining('null'), findsNothing);
    });

    // Every name in lib goes through serviceStaffFullName. This covers
    // the places with no test of their own, and any added later.
    test('nothing in lib joins a name and a last name by hand', () {
      final byHand = RegExp(
        r'name\}\s*\$\{[^}]*lastName|name\s*\+\s*.{0,8}lastName',
        caseSensitive: false,
      );
      expect(byHand.hasMatch(r"'${a.name} ${a.lastName}'"), isTrue);
      expect(byHand.hasMatch(r"'${a.name}${a.lastName != null}'"), isTrue);
      final found = <String>[];
      for (final file in Directory('lib').listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        final code = file
            .readAsLinesSync()
            .where((l) => !l.trimLeft().startsWith('//'))
            .join('\n');
        if (byHand.hasMatch(code)) found.add(file.path);
      }
      expect(found, isEmpty);
    });
  });
}
