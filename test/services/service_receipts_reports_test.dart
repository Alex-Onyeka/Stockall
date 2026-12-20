import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/service_records/service_records_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/services_report_/service_analysis_report_page.dart';
import 'package:stockall/pages/report/services_report_/service_table_report_page.dart';
import 'package:stockall/pages/report/services_report_/services_report_logic.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_desktop.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart';
import 'package:stockall/pages/services/add_service/add_service_page.dart';
import 'package:stockall/pages/services/sold_services/sold_service_tile.dart';
import 'package:stockall/pages/services/sold_services/sold_services_view.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/service_records_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Where a booking's service and attendant show: the receipt page, the
// service reports and the Sales page's Services view.

ServiceRecord _record(
  String uuid, {
  DateTime? start,
  String? attendantUuid,
  String? attendantName,
  String? oldStaff,
  double amount = 5000,
  double paid = 0,
  DateTime? cancelledAt,
}) {
  final from = start ?? DateTime.now();
  return ServiceRecord(
    uuid: uuid,
    shopId: 1,
    serviceUuid: 'svc-hair',
    serviceName: 'Haircut',
    customerName: 'Customer $uuid',
    start: from,
    end: from.add(const Duration(hours: 1)),
    unitPrice: amount,
    subtotal: amount,
    amount: amount,
    amountPaid: paid,
    cancelledAt: cancelledAt,
    attendantUuid: attendantUuid,
    attendantName: attendantName,
    subStaffName: oldStaff,
    staffId: 'staff-a',
    staffName: 'Cashier',
    createdAt: from,
  );
}

