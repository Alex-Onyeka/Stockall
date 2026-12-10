import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/constants/calculations.dart' show formatMoneyBig;
import 'package:stockall/local_database/item_history/item_histories_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/pages/report/general_report/class/general_report_logic.dart';
import 'package:stockall/pages/report/invoice_report/invoice_report_table/class/invoice_report_table_logic.dart';
import 'package:stockall/pages/report/items_report_/item_history_report/class/item_history_report_logic.dart';
import 'package:stockall/pages/report/items_report_/items_report_analysis/class/items_report_analysis_logic.dart';
import 'package:stockall/pages/report/items_report_/items_report_main/class/items_report_main_logic.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_analysis/class/item_sales_analysis_logic.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_analysis/components/item_sales_analysis_view.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_report_main/class/item_sales_report_logic.dart';
import 'package:stockall/pages/report/sales_report_/item_sales_report_main/components/item_sales_report_main_view.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_summary/class/receipts_report_summary_logic.dart';
import 'package:stockall/providers/receipts_provider.dart';

import '../customer_report_fixtures.dart' as customers;
import '../hotel_screen_harness.dart';
import '../item_sales_analysis_export_spec_test.dart' as analysis_export;
import '../item_sales_export_spec_test.dart' as sales_export;
import '../item_sales_report_logic_test.dart' show receipt, run;
import '../report_export_screen_harness.dart' show settleReportScreen;
import '../staff_report_fixtures.dart' as staff;
import 'service_sale_fixtures.dart';

