import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/customers/customer_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/pages/appointments/components/appointment_tile.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_mobile.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_desktop.dart'
    show ReceiptPageDesktop;
import 'package:stockall/pages/sales/make_sales/receipt_page/platforms/receipt_page_mobile.dart'
    show ReceiptPageMobile;
import 'package:stockall/pages/services/components/service_settlement_dialog.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';
import 'settlement_fixtures.dart';

// Settling a cancelled service from the pages, on a phone and on a
// desktop: the dialog from the status picker, Decide Later and Settle
// Deposit, Undo, the refund's own receipt page, and the locked line in
// the cart. Pages are opened and tapped on the real clock: they load the
// payments and save.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpServiceSales();
    await loadServices([...allServices(), braiding(), nails()]);
    await storeShopOffline();
  });
  tearDownAll(tearDownHotelHarness);

  final auth = Authorizations();

  setUp(() async {
    grantSettling();
    ServicesProvider()
      ..settlementOnlineCheck = (() async => true)
      ..settlementOnServerCheck = ((_) async => false);
    await CustomerFunc().createCustomer(
      customerFixture(uuid: salonCustomerUuid),
    );
    await CustomersProvider().fetchCustomersOffline();
  });

  Finder byKey(String key) => find.byKey(ValueKey(key));

  Future<void> open(WidgetTester tester, Widget page, Size size) async {
    await tester.runAsync(() async {
      await pumpSales(tester, page, size: size);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await settle(tester);
  }

  // Taps on the real clock, then lets what it started finish.
  Future<void> tap(WidgetTester tester, Finder finder, {int ms = 500}) async {
    await tester.ensureVisible(finder.first);
    await tester.pump();
    await tester.runAsync(() async {
      await tester.tap(finder.first);
      await Future<void>.delayed(Duration(milliseconds: ms));
    });
    await settle(tester);
  }

  Widget invoicePage(String uuid, Size size) {
    final response = CheckoutResponse(invoice: savedInvoice(uuid));
    return size == phone
        ? InvoicePageMobile(checkoutResponse: response)
        : InvoicePageDesktop(checkoutResponse: response);
  }

  Widget receiptPage(TempMainReceipt receipt, Size size) {
    final response = CheckoutResponse(receipt: receipt);
    return size == phone
        ? ReceiptPageMobile(response: response, isMain: false)
        : ReceiptPageDesktop(response: response, isMain: false);
  }

  Future<void> pick(WidgetTester tester, String line, String status) async {
    await tap(tester, byKey('serviceStatus-$line'));
    await tap(tester, byKey('serviceStatusChoice-$status'));
  }

  TempProductSaleRecord invoiceLine(String uuid) =>
      lineOf(savedInvoice(uuid).getItems(), 'Braiding');

  List<TempMainReceipt> refundsOf(String uuid) =>
      MainReceiptFunc().getReceipts().where((r) {
        final source = ServiceRefundSource.of(r);
        return source?.invoiceUuid == uuid || source?.receiptUuid == uuid;
      }).toList();

  for (final size in [phone, desktop]) {
    final on = size == phone ? 'phone' : 'desktop';

    testWidgets('$on: cancelling on an invoice asks about the deposit; part '
        'refunded by bank, then undone', (tester) async {
      final uuid = 'screena0-$on';
      await real(tester, () => storeInvoice(salonInvoice(uuid), paid: 5000));
      await open(tester, invoicePage(uuid, size), size);
      await pick(tester, '$uuid-braiding', 'cancelled');

      expect(find.text('Cancel Appointment?'), findsOneWidget);
      expect(find.textContaining('2,500.0 has been paid'), findsOneWidget);
      // Nothing is picked to start with.
      await tap(tester, find.text('Confirm'));
      expect(find.text('Choose what happens to the money.'), findsOneWidget);
      await tap(tester, byKey('settlementChoice-refund'));
      await tap(tester, find.widgetWithText(ChoiceChip, 'Bank'));
      final field = find.descendant(
        of: byKey('settlementAmount'),
        matching: find.byType(TextField),
      );
      await tester.enterText(field, '3000');
      await settle(tester);
      final refund = find.text('Refund').last;
      await tap(tester, refund);
      expect(find.textContaining('more than what was paid'), findsOneWidget);
      await tester.enterText(field, '1000');
      await settle(tester);
      expect(find.textContaining('The shop keeps'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tap(tester, refund, ms: 1200);

      expect(refundsOf(uuid).single.bank, -1000);
      expect(invoiceLine(uuid).settlement!.kept, 1500);
      expect(find.textContaining('1,000.0 refunded'), findsOneWidget);
      expect(find.textContaining('1,500.0 kept'), findsOneWidget);
      // Let the snack bar go.
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);

      await tap(tester, byKey('settlementAction-$uuid-braiding'));
      expect(find.text('Undo Settlement?'), findsOneWidget);
      expect(
        find.textContaining('The service goes back to Booked'),
        findsOneWidget,
      );
      await tap(tester, find.text('Undo It'), ms: 1200);
      expect(refundsOf(uuid), isEmpty);
      expect(invoiceLine(uuid).serviceStatus, 'booked');
      expect(byKey('settlement-$uuid-braiding'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$on: Decide Later leaves Settle Deposit on the receipt; No '
        'Show starts on Shop Keeps It', (tester) async {
      final uuid = 'screenb0-$on';
      await real(tester, () => storeReceipt(salonReceipt(uuid)));
      await open(tester, receiptPage(savedReceipt(uuid), size), size);
      await pick(tester, '$uuid-braiding', 'no_show');
      expect(find.text('Customer Didn\'t Show?'), findsOneWidget);
      // Picked already.
      expect(find.text('Keep It'), findsOneWidget);
      await tap(tester, byKey('settlementLater'), ms: 1000);
      final line = lineOf(savedReceipt(uuid).getItems(), 'Braiding');
      expect(line.serviceStatus, 'no_show');
      expect(line.isSettled, isFalse);
      expect(find.text('Deposit not settled'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);

      await tap(tester, byKey('settlementAction-$uuid-braiding'));
      expect(find.text('Settle Deposit'), findsWidgets);
      expect(find.text('Decide Later'), findsNothing);
      await tap(tester, find.text('Keep It'), ms: 1000);
      expect(
        lineOf(savedReceipt(uuid).getItems(), 'Braiding').settlement!.kept,
        10000,
      );
      expect(find.textContaining('10,000.0 kept'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('$on: the refund\'s receipt has no status or Edit, and '
        'Delete undoes the refund; its sale can\'t be deleted before', (
      tester,
    ) async {
      // Edit shows with Update Sales.
      grantAlso([auth.updateSale]);
      final uuid = 'screenc0-$on';
      await real(tester, () => storeReceipt(salonReceipt(uuid)));
      final change = await real(
        tester,
        () => ServicesProvider().settleServiceLine(
          receiptUuid: uuid,
          lineUuid: '$uuid-braiding',
          statusKey: 'cancelled',
          request: const SettlementRequest.refund(),
        ),
      );
      expect(change!.saved, isTrue, reason: change.error);

      await open(tester, receiptPage(savedReceipt(uuid), size), size);
      await tap(tester, find.text('Delete'));
      expect(find.text('Undo the Settlement First'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      final refund = refundsOf(uuid).single;
      await open(tester, receiptPage(refund, size), size);
      expect(find.text('Edit'), findsNothing);
      expect(
        byKey('serviceStatus-${refund.getItems().single.uuid}'),
        findsNothing,
      );
      expect(
        find.textContaining('Service Refund for Receipt #'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tap(tester, find.text('Delete'));
      expect(find.textContaining('This undoes the refund'), findsOneWidget);
      await tap(tester, find.text('Proceed').last, ms: 1500);
      expect(refundsOf(uuid), isEmpty);
      final line = lineOf(savedReceipt(uuid).getItems(), 'Braiding');
      expect(line.serviceStatus, 'booked');
      expect(line.isSettled, isFalse);
    });

    testWidgets('$on: an invoice with everything cancelled reads Cancelled, '
        'and its services show 0', (tester) async {
      final uuid = 'screend0-$on';
      await real(tester, () => storeInvoice(salonInvoice(uuid), paid: 5000));
      for (final name in ['braiding', 'nails']) {
        final change = await real(
          tester,
          () => ServicesProvider().settleServiceLine(
            invoiceUuid: uuid,
            lineUuid: '$uuid-$name',
            statusKey: 'cancelled',
            request: const SettlementRequest.refund(),
          ),
        );
        expect(change!.saved, isTrue, reason: change.error);
        await open(tester, invoicePage(uuid, size), size);
        // Nails, with 2,500 paid, until it is cancelled too.
        expect(
          find.text(name == 'braiding' ? 'Partial' : 'Paid'),
          name == 'braiding' ? findsOneWidget : findsNothing,
        );
        expect(
          find.textContaining('10,000'),
          name == 'braiding' ? findsWidgets : findsNothing,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
      expect(savedInvoice(uuid).getTotalMainRevenueInvoice(), 0);
    });
  }

  testWidgets('Cancel Appointment on the Appointments page asks about the '
      'deposit once, and only confirms when nothing was paid', (
    tester,
  ) async {
    await real(tester, () async {
      await storeInvoice(salonInvoice('screene0-a'), paid: 5000);
      await storeInvoice(salonInvoice('screenf0-a'));
    });
    Future<void> openTile(String uuid) => open(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: AnimatedBuilder(
            animation: ServicesProvider(),
            builder:
                (_, _) => AppointmentTile(
                  appointment: ServicesProvider().appointments().singleWhere(
                    (a) => a.lineUuid == '$uuid-braiding',
                  ),
                  theme: ThemeProvider(),
                ),
          ),
        ),
      ),
      phone,
    );
    Future<void> cancel(String uuid) async {
      await tap(tester, byKey('appointmentMenu-$uuid-braiding'));
      await tap(tester, find.text('Cancel Appointment'));
    }

    await openTile('screene0-a');
    await cancel('screene0-a');
    expect(find.textContaining('What happens to it?'), findsOneWidget);
    await tap(tester, byKey('settlementChoice-account'));
    await tap(tester, find.text('Move to Account'), ms: 1200);
    expect(refundsOf('screene0-a').single.customerAccount, -2500);
    expect(find.textContaining('moved to account'), findsOneWidget);
    expect(find.text('Cancelled'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await openTile('screenf0-a');
    await cancel('screenf0-a');
    expect(find.textContaining('What happens to it?'), findsNothing);
    expect(
      find.textContaining('left out of the invoice\'s total'),
      findsOneWidget,
    );
    await tap(tester, find.text('Cancel It'), ms: 1000);
    expect(savedInvoice('screenf0-a').cashAlt, closeTo(10000, 0.001));
  });

  testWidgets('a choice that can\'t be used is greyed out, with why', (
    tester,
  ) async {
    grantSettling(without: [auth.makeRefund]);
    await pumpSales(
      tester,
      ServiceSettlementDialog(
        line: salonInvoice('dlg-a').getItems().first,
        statusKey: 'cancelled',
        quote: const SettlementQuote(full: 10000, paid: 2500),
        customerUuid: null,
        customerName: null,
        calledOffAlready: false,
      ),
      size: const Size(360, 640),
    );
    expect(find.text('This sale has no saved customer.'), findsOneWidget);
    expect(find.text('You need the Make Refund permission.'), findsOneWidget);
    await tester.tap(byKey('settlementChoice-refund'));
    await settle(tester);
    expect(byKey('settlementAmount'), findsNothing);
    await tester.tap(byKey('settlementChoice-kept'));
    await settle(tester);
    expect(find.text('Keep It'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in the cart a settled line says so and can\'t be edited or '
      'removed', (tester) async {
    const uuid = 'screend0-a';
    await real(tester, () => storeInvoice(salonInvoice(uuid), paid: 5000));
    final change = await real(
      tester,
      () => ServicesProvider().settleServiceLine(
        invoiceUuid: uuid,
        lineUuid: '$uuid-braiding',
        statusKey: 'cancelled',
        request: const SettlementRequest.keep(),
      ),
    );
    expect(change!.saved, isTrue, reason: change.error);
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
    final lines = InvoicesProvider().convertInvoiceToCartItems(
      invoice: savedInvoice(uuid),
      saleRecords: savedInvoice(uuid).getItemsNoVoid()!,
      context: context,
    );
    await real(
      tester,
      () => storeCart(
        cart('edit-$uuid', type: 2, items: lines)..invoiceUuidEdit = uuid,
      ),
    );
    await pumpSales(
      tester,
      Scaffold(
        body: Column(
          children: [
            for (final line in lines)
              CartItemMain(
                theme: ThemeProvider(),
                cartItem: line,
                editAction: () {},
                deleteCartItem: () {},
              ),
          ],
        ),
      ),
      size: const Size(360, 800),
    );
    expect(find.textContaining('Cancelled - '), findsOneWidget);
    expect(find.textContaining('2,500.0 kept'), findsOneWidget);
    // Only Nails has them.
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
