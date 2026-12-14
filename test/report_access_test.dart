import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/report_list_tile.dart';
import 'package:stockall/pages/report/customer_report/customer_account_transactions/customer_account_transactions_page.dart';
import 'package:stockall/pages/report/customer_report/customer_analysis/customer_analysis_page.dart';
import 'package:stockall/pages/report/customer_report/customer_report_table/components/customer_report_table_view.dart';
import 'package:stockall/pages/report/customer_report/customer_report_table/customer_report_table_page.dart';
import 'package:stockall/pages/report/customer_report/customer_reward_earnings/customer_reward_earnings_page.dart';
import 'package:stockall/pages/report/error_log/error_log.dart';
import 'package:stockall/pages/report/events_log/events_log.dart';
import 'package:stockall/pages/report/expenses_report/expenses_report_page.dart';
import 'package:stockall/pages/report/expenses_report/expenses_report_table/expenses_report_table_page.dart';
import 'package:stockall/pages/report/expenses_report/expenses_summary/expenses_summary_page.dart';
import 'package:stockall/pages/report/general_report/components/general_report_departments_section.dart';
import 'package:stockall/pages/report/general_report/components/general_report_view.dart';
import 'package:stockall/pages/report/general_report/general_report_page.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_analysis/bookings_report_analysis_page.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/bookings_report_main_page.dart';
import 'package:stockall/pages/report/hotel_report_/hotel_report/hotel_report_page.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_analysis/rooms_report_analysis_page.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/rooms_report_main_page.dart';
import 'package:stockall/pages/report/invoice_credit_report/invoice_credit_report_page.dart';
import 'package:stockall/pages/report/invoice_report/invoice_report_table/class/invoice_report_table_logic.dart';
import 'package:stockall/pages/report/invoice_report/invoice_report_table/invoice_report_table_page.dart';
import 'package:stockall/pages/report/invoice_report/invoice_summary/invoice_summary_page.dart';
import 'package:stockall/pages/report/items_report_/item_history_report/item_history_report_page.dart';
import 'package:stockall/pages/report/items_report_/item_history_summary/item_history_summary_page.dart';
import 'package:stockall/pages/report/items_report_/items_report/items_report_page.dart';
import 'package:stockall/pages/report/items_report_/items_report_analysis/items_report_analysis_page.dart';
import 'package:stockall/pages/report/items_report_/items_report_main/items_report_main_page.dart';
import 'package:stockall/pages/report/order_report/order_report_page.dart';
import 'package:stockall/pages/report/order_report/order_report_table/order_report_table_page.dart';
import 'package:stockall/pages/report/order_report/order_summary/order_summary_page.dart';
import 'package:stockall/pages/report/production_report/material_history_summary/material_history_summary_page.dart';
import 'package:stockall/pages/report/production_report/material_history_table/material_history_table_page.dart';
import 'package:stockall/pages/report/production_report/materials_analysis/materials_analysis_page.dart';
import 'package:stockall/pages/report/production_report/materials_table/materials_table_page.dart';
import 'package:stockall/pages/report/production_report/produced_item_history_summary/produced_item_history_summary_page.dart';
import 'package:stockall/pages/report/production_report/produced_item_history_table/produced_item_history_table_page.dart';
import 'package:stockall/pages/report/production_report/produced_items_analysis/produced_items_analysis_page.dart';
import 'package:stockall/pages/report/production_report/produced_items_table/produced_items_table_page.dart';
import 'package:stockall/pages/report/production_report/production_records_table/production_records_table_page.dart';
import 'package:stockall/pages/report/production_report/production_report_page.dart';
import 'package:stockall/pages/report/production_report/production_summary/production_summary_page.dart';
import 'package:stockall/pages/report/production_report/usage_records_table/usage_records_table_page.dart';
import 'package:stockall/pages/report/production_report/usage_summary/usage_summary_page.dart';
import 'package:stockall/pages/report/purchase_report/purchase_item_analysis/purchase_item_analysis_page.dart';
import 'package:stockall/pages/report/purchase_report/purchase_item_report/purchase_item_report_page.dart';
import 'package:stockall/pages/report/purchase_report/purchase_report_page.dart';
import 'package:stockall/pages/report/purchase_report/purchase_report_table/purchase_report_table_page.dart';
import 'package:stockall/pages/report/purchase_report/purchase_summary/purchase_summary_page.dart';
import 'package:stockall/pages/report/report_page.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_analysis/item_sales_analysis_page.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_report_main/item_sales_report_main_page.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/receipts_report_main_page.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_summary/receipts_report_summary_page.dart';
import 'package:stockall/pages/report/sales_report_/sales_report/sales_report_page.dart';
import 'package:stockall/pages/report/sales_report_/session_reports_page.dart';
import 'package:stockall/pages/report/services_report_/service_analysis_report_page.dart';
import 'package:stockall/pages/report/services_report_/service_table_report_page.dart';
import 'package:stockall/pages/report/services_report_/services_report_page.dart';
import 'package:stockall/pages/report/staff_report/staff_analysis/staff_analysis_page.dart';
import 'package:stockall/pages/report/staff_report/staff_expenses/staff_expenses_page.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/components/staff_report_table_view.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/staff_report_table_page.dart';
import 'package:stockall/pages/report/storage_items_report_/storage_item_history_report/storage_item_history_report_page.dart';
import 'package:stockall/pages/report/storage_items_report_/storage_item_history_summary/storage_item_history_summary_page.dart';
import 'package:stockall/pages/report/storage_items_report_/storage_report/storage_report_page.dart';
import 'package:stockall/pages/report/storage_items_report_/storage_report_analysis/storage_report_analysis_page.dart';
import 'package:stockall/pages/report/storage_items_report_/storage_report_main/storage_report_main_page.dart';
import 'package:stockall/pages/report/supplier_report/supplier_analysis/supplier_analysis_page.dart';
import 'package:stockall/pages/report/supplier_report/supplier_report_table/supplier_report_table_page.dart';
import 'package:stockall/providers/app_version_provider.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/drafts_provider.dart';
import 'package:stockall/providers/error_log_provider.dart';
import 'package:stockall/providers/events_log_provider.dart';
import 'package:stockall/providers/expenses_provider.dart';
import 'package:stockall/providers/production_folder/materials_usage_provider.dart';
import 'package:stockall/providers/production_folder/production_record_provider.dart';
import 'package:stockall/providers/purchase_provider.dart';
import 'package:stockall/providers/report_provider.dart';
import 'package:stockall/providers/service_categories_provider.dart';
import 'package:stockall/providers/service_records_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/suppliers_provider.dart';
import 'package:stockall/services/report_access.dart';

