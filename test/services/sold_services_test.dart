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
import 'package:stockall/pages/invoices/invoice_list/platforms/invoice_list_desktop.dart'
    show InvoiceListDesktop;
import 'package:stockall/pages/invoices/invoice_list/platforms/invoice_list_mobile.dart'
    show InvoiceListMobile;
import 'package:stockall/pages/invoices/invoice_page/invoice_page_mobile.dart';
import 'package:stockall/pages/products/compnents/product_filter_button.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart'
    show ReceiptPageMobile;
import 'package:stockall/pages/sales/total_sales/platforms/total_sales_desktop.dart'
    show TotalSalesDesktop;
import 'package:stockall/pages/sales/total_sales/platforms/total_sales_mobile.dart'
    show TotalSalesMobile;
import 'package:stockall/pages/services/sold_services/search_sold_services_page.dart';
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
// cart and an order's delivery included); never from invoices, invoice
// payment receipts or void lines. It follows the Sales page's date,
// payment chip and department, and filters by status from a compact
// menu. The switch sits in the app bar; the top Search opens Search
// For A Service (service or customer). Its total is shown only there:
// a mixed receipt is counted once in the Sales page and dashboard
// totals. The services of unpaid and part-paid invoices are on the
// Invoices page, in the same view, under its Invoices/Services switch.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final dashDay = DateTime(2026, 3, 3, 12);
  final deptDay = DateTime(2026, 4, 4, 12);
  final openDay = DateTime(2026, 6, 6, 12);
  final statusDay = DateTime(2026, 5, 5, 12);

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

  // [total] is what the invoice is for (kept in its bank and cash
  // amounts); what was paid is on its payment receipts.
  TempInvoice invoiceOf(
    String uuid,
    List<TempProductSaleRecord> items, {
    required DateTime at,
    double total = 0,
    String? departmentUuid,
    String staffId = 'staff-a',
  }) =>
      docs.invoiceOf(total: total, originalCost: 11000)
        ..uuid = uuid
        ..shopId = 1
        ..createdAt = at
        ..staffId = staffId
        ..cashAlt = total
        ..departmentUuidNew = departmentUuid
        ..items = items;

  // A payment on [invoice]: its lines copied, with no status.
  TempMainReceipt paymentOf(
    TempInvoice invoice, {
    required DateTime at,
    double cash = 3000,
  }) =>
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
        cash: cash,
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
  // On openDay: a part-paid, an unpaid and a fully paid invoice (all
  // Bola Stores'), an unpaid one at each of Cancelled and No Show, and
  // two sales.
  late final openInvoice = invoiceOf(
    'open-invoice',
    lines('openinv', soda: 0, hours: 1, at: openDay, invoiceUuid: 'open-invoice'),
    at: openDay,
    total: 5000,
  );
  late final unpaidInvoice = invoiceOf(
    'unpaid-invoice',
    lines('unpinv', hours: 2, at: openDay, invoiceUuid: 'unpaid-invoice'),
    at: openDay,
    total: 11000,
  );
  late final paidInvoice = invoiceOf(
    'paid-invoice',
    lines('paidinv', soda: 0, hours: 4, at: openDay, invoiceUuid: 'paid-invoice'),
    at: openDay,
    total: 20000,
  );
  late final statusInvoices = [
    for (final status in ['cancelled', 'no_show'])
      invoiceOf(
        'inv-$status-invoice',
        lines(
          'inv-$status',
          soda: 0,
          at: openDay,
          invoiceUuid: 'inv-$status-invoice',
        )..single.serviceStatus = status,
        at: openDay,
        total: 10000,
      ),
  ];
  late final openReceipt = receiptOf(
    'open-receipt',
    lines('openrec', soda: 0, hours: 3, at: openDay, receiptUuid: 'open-receipt'),
    at: openDay,
    cash: 15000,
  );
  late final bolaReceipt = receiptOf(
    'bola-receipt',
    lines('bolarec', soda: 0, hours: 1, at: openDay, receiptUuid: 'bola-receipt'),
    at: openDay,
    cash: 5000,
    customerName: 'Bola Stores',
  );

  // On statusDay: one service at each of Pending, Cancelled and No
  // Show.
  late final statusReceipts = [
    for (final status in ['pending', 'cancelled', 'no_show'])
      receiptOf(
        'st-$status-receipt',
        lines('st-$status', soda: 0, at: statusDay)
          ..single.serviceStatus = status,
        at: statusDay,
        cash: 10000,
      ),
  ];

  setUpAll(() async {
    await setUpServiceSales();
    await storeShopOffline();
    for (final receipt in [
      dashReceipt,
      deptA,
      deptB,
      openReceipt,
      bolaReceipt,
      ...statusReceipts,
      paymentOf(openInvoice, at: openDay),
      paymentOf(paidInvoice, at: openDay, cash: 20000),
    ]) {
      await MainReceiptFunc().createReceipt(receipt);
    }
    for (final invoice in [
      openInvoice,
      unpaidInvoice,
      paidInvoice,
      ...statusInvoices,
    ]) {
      await InvoicesFunc().createInvoices(invoice);
    }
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

  Future<void> pumpInvoicesPage(WidgetTester tester, Size size) async {
    await tester.runAsync(() async {
      await pumpSales(
        tester,
        size == desktop ? const InvoiceListDesktop() : const InvoiceListMobile(),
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
  Finder servicesTotal(
    String amountAndCount, {
    String label = 'Services sold',
  }) => find.byWidgetPredicate(
    (w) =>
        w is Text &&
        w.key == const ValueKey('soldServicesTotal') &&
        RegExp(
          '^$label: \\D+${RegExp.escape(amountAndCount)}\$',
        ).hasMatch(w.data ?? ''),
  );

  // On the Invoices page.
  Finder invoiceServicesTotal(String amountAndCount) =>
      servicesTotal(amountAndCount, label: 'Invoice services');

  // [line] in Search For A Service.
  Finder foundInSearch(String lineUuid) => find.descendant(
    of: find.byType(SearchSoldServicesPage),
    matching: find.byKey(ValueKey('soldService-$lineUuid')),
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

    test('the total and count leave out Cancelled and No Show, which are '
        'still listed', () {
      final all = soldServiceLines(
        receipts: statusReceipts,
        invoices: const [],
      );
      expect(all, hasLength(3));
      expect(
        soldServiceStatuses(all),
        unorderedEquals(['pending', 'cancelled', 'no_show']),
      );
      expect(soldServicesTotal(all), 10000);
      expect(soldServicesCount(all), 1);
      for (final key in ['cancelled', 'no_show']) {
        final only = filterSoldServiceLines(all, statusKey: key);
        expect(only, hasLength(1));
        expect(only.single.countsAsSold, isFalse);
        expect(soldServicesTotal(only), 0);
        expect(soldServicesCount(only), 0);
      }
      // A line with no status is a sale.
      final plain = soldServiceLines(
        receipts: [
          receiptOf(
            'plain-receipt',
            lines('plain', soda: 0)..single.serviceStatus = null,
            at: dashDay,
          ),
        ],
        invoices: const [],
      );
      expect(plain.single.countsAsSold, isTrue);
      expect(soldServicesCount(plain), 1);
    });

    test('the payment chips: receipt lines by their receipt, invoice '
        'lines by their payments, unpaid invoices under All only', () {
      final payDay = DateTime(2026, 8, 8, 12);
      TempMainReceipt sale(String id, {double cash = 0, double bank = 0}) =>
          docs.receiptOf(
              cash: cash,
              bank: bank,
              originalCost: cash + bank,
              uuid: id,
              createdAt: payDay,
            )
            ..shopId = 1
            ..items = lines(id, soda: 0, at: payDay, receiptUuid: id);
      final cashSale = sale('pay-cash', cash: 10000);
      final bankSale = sale('pay-bank', bank: 10000);
      final splitSale = sale('pay-split', cash: 4000, bank: 6000);
      final bankInvoice = invoiceOf(
        'inv-bank',
        lines('inv-bank', soda: 0, at: payDay, invoiceUuid: 'inv-bank'),
        at: payDay,
      );
      // Part paid, by bank.
      final bankPayment =
          docs.receiptOf(
              bank: 3000,
              originalCost: 3000,
              uuid: 'pay-inv-bank',
              createdAt: payDay,
              salesTypeIndex: 2,
              invoiceUuid: 'inv-bank',
            )
            ..shopId = 1
            ..items = const [];
      final unpaidInvoice = invoiceOf(
        'inv-unpaid',
        lines('inv-unpaid', soda: 0, at: payDay, invoiceUuid: 'inv-unpaid'),
        at: payDay,
      );
      final allReceipts = [cashSale, bankSale, splitSale, bankPayment];
      final all = soldServiceLines(
        receipts: allReceipts,
        invoices: [bankInvoice, unpaidInvoice],
      );
      expect(all, hasLength(5));

      List<String> shown(int chip, {String? custom}) =>
          filterSoldServiceLinesByPayment(
                all,
                paymentMethod: chip,
                customMethod: custom,
                allReceipts: allReceipts,
              )
              .map((s) => s.line.uuid!.replaceAll('-svc', ''))
              .toList()
            ..sort();

      expect(shown(0), hasLength(5));
      expect(shown(1), ['pay-cash', 'pay-split']);
      expect(shown(2), ['inv-bank', 'pay-bank', 'pay-split']);
      expect(shown(3), ['pay-split']);
      expect(shown(4), isEmpty);
      // The unpaid invoice is under All only.
      for (final chip in [1, 2, 3, 4]) {
        expect(shown(chip), isNot(contains('inv-unpaid')));
      }
      // The receipt rule is the Receipts view's own.
      final receipts = ReceiptsProvider();
      for (final chip in [1, 2, 3, 4]) {
        receipts.paymentMethod = chip;
        expect(
          [cashSale, bankSale, splitSale]
              .where(receipts.matchesPaymentFilter)
              .map((r) => r.uuid)
              .toList()
            ..sort(),
          shown(chip).where((id) => id.startsWith('pay-')).toList(),
        );
      }
      receipts.paymentMethod = 0;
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
      expect(find.byKey(const ValueKey('soldServicesTotal')), findsNothing);
      // The app bar keeps its title.
      expect(find.text('All Sales'), findsOneWidget);
      await showServices(tester, false);
    });

    testWidgets('the switch is at the top, in the app bar, and is '
        'remembered ($where)', (tester) async {
      final servicesView = find.byKey(const ValueKey('soldServicesTotal'));
      await pumpSalesPage(tester, size);
      // In place of the title, as the Items page's switch.
      for (final key in ['salesSwitchReceipts', 'salesSwitchServices']) {
        expect(
          find.descendant(
            of: find.byType(AppBar),
            matching: find.byKey(ValueKey(key)),
          ),
          findsOneWidget,
        );
      }
      expect(find.text('All Sales'), findsNothing);
      final switchBottom =
          tester.getBottomLeft(find.byKey(const ValueKey('salesSwitchServices'))).dy;
      expect(
        tester.getTopLeft(find.text('Total Revenue')).dy,
        greaterThan(switchBottom),
      );
      expect(servicesView, findsNothing);
      await tapSwitch(tester, 'salesSwitchServices');
      expect(servicesView, findsOneWidget);
      expect(ServicesViewPrefs().salesShowsServicesNow(), isTrue);
      // No search of its own: the top Search is the one.
      expect(find.byKey(const ValueKey('soldServicesSearch')), findsNothing);

      // Opened again: still Services.
      await tester.pumpWidget(const SizedBox());
      await pumpSalesPage(tester, size);
      expect(servicesView, findsOneWidget);
      await tapSwitch(tester, 'salesSwitchReceipts');
      expect(servicesView, findsNothing);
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
      expect(find.text('Value of services sold'), findsOneWidget);
      expect(tile('dash-svc'), findsOneWidget);
      expect(find.byType(SoldServiceTile), findsOneWidget);
      expect(receipts.getTotalRevenueForSelectedDay(), 11000);
      await showServices(tester, false);
    });

    testWidgets('Cancelled and No Show services keep their tiles but are '
        'not counted ($where)', (tester) async {
      await showServices(tester, true);
      addTearDown(() => ServicesViewPrefs().setSalesShowsServices(1, false));
      await pumpSalesPage(tester, size);
      await showDay(tester, statusDay);
      addTearDown(() => ReceiptsProvider().clearDate());

      expect(find.byType(SoldServiceTile), findsNWidgets(3));
      expect(tile('st-cancelled-svc'), findsOneWidget);
      expect(tile('st-no_show-svc'), findsOneWidget);
      expect(servicesTotal('10,000.0 · 1 sold'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('soldServicesStatusMenu')));
      await settle(tester);
      await tester.tap(
        find.byKey(const ValueKey('soldServicesStatus-cancelled')),
      );
      await settle(tester);
      expect(find.byType(SoldServiceTile), findsOneWidget);
      expect(tile('st-cancelled-svc'), findsOneWidget);
      expect(servicesTotal('0.0 · 0 sold'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await showServices(tester, false);
    });

    testWidgets('the Services view: receipts only, no invoice or invoice '
        'payment; payment chips, status menu and the top Search '
        '($where)', (tester) async {
      await showServices(tester, true);
      addTearDown(() => ServicesViewPrefs().setSalesShowsServices(1, false));
      await pumpSalesPage(tester, size);
      await showDay(tester, openDay);
      addTearDown(() => ReceiptsProvider().clearDate());

      expect(find.byType(SoldServiceTile), findsNWidgets(2));
      expect(tile('openrec-svc'), findsOneWidget);
      expect(tile('bolarec-svc'), findsOneWidget);
      // The day's invoices and their payments: none here.
      for (final line in ['openinv-svc', 'unpinv-svc', 'paidinv-svc']) {
        expect(tile(line), findsNothing, reason: line);
        expect(tile('paid-$line'), findsNothing, reason: line);
      }
      expect(find.textContaining('Invoice #'), findsNothing);
      expect(find.textContaining('Receipt #'), findsNWidgets(2));
      expect(servicesTotal('20,000.0 · 2 sold'), findsOneWidget);
      expect(find.textContaining('3 Hours · Ada Customer'), findsOneWidget);

      // The payment chips are shown and filter the lines: both were
      // paid in cash. The shop's bank chips are its own methods.
      Future<void> chip(String title) async {
        final button = find.byWidgetPredicate(
          (w) => w is ProductsFilterButton && w.title == title,
        );
        await tester.ensureVisible(button);
        await tester.tap(button);
        await settle(tester);
      }

      addTearDown(() => ReceiptsProvider().selectPaymentMethod(0));
      await chip(gtbBank.displayName);
      expect(find.byType(SoldServiceTile), findsNothing);
      expect(servicesTotal('0.0 · 0 sold'), findsOneWidget);
      await chip('Cash');
      expect(find.byType(SoldServiceTile), findsNWidgets(2));
      await chip('All');
      expect(find.byType(SoldServiceTile), findsNWidgets(2));

      // The status filter is a compact menu on the total's line.
      final menu = find.byKey(const ValueKey('soldServicesStatusMenu'));
      expect(
        tester.getCenter(menu).dy,
        closeTo(
          tester.getCenter(find.byKey(const ValueKey('soldServicesTotal'))).dy,
          12,
        ),
      );
      expect(find.text('Status: All'), findsOneWidget);
      await tester.tap(menu);
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('soldServicesStatus-pending')));
      await settle(tester);
      expect(find.text('Status: Pending'), findsOneWidget);
      expect(find.byType(SoldServiceTile), findsNWidgets(2));
      await tester.tap(menu);
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('soldServicesStatusAll')));
      await settle(tester);
      expect(find.text('Status: All'), findsOneWidget);
      expect(find.byType(SoldServiceTile), findsNWidgets(2));

      // The top Search opens Search For A Service.
      await tester.tap(find.text('Search'));
      await settle(tester);
      expect(find.byType(SearchSoldServicesPage), findsOneWidget);
      expect(find.text('Search For A Service'), findsOneWidget);
      final search = find.byKey(const ValueKey('soldServicesSearch'));
      // Empty: the Sales page's day.
      expect(foundInSearch('bolarec-svc'), findsOneWidget);
      expect(foundInSearch('openrec-svc'), findsOneWidget);
      expect(foundInSearch('openinv-svc'), findsNothing);
      expect(foundInSearch('dash-svc'), findsNothing);
      await tester.enterText(search, 'nobody');
      await settle(tester);
      expect(find.text('No Services Found'), findsOneWidget);
      // By customer; Bola Stores' invoices aren't found here.
      await tester.enterText(search, 'bola');
      await settle(tester);
      expect(foundInSearch('bolarec-svc'), findsOneWidget);
      expect(foundInSearch('openrec-svc'), findsNothing);
      expect(foundInSearch('openinv-svc'), findsNothing);
      expect(foundInSearch('unpinv-svc'), findsNothing);
      // By service, on any loaded day.
      await tester.enterText(search, 'consult');
      await settle(tester);
      expect(foundInSearch('bolarec-svc'), findsOneWidget);
      expect(foundInSearch('openrec-svc'), findsOneWidget);
      expect(foundInSearch('dash-svc'), findsOneWidget);
      expect(foundInSearch('openinv-svc'), findsNothing);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(search)).pop();
      await settle(tester);
      expect(find.byType(SearchSoldServicesPage), findsNothing);
      await showServices(tester, false);
    });

    testWidgets('the Invoices page\'s Services view: unpaid and part-paid '
        'invoices only; Cancelled and No Show not counted; status menu and '
        'the top Search ($where)', (tester) async {
      await pumpInvoicesPage(tester, size);
      // Its own switch, Invoices first.
      final invoicesSide = find.byKey(const ValueKey('salesSwitchReceipts'));
      expect(
        find.descendant(of: find.byType(AppBar), matching: invoicesSide),
        findsOneWidget,
      );
      expect(
        find.descendant(of: invoicesSide, matching: find.text('Invoices')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('soldServicesTotal')), findsNothing);
      await tapSwitch(tester, 'salesSwitchServices');
      // The Sales page's choice isn't changed.
      expect(ServicesViewPrefs().salesShowsServicesNow(), isFalse);

      // openinv is part-paid, unpinv unpaid (its Soda isn't listed).
      const listed = [
        'openinv-svc',
        'unpinv-svc',
        'inv-cancelled-svc',
        'inv-no_show-svc',
      ];
      for (final line in listed) {
        expect(tile(line), findsOneWidget, reason: line);
      }
      // Not the paid invoice, a payment or a sale.
      expect(find.byType(SoldServiceTile), findsNWidgets(listed.length));
      expect(find.textContaining('Invoice #'), findsNWidgets(listed.length));
      expect(find.textContaining('Receipt #'), findsNothing);
      expect(invoiceServicesTotal('15,000.0 · 2 billed'), findsOneWidget);
      expect(
        find.text('Value of unpaid & partially paid invoice services'),
        findsOneWidget,
      );

      final menu = find.byKey(const ValueKey('soldServicesStatusMenu'));
      Future<void> pickStatus(String key) async {
        await tester.tap(menu);
        await settle(tester);
        await tester.tap(find.byKey(ValueKey(key)));
        await settle(tester);
      }

      await pickStatus('soldServicesStatus-cancelled');
      expect(find.byType(SoldServiceTile), findsOneWidget);
      expect(tile('inv-cancelled-svc'), findsOneWidget);
      expect(invoiceServicesTotal('0.0 · 0 billed'), findsOneWidget);
      await pickStatus('soldServicesStatus-pending');
      expect(find.byType(SoldServiceTile), findsNWidgets(2));
      expect(invoiceServicesTotal('15,000.0 · 2 billed'), findsOneWidget);
      await pickStatus('soldServicesStatusAll');
      expect(find.byType(SoldServiceTile), findsNWidgets(listed.length));

      // The top Search: the same invoices, by customer or service.
      await tester.tap(
        find.descendant(of: find.byType(AppBar), matching: find.text('Search')),
      );
      await settle(tester);
      final search = find.byKey(const ValueKey('soldServicesSearch'));
      expect(find.text('Search For A Service'), findsOneWidget);
      for (final query in ['', 'bola', 'consult']) {
        await tester.enterText(search, query);
        await settle(tester);
        for (final line in listed) {
          expect(foundInSearch(line), findsOneWidget, reason: '$line: $query');
        }
        for (final line in ['paidinv-svc', 'bolarec-svc', 'openrec-svc']) {
          expect(foundInSearch(line), findsNothing, reason: '$line: $query');
        }
      }
      await tester.enterText(search, 'nobody');
      await settle(tester);
      expect(find.text('No Services Found'), findsOneWidget);
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(search)).pop();
      await settle(tester);

      // Back to the invoices.
      await tapSwitch(tester, 'salesSwitchReceipts');
      expect(find.byKey(const ValueKey('soldServicesTotal')), findsNothing);
      expect(tester.takeException(), isNull);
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
      if (label == 'receipt') {
        await showServices(tester, true);
        addTearDown(() => ServicesViewPrefs().setSalesShowsServices(1, false));
        await pumpSalesPage(tester, narrow);
        await showDay(tester, openDay);
        addTearDown(() => ReceiptsProvider().clearDate());
      } else {
        await pumpInvoicesPage(tester, narrow);
        await tapSwitch(tester, 'salesSwitchServices');
      }
      await tester.tap(
        find.descendant(of: tile(lineUuid), matching: find.text('Consultation')),
      );
      await settle(tester);
      expect(find.byType(page), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
