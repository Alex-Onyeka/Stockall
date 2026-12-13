import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/components/receipts_report_filter_widgets.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/class/staff_report_table_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/components/staff_report_table_view.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_env.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_services/platforms/staff_services_desktop.dart';
import 'package:stockall/pages/report/staff_report/staff_services/platforms/staff_services_mobile.dart';
import 'package:stockall/pages/report/staff_report/staff_services/staff_services_page.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/sub_staff_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import '../hotel_screen_harness.dart';
import '../staff_report_fixtures.dart';
import 'service_sale_fixtures.dart';
import 'staff_services_fixtures.dart';

// The Services by Staff screen, without providers, and its button on
// the Staff Report. Money shows as 'N<value>'.

// The page listens to this, as it does to the providers in the app.
class _Data extends ChangeNotifier {
  List<TempMainReceipt> receipts = [
    receipt('r1', [
      done('Braids', value: 8000, quantity: 2),
      done('Massage', value: 5000, quantity: 1.5, unit: 'Hour'),
      done('Wash', staff: chi, value: 700, status: 'booked', at: oct(20)),
      done('Wash', staff: null, value: 300),
    ]),
  ];
  List<TempInvoice> invoices = [
    testInvoice(
      uuid: 'i1',
      total: 4000,
      createdAt: oct(16),
      items: [done('Braids', staff: chi, value: 4000)],
    ),
  ];
  final loads = <String>[];

  void changed() => notifyListeners();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  StaffServicesEnv env(_Data data, {StaffReportAccess? access}) =>
      StaffServicesEnv(
        access: (_) => access ?? staffAccess(),
        source:
            () => StaffServicesSource(
              receipts: data.receipts,
              invoices: data.invoices,
              staffNames: names,
              shopId: 1,
            ),
        load: (_, {required refreshFromStore, required period}) async {
          data.loads.add('${period.start?.day}-${period.end?.day}');
        },
        listen: (context) => Provider.of<_Data>(context),
        money: (_, v) => 'N$v',
        statusLabel: (key, _) => key == 'in_progress' ? 'In Progress' : key,
      );