List<ServiceReportRow> _rows(List<ServiceRecord> records) =>
    ServicesReportBuilder.buildRows(
      records: records,
      servicesByUuid: const {},
      moneyOf:
          (r) => serviceRecordMoneyOf(
            record: r,
            receipts: const [],
            invoices: const [],
          ),
      itemsCountOf: (_) => 0,
      categoryNames: const {},
      departmentNames: const {},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpServiceSales();
    await storeShopOffline();
    // A service sold the old way, with no booking.
    final now = DateTime.now();
    await MainReceiptFunc().createReceipt(
      docs.receiptOf(
          cash: 10000,
          originalCost: 10000,
          uuid: 'sale-1',
          createdAt: now,
          salesTypeIndex: 1,
        )
        ..shopId = 1
        ..staffId = 'staff-a'
        ..items = sales.buildSaleRecords(
          cartItems: [
            serviceCartLine(service: consultation(), quantity: 2),
          ],
          createdAt: now,
          shopId: 1,
          staffId: 'staff-a',
          staffName: 'Ada',
          customerUuid: null,
          customerName: null,
          departmentName: null,
          departmentUuid: null,
          receiptUuid: 'sale-1',
        ),
    );
    await ReceiptsProvider().loadReceiptsOffline(1);
  });
  tearDownAll(tearDownHotelHarness);

  setUp(() {
    UserProvider().currentUserMain!.access = [
      Authorizations().viewAllServices,
      Authorizations().viewAllTransactionRecords,
    ];
    ServiceRecordsProvider().recordsMain = [];
  });

  group('reports by attendant', () {
    final records = [
      _record('1', attendantUuid: 'a1', attendantName: 'Ada'),
      _record('2', attendantUuid: 'a1', attendantName: 'Ada', amount: 2000),
      _record('3', attendantUuid: 'a2', attendantName: 'Bola'),
      _record('4', oldStaff: 'Old Name'),
      _record('5'),
    ];

    test('group, filter and search', () {
      final rows = _rows(records);
      final groups = ServicesReportBuilder.groupSummaries(
        rows,
        ServiceReportGroupBy.attendant,
      );
      expect(groups.first.label, 'Ada');
      expect((groups.first.count, groups.first.revenue), (2, 7000));
      expect(groups.map((g) => g.label).toSet(), {
        'Ada',
        'Bola',
        'Old Name',
        'No Attendant',
      });

      expect(ServicesReportBuilder.attendantOptions(rows).map((o) => o.$2), [
        'Ada',
        'Bola',
        'Old Name',
        'No Attendant',
      ]);

      List<String> shown(ServiceReportFilters f) =>
          ServicesReportBuilder.applyFilters(
            rows,
            f,
          ).map((r) => r.record.uuid).toList();
      expect(shown(ServiceReportFilters()..attendantKey = 'a1'), ['1', '2']);
      expect(shown(ServiceReportFilters()..attendantKey = ''), ['5']);
      expect(shown(ServiceReportFilters()..search = 'bola'), ['3']);
      expect((ServiceReportFilters()..attendantKey = '').hasActive, isTrue);
    });

    test('who created it is its own group', () {
      expect(ServiceReportGroupBy.staff.label, 'Created By');
      final groups = ServicesReportBuilder.groupSummaries(
        _rows(records),
        ServiceReportGroupBy.staff,
      );
      expect(groups.single.label, 'Cashier');
    });
  });

  test('dates narrow All and Past, not what is still to be done', () {
    final day = DateTime(2026, 12, 15, 12);
    final records = [
      _record('today', start: day.subtract(const Duration(hours: 3)))
        ..endedAt = day.subtract(const Duration(hours: 2)),
      _record('old', start: day.subtract(const Duration(days: 5))),
      _record('ahead', start: day.add(const Duration(days: 5))),
    ];
    final window = (
      start: DateTime(2026, 12, 15, 4),
      end: DateTime(2026, 12, 16, 4),
    );
    List<String> shown(ServiceRecordListTab tab) =>
        filterServiceRecords(
          records: records,
          tab: tab,
          now: day,
          window: window,
        ).map((r) => r.uuid).toList();
    expect(shown(ServiceRecordListTab.all), ['today']);
    expect(shown(ServiceRecordListTab.past), ['today']);
    expect(shown(ServiceRecordListTab.upcoming), ['ahead']);
    expect(shown(ServiceRecordListTab.unpaid), ['ahead', 'today', 'old']);
  });

  testWidgets('a service\'s units start with time', (tester) async {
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
    // Products don't get them.
    expect(
      ServicePricingConfig.timeUnits.where(returnData().units.contains),
      isEmpty,
    );
    unitsBottomSheet(
      context,
      null,
      firstUnits: ServicePricingConfig.timeUnits,
    );
    await tester.pumpAndSettle();
    final tops = [
      for (final unit in ['Minute', 'Hour', 'Day'])
        tester.getTopLeft(find.text(unit)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(tester.takeException(), isNull);
  });

  for (final (name, size) in [('mobile', narrow), ('desktop', desktop)]) {
    group(name, () {
      testWidgets('a payment receipt shows the booking', (tester) async {
        final record = _record(
          'paid',
          attendantUuid: 'a1',
          attendantName: 'Bola',
        );
        ServiceRecordsProvider().recordsMain = [record];
        final receipt = buildServiceRecordPaymentReceipt(
          uuid: '71112222-3333-4444-5555-666677778888',
          record: record,
          payments: [PaymentEntry(method: PaymentMethods.cash, amount: 2000)],
          createdAt: DateTime.now(),
        );
        final response = CheckoutResponse(receipt: receipt);
        await tester.runAsync(() async {
          await pumpSales(
            tester,
            size == desktop
                ? ReceiptPageDesktop(response: response, isMain: false)
                : ReceiptPageMobile(response: response, isMain: false),
            size: size,
          );
          await Future<void>.delayed(const Duration(milliseconds: 300));
        });
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Service Payment'), findsOneWidget);
        expect(find.text('Haircut'), findsOneWidget);
        expect(find.text('Bola'), findsOneWidget);
        expect(find.text('View Booking'), findsOneWidget);
        // No empty item list or subtotal.
        expect(find.text('Item Record'), findsNothing);
        expect(find.text('Subtotal'), findsNothing);
      });

      testWidgets('older sold services stay beside the bookings', (
        tester,
      ) async {
        ServiceRecordsProvider().recordsMain = [
          _record('now'),
          _record('off', cancelledAt: DateTime.now()),
          _record('old', start: DateTime.now().subtract(const Duration(days: 9))),
        ];
        await pumpSales(
          tester,
          Scaffold(
            body: SoldServicesView(
              theme: ThemeProvider(),
              isDesktop: size == desktop,
            ),
          ),
          size: size,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(SoldServiceTile), findsOneWidget);
        expect(find.text('Sold Without a Booking'), findsOneWidget);
        // 10,000 sold and 5,000 booked; nothing for the cancelled one.
        expect(
          find.textContaining(RegExp(r'15,000.* · 2 records · 1 sold')),
          findsOneWidget,
        );
        await tester.tap(find.text('Unpaid'));
        await tester.pump();
        expect(find.byType(SoldServiceTile), findsNothing);
      });

      testWidgets('the reports show attendants', (tester) async {
        await tester.runAsync(() async {
          // The page reads them back from the device.
          await ServiceRecordsFunc().insertAll([
            _record('1', attendantUuid: 'a1', attendantName: 'Ada'),
            _record('2'),
          ]);
          await pumpSales(tester, const ServiceTableReportPage(), size: size);
          await Future<void>.delayed(const Duration(milliseconds: 600));
        });
        await settle(tester);
        expect(tester.takeException(), isNull);
        expect(find.text('Attendant'), findsOneWidget);
        expect(find.text('Ada'), findsOneWidget);
        expect(find.text('No Attendant'), findsOneWidget);

        await tester.runAsync(() async {
          await tester.pumpWidget(const SizedBox());
          await pumpSales(
            tester,
            const ServiceAnalysisReportPage(),
            size: size,
          );
          await Future<void>.delayed(const Duration(milliseconds: 600));
        });
        await settle(tester);
        await tester.ensureVisible(find.text('By Attendant'));
        await tester.tap(find.text('By Attendant'));
        await tester.pump();
        expect(find.text('Ada (1)'), findsOneWidget);
        expect(find.text('Created By'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a new service is offered salon statuses only', (
        tester,
      ) async {
        await pumpSales(tester, const AddServicePage(), size: size);
        expect(find.widgetWithText(FilterChip, 'Completed'), findsOneWidget);
        for (final label in ['En-Route', 'Delivered', 'Processing', 'Ready']) {
          expect(find.widgetWithText(FilterChip, label), findsNothing);
        }

        // One that has them, or could, keeps them.
        await tester.pumpWidget(const SizedBox());
        await pumpSales(
          tester,
          AddServicePage(service: consultation()),
          size: size,
        );
        expect(find.widgetWithText(FilterChip, 'Delivered'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
