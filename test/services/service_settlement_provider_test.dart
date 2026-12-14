import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/customer_account_receipts/customer_account_receipts_func.dart';
import 'package:stockall/local_database/customers/customer_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/created/created_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/updated/updated_receipts_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';
import 'settlement_fixtures.dart';

// Settling the money on a cancelled service through the provider: what is
// saved and queued, undoing it, booking again, and every refusal. Each
// test uses documents of its own.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpServiceSales();
    await loadServices([...allServices(), braiding(), nails()]);
    await storeShopOffline();
  });
  tearDownAll(tearDownHotelHarness);

  final auth = Authorizations();
  final services = ServicesProvider();

  // Ada's account back to [amount], on the device and loaded.
  Future<void> setBalance(double amount) async {
    await CustomerFunc().createCustomer(customerFixture(uuid: salonCustomerUuid)..balance = amount);
    await CustomersProvider().fetchCustomersOffline();
  }

  setUp(() async {
    grantSettling();
    services
      ..settlementOnlineCheck = (() async => true)
      ..settlementOnServerCheck = ((_) async => false);
    await setBalance(5000);
  });

  double balance() =>
      CustomersProvider().customers
          .firstWhere((c) => c.uuid == salonCustomerUuid)
          .getBalance();

  double total(TempInvoice invoice) => invoice.bank + invoice.cashAlt;

  TempProductSaleRecord invoiceLine(String uuid, [String name = 'Braiding']) =>
      lineOf(savedInvoice(uuid).getItems(), name);
  TempProductSaleRecord receiptLine(String uuid, [String name = 'Braiding']) =>
      lineOf(savedReceipt(uuid).getItems(), name);

  // The refund receipts for [uuid]'s services.
  List<TempMainReceipt> refundsOf(String uuid) =>
      MainReceiptFunc().getReceipts().where((r) {
        final source = ServiceRefundSource.of(r);
        return source?.invoiceUuid == uuid || source?.receiptUuid == uuid;
      }).toList();

  double paidOn(String uuid) =>
      invoicePaid(savedInvoice(uuid), MainReceiptFunc().getReceipts());

  Future<ServiceStatusChange> settle(
    WidgetTester tester, {
    String? invoice,
    String? receipt,
    String name = 'braiding',
    String? status = 'cancelled',
    required SettlementRequest request,
  }) async =>
      (await real(
        tester,
        () => services.settleServiceLine(
          invoiceUuid: invoice,
          receiptUuid: receipt,
          lineUuid: '${invoice ?? receipt}-$name',
          statusKey: status,
          request: request,
        ),
      ))!;

  Future<ServiceStatusChange> setStatus(
    WidgetTester tester,
    String status, {
    String? invoice,
    String? receipt,
    String name = 'braiding',
  }) async =>
      (await real(
        tester,
        () => services.setServiceLineStatus(
          invoiceUuid: invoice,
          receiptUuid: receipt,
          lineUuid: '${invoice ?? receipt}-$name',
          statusKey: status,
        ),
      ))!;

  Future<ServiceStatusChange> undo(
    WidgetTester tester, {
    String? invoice,
    String? receipt,
  }) async =>
      (await real(
        tester,
        () => services.undoSettlement(
          invoiceUuid: invoice,
          receiptUuid: receipt,
          lineUuid: '${invoice ?? receipt}-braiding',
        ),
      ))!;

  void expectSaved(ServiceStatusChange change) =>
      expect(change.saved, isTrue, reason: change.error);

  group('on an invoice (20,000, 5,000 paid)', () {
    testWidgets('refunded: a negative receipt is queued, the invoice comes '
        'down to 10,000 and 7,500 is owed', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-a'), paid: 5000));
      final change = await settle(
        tester,
        invoice: 'inv-a',
        request: const SettlementRequest.refund(),
      );
      expectSaved(change);
      final refund = refundsOf('inv-a').single;
      expect(refund.cashAlt, -2500);
      expect(refund.invoiceUuid, 'inv-a');
      expect(refund.staffId, currentUser().userId);
      expect(
        CreatedReceiptsFunc().getReceipts().map((r) => r.receipt.uuid),
        contains(refund.uuid),
      );
      expect(total(savedInvoice('inv-a')), closeTo(10000, 0.001));
      expect(paidOn('inv-a'), closeTo(2500, 0.001));
      final line = invoiceLine('inv-a');
      expect(line.serviceStatus, 'cancelled');
      expect(line.settlement!.choice, SettlementChoice.refund);
      expect(line.settlement!.receiptUuid, refund.uuid);
      expect(line.settlement!.previousStatus, 'booked');
      expect(change.log!.message, contains('2,500'));
      expect(change.log!.message, contains('Refunded (Cash)'));
      expect(balance(), 5000);
    });

    testWidgets('moved to the customer\'s account: credited once', (
      tester,
    ) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-b'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-b',
          request: const SettlementRequest.account(),
        ),
      );
      final refund = refundsOf('inv-b').single;
      expect(refund.customerAccount, -2500);
      expect(refund.cashAlt, 0);
      expect(balance(), 7500);
      final credit = CustomerAccountReceiptsFunc()
          .getCustomerAccountReceipts()
          .where((c) => c.receiptUuid == refund.uuid);
      expect(credit.single.amount, 2500);
      expect(credit.single.isAdd, isTrue);
      // A second tap changes nothing.
      final again = await settle(
        tester,
        invoice: 'inv-b',
        request: const SettlementRequest.account(),
      );
      expect(again.saved, isFalse);
      expect(again.error, contains('settled already'));
      expect(balance(), 7500);
      expect(refundsOf('inv-b'), hasLength(1));
    });

    testWidgets('two taps at once make one refund', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-c'), paid: 5000));
      final results = await real(tester, () {
        Future<ServiceStatusChange> tap() => services.settleServiceLine(
          invoiceUuid: 'inv-c',
          lineUuid: 'inv-c-braiding',
          statusKey: 'cancelled',
          request: const SettlementRequest.refund(),
        );
        return Future.wait([tap(), tap()]);
      });
      expect(results!.where((r) => r.saved), hasLength(1));
      expect(refundsOf('inv-c'), hasLength(1));
    });

    testWidgets('kept: no receipt, 12,500 charged', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-d'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-d',
          request: const SettlementRequest.keep(),
        ),
      );
      expect(refundsOf('inv-d'), isEmpty);
      expect(total(savedInvoice('inv-d')), closeTo(12500, 0.001));
      expect(invoiceLine('inv-d').settlement!.kept, 2500);
    });

    testWidgets('part given back: the shop keeps the rest', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-e'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-e',
          request: const SettlementRequest.refund(
            amount: 1000,
            method: PaymentMethods.bank,
          ),
        ),
      );
      final refund = refundsOf('inv-e').single;
      expect(refund.bank, -1000);
      expect(invoiceLine('inv-e').settlement!.kept, 1500);
      expect(total(savedInvoice('inv-e')), closeTo(11500, 0.001));
    });

    testWidgets('nothing paid: cancelling takes it off the invoice, and '
        'booking again puts it back', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-f')));
      expectSaved(await setStatus(tester, 'cancelled', invoice: 'inv-f'));
      expect(total(savedInvoice('inv-f')), closeTo(10000, 0.001));
      expect(
        invoiceLine('inv-f').settlement!.choice,
        SettlementChoice.unpaid,
      );
      expectSaved(await setStatus(tester, 'booked', invoice: 'inv-f'));
      expect(total(savedInvoice('inv-f')), closeTo(20000, 0.001));
      expect(invoiceLine('inv-f').isSettled, isFalse);
    });

    testWidgets('Decide Later: cancelled, the money waits, and it can be '
        'settled afterwards', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-g'), paid: 5000));
      expectSaved(await setStatus(tester, 'cancelled', invoice: 'inv-g'));
      expect(isUnsettled(invoiceLine('inv-g')), isTrue);
      expect(total(savedInvoice('inv-g')), closeTo(20000, 0.001));
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-g',
          status: null,
          request: const SettlementRequest.refund(),
        ),
      );
      expect(isUnsettled(invoiceLine('inv-g')), isFalse);
      expect(total(savedInvoice('inv-g')), closeTo(10000, 0.001));
    });

    testWidgets('undone: the refund and credit are gone, the invoice and '
        'status as before, and it can be settled again', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-h'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-h',
          request: const SettlementRequest.account(),
        ),
      );
      final first = refundsOf('inv-h').single.uuid;
      expect(balance(), 7500);
      expectSaved(await undo(tester, invoice: 'inv-h'));
      expect(refundsOf('inv-h'), isEmpty);
      expect(balance(), 5000);
      expect(total(savedInvoice('inv-h')), closeTo(20000, 0.001));
      expect(invoiceLine('inv-h').serviceStatus, 'booked');
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-h',
          request: const SettlementRequest.refund(),
        ),
      );
      expect(refundsOf('inv-h').single.uuid, isNot(first));
    });

    testWidgets('undoing is refused once the customer spent the credit', (
      tester,
    ) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-i'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-i',
          request: const SettlementRequest.account(),
        ),
      );
      await real(tester, () => setBalance(100));
      final change = await undo(tester, invoice: 'inv-i');
      expect(change.saved, isFalse);
      expect(change.error, contains('already used'));
      expect(refundsOf('inv-i'), hasLength(1));
      expect(total(savedInvoice('inv-i')), closeTo(10000, 0.001));
    });

    testWidgets('booked again after a refund: charged in full, and the '
        'refund stays', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-j'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-j',
          request: const SettlementRequest.refund(),
        ),
      );
      expectSaved(await setStatus(tester, 'booked', invoice: 'inv-j'));
      expect(total(savedInvoice('inv-j')), closeTo(20000, 0.001));
      expect(paidOn('inv-j'), closeTo(2500, 0.001));
      expect(refundsOf('inv-j'), hasLength(1));
      // Delete on that refund's own page now removes only the refund.
      final change = await real(
        tester,
        () => services.deleteServiceRefund(refundsOf('inv-j').single),
      );
      expectSaved(change!);
      expect(refundsOf('inv-j'), isEmpty);
      expect(paidOn('inv-j'), closeTo(5000, 0.001));
      expect(invoiceLine('inv-j').serviceStatus, 'booked');
    });

    testWidgets('a refund left by a settlement that stopped half way is '
        'finished, not made twice', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('inv-k'), paid: 5000));
      final line = invoiceLine('inv-k');
      final left = buildServiceRefundReceipt(
        line: line,
        receipt: null,
        invoice: savedInvoice('inv-k'),
        number: '1',
        choice: SettlementChoice.refund,
        quote: const SettlementQuote(full: 10000, paid: 2500),
        amount: 2500,
        method: PaymentMethods.cash,
        uuid: settlementReceiptUuid(
          documentUuid: 'inv-k',
          lineUuid: 'inv-k-braiding',
          attempt: 1,
        ),
        createdAt: DateTime.now(),
        staffId: 'staff-a',
        staffName: 'Ada',
      );
      await real(tester, () => storeReceipt(left));
      expectSaved(
        await settle(
          tester,
          invoice: 'inv-k',
          request: const SettlementRequest.refund(),
        ),
      );
      expect(refundsOf('inv-k'), hasLength(1));
      expect(invoiceLine('inv-k').settlement!.paid, 2500);
      expect(total(savedInvoice('inv-k')), closeTo(10000, 0.001));
    });
  });

  group('the invoice being edited', () {
    // Opens [uuid] in a cart, as Edit Invoice does.
    Future<BuildContext> edit(WidgetTester tester, String uuid) async {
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
      final invoice = savedInvoice(uuid);
      final lines = InvoicesProvider().convertInvoiceToCartItems(
        invoice: invoice,
        saleRecords: invoice.getItemsNoVoid()!,
        context: context,
      );
      await real(
        tester,
        () => storeCart(
          cart('edit-$uuid', type: 2, items: lines)
            ..invoiceUuidEdit = uuid
            ..isReceiptEdit = true
            ..fixedDiscount = invoice.fixedDiscount
            ..createdDate = invoice.createdAt,
        ),
      );
      return context;
    }

    TempCartItem cartLine(String uuid) => sales
        .currentCart()
        .cartItems
        .singleWhere((l) => l.uuid == '$uuid-braiding');

    testWidgets('charges what the shop kept, locks that line, and saves the '
        'same total', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('edita000-a'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'edita000-a',
          request: const SettlementRequest.keep(),
        ),
      );
      final context = await edit(tester, 'edita000-a');
      expect(sales.calcFinalTotal(), closeTo(12500, 0.001));

      // Saving this cart would bring the charge back.
      final undone = await undo(tester, invoice: 'edita000-a');
      expect(undone.saved, isFalse);
      expect(undone.error, contains('open in a cart'));
      expect(total(savedInvoice('edita000-a')), closeTo(12500, 0.001));
      final booked = await setStatus(
        tester,
        'booked',
        invoice: 'edita000-a',
      );
      expect(booked.saved, isFalse);
      expect(booked.error, contains('open in a cart'));
      expect(invoiceLine('edita000-a').serviceStatus, 'cancelled');

      final line = cartLine('edita000-a');
      expect(sales.lockedLineError(line), contains('undo the settlement'));
      await real(
        tester,
        () => sales.removeItemFromCart(line, context),
      );
      expect(sales.currentCart().cartItems, hasLength(2));

      // One more Nails: 10,000 more.
      sales.currentCart().cartItems
          .singleWhere((l) => l.uuid == 'edita000-a-nails')
          .quantity = 2;
      expect(sales.calcFinalTotal(), closeTo(22500, 0.001));
      final placed = await real(
        tester,
        () => sales.checkoutMain(
          context: context,
          salesCartItem: sales.currentCart(),
          shopId: 1,
          // The checkout page passes an invoice's total this way.
          payments: cash(sales.calcFinalTotal()),
        ),
      );
      expect(placed?.invoice, isNotNull);
      expect(total(savedInvoice('edita000-a')), closeTo(22500, 0.001));
      final saved = invoiceLine('edita000-a');
      expect(saved.serviceStatus, 'cancelled');
      expect(saved.settlement!.kept, 2500);
      expect(saved.settlement!.full, closeTo(10000, 0.001));
    });

    testWidgets('with a fixed discount the total doesn\'t move', (
      tester,
    ) async {
      await real(
        tester,
        () => storeInvoice(salonInvoice('editb000-b', discount: 2000), paid: 4500),
      );
      expectSaved(
        await settle(
          tester,
          invoice: 'editb000-b',
          request: const SettlementRequest.refund(),
        ),
      );
      expect(total(savedInvoice('editb000-b')), closeTo(9000, 0.001));
      final context = await edit(tester, 'editb000-b');
      // The page does this when it opens.
      await real(tester, () async => sales.addAnyDiscount());
      expect(sales.calcFinalTotal(), closeTo(9000, 0.001));
      await real(
        tester,
        () => sales.checkoutMain(
          context: context,
          salesCartItem: sales.currentCart(),
          shopId: 1,
          // The checkout page passes an invoice's total this way.
          payments: cash(sales.calcFinalTotal()),
        ),
      );
      expect(total(savedInvoice('editb000-b')), closeTo(9000, 0.001));
      expect(
        chargedInvoiceDiscount(savedInvoice('editb000-b')),
        closeTo(1000, 0.001),
      );
      // And undone after the edit, all of it is back.
      expectSaved(await undo(tester, invoice: 'editb000-b'));
      expect(total(savedInvoice('editb000-b')), closeTo(18000, 0.001));
    });
  });

  testWidgets('a later payment on the invoice is for the other service', (
    tester,
  ) async {
    await real(tester, () => storeInvoice(salonInvoice('pay-a'), paid: 5000));
    expectSaved(
      await settle(
        tester,
        invoice: 'pay-a',
        request: const SettlementRequest.keep(),
      ),
    );
    final invoice = savedInvoice('pay-a');
    final made = await real(
      tester,
      () => InvoicesProvider().makeInvoicePayment(
        invoice: invoice,
        salesRecords: invoice.getItemsNoVoid()!,
        currentPayment: 7500,
        cashAmount: 7500,
        bankAmount: 0,
        customerAmount: 0,
      ),
    );
    expect(made, 1);
    final payment = MainReceiptFunc().getReceipts().singleWhere(
      (r) => r.invoiceUuid == 'pay-a' && r.cashAlt == 7500,
    );
    expect(payment.getItems().single.productName, 'Nails');
    expect(payment.getItems().single.revenue, closeTo(7500, 0.001));
    expect(paidOn('pay-a'), closeTo(total(savedInvoice('pay-a')), 0.001));
  });

  group('on a paid receipt', () {
    testWidgets('a refund is a receipt of its own; the original keeps its '
        'amounts and is queued with the settlement', (tester) async {
      await real(tester, () => storeReceipt(salonReceipt('rec-a')));
      expectSaved(
        await settle(
          tester,
          receipt: 'rec-a',
          request: const SettlementRequest.refund(amount: 7500),
        ),
      );
      final refund = refundsOf('rec-a').single;
      expect(refund.cashAlt, -7500);
      expect(refund.invoiceUuid, isNull);
      expect(savedReceipt('rec-a').cashAlt, 20000);
      expect(receiptLine('rec-a').settlement!.kept, 2500);
      expect(
        UpdatedReceiptsFunc().getReceiptIds().map((r) => r.receiptUuid),
        contains('rec-a'),
      );
      // It can't be deleted, or the service booked again, until undone.
      expect(
        services.settlementDeleteError(savedReceipt('rec-a')),
        contains('Undo that settlement first'),
      );
      final again = await setStatus(tester, 'booked', receipt: 'rec-a');
      expect(again.saved, isFalse);
      expect(again.error, contains('given back'));
      // Deleting the refund from its own page undoes the settlement.
      final deleted = await real(
        tester,
        () => services.deleteServiceRefund(refund),
      );
      expectSaved(deleted!);
      expect(refundsOf('rec-a'), isEmpty);
      expect(receiptLine('rec-a').serviceStatus, 'booked');
      expect(services.settlementDeleteError(savedReceipt('rec-a')), isNull);
    });

    testWidgets('No Show, kept, then booked again: it counts as paid again', (
      tester,
    ) async {
      await real(tester, () => storeReceipt(salonReceipt('rec-b')));
      expectSaved(
        await settle(
          tester,
          receipt: 'rec-b',
          status: 'no_show',
          request: const SettlementRequest.keep(),
        ),
      );
      expect(receiptLine('rec-b').settlement!.kept, 10000);
      expect(services.settlementDeleteError(savedReceipt('rec-b')), isNull);
      expectSaved(await setStatus(tester, 'booked', receipt: 'rec-b'));
      expect(receiptLine('rec-b').isSettled, isFalse);
      expect(refundsOf('rec-b'), isEmpty);
    });

    testWidgets('a room booking\'s sale: the refund leaves the room\'s '
        'payments alone', (tester) async {
      await real(
        tester,
        () => storeReceipt(salonReceipt('rec-c', bookingUuid: 'room-1')),
      );
      expectSaved(
        await settle(
          tester,
          receipt: 'rec-c',
          request: const SettlementRequest.refund(),
        ),
      );
      expect(refundsOf('rec-c').single.bookingUuid, isNull);
    });

    testWidgets('loyalty rewards are left alone', (tester) async {
      final shop = ShopProvider().userShops.first
        ..manageCustomerReward = true
        ..customerPercentageReward = 10;
      addTearDown(
        () =>
            shop
              ..manageCustomerReward = false
              ..customerPercentageReward = 0,
      );
      await real(tester, () => storeReceipt(salonReceipt('rec-d')));
      expectSaved(
        await settle(
          tester,
          receipt: 'rec-d',
          request: const SettlementRequest.refund(),
        ),
      );
      final refund = refundsOf('rec-d').single;
      expect(
        CustomerAccountReceiptsFunc().getCustomerAccountReceipts().where(
          (c) => c.receiptUuid == refund.uuid,
        ),
        isEmpty,
      );
    });
  });

  group('refused, with nothing saved', () {
    // A fresh invoice, settled; expects [error] and no change.
    Future<void> expectRefused(
      WidgetTester tester,
      String uuid,
      SettlementRequest request,
      String error, {
      TempInvoice? invoice,
    }) async {
      await real(
        tester,
        () => storeInvoice(invoice ?? salonInvoice(uuid), paid: 5000),
      );
      final change = await settle(tester, invoice: uuid, request: request);
      expect(change.saved, isFalse);
      expect(change.error, contains(error));
      expect(refundsOf(uuid), isEmpty);
      expect(total(savedInvoice(uuid)), closeTo(20000, 0.001));
      expect(invoiceLine(uuid).serviceStatus, 'booked');
      expect(balance(), 5000);
    }

    testWidgets('a refund without Make Refund', (tester) async {
      grantSettling(without: [auth.makeRefund]);
      await expectRefused(
        tester,
        'no-a',
        const SettlementRequest.refund(),
        'Make Refund',
      );
      // Keeping it needs no such permission.
      expectSaved(
        await settle(
          tester,
          invoice: 'no-a',
          request: const SettlementRequest.keep(),
        ),
      );
    });

    testWidgets('the account without Credit Customers Account', (
      tester,
    ) async {
      grantSettling(without: [auth.creditCustomersAccount]);
      await expectRefused(
        tester,
        'no-b',
        const SettlementRequest.account(),
        'Credit Customers Account',
      );
    });

    testWidgets('the account with no saved customer', (tester) async {
      await expectRefused(
        tester,
        'no-c',
        const SettlementRequest.account(),
        'no saved customer',
        invoice: salonInvoice('no-c', customerUuid: null),
      );
    });

    testWidgets('the account while offline; a refund still works', (
      tester,
    ) async {
      services.settlementOnlineCheck = () async => false;
      await expectRefused(
        tester,
        'no-d',
        const SettlementRequest.account(),
        'internet',
      );
      expectSaved(
        await settle(
          tester,
          invoice: 'no-d',
          request: const SettlementRequest.refund(),
        ),
      );
    });

    testWidgets('the account when another device settled it', (tester) async {
      services.settlementOnServerCheck = (_) async => true;
      await expectRefused(
        tester,
        'no-e',
        const SettlementRequest.account(),
        'another device',
      );
    });

    testWidgets('more than was paid', (tester) async {
      await expectRefused(
        tester,
        'no-f',
        const SettlementRequest.refund(amount: 2600),
        'more than what was paid',
      );
    });

    testWidgets('undoing without Delete Sales', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('no-g'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'no-g',
          request: const SettlementRequest.refund(),
        ),
      );
      grantSettling(without: [auth.deleteSale]);
      final change = await undo(tester, invoice: 'no-g');
      expect(change.saved, isFalse);
      expect(change.error, contains('Delete Sales'));
      expect(refundsOf('no-g'), hasLength(1));
    });

    testWidgets('settling a service that is still on', (tester) async {
      await real(tester, () => storeInvoice(salonInvoice('no-h'), paid: 5000));
      final change = await settle(
        tester,
        invoice: 'no-h',
        status: null,
        request: const SettlementRequest.refund(),
      );
      expect(change.saved, isFalse);
      expect(change.error, contains('Only a cancelled service'));
    });

    testWidgets('while business is closed, money can\'t go back but can be '
        'kept; once open the refund and credit get the session', (
      tester,
    ) async {
      final shop = ShopProvider().userShops.first;
      final before = (shop.enableBusinessSessions, shop.sessionControlledRecords);
      shop
        ..enableBusinessSessions = true
        ..sessionControlledRecords = [
          BusinessSessionRecordTypes.receipts,
          BusinessSessionRecordTypes.customerAccountReceipts,
        ];
      addTearDown(() {
        shop
          ..enableBusinessSessions = before.$1
          ..sessionControlledRecords = before.$2;
        BusinessSessionProvider().clearSessions();
      });
      await expectRefused(
        tester,
        'no-i',
        const SettlementRequest.refund(),
        'Open business',
      );
      await real(tester, () => storeInvoice(salonInvoice('no-j'), paid: 5000));
      expectSaved(
        await settle(
          tester,
          invoice: 'no-j',
          request: const SettlementRequest.keep(),
        ),
      );
      final session = await real(
        tester,
        () => BusinessSessionProvider().openSession(shopId: 1),
      );
      expectSaved(
        await settle(
          tester,
          invoice: 'no-i',
          request: const SettlementRequest.account(),
        ),
      );
      final refund = refundsOf('no-i').single;
      expect(refund.sessionUuid, session!.uuid);
      expect(
        CustomerAccountReceiptsFunc()
            .getCustomerAccountReceipts()
            .singleWhere((c) => c.receiptUuid == refund.uuid)
            .sessionUuid,
        session.uuid,
      );
    });
  });

  testWidgets('a receipt with money given back, and a refund, can\'t be '
      'edited', (tester) async {
    await real(tester, () => storeReceipt(salonReceipt('rec-e')));
    expectSaved(
      await settle(
        tester,
        receipt: 'rec-e',
        request: const SettlementRequest.refund(),
      ),
    );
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
    for (final receipt in [
      savedReceipt('rec-e'),
      refundsOf('rec-e').single,
    ]) {
      await real(
        tester,
        () => sales.onEditReceipt(receipt: receipt, context: context),
      );
      await settle2(tester);
      expect(find.text('Can\'t Edit This Receipt'), findsOneWidget);
      Navigator.of(context, rootNavigator: true).pop();
      await settle2(tester);
    }
    expect(ReceiptsProvider().receipts, isNotEmpty);
  });
}

Future<void> settle2(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}