import 'hotel_screen_harness.dart';

// Who sees which report (lib/services/report_access.dart): the Reports
// page's tiles, the report pages and the links between them, each with
// and without the report's permission, at phone and desktop width. The
// last group checks that 20261215130000_report_permissions.sql leaves
// everyone with the reports they see today.

final _a = Authorizations();

void _setAccess(List<String> access) {
  currentUser().access
    ..clear()
    ..addAll(access);
}

// The Reports page's tile for each report. Receipts and item sales have
// no tile of their own: they are on the Sales Report page.
const _tiles = {
  ReportId.general: 'General Report',
  ReportId.sessions: 'Business Sessions Report',
  ReportId.items: 'Items Report',
  ReportId.hotel: 'Hotel Report',
  ReportId.services: 'Services Report',
  ReportId.storage: 'Storage Report',
  ReportId.production: 'Production Report',
  ReportId.sales: 'Sales Report',
  ReportId.invoices: 'Invoice/Credit Report',
  ReportId.orders: 'Order Report',
  ReportId.purchases: 'Purchase Report',
  ReportId.suppliers: 'Supplier Report',
  ReportId.customers: 'Customer Report',
  ReportId.staff: 'Staff Report',
  ReportId.expenses: 'Expenses Report',
  ReportId.eventsLog: 'Events Log',
  ReportId.errorLog: 'Error Log',
};