  Future<_Data> pump(
    WidgetTester tester, {
    double width = 1400,
    StaffReportAccess? access,
    ReceiptsReportPeriod? period = allTime,
    _Data? data,
  }) async {
    final d = data ?? _Data();
    await pumpSales(
      tester,
      ChangeNotifierProvider<_Data>.value(
        value: d,
        child: StaffServicesPage(
          key: UniqueKey(),
          initialPeriod: period,
          env: env(d, access: access),
        ),
      ),
      size: Size(width, 900),
    );
    if (find.text('View').evaluate().isNotEmpty) {
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
    }
    return d;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  double y(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  for (final width in [360.0, 400.0, 1000.0, 1400.0]) {
    testWidgets('people, their services when opened, and totals at '
        '${width.toInt()} px', (tester) async {
      await pump(tester, width: width);
      expect(
        find.byType(width < 1024 ? StaffServicesMobile : StaffServicesDesktop),
        findsOneWidget,
      );
      expect(y(tester, 'Ada Obi'), lessThan(y(tester, 'Chi')));
      expect(y(tester, 'Chi'), lessThan(y(tester, 'Unassigned')));
      expect(find.text('N13000.0'), findsOneWidget);
      expect(find.text('3.5'), findsOneWidget);
      // Totals.
      expect(find.text('2 staff'), findsOneWidget);
      expect(find.text('N18000.0'), findsOneWidget);
      expect(find.text('Braids'), findsNothing);

      await tap(tester, find.text('Ada Obi'));
      expect(find.text('Braids'), findsOneWidget);
      expect(find.text('2 Sessions'), findsOneWidget);
      expect(find.text('1.5 Hours'), findsOneWidget);
      await tap(tester, find.text('Ada Obi'));
      expect(find.text('Braids'), findsNothing);

      await tap(tester, find.text('Filters'));
      for (final label in ['Staff', 'Service', 'Status']) {
        expect(find.text(label), findsWidgets);
      }
      // No departments in this shop.
      expect(find.text('Department'), findsNothing);
      expect(find.text('Export'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('search, a filter, its chip, and Reset All Filters', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField).first, 'wash');
    await tester.pumpAndSettle();
    expect(find.text('Ada Obi'), findsNothing);
    expect(find.text('N1000.0'), findsOneWidget);

    await tap(tester, find.text('Reset All Filters'));
    expect(find.text('Ada Obi'), findsOneWidget);

    await tap(tester, find.text('Filters'));
    // Staff, Service, Status.
    await tap(tester, find.text('All').at(0));
    await tap(tester, find.text('Unassigned').last);
    expect(find.text('Staff: Unassigned'), findsOneWidget);
    expect(find.text('Filters (1)'), findsOneWidget);
    expect(find.text('Ada Obi'), findsNothing);

    await tap(
      tester,
      find.descendant(
        of: find.byType(InputChip),
        matching: find.byIcon(Icons.close),
      ),
    );
    expect(find.text('Ada Obi'), findsOneWidget);
    expect(find.byType(InputChip), findsNothing);
  });

  testWidgets('departments: a filter when the shop has them', (tester) async {
    await pump(tester, access: staffAccess(departmentsEnabled: true));
    await tap(tester, find.text('Filters'));
    expect(find.text('Department'), findsOneWidget);
  });

  testWidgets('a column sorts, largest first, then the other way', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text('Unpaid'));
    expect(y(tester, 'Chi'), lessThan(y(tester, 'Ada Obi')));
    await tap(tester, find.text('Unpaid'));
    expect(y(tester, 'Ada Obi'), lessThan(y(tester, 'Chi')));
    expect(y(tester, 'Chi'), lessThan(y(tester, 'Unassigned')));
  });

  testWidgets('the period: what it loads and what it shows', (tester) async {
    final day20 = ReceiptsReportPeriod.day(oct(20));
    final data = await pump(tester, period: day20);
    expect(data.loads, ['20-20']);
    expect(find.text('Date: ${receiptsPeriodLabel(day20)}'), findsOneWidget);
    // Only the appointment of the 20th, sold on the 17th.
    expect(find.text('Chi'), findsOneWidget);
    expect(find.text('N700.0'), findsWidgets);
    expect(find.text('Ada Obi'), findsNothing);
  });

  testWidgets('an empty period, and a search with no match', (tester) async {
    final data = await pump(
      tester,
      width: 360,
      period: ReceiptsReportPeriod.day(oct(1)),
    );
    expect(find.text('No services in this period'), findsOneWidget);
    await pump(tester, data: data, width: 1400);
    await tester.enterText(find.byType(TextField).first, 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No Matching Services'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a status changed elsewhere shows without a refresh', (
    tester,
  ) async {
    final data = await pump(tester);
    expect(find.text('Unassigned'), findsOneWidget);
    data.receipts.single.items!.last.serviceStatus = 'cancelled';
    data.changed();
    await tester.pumpAndSettle();
    expect(find.text('Unassigned'), findsNothing);
    expect(find.text('N17700.0'), findsOneWidget);
    expect(data.loads, hasLength(1));
  });

  testWidgets('without View Date and View All Transactions: today, and only '
      'their own', (tester) async {
    final today = DateTime.now();
    final data =
        _Data()
          ..invoices = []
          ..receipts = [
            receipt('r1', [
              done('Braids', value: 50),
              done('Braids', staff: chi, value: 70),
              done('Braids', staff: null, value: 90),
            ], at: today, staffId: 'staff-b'),
            receipt('r2', [done('Wash', value: 1000)]),
          ];
    await pump(
      tester,
      data: data,
      period: allTime,
      access: staffAccess(canPickDate: false, canViewAllTransactions: false),
    );
    expect(data.loads, ['${today.day}-${today.day}']);
    expect(find.text('Ada Obi'), findsOneWidget);
    expect(find.text('Chi'), findsNothing);
    expect(find.text('Unassigned'), findsNothing);
    expect(find.text('N50.0'), findsWidgets);
    await tap(tester, find.text('Filters'));
    expect(find.text('Service'), findsOneWidget);
    // The Staff column, and no Staff filter.
    expect(find.text('Staff'), findsOneWidget);
  });

  testWidgets('in the app: the sales and people on this device', (
    tester,
  ) async {
    final at = DateTime.now();
    final user = testUser(name: 'Ada', lastName: 'Obi');
    UserProvider().usersMain.add(user);
    addTearDown(() => UserProvider().usersMain.remove(user));
    await real(tester, () async {
      await MainReceiptFunc().createReceipt(
        receipt('live-1', [
          done('Braids', value: 8000, savedName: 'Ada Saved'),
          done('Wash', staff: null, value: 300, status: 'no_show'),
        ], at: at),
      );
      await ReceiptsProvider().loadReceiptsOffline(1);
    });
    await tester.runAsync(() async {
      await pumpSales(
        tester,
        ChangeNotifierProvider<SubStaffProvider>.value(
          value: SubStaffProvider(),
          child: const StaffServicesPage(),
        ),
        size: const Size(1400, 900),
      );
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await settle(tester);
    // Their name now, not the one saved on the line.
    expect(find.text('Ada Obi'), findsOneWidget);
    expect(find.text('1 staff'), findsOneWidget);
    expect(find.text('Unassigned'), findsNothing);
    expect(find.textContaining('8,000'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  group('the Staff Report button', () {
    for (final isDesktop in [true, false]) {
      testWidgets('opens on its period while Services is on '
          '(${isDesktop ? 'desktop' : 'mobile'})', (tester) async {
        final base = fakeStaffEnv();
        final opened = <ReceiptsReportPeriod>[];
        var on = true;
        StaffReportEnv env() => StaffReportEnv(
          access: base.access,
          source: base.source,
          load: base.load,
          signature: base.signature,
          listen: base.listen,
          money: base.money,
          openAnalysis: base.openAnalysis,
          openReceipt: base.openReceipt,
          openInvoice: base.openInvoice,
          openOrder: base.openOrder,
          openPurchase: base.openPurchase,
          openExpense: base.openExpense,
          openReceiptsTable: base.openReceiptsTable,
          openInvoiceTable: base.openInvoiceTable,
          openOrderTable: base.openOrderTable,
          openPurchaseTable: base.openPurchaseTable,
          openExpensesTable: base.openExpensesTable,
          openServices: (_, period) async => opened.add(period),
          usesServices: () => on,
        );
        final day = ReceiptsReportPeriod.day(oct(17));
        await pumpSales(
          tester,
          StaffReportTableView(
            isDesktop: isDesktop,
            initialPeriod: day,
            env: env(),
          ),
          size: Size(isDesktop ? 1400 : 360, 900),
        );
        if (!isDesktop) await tap(tester, find.text('View'));
        await tap(tester, find.text('Services by Staff'));
        expect(opened.single.start, day.start);
        expect(tester.takeException(), isNull);

        on = false;
        await tap(tester, find.text('Filters'));
        expect(find.text('Services by Staff'), findsNothing);
      });
    }
  });
}
