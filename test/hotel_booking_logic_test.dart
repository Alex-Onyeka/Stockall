import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';

BookingRecord booking({
  String uuid = 'b1',
  DateTime? start,
  DateTime? end,
  double amount = 100000,
  double? paid,
  int status = BookingStatus.active,
  String room = 'Room 101',
  String? customer = 'Ada',
  String? customerUuid = 'cust-1',
}) {
  return BookingRecord(
    uuid: uuid,
    shopId: 1,
    roomUuid: 'room-1',
    roomName: room,
    customerName: customer,
    customerUuid: customerUuid,
    start: start ?? DateTime(2026, 12, 3, 12),
    end: end ?? DateTime(2026, 12, 5, 12),
    bookingType: BookingType.fullTime,
    billedHours: 48,
    subtotal: amount,
    amount: amount,
    status: status,
    departmentUuid: 'dept-1',
    departmentName: 'Front Desk',
    createdAt: DateTime(2026, 12, 1),
    amountPaid: paid,
  );
}

TempMainReceipt receipt(
  String uuid, {
  String? bookingUuid = 'b1',
  double cash = 0,
  double bank = 0,
  double account = 0,
  int type = 4,
}) {
  return TempMainReceipt(
    uuid: uuid,
    createdAt: DateTime(2026, 12, 1),
    shopId: 1,
    staffId: 's',
    staffName: 'Staff',
    paymentMethod: PaymentMethods.cash,
    bank: bank,
    cashAlt: cash,
    customerAccount: account,
    isInvoice: false,
    salesTypeIndex: type,
    departmentName: null,
    departmentUuidNew: null,
    cartName: null,
    subStaffName: null,
    comment: null,
    bookingUuid: bookingUuid,
  );
}