// Every page that opens without building a State first.
final _pages = <ReportId, List<StatelessWidget>>{
  ReportId.general: [const GeneralReportPage()],
  ReportId.sessions: [const SessionReportsPage()],
  ReportId.items: [
    const ItemsReportPage(),
    const ItemsReportMainPage(),
    const ItemsReportAnalysisPage(),
    const ItemHistoryReportPage(),
    const ItemHistorySummaryPage(),
  ],
  ReportId.hotel: [
    const HotelReportPage(),
    const RoomsReportMainPage(),
    const RoomsReportAnalysisPage(),
    const BookingsReportMainPage(),
    const BookingsReportAnalysisPage(),
  ],
  ReportId.storage: [
    const StorageReportPage(),
    const StorageReportMainPage(),
    const StorageReportAnalysisPage(),
    const StorageItemHistoryReportPage(),
    const StorageItemHistorySummaryPage(),
  ],
  ReportId.production: [
    const ProductionReportPage(),
    const MaterialsTablePage(),
    const MaterialsAnalysisPage(),
    const MaterialHistoryTablePage(),
    const MaterialHistorySummaryPage(),
    const UsageRecordsTablePage(),
    const UsageSummaryPage(),
    const ProducedItemsTablePage(),
    const ProducedItemsAnalysisPage(),
    const ProducedItemHistoryTablePage(),
    const ProducedItemHistorySummaryPage(),
    const ProductionRecordsTablePage(),
    const ProductionSummaryPage(),
  ],
  ReportId.sales: [const SalesReportPage()],
  ReportId.receiptSales: [
    const ReceiptsReportMainPage(),
    const ReceiptsReportSummaryPage(),
  ],
  ReportId.itemSales: [
    const ItemSalesReportMainPage(),
    const ItemSalesAnalysisPage(),
  ],
  ReportId.invoices: [
    const InvoiceCreditReportPage(),
    const InvoiceReportTablePage(),
    const InvoiceSummaryPage(),
  ],
  ReportId.orders: [
    const OrderReportPage(),
    const OrderReportTablePage(),
    const OrderSummaryPage(),
  ],
  ReportId.purchases: [
    const PurchaseReportPage(),
    const PurchaseReportTablePage(),
    const PurchaseSummaryPage(),
    const PurchaseItemReportPage(),
    const PurchaseItemAnalysisPage(),
  ],
  ReportId.suppliers: [
    const SupplierReportTablePage(),
    const SupplierAnalysisPage(supplierKey: 'sup-1'),
  ],
  ReportId.customers: [
    const CustomerReportTablePage(),
    CustomerAnalysisPage(customer: customerFixture()),
    CustomerRewardEarningsPage(customer: customerFixture()),
    CustomerAccountTransactionsPage(customer: customerFixture()),
  ],
  ReportId.staff: [
    const StaffReportTablePage(),
    const StaffAnalysisPage(staffKey: 'staff-a'),
    const StaffExpensesPage(staffKey: 'staff-a'),
  ],
  ReportId.expenses: [
    const ExpensesReportPage(),
    const ExpensesReportTablePage(),
    const ExpensesSummaryPage(),
  ],
};

// The pages with a State, or that read a provider first, so they have to
// be pumped.
final _pumpedPages = <(ReportId, Widget)>[
  (ReportId.services, const ServicesReportPage()),
  (
    ReportId.sessions,
    SessionDetailReportPage(
      session: BusinessSession(
        uuid: 'session-1',
        shopId: 1,
        openedAt: DateTime(2026, 12, 1, 8),
      ),
    ),
  ),
  (ReportId.services, const ServiceTableReportPage()),
  (ReportId.services, const ServiceAnalysisReportPage()),
  (ReportId.eventsLog, const EventsLog()),
  (ReportId.errorLog, const ErrorLog()),
];

class _LastRoute extends NavigatorObserver {
  Route<dynamic>? route;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    this.route = route;
  }
}

Future<void> _pump(WidgetTester tester, Widget page, {Size size = phone}) =>
    pumpHotel(
      tester,
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AppVersionProvider>(
            create: (_) => AppVersionProvider(),
          ),
          ChangeNotifierProvider<ServiceCategoriesProvider>.value(
            value: ServiceCategoriesProvider(),
          ),
          ChangeNotifierProvider<BusinessSessionProvider>.value(
            value: BusinessSessionProvider(),
          ),
          ChangeNotifierProvider<DraftsProvider>.value(
            value: DraftsProvider(),
          ),
          ChangeNotifierProvider<ErrorLogProvider>.value(
            value: ErrorLogProvider(),
          ),
          ChangeNotifierProvider<ReportProvider>(
            create: (_) => ReportProvider(),
          ),
          ChangeNotifierProvider<EventsLogProvider>.value(
            value: EventsLogProvider(),
          ),
          ChangeNotifierProvider<ServiceRecordsProvider>.value(
            value: ServiceRecordsProvider(),
          ),
          ChangeNotifierProvider<ExpensesProvider>.value(
            value: ExpensesProvider(),
          ),
          ChangeNotifierProvider<PurchaseProvider>.value(
            value: PurchaseProvider(),
          ),
          ChangeNotifierProvider<SuppliersProvider>.value(
            value: SuppliersProvider(),
          ),
          ChangeNotifierProvider<ProductionRecordsProvider>.value(
            value: ProductionRecordsProvider(),
          ),
          ChangeNotifierProvider<MaterialsUsageProvider>.value(
            value: MaterialsUsageProvider(),
          ),
        ],
        child: page,
      ),
      size: size,
    );

