import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/temp_customer_account_receipts/customer_account_receipts.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/customer_account_receipts/customer_account_receipts_func.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/invoices/unsync_funcs/updated/updated_invoices_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/updated/updated_receipts_func.dart';
import 'package:stockall/local_database/services_view_prefs/services_view_prefs.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_desktop.dart'
    show ReceiptPageDesktop;
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart'
    show ReceiptPageMobile;
import 'package:stockall/pages/sales/total_sales/platforms/total_sales_mobile.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/services_provider.dart';

import '../documents/document_fixtures.dart' as docs;
import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 4: changing a sold service line's status from the receipt
// page, the invoice page and a Services tab tile. The save starts from
// the latest local copy, goes through updateReceipt (customer
// accounts left alone) or updateInvoice, lands in their sync queues,
// and builds an event log entry. Without Update Service Status, for a
// deleted service and on an invoice payment receipt it is read-only.
//
// The receipt and invoice pages log when they open, so they are
// pumped inside runAsync (the real clock); taps that end in a save
// start there too.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final today = DateTime.now();

  // 2 Soda and 2 hours of Consultation, sold from Pending, on
  // [prefix]-receipt (or [prefix]-invoice).
  List<TempProductSaleRecord> mixedLines(
    String prefix, {
    bool invoice = false,
  }) => sales.buildSaleRecords(
    cartItems: [
      sodaLine(2, uuid: '$prefix-soda'),
      serviceCartLine(
        service: consultation(),
        quantity: 2,
        uuid: '$prefix-svc',
      ),
    ],
    createdAt: today,
    shopId: 1,
    staffId: 'staff-a',
    staffName: 'Ada',
    customerUuid: adaUuid,
    customerName: 'Ada Customer',
    departmentName: null,
    departmentUuid: null,
    receiptUuid: invoice ? null : '$prefix-receipt',
    invoiceUuid: invoice ? '$prefix-invoice' : null,
  );

  TempMainReceipt receiptWith(
    String uuid,
    List<TempProductSaleRecord> lines, {
    int salesTypeIndex = 1,
    String? invoiceUuid,
  }) =>
      docs.receiptOf(
          cash: 11000,
          originalCost: 11000,
          uuid: uuid,
          createdAt: today,
          customerName: 'Ada Customer',
          salesTypeIndex: salesTypeIndex,
          invoiceUuid: invoiceUuid,
        )
        ..shopId = 1
        ..staffId = currentUser().userId!
        ..items = lines;

  TempInvoice invoiceWith(String uuid, List<TempProductSaleRecord> lines) =>
      docs.invoiceOf(total: 11000, originalCost: 11000)
        ..uuid = uuid
        ..shopId = 1
        ..createdAt = today
        ..staffId = currentUser().userId!
        ..items = lines;

  // [mixedLines] and a void Soda with its reason.
  List<TempProductSaleRecord> linesWithVoid(
    String prefix, {
    bool invoice = false,
  }) {
    final voided = mixedLines(prefix, invoice: invoice).first
      ..uuid = '$prefix-void'
      ..isVoid = true
      ..voidReason = 'Customer changed their mind';
    return [...mixedLines(prefix, invoice: invoice), voided];
  }

  // A line of a service no longer on this device, at Completed.
  TempProductSaleRecord goneLine() =>
      mixedLines('gone').singleWhere((l) => l.isServiceLine).copy(
        serviceUuid: 'svc-gone',
        productUuid: 'svc-gone',
        productName: 'Old Tailoring',
        serviceStatus: 'completed',
      );

  TempProductSaleRecord? storedLine(String receiptUuid, String lineUuid) =>
      MainReceiptFunc()
          .getSingleReceipt(uuid: receiptUuid)
          ?.getItems()
          .where((l) => l.uuid == lineUuid)
          .firstOrNull;

  TempProductSaleRecord? storedInvoiceLine(String uuid, String lineUuid) =>
      InvoicesFunc()
          .getInvoices()
          .where((i) => i.uuid == uuid)
          .firstOrNull
          ?.getItems()
          .where((l) => l.uuid == lineUuid)
          .firstOrNull;

  bool queued(String receiptUuid) => UpdatedReceiptsFunc()
      .getReceiptIds()
      .any((r) => r.receiptUuid == receiptUuid);

  final permission = Authorizations().updateServiceStatus;
  void grant(bool on) {
    currentUser().access.remove(permission);
    if (on) currentUser().access.add(permission);
  }

  setUpAll(() async {
    await setUpServiceSales();
    await storeShopOffline();
    grant(true);
    for (final prefix in ['page', 'desk', 'tile', 'prov', 'ui']) {
      await MainReceiptFunc().createReceipt(
        receiptWith('$prefix-receipt', mixedLines(prefix)),
      );
    }
    await MainReceiptFunc().createReceipt(
      receiptWith('gone-receipt', [goneLine()]),
    );
    // A payment on inv-invoice, with a status copied the Phase 3 way.
    await MainReceiptFunc().createReceipt(
      receiptWith(
        'pay-receipt',
        mixedLines('pay'),
        salesTypeIndex: 2,
        invoiceUuid: 'inv-invoice',
      ),
    );
    await MainReceiptFunc().createReceipt(
      receiptWith('void-receipt', linesWithVoid('void'))
        ..checkoutStaffUuid = 'staff-b'
        ..checkoutStaffName = 'Bola',
    );
    await InvoicesFunc().createInvoices(
      invoiceWith('voidinv-invoice', linesWithVoid('voidinv', invoice: true)),
    );
    await InvoicesFunc().createInvoices(
      invoiceWith('inv-invoice', mixedLines('inv', invoice: true)),
    );
    await InvoicesFunc().createInvoices(
      invoiceWith('invpage-invoice', mixedLines('invpage', invoice: true)),
    );
    await CustomerAccountReceiptsFunc().createCustomerAccountReceipts(
      CustomerAccountReceipts(
        uuid: 'acct-prov',
        amount: 110,
        customerName: 'Ada Customer',
        customerUuid: adaUuid,
        isAdd: true,
        isBalance: false,
        receiptUuid: 'prov-receipt',
      ),
    );
    await ReceiptsProvider().loadReceiptsOffline(1);
    await InvoicesProvider().loadInvoicesOffline(1);
  });
  tearDownAll(tearDownHotelHarness);

  // Pumps [page] on the real clock: the receipt and invoice pages log
  // when they open.
  Future<void> pumpReal(WidgetTester tester, Widget page, Size size) async {
    await tester.runAsync(() async {
      await pumpSales(tester, page, size: size);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  // Opens [chip]'s status choices (on the real clock, so the save
  // that follows runs there too).
  Future<void> openChoices(WidgetTester tester, Finder chip) async {
    await scrollToEnd(tester);
    expect(chip, findsOneWidget);
    await tester.runAsync(() => tester.tap(chip));
    await settle(tester);
  }

  Future<void> choose(WidgetTester tester, String key) async {
    await tester.runAsync(() async {
      await tester.tap(find.byKey(ValueKey('serviceStatusChoice-$key')));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await settle(tester);
  }

  Widget receiptPage(String uuid, Size size) {
    final response = CheckoutResponse(
      receipt: MainReceiptFunc().getSingleReceipt(uuid: uuid),
    );
    return size == phone
        ? ReceiptPageMobile(response: response, isMain: false)
        : ReceiptPageDesktop(response: response, isMain: false);
  }

  group('with Update Service Status', () {
    testWidgets('from the receipt page (mobile): the service\'s statuses '
        'in order; picking one saves it to the line and queues the '
        'receipt', (tester) async {
      await pumpReal(tester, receiptPage('page-receipt', phone), phone);
      expect(find.text('Pending'), findsOneWidget);
      await openChoices(
        tester,
        find.byKey(const ValueKey('serviceStatus-page-svc')),
      );

      expect(find.text('Change Status'), findsOneWidget);
      final pending = find.byKey(
        const ValueKey('serviceStatusChoice-pending'),
      );
      final completed = find.byKey(
        const ValueKey('serviceStatusChoice-completed'),
      );
      expect(pending, findsOneWidget);
      expect(completed, findsOneWidget);
      expect(
        tester.getTopLeft(pending).dy,
        lessThan(tester.getTopLeft(completed).dy),
      );

      await choose(tester, 'completed');
      expect(find.text('Change Status'), findsNothing);
      expect(storedLine('page-receipt', 'page-svc')!.serviceStatus, 'completed');
      expect(storedLine('page-receipt', 'page-soda')!.serviceStatus, isNull);
      expect(queued('page-receipt'), isTrue);
      expect(find.text('Completed'), findsOneWidget);
    });

    testWidgets('from the receipt page (desktop)', (tester) async {
      await pumpReal(tester, receiptPage('desk-receipt', desktop), desktop);
      await openChoices(
        tester,
        find.byKey(const ValueKey('serviceStatus-desk-svc')),
      );
      await choose(tester, 'completed');
      expect(storedLine('desk-receipt', 'desk-svc')!.serviceStatus, 'completed');
      expect(queued('desk-receipt'), isTrue);
    });

    testWidgets('from the invoice page (desktop): saved to the invoice '
        'line and queued for updateInvoicesSync', (tester) async {
      final invoice =
          InvoicesFunc().getInvoices().singleWhere(
            (i) => i.uuid == 'invpage-invoice',
          );
      await pumpReal(
        tester,
        InvoicePageDesktop(
          checkoutResponse: CheckoutResponse(invoice: invoice),
        ),
        desktop,
      );
      await openChoices(
        tester,
        find.byKey(const ValueKey('serviceStatus-invpage-svc')),
      );
      await choose(tester, 'completed');
      expect(
        storedInvoiceLine('invpage-invoice', 'invpage-svc')!.serviceStatus,
        'completed',
      );
      final snapshot = UpdatedInvoicesFunc().getInvoiceIds().singleWhere(
        (u) => u.updatedInvoice.uuid == 'invpage-invoice',
      );
      expect(
        snapshot.updatedInvoice
            .getItems()
            .singleWhere((l) => l.isServiceLine)
            .serviceStatus,
        'completed',
      );
    });

    testWidgets('from a Services tab tile', (tester) async {
      await tester.runAsync(
        () => ServicesViewPrefs().setSalesShowsServices(1, true),
      );
      await pumpReal(tester, const TotalSalesMobile(), narrow);
      final chip = find.descendant(
        of: find.byKey(const ValueKey('soldService-tile-svc')),
        matching: find.byKey(const ValueKey('serviceStatus-tile-svc')),
      );
      await openChoices(tester, chip);
      await choose(tester, 'completed');
      expect(storedLine('tile-receipt', 'tile-svc')!.serviceStatus, 'completed');
      expect(queued('tile-receipt'), isTrue);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('soldService-tile-svc')),
          matching: find.text('Completed'),
        ),
        findsOneWidget,
      );
      await tester.runAsync(
        () => ServicesViewPrefs().setSalesShowsServices(1, false),
      );
    });

    testWidgets('the receipt save starts from the local row, leaves the '
        'customer account entries alone and returns its event log '
        'entry', (tester) async {
      final result = await tester.runAsync(
        () => ServicesProvider().setServiceLineStatus(
          receiptUuid: 'prov-receipt',
          lineUuid: 'prov-svc',
          statusKey: 'completed',
        ),
      );
      expect(result!.saved, isTrue, reason: result.error);
      expect(storedLine('prov-receipt', 'prov-svc')!.serviceStatus, 'completed');
      // The rest of the row is as it was.
      final row = MainReceiptFunc().getSingleReceipt(uuid: 'prov-receipt')!;
      expect(row.cashAlt, 11000);
      expect(row.getItems(), hasLength(2));
      expect(queued('prov-receipt'), isTrue);
      // updateReceipt without the flag would delete and redo this.
      final accounts = CustomerAccountReceiptsFunc()
          .getCustomerAccountReceipts()
          .where((a) => a.receiptUuid == 'prov-receipt');
      expect(accounts.map((a) => a.uuid), ['acct-prov']);
      expect(accounts.single.amount, 110);

      final log = result.log!;
      expect(log.tableName, 'receipts');
      expect(log.event, 'updated');
      expect(log.title, contains('Consultation'));
      expect(
        log.message,
        startsWith(
          'Service Status Changed: Consultation, Pending → Completed #',
        ),
      );
    });

    testWidgets('a receipt\'s void reasons and checkout staff are kept', (
      tester,
    ) async {
      final result = await tester.runAsync(
        () => ServicesProvider().setServiceLineStatus(
          receiptUuid: 'void-receipt',
          lineUuid: 'void-svc',
          statusKey: 'completed',
        ),
      );
      expect(result!.saved, isTrue, reason: result.error);
      expect(storedLine('void-receipt', 'void-svc')!.serviceStatus, 'completed');
      final voided = storedLine('void-receipt', 'void-void')!;
      expect(voided.isVoid, isTrue);
      expect(voided.voidReason, 'Customer changed their mind');
      final row = MainReceiptFunc().getSingleReceipt(uuid: 'void-receipt')!;
      expect(row.checkoutStaffUuid, 'staff-b');
      expect(row.checkoutStaffName, 'Bola');
    });

    testWidgets('an invoice\'s void reasons are kept', (tester) async {
      final result = await tester.runAsync(
        () => ServicesProvider().setServiceLineStatus(
          invoiceUuid: 'voidinv-invoice',
          lineUuid: 'voidinv-svc',
          statusKey: 'completed',
        ),
      );
      expect(result!.saved, isTrue, reason: result.error);
      expect(
        storedInvoiceLine('voidinv-invoice', 'voidinv-svc')!.serviceStatus,
        'completed',
      );
      expect(
        storedInvoiceLine('voidinv-invoice', 'voidinv-void')!.voidReason,
        'Customer changed their mind',
      );
    });

    testWidgets('the invoice save returns an invoices event log entry', (
      tester,
    ) async {
      final result = await tester.runAsync(
        () => ServicesProvider().setServiceLineStatus(
          invoiceUuid: 'inv-invoice',
          lineUuid: 'inv-svc',
          statusKey: 'completed',
        ),
      );
      expect(result!.saved, isTrue, reason: result.error);
      expect(
        storedInvoiceLine('inv-invoice', 'inv-svc')!.serviceStatus,
        'completed',
      );
      expect(
        UpdatedInvoicesFunc().getInvoiceIds().any(
          (u) => u.updatedInvoice.uuid == 'inv-invoice',
        ),
        isTrue,
      );
      expect(result.log!.tableName, 'invoices');
      expect(result.log!.event, 'updated');
      expect(
        result.log!.message,
        startsWith(
          'Service Status Changed: Consultation, Pending → Completed #',
        ),
      );
    });

    testWidgets('refused: a deleted service, an invoice payment receipt, '
        'an item line and a status the service doesn\'t have', (
      tester,
    ) async {
      Future<ServiceStatusChange> set({
        String? receiptUuid,
        required String line,
        String status = 'completed',
      }) async =>
          (await tester.runAsync(
            () => ServicesProvider().setServiceLineStatus(
              receiptUuid: receiptUuid,
              lineUuid: line,
              statusKey: status,
            ),
          ))!;

      final gone = await set(
        receiptUuid: 'gone-receipt',
        line: 'gone-svc',
        status: 'pending',
      );
      expect(gone.saved, isFalse);
      expect(gone.error, contains('read-only'));
      expect(storedLine('gone-receipt', 'gone-svc')!.serviceStatus, 'completed');

      final payment = await set(receiptUuid: 'pay-receipt', line: 'pay-svc');
      expect(payment.saved, isFalse);
      expect(storedLine('pay-receipt', 'pay-svc')!.serviceStatus, 'pending');

      final item = await set(receiptUuid: 'ui-receipt', line: 'ui-soda');
      expect(item.saved, isFalse);

      final cancelled = await set(
        receiptUuid: 'ui-receipt',
        line: 'ui-svc',
        status: 'cancelled',
      );
      expect(cancelled.saved, isFalse);
      expect(storedLine('ui-receipt', 'ui-svc')!.serviceStatus, 'pending');
      expect(queued('ui-receipt'), isFalse);
    });
  });

  group('read-only', () {
    testWidgets('without Update Service Status the save is refused and '
        'the receipt page\'s status opens nothing', (tester) async {
      grant(false);
      addTearDown(() => grant(true));
      final refused = await tester.runAsync(
        () => ServicesProvider().setServiceLineStatus(
          receiptUuid: 'ui-receipt',
          lineUuid: 'ui-svc',
          statusKey: 'completed',
        ),
      );
      expect(refused!.saved, isFalse);
      expect(storedLine('ui-receipt', 'ui-svc')!.serviceStatus, 'pending');

      await pumpReal(tester, receiptPage('ui-receipt', phone), phone);
      await openChoices(
        tester,
        find.byKey(const ValueKey('serviceStatus-ui-svc')),
      );
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Change Status'), findsNothing);
      expect(find.byIcon(Icons.arrow_drop_down), findsNothing);
    });

    testWidgets('a deleted service shows its status read-only', (
      tester,
    ) async {
      await pumpReal(tester, receiptPage('gone-receipt', desktop), desktop);
      await openChoices(
        tester,
        find.byKey(const ValueKey('serviceStatus-gone-svc')),
      );
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Change Status'), findsNothing);
    });

    testWidgets('an invoice payment receipt shows no status', (
      tester,
    ) async {
      await pumpReal(tester, receiptPage('pay-receipt', phone), phone);
      await scrollToEnd(tester);
      expect(find.textContaining('Consultation'), findsWidgets);
      expect(
        find.byKey(const ValueKey('serviceStatus-pay-svc')),
        findsNothing,
      );
    });
  });
}