// Phase 5: services in the reports.
//
// Consultation: ₦5,000 per hour, cost ₦2,000 per hour.
// Managed Soda: ₦500 a bottle, cost ₦300.
//
// The mixed receipt: 2 Soda (₦1,000, cost ₦600) and 2 hours of
// Consultation (₦10,000, cost ₦4,000) = ₦11,000, profit ₦6,400.
// The items-only receipt: 1 Soda (₦500, cost ₦300).
// The services-only receipt: 1 hour (₦5,000, cost ₦2,000).
//
// Both:     revenue 16,500, cost 6,900, profit 9,600.
// Items:    revenue  1,500, cost   900, profit   600.
// Services: revenue 15,000, cost 6,000, profit 9,000.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  var n = 0;
  List<TempProductSaleRecord> lines({
    required String receiptUuid,
    double soda = 0,
    double hours = 0,
    DateTime? at,
    String? invoiceUuid,
  }) {
    final records = sales.buildSaleRecords(
      cartItems: [
        if (soda > 0) sodaLine(soda, uuid: 'rpt-soda-${n++}'),
        if (hours > 0)
          serviceCartLine(
            service: consultation(),
            quantity: hours,
            uuid: 'rpt-svc-${n++}',
          ),
      ],
      createdAt: at ?? DateTime(2026, 10, 17, 12),
      shopId: 1,
      staffId: 'staff-a',
      staffName: 'Ada',
      customerUuid: null,
      customerName: null,
      departmentName: null,
      departmentUuid: null,
      receiptUuid: receiptUuid,
    );
    for (final r in records) {
      r.invoiceUuid = invoiceUuid;
    }
    return records;
  }

  TempMainReceipt sale(
    String uuid, {
    double soda = 0,
    double hours = 0,
    DateTime? at,
  }) {
    final items = lines(receiptUuid: uuid, soda: soda, hours: hours, at: at);
    final total = items.fold<double>(0, (sum, l) => sum + l.revenue);
    return receipt(
      uuid: uuid,
      barcode: uuid.replaceAll(RegExp(r'\D'), ''),
      createdAt: at,
      cash: total,
      items: items,
    );
  }

  List<TempMainReceipt> receipts({DateTime? at}) => [
    sale('r-mixed-0001', soda: 2, hours: 2, at: at),
    sale('r-items-0002', soda: 1, at: at),
    sale('r-svc-0003', hours: 1, at: at),
  ];

  List<ItemSalesRow> rowsOf(List<TempMainReceipt> receipts) =>
      ItemSalesRowBuilder.buildAll(
        receipts: receipts,
        legacySales: const [],
        productsByUuid: {sodaUuid: managedSoda()},
        categoryNameByUuid: const {},
      );

  ItemSalesFilters kind(ItemSalesKindFilter k) =>
      ItemSalesFilters(kindFilter: k);

  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  group('the sold lines', () {
    test('a service line costs its cost per hour times the hours', () {
      final mixed = lines(receiptUuid: 'r-cost', soda: 2, hours: 2.5);
      final service = mixed.singleWhere((l) => l.isServiceLine);
      final soda = mixed.singleWhere((l) => !l.isServiceLine);
      expect(service.quantity, 2.5);
      expect(service.revenue, 12500);
      expect(service.costPrice, 5000);
      expect(soda.revenue, 1000);
      expect(soda.costPrice, 600);
    });
  });

  group('Item Sales: the Items / Services filter', () {
    final expected = {
      ItemSalesKindFilter.both: (
        rows: 4,
        revenue: 16500.0,
        cost: 6900.0,
        profit: 9600.0,
      ),
      ItemSalesKindFilter.items: (
        rows: 2,
        revenue: 1500.0,
        cost: 900.0,
        profit: 600.0,
      ),
      ItemSalesKindFilter.services: (
        rows: 2,
        revenue: 15000.0,
        cost: 6000.0,
        profit: 9000.0,
      ),
    };

    test('Both is the default', () {
      expect(ItemSalesFilters().kindFilter, ItemSalesKindFilter.both);
      expect(ItemSalesFilters().activeCount, 0);
      expect(kind(ItemSalesKindFilter.services).activeCount, 1);
      expect(
        ItemSalesKindFilter.values.map((k) => k.label),
        ['Both', 'Items', 'Services'],
      );
    });

    for (final entry in expected.entries) {
      test('${entry.key.label}: rows, revenue, cost and profit', () {
        final rows = run(rowsOf(receipts()), filters: kind(entry.key));
        final page = ItemSalesQuery.paginate(rows, 1);
        expect(rows, hasLength(entry.value.rows));
        expect(page.totalRevenue, entry.value.revenue);
        expect(page.totalCost, entry.value.cost);
        expect(page.totalProfit, entry.value.profit);
        expect(page.totalProfit, page.totalRevenue - page.totalCost);
        switch (entry.key) {
          case ItemSalesKindFilter.items:
            expect(rows.every((r) => !r.isService), isTrue);
          case ItemSalesKindFilter.services:
            expect(rows.every((r) => r.isService), isTrue);
          case ItemSalesKindFilter.both:
            expect(rows.where((r) => r.isService), hasLength(2));
        }
      });

      test('${entry.key.label}: the analysis stats follow the filter', () {
        final rows = run(rowsOf(receipts()), filters: kind(entry.key));
        final stats = ItemSalesAnalysisBuilder.stats(rows);
        expect(stats.totalLines, entry.value.rows);
        expect(stats.totalRevenue, entry.value.revenue);
        expect(stats.totalProfit, entry.value.profit);
      });
    }

    test('a service row is in the "Services" category, not a deleted '
        'item', () {
      final rows = rowsOf(receipts());
      final service = rows.firstWhere((r) => r.isService);
      final soda = rows.firstWhere((r) => !r.isService);
      expect(service.categoryLabel, 'Services');
      expect(soda.categoryLabel, isNot('Services'));

      final deleted = ItemSalesFilters(categoryKey: itemSalesDeletedItemKey);
      expect(run(rows, filters: deleted), isEmpty);
      final services = ItemSalesFilters(categoryKey: itemSalesServicesKey);
      expect(run(rows, filters: services), hasLength(2));

      final categories = ItemSalesAnalysisBuilder.categories(rows);
      expect(categories.map((g) => g.label), contains('Services'));
      expect(
        categories.map((g) => g.key),
        isNot(contains(itemSalesDeletedItemKey)),
      );
    });
  });

  group('exports follow the filter and say which was used', () {
    for (final k in ItemSalesKindFilter.values) {
      test('item sales export: ${k.label}', () {
        final filters = kind(k);
        final rows = run(rowsOf(receipts()), filters: filters);
        final spec = sales_export.specFor(rows, filters: filters);
        expect(
          [for (final x in spec.filters) '${x.label}: ${x.value}'],
          contains('Items/Services: ${k.label}'),
        );
        final t = sales_export.tableOf(spec);
        expect(t.rows, hasLength(rows.length));
        final page = ItemSalesQuery.paginate(rows, 1);
        expect(t.totals![t.indexOf('revenue')].raw, page.totalRevenue);
        expect(t.totals![t.indexOf('profit')].raw, page.totalProfit);
        expect(t.totals![t.indexOf('costPrice')].raw, page.totalCost);
      });

      test('item sales analysis export: ${k.label}', () {
        final filters = kind(k);
        final rows = run(rowsOf(receipts()), filters: filters);
        final spec = analysis_export.specFor(rows, filters: filters);
        expect(
          [for (final x in spec.filters) '${x.label}: ${x.value}'],
          contains('Items/Services: ${k.label}'),
        );
        final stats = ItemSalesAnalysisBuilder.stats(rows);
        final m = analysis_export.statsOf(spec);
        expect(m['Total Revenue']!.raw, stats.totalRevenue);
        expect(m['Total Profit/Loss']!.raw, stats.totalProfit);
      });
    }

    test('the Services export total is the services alone', () {
      final filters = kind(ItemSalesKindFilter.services);
      final rows = run(rowsOf(receipts()), filters: filters);
      final t = sales_export.tableOf(
        sales_export.specFor(rows, filters: filters),
      );
      expect(t.totals![t.indexOf('revenue')].raw, 15000);
      expect(t.totals![t.indexOf('profit')].raw, 9000);
    });
  });

  group('product records and item history skip services', () {
    test('Items Report Analysis: a service named like an item is not '
        'that item\'s sale', () {
      // A service sold under the item's own name.
      final named = lines(receiptUuid: 'r-named', soda: 1, hours: 2);
      final service = named.singleWhere((l) => l.isServiceLine)
        ..productName = 'Managed Soda';
      expect(service.isServiceLine, isTrue);

      final itemRows = ItemsReportRowBuilder.buildAll(
        products: [managedSoda()],
        categories: const [],
      );
      final soda = ItemsReportAnalysisBuilder.computePerformance(
        rows: itemRows,
        salesRecords: named,
        period: ItemAnalysisPeriod.allTime,
        businessNow: DateTime(2026, 10, 17),
      ).single;
      expect(soda.salesCount, 1);
      expect(soda.unitsSold, 1);
      expect(soda.salesRevenue, 500);
      expect(soda.realizedProfit, 200);

      // With no sale of the item itself, the match falls back to the
      // name: the service must not be found there either.
      final onlyService = ItemsReportAnalysisBuilder.computePerformance(
        rows: itemRows,
        salesRecords: [service],
        period: ItemAnalysisPeriod.allTime,
        businessNow: DateTime(2026, 10, 17),
      ).single;
      expect(onlyService.salesCount, 0);
      expect(onlyService.salesRevenue, 0);
    });

    testWidgets('item history: a mixed sale writes the item\'s history '
        'and none for the service', (tester) async {
      final before = ItemHistoriesFunc().getItemHistories().length;
      await real(tester, () async {
        await storeCart(
          cart(
            'aaaa5555-0000-0000-0000-000000000005',
            items: [
              sodaLine(2),
              serviceCartLine(service: consultation(), quantity: 2),
            ],
          ),
        );
      });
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
      final res = await real(
        tester,
        () => sales.checkoutMain(
          context: context,
          salesCartItem: sales.currentCart(),
          shopId: 1,
          payments: cash(11000),
        ),
      );
      expect(res?.receipt, isNotNull);

      final all = ItemHistoriesFunc().getItemHistories();
      expect(all.length, before + 1);
      final report = ItemHistoryReportQuery.filterAndSort(
        rows: all,
        filters: ItemHistoryReportFilters(),
        sortField: ItemHistorySortField.createdAt,
        ascending: false,
        departmentsEnabled: false,
      );
      expect(report.where((h) => h.itemUuid == sodaUuid), isNotEmpty);
      expect(report.where((h) => h.itemUuid == consultUuid), isEmpty);
    });
  });

  group('receipt-level reports count a mixed receipt once', () {
    TempMainReceipt mixed() => sale('r-once-0009', soda: 2, hours: 2);

    test('Receipts Report: one row, ₦11,000, profit ₦6,400', () {
      final rows = ReceiptsReportRowBuilder.buildAll(
        receipts: [mixed()],
        legacySales: const [],
      );
      expect(rows, hasLength(1));
      expect(rows.single.revenue, 11000);
      expect(rows.single.lineRevenue, 11000);
      expect(rows.single.profit, 6400);
      expect(rows.single.items, 4);
      final page = ReceiptsReportQuery.paginate(rows, 1);
      expect(page.totalRevenue, 11000);
      expect(page.totalProfit, 6400);
    });

    test('Receipt Report Summary', () {
      final rows = ReceiptsReportRowBuilder.buildAll(
        receipts: [mixed()],
        legacySales: const [],
      );
      final stats = ReceiptsSummaryBuilder.stats(rows);
      expect(stats.totalReceipts, 1);
      expect(stats.totalRevenue, 11000);
      expect(stats.knownProfit, 6400);
    });

    test('General Report', () {
      final figures = GeneralReportFigures.build(
        receiptRows: ReceiptsReportRowBuilder.buildAll(
          receipts: [mixed()],
          legacySales: const [],
        ),
        purchaseRows: const [],
        expenses: const [],
        period: const ReceiptsReportPeriod.allTime(),
        profitVisible: true,
      );
      expect(figures.receiptCount, 1);
      expect(figures.totalRevenue, 11000);
      expect(figures.grossProfit, 6400);
    });

    test('Staff Report', () {
      final base = staff.buildStaffBase(
        staff: [staff.testUser()],
        receipts: [mixed()],
      );
      final row = staff.staffRowFor(base, 'staff-a');
      expect(row.receiptCount, 1);
      expect(row.receiptSales, 11000);
    });

    test('Customer Report', () {
      final items = lines(receiptUuid: 'r-cust-0010', soda: 2, hours: 2);
      final base = customers.buildBase(
        receipts: [
          customers.testReceipt(uuid: 'r-cust-0010', cash: 11000, items: items),
        ],
      );
      final row = customers.rowFor(base, 'cust-1');
      expect(row.receiptPurchases, 11000);
      expect(row.revenue, 11000);
    });

    test('Invoice Report: an invoice with a service, counted once', () {
      final items = lines(
        receiptUuid: 'r-inv',
        soda: 2,
        hours: 2,
        invoiceUuid: 'inv-svc-0011',
      );
      final rows = InvoiceReportRowBuilder.buildAll(
        invoices: [
          customers.testInvoice(uuid: 'inv-svc-0011', total: 11000, items: items),
        ],
        allReceipts: const [],
        allProductSales: const [],
        customerMap: const {},
      );
      expect(rows, hasLength(1));
      expect(rows.single.invoiceTotal, 11000);
      expect(rows.single.cost, 4600);
      expect(rows.single.profit, 6400);
    });
  });

  group('on screen', () {
    // Today's three receipts, as the report reads them on the device.
    // Stored before any view is pumped: a view logs as it loads, and
    // a log on the fake clock would hang later saves.
    setUpAll(() async {
      await MainReceiptFunc().clearReceipts();
      for (final r in receipts(at: DateTime.now())) {
        await MainReceiptFunc().createReceipt(r);
      }
      await ReceiptsProvider().loadReceiptsOffline(1);
    });

    // Until the view has loaded (the real clock: the load reads the
    // device and checks the connection).
    Future<void> settleLoad(WidgetTester tester) async {
      for (var i = 0; i < 60; i++) {
        await settleReportScreen(tester);
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          return;
        }
      }
    }

    // Pumped on the real clock, so the view's load (which logs) ends
    // there; a log left on the fake clock would hang the next view's
    // load.
    Future<void> pumpReport(WidgetTester tester, Widget view, Size size) async {
      await tester.runAsync(
        () => pumpSales(tester, Scaffold(body: view), size: size),
      );
      await settleLoad(tester);
    }

    Finder popupOption(String label) => find.descendant(
      of: find.byWidgetPredicate(
        (w) => w.runtimeType.toString().startsWith(
          '_ReportSearchableDropdownPopup',
        ),
      ),
      matching: find.text(label),
    );

    Future<void> pickServices(WidgetTester tester) async {
      final view = find.text('View');
      if (view.evaluate().isNotEmpty) {
        await tester.tap(view.first);
        await settleReportScreen(tester);
      }
      await tester.tap(find.text('Filters').first);
      await settleReportScreen(tester);
      final dropdown = find.byKey(const ValueKey('itemSalesKindFilter'));
      await tester.ensureVisible(dropdown);
      await tester.pump();
      await tester.tap(dropdown);
      await settleReportScreen(tester);
      await tester.tap(popupOption('Services'));
      await settleReportScreen(tester);
    }

    String money(WidgetTester tester, Type view, double amount) =>
        formatMoneyBig(amount: amount, context: tester.element(find.byType(view)));

    // The phone size of the other report screen tests: at 360 x 740,
    // with the filter panel open, any active filter's chips squeeze
    // the table (already so before services).
    const reportPhone = Size(500, 900);
    for (final size in [reportPhone, desktop]) {
      final where = size == reportPhone ? 'mobile' : 'desktop';
      final isDesktop = size != reportPhone;

      testWidgets('Item Sales Report: Services leaves the items out and '
          'totals the services ($where)', (tester) async {
        await pumpReport(
          tester,
          ItemSalesReportMainView(isDesktop: isDesktop),
          size,
        );
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Managed Soda'), findsWidgets);
        expect(
          find.textContaining(money(tester, ItemSalesReportMainView, 16500)),
          findsWidgets,
        );

        await pickServices(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Items/Services: Services'), findsOneWidget);
        expect(find.textContaining('Managed Soda'), findsNothing);
        expect(find.textContaining('Consultation'), findsWidgets);
        // The total row: the services' revenue (profit is checked in
        // the logic tests; the harness user can't see cost).
        expect(
          find.textContaining(money(tester, ItemSalesReportMainView, 15000)),
          findsWidgets,
        );
        expect(
          find.textContaining(money(tester, ItemSalesReportMainView, 16500)),
          findsNothing,
        );
      });

      testWidgets('Item Sales Analysis: Services changes the totals '
          '($where)', (tester) async {
        await pumpReport(
          tester,
          ItemSalesAnalysisView(isDesktop: isDesktop),
          size,
        );
        expect(tester.takeException(), isNull);
        expect(
          find.textContaining(money(tester, ItemSalesAnalysisView, 16500)),
          findsWidgets,
        );

        await pickServices(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Items/Services: Services'), findsOneWidget);
        expect(
          find.textContaining(money(tester, ItemSalesAnalysisView, 15000)),
          findsWidgets,
        );
        expect(
          find.textContaining(money(tester, ItemSalesAnalysisView, 16500)),
          findsNothing,
        );
      });
    }
  });
}