void main() {
  final now = DateTime(2026, 12, 4, 10);

  group('money', () {
    test('balance and payment status', () {
      expect(bookingBalance(booking(paid: null)), 100000);
      expect(
        bookingPaymentStatus(booking(paid: null)),
        BookingPaymentStatus.unpaid,
      );
      expect(
        bookingPaymentStatus(booking(paid: 40000)),
        BookingPaymentStatus.part,
      );
      expect(bookingBalance(booking(paid: 40000)), 60000);
      expect(
        bookingPaymentStatus(booking(paid: 100000)),
        BookingPaymentStatus.paid,
      );
    });

    test('an amount lowered below what was paid is overpaid', () {
      final b = booking(amount: 80000, paid: 100000);
      expect(bookingBalance(b), -20000);
      expect(bookingPaymentStatus(b), BookingPaymentStatus.overpaid);
    });

    test('net paid: payments minus refunds', () {
      expect(
        netPaidFromReceipts([
          receipt('p1', cash: 30000),
          receipt('p2', bank: 20000, account: 10000),
          receipt('r1', cash: -15000, type: 5),
        ]),
        45000,
      );
    });
  });

  group('amount paid repair (receipts are the source of truth)', () {
    test('two devices paying offline: every receipt counts once', () {
      // Device A's payment is on the server; device B's is still queued
      // here, and the server also has B's earlier upload of another one.
      final merged = mergeBookingReceipts(
        server: [receipt('a1', cash: 50000), receipt('b1p', cash: 20000)],
        localPending: [receipt('b1p', cash: 20000), receipt('b2', cash: 5000)],
        pendingDeleteUuids: {},
      );
      expect(merged.map((r) => r.uuid).toSet(), {'a1', 'b1p', 'b2'});
      expect(netPaidFromReceipts(merged), 75000);
    });

    test('receipts waiting to be deleted here are left out', () {
      final merged = mergeBookingReceipts(
        server: [receipt('a1', cash: 50000), receipt('a2', cash: 10000)],
        localPending: [],
        pendingDeleteUuids: {'a2'},
      );
      expect(netPaidFromReceipts(merged), 50000);
    });

    test('a refund rejected by the server stays counted while queued', () {
      final merged = mergeBookingReceipts(
        server: [receipt('p1', cash: 50000)],
        localPending: [receipt('r1', cash: -20000, type: 5)],
        pendingDeleteUuids: {},
      );
      expect(netPaidFromReceipts(merged), 30000);
    });
  });

  group('dashboard Room Bookings count', () {
    test('active and upcoming bookings; not past, checked out or cancelled', () {
      final now = DateTime(2026, 12, 4, 9);
      final bookings = [
        booking(uuid: 'active'),
        booking(
          uuid: 'upcoming',
          start: DateTime(2026, 12, 10, 12),
          end: DateTime(2026, 12, 12, 12),
        ),
        booking(
          uuid: 'past',
          start: DateTime(2026, 11, 1, 12),
          end: DateTime(2026, 11, 2, 12),
        ),
        booking(uuid: 'checked-out', status: BookingStatus.checkedOut),
        booking(
          uuid: 'cancelled-upcoming',
          start: DateTime(2026, 12, 10, 12),
          end: DateTime(2026, 12, 12, 12),
          status: BookingStatus.cancelled,
        ),
      ];
      expect(activeAndUpcomingBookings(bookings, now), 2);
      expect(activeAndUpcomingBookings(const [], now), 0);
    });
  });

  group('bookings list', () {
    final active = booking(
      uuid: 'active',
      start: DateTime(2026, 12, 3, 12),
      end: DateTime(2026, 12, 5, 12),
      paid: 100000,
    );
    final upcoming = booking(
      uuid: 'upcoming',
      start: DateTime(2026, 12, 10, 12),
      end: DateTime(2026, 12, 11, 12),
      room: 'Suite 2',
      customer: 'Bola',
    );
    final ended = booking(
      uuid: 'ended',
      start: DateTime(2026, 11, 20, 12),
      end: DateTime(2026, 11, 22, 12),
      paid: 50000,
    );
    final checkedOut = booking(
      uuid: 'checked-out',
      start: DateTime(2026, 12, 3, 12),
      end: DateTime(2026, 12, 4, 9),
      status: BookingStatus.checkedOut,
      paid: 100000,
    );
    final cancelled = booking(
      uuid: 'cancelled',
      start: DateTime(2026, 12, 6, 12),
      end: DateTime(2026, 12, 7, 12),
      status: BookingStatus.cancelled,
    );
    final all = [active, upcoming, ended, checkedOut, cancelled];

    List<String> tab(BookingListTab t, {String search = ''}) =>
        filterBookings(
          bookings: all,
          tab: t,
          search: search,
          now: now,
        ).map((b) => b.uuid).toList();

    test('tabs', () {
      expect(tab(BookingListTab.active), ['active']);
      expect(tab(BookingListTab.upcoming), ['upcoming']);
      // Past: ended, checked out and cancelled.
      expect(tab(BookingListTab.past).toSet(), {
        'ended',
        'checked-out',
        'cancelled',
      });
      // Unpaid: money still owed, cancelled bookings excluded.
      expect(tab(BookingListTab.unpaid).toSet(), {'upcoming', 'ended'});
      expect(tab(BookingListTab.all).length, 5);
    });

    test('newest start first', () {
      expect(tab(BookingListTab.all).first, 'upcoming');
      expect(tab(BookingListTab.all).last, 'ended');
    });

    test('search matches customer or room', () {
      expect(tab(BookingListTab.all, search: 'bola'), ['upcoming']);
      expect(tab(BookingListTab.all, search: 'SUITE'), ['upcoming']);
    });
  });

  group('validation', () {
    test('dates: end after start; same day with a later hour is fine', () {
      expect(validateBookingDates(start: null, end: now), isNotNull);
      expect(validateBookingDates(start: now, end: null), isNotNull);
      expect(validateBookingDates(start: now, end: now), isNotNull);
      expect(
        validateBookingDates(
          start: DateTime(2026, 12, 4, 12),
          end: DateTime(2026, 12, 4, 16),
        ),
        isNull,
      );
    });

    test('payment: above zero and not more than the balance', () {
      PaymentEntry cash(double a) =>
          PaymentEntry(method: PaymentMethods.cash, amount: a);
      expect(
        validateBookingPayment(amount: 0, balance: 100, entries: [cash(0)]),
        isNotNull,
      );
      expect(
        validateBookingPayment(
          amount: 150,
          balance: 100,
          entries: [cash(150)],
        ),
        isNotNull,
      );
      expect(
        validateBookingPayment(
          amount: 100,
          balance: 100,
          entries: [cash(100)],
        ),
        isNull,
      );
    });

    test('payment: split must add up; Account needs a customer balance', () {
      expect(
        validateBookingPayment(
          amount: 100,
          balance: 100,
          entries: [
            PaymentEntry(method: PaymentMethods.cash, amount: 60),
            PaymentEntry(method: 'GTBank', amount: 30),
          ],
        ),
        isNotNull,
      );
      expect(
        validateBookingPayment(
          amount: 100,
          balance: 100,
          entries: [PaymentEntry(method: PaymentMethods.account, amount: 100)],
        ),
        isNotNull,
      );
      expect(
        validateBookingPayment(
          amount: 100,
          balance: 100,
          entries: [PaymentEntry(method: PaymentMethods.account, amount: 100)],
          accountBalance: 50,
        ),
        isNotNull,
      );
      expect(
        validateBookingPayment(
          amount: 100,
          balance: 100,
          entries: [PaymentEntry(method: PaymentMethods.account, amount: 100)],
          accountBalance: 500,
        ),
        isNull,
      );
    });

    test('refund: up to net paid, one method, Account only when allowed', () {
      expect(
        validateRefund(
          amount: 0,
          netPaid: 100,
          method: PaymentMethods.cash,
          accountAllowed: true,
        ),
        isNotNull,
      );
      expect(
        validateRefund(
          amount: 120,
          netPaid: 100,
          method: PaymentMethods.cash,
          accountAllowed: true,
        ),
        isNotNull,
      );
      expect(
        validateRefund(
          amount: 50,
          netPaid: 100,
          method: PaymentMethods.split,
          accountAllowed: true,
        ),
        isNotNull,
      );
      expect(
        validateRefund(
          amount: 50,
          netPaid: 100,
          method: PaymentMethods.account,
          accountAllowed: false,
        ),
        isNotNull,
      );
      expect(
        validateRefund(
          amount: 100,
          netPaid: 100,
          method: 'GTBank',
          accountAllowed: false,
        ),
        isNull,
      );
    });
  });

  group('payment method entries', () {
    test('one method: the whole amount, custom bank name kept', () {
      List<String> methods(int option, {String? bank}) =>
          bookingPaymentEntries(option: option, amount: 500, bankName: bank)
              .map((e) => '${e.method}:${e.amount}')
              .toList();
      expect(methods(BookingPaymentOption.cash), ['Cash:500.0']);
      expect(methods(BookingPaymentOption.bank), ['Bank:500.0']);
      expect(methods(BookingPaymentOption.bank, bank: 'GTBank'), [
        'GTBank:500.0',
      ]);
      expect(methods(BookingPaymentOption.account), ['Account:500.0']);
    });

    test('split: typed amounts, zeros dropped, checked against the total', () {
      final entries = bookingPaymentEntries(
        option: BookingPaymentOption.split,
        amount: 500,
        bankName: 'GTBank',
        splitCash: 300,
        splitBank: 200,
      );
      expect(entries.map((e) => e.method), [PaymentMethods.cash, 'GTBank']);
      expect(
        validateBookingPayment(amount: 500, balance: 500, entries: entries),
        isNull,
      );
      final short = bookingPaymentEntries(
        option: BookingPaymentOption.split,
        amount: 500,
        splitCash: 300,
      );
      expect(
        validateBookingPayment(amount: 500, balance: 500, entries: short),
        isNotNull,
      );
    });
  });

  group('picker default time', () {
    final day = DateTime(2026, 12, 10);

    test('a picked day starts at 12:00 PM', () {
      expect(defaultBookingMoment(day: day), DateTime(2026, 12, 10, 12));
      // A start on an earlier day doesn't change it.
      expect(
        defaultBookingMoment(day: day, notBefore: DateTime(2026, 12, 9, 15)),
        DateTime(2026, 12, 10, 12),
      );
    });

    test('an end on the start\'s day after 12:00 PM: the next hour', () {
      expect(
        defaultBookingMoment(day: day, notBefore: DateTime(2026, 12, 10, 12)),
        DateTime(2026, 12, 10, 13),
      );
      expect(
        defaultBookingMoment(
          day: day,
          notBefore: DateTime(2026, 12, 10, 16, 30),
        ),
        DateTime(2026, 12, 10, 17),
      );
      // A start before noon on the same day keeps 12:00 PM.
      expect(
        defaultBookingMoment(day: day, notBefore: DateTime(2026, 12, 10, 9)),
        DateTime(2026, 12, 10, 12),
      );
    });

    test('late start: stays on the same day', () {
      expect(
        defaultBookingMoment(
          day: day,
          notBefore: DateTime(2026, 12, 10, 23, 15),
        ),
        DateTime(2026, 12, 10, 23, 59),
      );
    });
  });

  group('Book Room form', () {
    test('amount paid now: full, part or nothing', () {
      expect(
        bookingPayNowAmount(payNow: BookingPayNow.paid, total: 75000.004),
        75000,
      );
      expect(
        bookingPayNowAmount(
          payNow: BookingPayNow.part,
          total: 75000,
          partAmount: 20000,
        ),
        20000,
      );
      expect(
        bookingPayNowAmount(payNow: BookingPayNow.part, total: 75000),
        0,
      );
      expect(
        bookingPayNowAmount(
          payNow: BookingPayNow.unpaid,
          total: 75000,
          partAmount: 20000,
        ),
        0,
      );
    });

    test('part payment: above zero and not more than the amount', () {
      expect(validatePartPayment(amount: null, total: 100), isNotNull);
      expect(validatePartPayment(amount: 0, total: 100), isNotNull);
      expect(validatePartPayment(amount: 120, total: 100), isNotNull);
      expect(validatePartPayment(amount: 40, total: 100), isNull);
      expect(validatePartPayment(amount: 100, total: 100), isNull);
    });

    test('form: discount 0–100, custom amount, a price is needed', () {
      String? check({
        String discount = '',
        String custom = '',
        bool allowCustom = false,
        bool hasRate = true,
      }) => validateBookingForm(
        discountText: discount,
        customAmountText: custom,
        allowCustomAmount: allowCustom,
        hasRate: hasRate,
      );
      expect(check(), isNull);
      expect(check(discount: '15'), isNull);
      expect(check(discount: '120'), isNotNull);
      expect(check(discount: 'abc'), isNotNull);
      expect(check(custom: 'x', allowCustom: true), isNotNull);
      // No price for this booking: blocked unless a custom amount is typed.
      expect(check(hasRate: false), isNotNull);
      expect(check(hasRate: false, allowCustom: true), isNotNull);
      expect(check(hasRate: false, allowCustom: true, custom: '50,000'), isNull);
      // A custom amount on a room that doesn't allow it is ignored.
      expect(check(hasRate: false, custom: '50,000'), isNotNull);
    });

    test('editing applies the new price and keeps payments', () {
      final original = booking(amount: 100000, paid: 60000);
      final prices = [
        RoomPriceClass(
          uuid: 'daily',
          roomUuid: 'room-2',
          unit: RoomPriceUnit.daily,
          priceValue: 20000,
          createdAt: DateTime(2026),
        ),
      ];
      final start = DateTime(2026, 12, 3, 12);
      final end = DateTime(2026, 12, 5, 12);
      final price = priceBooking(
        prices: prices,
        start: start,
        end: end,
        bookingType: BookingType.fullTime,
        discountPercent: 10,
      );
      final edited = applyBookingPrice(
        base: original,
        roomUuid: 'room-2',
        roomName: 'Room 202',
        start: start,
        end: end,
        bookingType: BookingType.fullTime,
        price: price,
      );
      expect(edited.uuid, original.uuid);
      expect(edited.roomUuid, 'room-2');
      expect(edited.roomName, 'Room 202');
      expect(edited.billedHours, 48);
      expect(edited.rateUnit, RoomPriceUnit.daily);
      expect(edited.subtotal, 40000);
      expect(edited.discount, 10);
      expect(edited.amount, 36000);
      // Payments stay; the lower amount leaves it overpaid.
      expect(edited.paid, 60000);
      expect(bookingBalance(edited), -24000);
      expect(bookingPaymentStatus(edited), BookingPaymentStatus.overpaid);
      expect(edited.customerUuid, original.customerUuid);
      expect(edited.departmentUuid, original.departmentUuid);
      expect(edited.createdAt, original.createdAt);
    });

    test('a custom amount clears the old rate fields', () {
      final original = booking();
      final price = priceBooking(
        prices: const [],
        start: DateTime(2026, 12, 3, 12),
        end: DateTime(2026, 12, 4, 12),
        bookingType: BookingType.fullTime,
        allowCustomAmount: true,
        customAmount: 15000,
      );
      final edited = applyBookingPrice(
        base: original..rateUnit = RoomPriceUnit.weekly,
        roomUuid: 'room-1',
        roomName: 'Room 101',
        start: DateTime(2026, 12, 3, 12),
        end: DateTime(2026, 12, 4, 12),
        bookingType: BookingType.fullTime,
        price: price,
      );
      expect(edited.rateUnit, isNull);
      expect(edited.isCustomAmount, isTrue);
      expect(edited.amount, 15000);
      expect(edited.discount, isNull);
    });
  });

  group('Booking Details', () {
    test('state chip: upcoming, active, ended, checked out, cancelled', () {
      expect(
        bookingStateOf(
          booking(start: DateTime(2026, 12, 6), end: DateTime(2026, 12, 7)),
          now,
        ),
        BookingState.upcoming,
      );
      expect(bookingStateOf(booking(), now), BookingState.active);
      expect(
        bookingStateOf(
          booking(start: DateTime(2026, 12, 1), end: DateTime(2026, 12, 2)),
          now,
        ),
        BookingState.ended,
      );
      expect(
        bookingStateOf(booking(status: BookingStatus.checkedOut), now),
        BookingState.checkedOut,
      );
      expect(
        bookingStateOf(booking(status: BookingStatus.cancelled), now),
        BookingState.cancelled,
      );
      // A booking ending exactly now has ended.
      expect(
        bookingStateOf(booking(start: DateTime(2026, 12, 3), end: now), now),
        BookingState.ended,
      );
    });

    test('saved booking price matches Book Room\'s breakdown', () {
      final prices = [
        RoomPriceClass(
          uuid: 'weekly',
          roomUuid: 'room-1',
          unit: RoomPriceUnit.weekly,
          priceValue: 70000,
          createdAt: DateTime(2026),
        ),
      ];
      final start = DateTime(2026, 12, 1, 12);
      final end = DateTime(2026, 12, 11, 12);
      final price = priceBooking(
        prices: prices,
        start: start,
        end: end,
        bookingType: BookingType.fullTime,
        discountPercent: 10,
      );
      final saved = applyBookingPrice(
        base: booking(),
        roomUuid: 'room-1',
        roomName: 'Room 101',
        start: start,
        end: end,
        bookingType: BookingType.fullTime,
        price: price,
      );
      final back = bookingPriceOf(saved);
      expect(back.billedHours, price.billedHours);
      expect(back.rateUnit, RoomPriceUnit.weekly);
      expect(back.rateValue, 70000);
      expect(back.quantity, closeTo(price.quantity, 1e-9));
      expect(back.subtotal, price.subtotal);
      expect(back.discountPercent, 10);
      expect(back.discountAmount, price.discountAmount);
      expect(back.total, price.total);
      expect(back.isCustomRate, isFalse);
    });

    test('refund amount: none, full net paid, or the typed partial', () {
      expect(refundAmountFor(choice: RefundChoice.none, netPaid: 500), 0);
      expect(refundAmountFor(choice: RefundChoice.full, netPaid: 500), 500);
      expect(refundAmountFor(choice: RefundChoice.full, netPaid: -5), 0);
      expect(
        refundAmountFor(
          choice: RefundChoice.partial,
          netPaid: 500,
          partialAmount: 120.004,
        ),
        120,
      );
      expect(refundAmountFor(choice: RefundChoice.partial, netPaid: 500), 0);
    });
  });

  group('Refund Overpayment', () {
    test('overpaid amount, and which bookings can refund it', () {
      expect(overpaidAmount(booking(amount: 80000, paid: 100000)), 20000);
      expect(overpaidAmount(booking(amount: 100000, paid: 100000)), 0);
      expect(overpaidAmount(booking(amount: 100000, paid: 40000)), 0);
      expect(canRefundOverpayment(booking(amount: 80000, paid: 100000)), isTrue);
      // Checked-out bookings too.
      expect(
        canRefundOverpayment(
          booking(
            amount: 80000,
            paid: 100000,
            status: BookingStatus.checkedOut,
          ),
        ),
        isTrue,
      );
      // Not cancelled ones (Cancel has its own refund).
      expect(
        canRefundOverpayment(
          booking(amount: 80000, paid: 100000, status: BookingStatus.cancelled),
        ),
        isFalse,
      );
      expect(canRefundOverpayment(booking(amount: 100000, paid: 100000)), isFalse);
    });

    test('limited to the overpaid amount, one method, Account when allowed', () {
      String? check(
        double amount, {
        String method = PaymentMethods.cash,
        bool account = true,
      }) => validateOverpaymentRefund(
        amount: amount,
        overpaid: 20000,
        method: method,
        accountAllowed: account,
      );
      expect(check(20000), isNull);
      expect(check(5000, method: 'GTBank'), isNull);
      expect(check(0), isNotNull);
      expect(check(20001), contains('overpaid'));
      expect(check(5000, method: PaymentMethods.split), isNotNull);
      expect(
        check(5000, method: PaymentMethods.account, account: false),
        isNotNull,
      );
      expect(check(5000, method: PaymentMethods.account), isNull);
    });

    test('the refund receipt is type 5 and brings the booking back to paid', () {
      final b = booking(amount: 80000, paid: 100000);
      final r = buildBookingRefundReceipt(
        booking: b,
        amount: overpaidAmount(b),
        method: PaymentMethods.account,
        uuid: 'r1',
        createdAt: now,
        staffId: 's',
        staffName: 'Staff',
        comment: 'Overpayment refund',
      );
      expect(r.salesTypeIndex, 5);
      expect(r.customerAccount, -20000);
      expect(r.paymentEntries!.single.amount, -20000);
      final after = b.copyWith(amountPaid: b.paid + r.getTotalRevenue());
      expect(bookingBalance(after), 0);
      expect(bookingPaymentStatus(after), BookingPaymentStatus.paid);
      // Refunds don't count as rewards.
      expect(r.getCustomerReward(), 0);
    });
  });

  group('deleting a booking receipt', () {
    test('a payment comes off; a refund is added back', () {
      final b = booking(paid: 60000);
      expect(paidAfterDeletingReceipt(b, receipt('p', cash: 40000)), 20000);
      expect(
        paidAfterDeletingReceipt(b, receipt('r', bank: -15000, type: 5)),
        75000,
      );
      expect(
        paidAfterDeletingReceipt(
          b,
          receipt('s', cash: 10000, bank: 5000, account: 5000),
        ),
        40000,
      );
    });
  });

  group('check out', () {
    test('only once started; never later than the booked end', () {
      final b = booking();
      expect(canCheckOut(b, DateTime(2026, 12, 3, 11)), isFalse);
      expect(canCheckOut(b, now), isTrue);
      expect(checkOutEnd(b, now), now);
      final late = DateTime(2026, 12, 6, 9);
      expect(checkOutEnd(b, late), b.end);
      expect(
        canCheckOut(booking(status: BookingStatus.cancelled), now),
        isFalse,
      );
    });
  });

  group('receipts', () {
    test('payment receipt: type 4, booking fields, entries, balance', () {
      final b = booking(paid: 20000);
      final r = buildBookingPaymentReceipt(
        booking: b,
        entries: [
          PaymentEntry(method: PaymentMethods.cash, amount: 30000),
          PaymentEntry(method: 'GTBank', amount: 10000),
          PaymentEntry(method: PaymentMethods.account, amount: 0),
        ],
        uuid: 'r1',
        createdAt: now,
        staffId: 'staff-1',
        staffName: 'Ade Obi',
      );
      expect(r.salesTypeIndex, 4);
      expect(r.isInvoice, isFalse);
      expect(r.invoiceUuid, isNull);
      expect(r.bookingUuid, 'b1');
      expect(r.roomUuid, 'room-1');
      expect(r.roomName, 'Room 101');
      expect(r.bookingStart, b.start);
      expect(r.bookingEnd, b.end);
      expect(r.customerUuid, 'cust-1');
      expect(r.departmentUuidNew, 'dept-1');
      expect(r.cashAlt, 30000);
      expect(r.bank, 10000);
      expect(r.customerAccount, 0);
      expect(r.getTotalRevenue(), 40000);
      expect(r.paymentMethod, PaymentMethods.split);
      expect(r.paymentEntries!.map((e) => e.method), [
        PaymentMethods.cash,
        'GTBank',
      ]);
      // 100000 - 20000 already paid - 40000 now.
      expect(r.balance, 40000);
    });

    test('single custom bank payment keeps the bank name', () {
      final r = buildBookingPaymentReceipt(
        booking: booking(),
        entries: [PaymentEntry(method: 'GTBank', amount: 5000)],
        uuid: 'r1',
        createdAt: now,
        staffId: null,
        staffName: null,
      );
      expect(r.paymentMethod, 'GTBank');
      expect(r.bank, 5000);
    });

    test('refund receipt: type 5, negative amounts and entry', () {
      for (final (method, cash, bank, account) in [
        (PaymentMethods.cash, -25000.0, 0.0, 0.0),
        ('GTBank', 0.0, -25000.0, 0.0),
        (PaymentMethods.account, 0.0, 0.0, -25000.0),
      ]) {
        final r = buildBookingRefundReceipt(
          booking: booking(paid: 60000),
          amount: 25000,
          method: method,
          uuid: 'r1',
          createdAt: now,
          staffId: 'staff-1',
          staffName: 'Ade Obi',
          comment: 'Guest left early',
        );
        expect(r.salesTypeIndex, 5, reason: method);
        expect(r.bookingUuid, 'b1');
        expect(r.cashAlt, cash, reason: method);
        expect(r.bank, bank, reason: method);
        expect(r.customerAccount, account, reason: method);
        expect(r.getTotalRevenue(), -25000);
        expect(r.paymentMethod, method);
        expect(r.paymentEntries!.single.method, method);
        expect(r.paymentEntries!.single.amount, -25000);
        expect(r.displayPayments().single.amount, -25000);
        expect(r.comment, 'Guest left early');
      }
    });

    test('customer rewards are off for booking receipts', () {
      final payment = receipt('p1', cash: 50000);
      final refund = receipt('r1', cash: -50000, type: 5);
      final sale = receipt('s1', bookingUuid: null, cash: 50000, type: 1);
      expect(payment.isBookingReceipt, isTrue);
      expect(refund.isBookingReceipt, isTrue);
      expect(sale.isBookingReceipt, isFalse);
      // Returns before reading the shop's reward percentage.
      expect(payment.getCustomerReward(), 0);
      expect(refund.getCustomerReward(), 0);
      // Like receiptKindOf: type 4/5 needs its booking uuid, and a
      // booking uuid alone (another type) is not enough.
      expect(receipt('x', bookingUuid: null, type: 4).isBookingReceipt, isFalse);
      expect(receipt('y', bookingUuid: null, type: 5).isBookingReceipt, isFalse);
      expect(receipt('z', type: 1).isBookingReceipt, isFalse);
    });
  });
}
