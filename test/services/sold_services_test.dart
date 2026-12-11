import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/classes/temp_current_department/temp_current_department.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/department_current/current_department_func.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/services_view_prefs/services_view_prefs.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_mobile.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart'
    show ReceiptPageMobile;
import 'package:stockall/pages/sales/total_sales/platforms/total_sales_desktop.dart'
    show TotalSalesDesktop;
import 'package:stockall/pages/sales/total_sales/platforms/total_sales_mobile.dart'
    show TotalSalesMobile;
import 'package:stockall/pages/services/sold_services/sold_service_tile.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 4: the Sales page's Receipts/Services switch and Services
// view. One tile per sold service line from sale receipts (a booking's
// cart and an order's delivery included) and invoices (unpaid ones
// included); never from invoice payment receipts or void lines. It
// follows the Sales page's date and department, filters by status and
// searches by service or customer. Its total is shown only there: a
// mixed receipt is counted once in the Sales page and dashboard
// totals.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dashDay = DateTime(2026, 3, 3, 12);
  final deptDay = DateTime(2026, 4, 4, 12);
  final openDay = DateTime(2026, 6, 6, 12);

  // [soda] Soda and [hours] of Consultation (from Pending).
  List<TempProductSaleRecord> lines(
    String prefix, {
    double soda = 2,
    double hours = 2,
    DateTime? at,
    String? receiptUuid,
    String? invoiceUuid,
  }) => sales.buildSaleRecords(
    cartItems: [
      if (soda > 0) sodaLine(soda, uuid: '$prefix-soda'),
      serviceCartLine(
        service: consultation(),
        quantity: hours,
        uuid: '$prefix-svc',
      ),
    ],
    createdAt: at ?? dashDay,
    shopId: 1,
    staffId: 'staff-a',
    staffName: 'Ada',
    customerUuid: adaUuid,
    customerName: 'Ada Customer',
    departmentName: null,
    departmentUuid: null,
    receiptUuid: receiptUuid,
    invoiceUuid: invoiceUuid,
  );

  TempMainReceipt receiptOf(
    String uuid,
    List<TempProductSaleRecord> items, {
    required DateTime at,
    double cash = 11000,
    int salesTypeIndex = 1,
    String? invoiceUuid,
    String? orderUuid,
    String? departmentUuid,
    String? customerName = 'Ada Customer',
  }) =>
      docs.receiptOf(
          cash: cash,
          originalCost: cash,
          uuid: uuid,
          createdAt: at,
          customerName: customerName,
          salesTypeIndex: salesTypeIndex,
          invoiceUuid: invoiceUuid,
          orderUuid: orderUuid,
        )
        ..shopId = 1
        ..staffId = 'staff-a'
        ..departmentUuidNew = departmentUuid
        ..items = items;

  TempInvoice invoiceOf(
    String uuid,
    List<TempProductSaleRecord> items, {
    required DateTime at,
    double paid = 0,
    String? departmentUuid,
    String staffId = 'staff-a',
  }) =>
      docs.invoiceOf(total: paid, originalCost: 11000)
        ..uuid = uuid
        ..shopId = 1
        ..createdAt = at
        ..staffId = staffId
        ..cashAlt = paid
        ..departmentUuidNew = departmentUuid
        ..items = items;

  // A payment on [invoice]: its lines copied, with no status.
  TempMainReceipt paymentOf(TempInvoice invoice, {required DateTime at}) =>
      receiptOf(
        'pay-${invoice.uuid}',
        invoice
            .getItems()
            .map(
              (l) => l.copy(
                uuid: 'paid-${l.uuid}',
                receiptUuid: 'pay-${invoice.uuid}',
              )..serviceStatus = null,
            )
            .toList(),
        at: at,
        cash: 3000,
        salesTypeIndex: 2,
        invoiceUuid: invoice.uuid,
      );

  late final dashReceipt = receiptOf(
    'dash-receipt',
    lines('dash', receiptUuid: 'dash-receipt'),
    at: dashDay,
  );
  // Department A and B, on deptDay.
  late final deptA = receiptOf(
    'depta-receipt',
    lines('depta', at: deptDay, receiptUuid: 'depta-receipt'),
    at: deptDay,
    departmentUuid: 'dept-a',
  );
  late final deptB = receiptOf(
    'deptb-receipt',
    lines('deptb', at: deptDay, receiptUuid: 'deptb-receipt'),
    at: deptDay,
    departmentUuid: 'dept-b',
  );
  // On openDay: an unpaid invoice with one payment, and a sale.
  late final openInvoice = invoiceOf(
    'open-invoice',
    lines('openinv', soda: 0, hours: 1, at: openDay, invoiceUuid: 'open-invoice'),
    at: openDay,
  );
  late final openReceipt = receiptOf(
    'open-receipt',
    lines('openrec', soda: 0, hours: 3, at: openDay, receiptUuid: 'open-receipt'),
    at: openDay,
    cash: 15000,
  );

  setUpAll(() async {
    await setUpServiceSales();
    await storeShopOffline();
    for (final receipt in [
      dashReceipt,
      deptA,
      deptB,
      openReceipt,
      paymentOf(openInvoice, at: openDay),
    ]) {
      await MainReceiptFunc().createReceipt(receipt);
    }
    await InvoicesFunc().createInvoices(openInvoice);
    await ReceiptsProvider().loadReceiptsOffline(1);
    await InvoicesProvider().loadInvoicesOffline(1);
  });
  tearDownAll(tearDownHotelHarness);

  // The Sales page's date, on the real clock (setRange logs).
  Future<void> showDay(WidgetTester tester, DateTime day) async {
    await tester.runAsync(() async {
      ReceiptsProvider().setRange(day, day);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  Future<void> showServices(WidgetTester tester, bool on) async {
    await tester.runAsync(
      () => ServicesViewPrefs().setSalesShowsServices(1, on),
    );
  }

  Future<void> pumpSalesPage(WidgetTester tester, Size size) async {
    await tester.runAsync(() async {
      await pumpSales(
        tester,
        size == desktop ? const TotalSalesDesktop() : const TotalSalesMobile(),
        size: size,
      );
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await settle(tester);
  }

  Future<void> tapSwitch(WidgetTester tester, String key) async {
    await tester.runAsync(() async {
      await tester.tap(find.byKey(ValueKey(key)));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  // The Services view's total; the symbol depends on the platform
  // (₦ or NGN).
  Finder servicesTotal(String amountAndCount) => find.byWidgetPredicate(
    (w) =>
        w is Text &&
        w.key == const ValueKey('soldServicesTotal') &&
        RegExp(
          '^Services sold: \\D+${RegExp.escape(amountAndCount)}\$',
        ).hasMatch(w.data ?? ''),
  );

  Finder tile(String lineUuid) => find.byKey(ValueKey('soldService-$lineUuid'));

  // ---------------------------------------------------------------
  // Saves (real clock), first.
  // ---------------------------------------------------------------
  testWidgets('a service sold from a booking\'s cart appears once, with '
      'its status', (tester) async {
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
    await tester.runAsync(() async {
      await storeCart(cart('bk-cart-0000-0000-0000-000000000001'));
      // Extra Services' Order Service: the booking's services cart.
      await sales.startBookingCart(
        bookingUuid: 'booking-svc',
        customerUuid: adaUuid,
        customerName: 'Ada Customer',
        kind: BookingCartKind.services,
      );
    });
    sales.currentCart().cartItems.add(
      serviceCartLine(
        service: consultation(),
        quantity: 1.5,
        uuid: 'booking-svc-line',
      ),
    );
    final res = await tester.runAsync(
      () => sales.checkoutMain(
        context: context,
        salesCartItem: sales.currentCart(),
        shopId: 1,
        payments: [PaymentEntry(method: PaymentMethods.cash, amount: 7500)],
        partPayment: null,
      ),
    );
    await tester.runAsync(() async {
      await sales.closeBookingCart();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    final receipt = res!.receipt!;
    // A sale from the booking's cart, not a booking payment.
    expect(receipt.bookingUuid, 'booking-svc');
    expect(receipt.salesTypeIndex, 1);
    expect(receiptListsServices(receipt), isTrue);

    final today = soldServiceLines(
      receipts: ReceiptsProvider().returnReceiptsBasedOnPaymentMethod(),
      invoices: const [],
    ).where((sold) => sold.line.uuid == 'booking-svc-line');
    expect(today, hasLength(1));
    expect(today.single.status, 'pending');
    expect(today.single.quantityLabel(), '1.5 Hours');

    await showServices(tester, true);
    addTearDown(() => ServicesViewPrefs().setSalesShowsServices(1, false));
    await pumpSalesPage(tester, narrow);
    expect(tile('booking-svc-line'), findsOneWidget);
    expect(
      find.descendant(
        of: tile('booking-svc-line'),
        matching: find.text('Pending'),
      ),
      findsOneWidget,
    );
    await showServices(tester, false);
  });

  // ---------------------------------------------------------------
  // Which lines are listed.
  // ---------------------------------------------------------------
  group('the lines', () {
    final invoiceDay = DateTime(2026, 7, 7, 12);
    late final invoice = invoiceOf(
      'logic-invoice',
      lines('loginv', at: invoiceDay, invoiceUuid: 'logic-invoice'),
      at: invoiceDay,
    );

    test('an invoice and its payment receipt give one line, the '
        'invoice\'s', () {
      final sold = soldServiceLines(
        receipts: [paymentOf(invoice, at: invoiceDay)],
        invoices: [invoice],
      );
      expect(sold, hasLength(1));
      expect(sold.single.isInvoice, isTrue);
      expect(sold.single.line.uuid, 'loginv-svc');
      expect(sold.single.status, 'pending');
      expect(sold.single.documentLabel, 'Invoice');
    });

    test('an unpaid credit invoice is listed', () {
      expect(invoice.cashAlt + invoice.bank, 0);
      expect(
        soldServiceLines(receipts: const [], invoices: [invoice]),
        hasLength(1),
      );
    });

    test('void lines give no line', () {
      final voided = receiptOf(
        'void-receipt',
        lines('void', receiptUuid: 'void-receipt')
            .map((l) => l.isServiceLine ? (l..isVoid = true) : l)
            .toList(),
        at: dashDay,
      );
      expect(
        soldServiceLines(receipts: [voided], invoices: const []),
        isEmpty,
      );
    });

    test('an order delivery receipt is listed; booking payments and '
        'refunds are not', () {
      final delivery = receiptOf(
        'delivery-receipt',
        lines('delivery', receiptUuid: 'delivery-receipt'),
        at: dashDay,
        salesTypeIndex: 3,
        orderUuid: 'order-1',
      );
      final bookingPayment = receiptOf(
        'bp-receipt',
        lines('bp', receiptUuid: 'bp-receipt'),
        at: dashDay,
        salesTypeIndex: 4,
      )..bookingUuid = 'booking-1';
      final bookingRefund = receiptOf(
        'br-receipt',
        lines('br', receiptUuid: 'br-receipt'),
        at: dashDay,
        salesTypeIndex: 5,
      )..bookingUuid = 'booking-1';
      final sold = soldServiceLines(
        receipts: [delivery, bookingPayment, bookingRefund],
        invoices: const [],
      );
      expect(sold.map((s) => s.line.uuid), ['delivery-svc']);
    });

    test('the status filter and the search by service or customer', () {
      final walkIn = receiptOf(
        'walkin-receipt',
        lines('walkin', receiptUuid: 'walkin-receipt'),
        at: dashDay,
        customerName: null,
      );
      final done = receiptOf(
        'done-receipt',
        lines('done', receiptUuid: 'done-receipt')
            .map((l) => l.isServiceLine ? (l..serviceStatus = 'completed') : l)
            .toList(),
        at: dashDay,
      );
      final all = soldServiceLines(
        receipts: [walkIn, done],
        invoices: const [],
      );
      expect(soldServiceStatuses(all), unorderedEquals(['pending', 'completed']));
      expect(
        filterSoldServiceLines(all, statusKey: 'completed').map((s) => s.line.uuid),
        ['done-svc'],
      );
      expect(filterSoldServiceLines(all, search: 'consult'), hasLength(2));
      expect(filterSoldServiceLines(all, search: 'ADA CUST'), hasLength(1));
      expect(filterSoldServiceLines(all, search: 'tailor'), isEmpty);
      expect(soldServicesTotal(all), 20000);
      expect(all.firstWhere((s) => s.receipt == walkIn).customerName, isNull);
    });

    test('the date window: today, one day, a range', () {
      final today = salesWindow();
      expect(inSalesWindow(DateTime.now(), today), isTrue);
      final day = salesWindow(dateSet: dashDay);
      expect(inSalesWindow(dashDay, day), isTrue);
      expect(inSalesWindow(deptDay, day), isFalse);
      final range = salesWindow(
        rangeStartDate: DateTime(2026, 3, 1),
        rangeEndDate: DateTime(2026, 4, 4),
      );
      expect(inSalesWindow(dashDay, range), isTrue);
      expect(inSalesWindow(deptDay, range), isTrue);
      expect(inSalesWindow(openDay, range), isFalse);
      expect(
        salesWindowInvoices([openInvoice], range),
        isEmpty,
      );
      expect(
        salesWindowInvoices([openInvoice], salesWindow(dateSet: openDay)),
        [openInvoice],
      );
    });

    test('invoices: only the user\'s own without View All Transaction '
        'Records', () {
      final mine = invoiceOf('mine', const [], at: openDay);
      final theirs = invoiceOf(
        'theirs',
        const [],
        at: openDay,
        staffId: 'staff-b',
      );
      final window = salesWindow(dateSet: openDay);
      expect(salesWindowInvoices([mine, theirs], window), [mine]);
      final viewAll = Authorizations().viewAllTransactionRecords;
      currentUser().access.add(viewAll);
      addTearDown(() => currentUser().access.remove(viewAll));
      expect(salesWindowInvoices([mine, theirs], window), [mine, theirs]);
    });

    testWidgets('the current department', (tester) async {
      final viewAllDepts = Authorizations().viewAllDepartments;
      currentUser().access.add(viewAllDepts);
      await tester.runAsync(() async {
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
        currentUser().access.remove(viewAllDepts);
      });
      final window = salesWindow(dateSet: deptDay);
      final receipts = ReceiptsProvider()
        ..dateSet = deptDay
        ..rangeStartDate = null;
      final sold = soldServiceLines(
        receipts: receipts.returnReceiptsBasedOnPaymentMethod(),
        invoices: salesWindowInvoices([
          invoiceOf('inv-a', lines('inva', invoiceUuid: 'inv-a'), at: deptDay, departmentUuid: 'dept-a'),
          invoiceOf('inv-b', lines('invb', invoiceUuid: 'inv-b'), at: deptDay, departmentUuid: 'dept-b'),
        ], window),
      );
      expect(
        sold.map((s) => s.line.uuid),
        unorderedEquals(['depta-svc', 'inva-svc']),
      );
      receipts.dateSet = null;
      await tester.runAsync(
        () => CurrentDepartmentFunc().clearCurrentDepartment(),
      );
    });

    test('quantity labels', () {
      expect(serviceQuantityLabel(1, 'Hour'), '1 Hour');
      expect(serviceQuantityLabel(2.5, 'Hour'), '2.5 Hours');
      expect(serviceQuantityLabel(3, 'Service'), '3 Services');
      expect(serviceQuantityLabel(2, 'Box'), '2 Boxes');
      expect(serviceQuantityLabel(2, 'Day'), '2 Days');
      expect(serviceQuantityLabel(2, 'Study'), '2 Studies');
      expect(serviceQuantityLabel(2, 'Hours'), '2 Hours');
    });
  });

  // ---------------------------------------------------------------
  // The Sales page, at both widths.
  // ---------------------------------------------------------------
  for (final size in [narrow, desktop]) {
    final where = size == narrow ? 'mobile' : 'desktop';

    testWidgets('no switch with Services off ($where)', (tester) async {
      setServicesOn(false);
      addTearDown(() => setServicesOn(true));
      await showServices(tester, true);
      addTearDown(() => ServicesViewPrefs().setSalesShowsServices(1, false));
      await pumpSalesPage(tester, size);
      expect(find.byKey(const ValueKey('salesSwitchServices')), findsNothing);
      expect(find.byKey(const ValueKey('soldServicesSearch')), findsNothing);
      await showServices(tester, false);
    });

    testWidgets('the switch is remembered ($where)', (tester) async {
      await pumpSalesPage(tester, size);
      expect(find.byKey(const ValueKey('salesSwitchReceipts')), findsOneWidget);
      expect(find.byKey(const ValueKey('soldServicesSearch')), findsNothing);
      await tapSwitch(tester, 'salesSwitchServices');
      expect(find.byKey(const ValueKey('soldServicesSearch')), findsOneWidget);
      expect(ServicesViewPrefs().salesShowsServicesNow(), isTrue);

      // Opened again: still Services.
      await tester.pumpWidget(const SizedBox());
      await pumpSalesPage(tester, size);
      expect(find.byKey(const ValueKey('soldServicesSearch')), findsOneWidget);
      await tapSwitch(tester, 'salesSwitchReceipts');
      expect(find.byKey(const ValueKey('soldServicesSearch')), findsNothing);
      expect(ServicesViewPrefs().salesShowsServicesNow(), isFalse);
    });

    testWidgets('a mixed receipt is counted once: Sales page and dashboard '
        'totals; the Services total is apart ($where)', (tester) async {
      await pumpSalesPage(tester, size);
      await showDay(tester, dashDay);
      addTearDown(() => ReceiptsProvider().clearDate());

      final receipts = ReceiptsProvider();
      // What the dashboard banner shows (all, and this user's).
      expect(receipts.getTotalRevenueForSelectedDay(), 11000);
      expect(
        receipts.getTotalRevenueForSelectedDayAll(staffId: 'staff-a'),
        11000,
      );
      Finder summary(String title) => find.ancestor(
        of: find.text(title),
        // Mobile and desktop each have a ValueSummaryTabSmall.
        matching: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'ValueSummaryTabSmall',
        ),
      );
      void expectSalesTotals() {
        expect(
          find.descendant(of: summary('Total Revenue'), matching: find.textContaining('11,000.0')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: summary('Sales Number'), matching: find.text('1.0')),
          findsOneWidget,
        );
      }

      expectSalesTotals();
      await tapSwitch(tester, 'salesSwitchServices');
      addTearDown(() => ServicesViewPrefs().setSalesShowsServices(1, false));
      // The same sales totals; the Services total is its own.
      expectSalesTotals();
      expect(
        servicesTotal('10,000.0 · 1 sold'),
        findsOneWidget,
      );
      expect(
        find.text('Value of services sold, including unpaid invoices'),
        findsOneWidget,
      );
      expect(tile('dash-svc'), findsOneWidget);
      expect(find.byType(SoldServiceTile), findsOneWidget);
      expect(receipts.getTotalRevenueForSelectedDay(), 11000);
      await showServices(tester, false);
    });

    testWidgets('the Services view: an unpaid invoice and its payment give '
        'one tile; status filter and search ($where)', (tester) async {
      await showServices(tester, true);
      addTearDown(() => ServicesViewPrefs().setSalesShowsServices(1, false));
      await pumpSalesPage(tester, size);
      await showDay(tester, openDay);
      addTearDown(() => ReceiptsProvider().clearDate());

      expect(find.byType(SoldServiceTile), findsNWidgets(2));
      expect(tile('openinv-svc'), findsOneWidget);
      expect(tile('openrec-svc'), findsOneWidget);
      expect(find.textContaining('Invoice #'), findsOneWidget);
      expect(find.textContaining('Receipt #'), findsOneWidget);
      expect(servicesTotal('20,000.0 · 2 sold'), findsOneWidget);
      expect(find.textContaining('3 Hours · Ada Customer'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('soldServicesSearch')),
        'nobody',
      );
      await settle(tester);
      expect(find.byType(SoldServiceTile), findsNothing);
      expect(find.text('No Services Sold'), findsOneWidget);
      // The invoice's customer is Bola Stores.
      await tester.enterText(
        find.byKey(const ValueKey('soldServicesSearch')),
        'bola',
      );
      await settle(tester);
      expect(find.byType(SoldServiceTile), findsOneWidget);
      expect(tile('openinv-svc'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('soldServicesSearch')),
        'consult',
      );
      await settle(tester);
      expect(find.byType(SoldServiceTile), findsNWidgets(2));

      await tester.tap(find.byKey(const ValueKey('soldServicesStatus-pending')));
      await settle(tester);
      expect(find.byType(SoldServiceTile), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('soldServicesStatusAll')));
      await settle(tester);
      expect(find.byType(SoldServiceTile), findsNWidgets(2));
      await showServices(tester, false);
    });
  }

  // ---------------------------------------------------------------
  // Opening a tile's document: those pages log when they open, so
  // these come last.
  // ---------------------------------------------------------------
  for (final (label, lineUuid, page) in [
    ('receipt', 'openrec-svc', ReceiptPageMobile),
    ('invoice', 'openinv-svc', InvoicePageMobile),
  ]) {
    testWidgets('tapping a tile opens its $label', (tester) async {
      await showServices(tester, true);
      addTearDown(() => ServicesViewPrefs().setSalesShowsServices(1, false));
      await pumpSalesPage(tester, narrow);
      await showDay(tester, openDay);
      addTearDown(() => ReceiptsProvider().clearDate());
      await tester.tap(
        find.descendant(of: tile(lineUuid), matching: find.text('Consultation')),
      );
      await settle(tester);
      expect(find.byType(page), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
