import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';

import 'hotel_booking_orders_test.dart' show line;
import 'hotel_screen_harness.dart';

// Add Payment on a booking with orders (addPaymentWithOrders), saved for
// real: the harness's active booking owes 45,000 on the room and 20,000
// on its invoice (30,000, 10,000 paid). Then Refund Overpayment, limited
// to the room's overpayment less what the booking's invoices owe. Plain
// async tests, so Hive saves run on the real clock.

final provider = BookingRecordsProvider();

double invoiceOwed() =>
    InvoicesProvider().invoicesMain
        .firstWhere((i) => i.uuid == hotel.bookingInvoiceUuid)
        .getBalance();

// An unpaid invoice of [total] made from [bookingUuid].
Future<void> saveInvoice(String uuid, String bookingUuid, double total) async {
  await InvoicesFunc().createInvoices(
    TempInvoice(
      uuid: uuid,
      createdAt: DateTime.now(),
      shopId: 1,
      staffId: 'staff-a',
      staffName: 'Ada',
      paymentMethod: PaymentMethods.cash,
      bank: 0,
      cashAlt: total,
      customerName: longCustomerName,
      customerUuid: adaUuid,
      departmentName: null,
      departmentUuidNew: null,
      cartName: null,
      subStaffName: null,
      comment: null,
      bookingUuid: bookingUuid,
    ),
  );
  await InvoicesProvider().loadInvoicesOffline(1);
}