// What [page] builds, without drawing it.
Widget _built(StatelessWidget page, BuildContext context) =>
    // ignore: invalid_use_of_protected_member
    page.build(context);

const _widths ={'phone': phone, 'desktop': Size(1400, 900)};

Set<String> _tilesShown(WidgetTester tester) =>
    tester
        .widgetList<ReportListTile>(find.byType(ReportListTile))
        .map((t) => t.title)
        .toSet();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    // Every setting a tile depends on is on (the plan already is).
    final shop = ShopProvider().userShop()!;
    shop.manageServices = true;
    shop.manageProductions = true;
    shop.manageInventoryStorage = true;
    shop.enableBusinessSessions = true;
  });
  tearDownAll(tearDownHotelHarness);
  setUp(() => _setAccess(const []));

  group('tiles', () {
    for (final MapEntry(key: name, value: size) in _widths.entries) {
      testWidgets('$name: none without a report permission', (tester) async {
        _setAccess([_a.viewReports, _a.viewSales, _a.makeSale]);
        await _pump(tester, const ReportPage(), size: size);
        expect(_tilesShown(tester), isEmpty);
      });

      testWidgets('$name: each permission shows its own tile', (tester) async {
        for (final MapEntry(key: report, value: title) in _tiles.entries) {
          for (final permission in reportPermissions(report)) {
            _setAccess([permission]);
            await _pump(tester, const ReportPage(), size: size);
            expect(_tilesShown(tester), {title}, reason: permission);
            await tester.pumpWidget(const SizedBox());
          }
        }
      });

      testWidgets('$name: all of them, and none a setting turns off', (
        tester,
      ) async {
        _setAccess([for (final r in ReportId.values) ...reportPermissions(r)]);
        await _pump(tester, const ReportPage(), size: size);
        expect(_tilesShown(tester), _tiles.values.toSet());
        await tester.pumpWidget(const SizedBox());

        final shop = ShopProvider().userShop()!;
        shop.manageServices = false;
        shop.manageProductions = false;
        shop.manageInventoryStorage = false;
        shop.enableBusinessSessions = false;
        shop.manageHotel = false;
        addTearDown(() {
          shop.manageServices = true;
          shop.manageProductions = true;
          shop.manageInventoryStorage = true;
          shop.enableBusinessSessions = true;
          shop.manageHotel = true;
        });
        await _pump(tester, const ReportPage(), size: size);
        expect(
          _tiles.values.toSet().difference(_tilesShown(tester)),
          {
            'Services Report',
            'Production Report',
            'Storage Report',
            'Business Sessions Report',
            'Hotel Report',
          },
        );
      });
    }

    testWidgets('the drawer has Report only when there is one to see', (
      tester,
    ) async {
      Finder reportLink() => find.descendant(
        of: find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == 'DrawerNavItems',
        ),
        matching: find.text('Report'),
      );
      _setAccess([_a.viewReports]);
      await _pump(tester, const ReportPage(), size: const Size(1400, 1600));
      expect(reportLink(), findsNothing);
      await tester.pumpWidget(const SizedBox());

      _setAccess([_a.viewReports, _a.viewStaffReport]);
      await _pump(tester, const ReportPage(), size: const Size(1400, 1600));
      expect(reportLink(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      // View Reports is still needed there.
      _setAccess([_a.viewStaffReport]);
      await _pump(tester, const ReportPage(), size: const Size(1400, 1600));
      expect(reportLink(), findsNothing);
    });
  });

  group('pages', () {
    test('every report has a page here', () {
      expect(
        {..._pages.keys, for (final (report, _) in _pumpedPages) report},
        ReportId.values.toSet(),
      );
    });

    testWidgets('open with the permission, not without it', (tester) async {
      late BuildContext plain;
      late BuildContext linked;
      await _pump(
        tester,
        Column(
          children: [
            Builder(
              builder: (context) {
                plain = context;
                return const SizedBox();
              },
            ),
            ReportLink(
              Builder(
                builder: (context) {
                  linked = context;
                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      );
      for (final MapEntry(key: report, value: pages) in _pages.entries) {
        for (final page in pages) {
          final reason = '${page.runtimeType}';
          // Everything except this report's own.
          _setAccess([
            _a.viewReports,
            _a.viewSales,
            for (final r in ReportId.values) ...reportPermissions(r),
          ]);
          currentUser().access.removeWhere(reportPermissions(report).contains);
          expect(
            _built(page, plain),
            isA<ReportAccessDenied>(),
            reason: reason,
          );
          // From a link, it follows the page it was opened from.
          expect(
            _built(page, linked),
            isNot(isA<ReportAccessDenied>()),
            reason: reason,
          );
          for (final permission in reportPermissions(report)) {
            _setAccess([permission]);
            expect(
              _built(page, plain),
              isNot(isA<ReportAccessDenied>()),
              reason: '$reason, $permission',
            );
          }
        }
      }
    });

    for (final MapEntry(key: name, value: size) in _widths.entries) {
      testWidgets('$name: the pages that have to be drawn', (tester) async {
        for (final (report, page) in _pumpedPages) {
          _setAccess([_a.viewReports]);
          await _pump(tester, page, size: size);
          expect(tester.takeException(), isNull);
          expect(
            find.text('You don\'t have access to this report.'),
            findsOneWidget,
            reason: '${page.runtimeType}',
          );
          await tester.pumpWidget(const SizedBox());

          _setAccess(reportPermissions(report));
          await _pump(tester, page, size: size);
          expect(
            find.byType(ReportAccessDenied),
            findsNothing,
            reason: '${page.runtimeType}',
          );
          // Some refresh the whole app on opening, which needs providers
          // this test doesn't mount.
          expect(
            tester.takeException(),
            anyOf(isNull, isA<ProviderNotFoundException>()),
            reason: '${page.runtimeType}',
          );
          await tester.pumpWidget(const SizedBox());
        }
      });
    }
  });

  group('links from a report the user can open', () {
    // Runs [open] and returns the page it pushed, without drawing it.
    Future<Widget> pushed(
      WidgetTester tester,
      void Function(BuildContext context) open,
    ) async {
      final observer = _LastRoute();
      late BuildContext context;
      await _pump(
        tester,
        Navigator(
          observers: [observer],
          onGenerateRoute:
              (_) => MaterialPageRoute(
                builder: (c) {
                  context = c;
                  return const SizedBox();
                },
              ),
        ),
      );
      open(context);
      final page = (observer.route! as MaterialPageRoute).builder(context);
      await tester.pumpWidget(const SizedBox());
      return page;
    }

    final today = ReceiptsReportPeriod.day(DateTime(2026, 12, 14));

    testWidgets('General Report', (tester) async {
      final env = GeneralReportEnv.live();
      for (final (open, type) in [
        (env.openReceipts, ReceiptsReportMainPage),
        (env.openPurchases, PurchaseReportTablePage),
      ]) {
        final page = await pushed(tester, (c) => open(c, today));
        expect(page, isA<ReportLink>());
        expect((page as ReportLink).child.runtimeType, type);
      }
    });

    testWidgets('General Report department tiles', (tester) async {
      _setAccess([_a.viewGeneralReport]);
      final observer = _LastRoute();
      final opened = <Type>{};
      for (final label in [
        'Sales',
        'Invoices',
        'Orders',
        'Expenses',
        'Purchases',
        'Bookings',
        'Productions',
        'Material Usages',
      ]) {
        await _pump(
          tester,
          Navigator(
            observers: [observer],
            onGenerateRoute:
                (_) => MaterialPageRoute(
                  builder:
                      (_) => Scaffold(
                        body: SingleChildScrollView(
                          child: GeneralReportDepartmentsSection(period: today),
                        ),
                      ),
                ),
          ),
          size: const Size(1400, 900),
        );
        observer.route = null;
        await tester.tap(find.text(label).first);
        final route = observer.route as MaterialPageRoute?;
        expect(route, isNotNull, reason: label);
        final page = route!.builder(tester.element(find.text(label).first));
        expect(page, isA<ReportLink>(), reason: label);
        opened.add((page as ReportLink).child.runtimeType);
        await tester.pumpWidget(const SizedBox());
      }
      expect(opened, {
        ReceiptsReportMainPage,
        InvoiceReportTablePage,
        OrderReportTablePage,
        ExpensesReportTablePage,
        PurchaseReportTablePage,
        BookingsReportMainPage,
        ProductionRecordsTablePage,
        UsageRecordsTablePage,
      });
    });

    testWidgets('Customer and Staff reports', (tester) async {
      // The employee page opens its links through StaffReportEnv too.
      for (final open in <void Function(BuildContext)>[
        (c) => CustomerReportEnv.live().openInvoiceTable(
          c,
          InvoiceReportFilters(),
        ),
        (c) => CustomerReportEnv.live().openAnalysis(
          c,
          customerFixture(),
          today,
        ),
        (c) => StaffReportEnv.live().openInvoiceTable(
          c,
          InvoiceReportFilters(),
        ),
        (c) => StaffReportEnv.live().openExpensesTable(c, 'staff-a', today),
      ]) {
        expect(await pushed(tester, open), isA<ReportLink>());
      }
    });

    testWidgets('a linked page opens without its own permission', (
      tester,
    ) async {
      _setAccess([_a.viewGeneralReport]);
      await _pump(
        tester,
        const ReportLink(ServicesReportPage()),
        size: const Size(1400, 900),
      );
      expect(find.byType(ReportAccessDenied), findsNothing);
      // Only that page: one opened from the Reports page still asks.
      await _pump(tester, const ServicesReportPage());
      expect(find.byType(ReportAccessDenied), findsOneWidget);
    });
  });

  group('the migration', () {
    final sql =
        File(
          'supabase/migrations/20261215130000_report_permissions.sql',
        ).readAsStringSync();
    final start = sql.indexOf('pairs text[][] := array[');
    final body = sql.substring(start, sql.indexOf('];', start));
    final pairs = [
      for (final m in RegExp(r"\['([^']+)','([^']+)'\]").allMatches(body))
        (m.group(1)!, m.group(2)!),
    ];
    final reach = {_a.viewReports, _a.viewSales, _a.makeSale};

    Set<String> migrate(Set<String> access) => {
      ...access,
      if (access.any(reach.contains))
        for (final (has, adds) in pairs)
          if (access.contains(has)) adds,
    };

    // The tiles' conditions before this change, with every shop setting
    // and the plan on.
    Set<ReportId> before(Set<String> x) => {
      if (x.contains(_a.viewGeneralReport)) ...{
        ReportId.general,
        ReportId.sessions,
        ReportId.staff,
        ReportId.eventsLog,
        ReportId.errorLog,
      },
      if (x.contains(_a.viewReceiptSalesReport)) ...{
        ReportId.sessions,
        ReportId.sales,
      },
      if (x.contains(_a.viewItemSalesReport)) ReportId.sales,
      if (x.contains(_a.viewItemsReport)) ReportId.items,
      if (x.contains(_a.viewHotelReport)) ReportId.hotel,
      if (x.contains(_a.viewStorageReport)) ReportId.storage,
      ReportId.services,
      if (x.contains(_a.viewProductions)) ReportId.production,
      if (x.contains(_a.viewInvoiceSalesReport)) ...{
        ReportId.invoices,
        ReportId.orders,
      },
      if (x.contains(_a.managePurchases)) ...{
        ReportId.purchases,
        ReportId.suppliers,
      },
      if (x.contains(_a.viewCustomers) || x.contains(_a.viewCustomersAccount))
        ReportId.customers,
      if (x.contains(_a.employeePage)) ReportId.staff,
      if (x.contains(_a.viewExpenses)) ReportId.expenses,
    };

    test('gives only permissions the app has', () {
      expect(pairs, hasLength(16));
      final known = {
        for (final r in ReportId.values) ...reportPermissions(r),
      };
      for (final (_, adds) in pairs) {
        expect(known, contains(adds));
      }
    });

    test('everyone who reaches Reports today sees the same reports', () {
      final old = [
        ...reach,
        _a.viewGeneralReport,
        _a.viewReceiptSalesReport,
        _a.viewItemSalesReport,
        _a.viewItemsReport,
        _a.viewHotelReport,
        _a.viewStorageReport,
        _a.viewProductions,
        _a.viewInvoiceSalesReport,
        _a.managePurchases,
        _a.viewCustomers,
        _a.viewCustomersAccount,
        _a.employeePage,
        _a.viewExpenses,
      ];
      for (var bits = 0; bits < 1 << old.length; bits++) {
        final access = {
          for (var i = 0; i < old.length; i++)
            if (bits & (1 << i) != 0) old[i],
        };
        final after = migrate(access);
        // Nobody gains anything they can't reach today.
        if (!access.any(reach.contains)) {
          if (after.length != access.length) fail('$access gained $after');
          continue;
        }
        final seen = {
          for (final r in _tiles.keys)
            if (reportPermissions(r).any(after.contains)) r,
        };
        final expected = before(access);
        if (seen.length != expected.length || !seen.containsAll(expected)) {
          fail('$access saw $expected, now sees $seen');
        }
      }
    });
  });
}