List<PaymentEntry> cash(double amount) => [
  PaymentEntry(method: PaymentMethods.cash, amount: amount),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    // A real invoice has items (the payment's event log names them).
    InvoicesProvider().invoicesMain
        .firstWhere((i) => i.uuid == hotel.bookingInvoiceUuid)
        .items = [line()..uuid = 'inv-line-1'];
  });
  tearDownAll(tearDownHotelHarness);

  test('the combined balance is the room\'s plus the invoice\'s', () {
    final m = provider.bookingMoneyFor(hotel.booking(hotel.activeBookingUuid));
    expect(m.roomBalance, 45000);
    expect(m.invoicesOwed, 20000);
    expect(m.balance, 65000);
  });

  test('more than the combined balance saves nothing', () async {
    final receipts = ReceiptsProvider().receipts.length;
    final result = await provider.addPaymentWithOrders(
      booking: hotel.booking(hotel.activeBookingUuid),
      entries: cash(65001),
    );
    expect(result.isOk, isFalse);
    expect(result.error, contains('more than the balance'));
    expect(ReceiptsProvider().receipts.length, receipts);
  });

  test('less than the invoice owes: only the invoice is paid', () async {
    final booking = hotel.booking(hotel.activeBookingUuid);
    final roomReceipts = provider.receiptsForBooking(booking.uuid).length;
    final result = await provider.addPaymentWithOrders(
      booking: booking,
      entries: cash(8000),
    );
    expect(result.isOk, isTrue, reason: result.error);
    expect(result.receipt, isNull);
    expect(invoiceOwed(), 12000);
    expect(hotel.booking(booking.uuid).paid, 45000);
    expect(provider.receiptsForBooking(booking.uuid).length, roomReceipts);
    final payment = provider.invoicePaymentsForBooking(booking.uuid).last;
    expect(payment.salesTypeIndex, 2);
    expect(payment.invoiceUuid, hotel.bookingInvoiceUuid);
    expect(payment.getTotalRevenue(), 8000);
  });

  test('a split pays the invoice first, then the room', () async {
    final booking = hotel.booking(hotel.activeBookingUuid);
    final result = await provider.addPaymentWithOrders(
      booking: booking,
      entries: [
        PaymentEntry(method: PaymentMethods.cash, amount: 15000),
        PaymentEntry(method: gtbBank.displayName, amount: 10000),
      ],
      banks: [gtbBank],
    );
    expect(result.isOk, isTrue, reason: result.error);

    // The invoice: 12,000 in cash, and it's paid off.
    expect(invoiceOwed(), 0);
    final invoicePayment =
        provider.invoicePaymentsForBooking(booking.uuid).last;
    expect(
      invoicePayment.paymentEntries!.map((e) => '${e.method} ${e.amount}'),
      ['Cash 12000.0'],
    );
    expect(invoicePayment.cashAlt, 12000);
    expect(invoicePayment.bank, 0);
    expect(invoicePayment.selectedBank, isNull);

    // The room: the other 3,000 cash and the 10,000 by bank, one receipt.
    final roomPayment = result.receipt!;
    expect(roomPayment.salesTypeIndex, BookingReceiptType.payment);
    expect(roomPayment.paymentEntries!.map((e) => '${e.method} ${e.amount}'), [
      'Cash 3000.0',
      '${gtbBank.displayName} 10000.0',
    ]);
    expect(roomPayment.selectedBank?.uuid, gtbBank.uuid);
    expect(hotel.booking(booking.uuid).paid, 58000);

    final m = provider.bookingMoneyFor(hotel.booking(booking.uuid));
    expect(m.invoicesOwed, 0);
    expect(m.balance, 32000);
    // The room payments don't include the invoice payments.
    expect(
      provider
          .receiptsForBooking(booking.uuid)
          .every((r) => r.invoiceUuid == null),
      isTrue,
    );
    expect(returnBookingRecordsProvider(), same(provider));
  });

  // Each receipt of a split saves its own part's bank details, not one
  // bank for every part.
  group('the bank details on each part', () {
    test('the one custom bank in a part, else none', () {
      PaymentEntry entry(String method, double amount) =>
          PaymentEntry(method: method, amount: amount);
      final banks = [gtbBank, opayPos];
      expect(
        bookingPartSelectedBank([
          entry(PaymentMethods.cash, 100),
          entry(gtbBank.displayName, 200),
        ], banks)?.uuid,
        gtbBank.uuid,
      );
      expect(
        bookingPartSelectedBank([entry(opayPos.displayName, 50)], banks)?.uuid,
        opayPos.uuid,
      );
      // Plain Bank and Cash carry no bank details.
      expect(
        bookingPartSelectedBank([
          entry(PaymentMethods.bank, 100),
          entry(PaymentMethods.cash, 100),
        ], banks),
        isNull,
      );
      // Two custom banks in one part: neither is picked.
      expect(
        bookingPartSelectedBank([
          entry(gtbBank.displayName, 100),
          entry(opayPos.displayName, 100),
        ], banks),
        isNull,
      );
      // A bank the payment didn't use isn't matched.
      expect(
        bookingPartSelectedBank([entry(gtbBank.displayName, 100)], [opayPos]),
        isNull,
      );
    });

    test('GTBank then Opay over an invoice and the room: each receipt '
        'keeps its own bank', () async {
      // The upcoming booking: 50,000 on the room, nothing paid, plus a new
      // 5,000 invoice.
      final uuid = hotel.upcomingBookingUuid;
      const invoiceUuid = 'b1e0ce04-0000-0000-0000-000000000004';
      await saveInvoice(invoiceUuid, uuid, 5000);
      InvoicesProvider().invoicesMain
          .firstWhere((i) => i.uuid == invoiceUuid)
          .items = [line()..uuid = 'inv-line-4'];
      final result = await provider.addPaymentWithOrders(
        booking: hotel.booking(uuid),
        entries: [
          PaymentEntry(method: gtbBank.displayName, amount: 5000),
          PaymentEntry(method: opayPos.displayName, amount: 3000),
        ],
        banks: [gtbBank, opayPos],
      );
      expect(result.isOk, isTrue, reason: result.error);
      final invoicePayment = ReceiptsProvider().receipts.firstWhere(
        (r) => r.invoiceUuid == invoiceUuid,
      );
      expect(
        invoicePayment.paymentEntries!.map((e) => '${e.method} ${e.amount}'),
        ['${gtbBank.displayName} 5000.0'],
      );
      expect(invoicePayment.selectedBank?.uuid, gtbBank.uuid);
      final roomPayment = result.receipt!;
      expect(
        roomPayment.paymentEntries!.map((e) => '${e.method} ${e.amount}'),
        ['${opayPos.displayName} 3000.0'],
      );
      expect(roomPayment.selectedBank?.uuid, opayPos.uuid);
    });
  });

  // The overpaid booking: 135,000 paid, then shortened to 90,000.
  group('Refund Overpayment less what the invoices owe', () {
    test('the whole overpayment while no invoice owes', () {
      final booking = hotel.booking(hotel.overpaidBookingUuid);
      expect(provider.refundableOverpayment(booking), 45000);
    });

    test(
      'an unpaid invoice lowers it; no more than that is refunded',
      () async {
        await saveInvoice(
          'b1e0ce02-0000-0000-0000-000000000002',
          hotel.overpaidBookingUuid,
          30000,
        );
        final booking = hotel.booking(hotel.overpaidBookingUuid);
        expect(provider.refundableOverpayment(booking), 15000);
        expect(provider.bookingMoneyFor(booking).balance, -15000);

        final tooMuch = await provider.refundOverpayment(
          booking: booking,
          amount: 15001,
          method: PaymentMethods.cash,
        );
        expect(tooMuch.isOk, isFalse);
        expect(tooMuch.error, contains('more than the overpaid amount'));
        expect(hotel.booking(booking.uuid).paid, 135000);

        final ok = await provider.refundOverpayment(
          booking: booking,
          amount: 15000,
          method: PaymentMethods.cash,
        );
        expect(ok.isOk, isTrue, reason: ok.error);
        expect(hotel.booking(booking.uuid).paid, 120000);
        expect(provider.refundableOverpayment(hotel.booking(booking.uuid)), 0);
      },
    );

    test('nothing to refund once the invoices owe as much or more', () async {
      await saveInvoice(
        'b1e0ce03-0000-0000-0000-000000000003',
        hotel.overpaidBookingUuid,
        20000,
      );
      final booking = hotel.booking(hotel.overpaidBookingUuid);
      // Room overpaid by 30,000; the invoices owe 50,000.
      expect(provider.refundableOverpayment(booking), 0);
      expect(
        canRefundOverpayment(
          booking,
          invoicesOwed: provider.bookingMoneyFor(booking).invoicesOwed,
        ),
        isFalse,
      );
      final result = await provider.refundOverpayment(
        booking: booking,
        amount: 1000,
        method: PaymentMethods.cash,
      );
      expect(result.isOk, isFalse);
      expect(result.error, 'This booking has no overpayment to refund.');
    });
  });
}
