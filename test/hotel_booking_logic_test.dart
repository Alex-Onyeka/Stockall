import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';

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

  group('Room Details active booking', () {
    test('the booking holding the room now, else none', () {
      final now = DateTime(2026, 12, 4, 9);
      final active = booking(uuid: 'active');
      final upcoming = booking(
        uuid: 'upcoming',
        start: DateTime(2026, 12, 10, 12),
        end: DateTime(2026, 12, 12, 12),
      );
      final checkedOut = booking(
        uuid: 'checked-out',
        status: BookingStatus.checkedOut,
      );
      final cancelled = booking(
        uuid: 'cancelled',
        status: BookingStatus.cancelled,
      );
      expect(
        activeBookingFor([upcoming, checkedOut, active, cancelled], now)?.uuid,
        'active',
      );
      expect(activeBookingFor([upcoming, checkedOut, cancelled], now), isNull);
      // The end time is not included: at 12:00 on the 5th it's over, but
      // a guest not checked out still holds the room (overstaying).
      expect(
        activeBookingFor([active], DateTime(2026, 12, 5, 12))?.uuid,
        'active',
      );
      expect(
        activeBookingFor([checkedOut], DateTime(2026, 12, 5, 12)),
        isNull,
      );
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

  group('Customer Details bookings', () {
    // now = Dec 4, 10:00.
    final list = [
      booking(
        uuid: 'ended',
        start: DateTime(2026, 11, 20, 12),
        end: DateTime(2026, 11, 22, 12),
      ),
      booking(
        uuid: 'upcoming-late',
        start: DateTime(2026, 12, 20, 12),
        end: DateTime(2026, 12, 21, 12),
      ),
      booking(
        uuid: 'active-late',
        start: DateTime(2026, 12, 1, 12),
        end: DateTime(2026, 12, 9, 12),
      ),
      booking(
        uuid: 'checked-out',
        start: DateTime(2026, 12, 1, 12),
        end: DateTime(2026, 12, 2, 12),
        status: BookingStatus.checkedOut,
      ),
      booking(
        uuid: 'upcoming-soon',
        start: DateTime(2026, 12, 10, 12),
        end: DateTime(2026, 12, 11, 12),
      ),
      // Its dates are ahead, but cancelled goes with the rest.
      booking(
        uuid: 'cancelled',
        start: DateTime(2026, 12, 15, 12),
        end: DateTime(2026, 12, 16, 12),
        status: BookingStatus.cancelled,
      ),
      booking(
        uuid: 'active-soon',
        start: DateTime(2026, 12, 3, 12),
        end: DateTime(2026, 12, 5, 12),
      ),
      booking(
        uuid: 'someone-else',
        start: DateTime(2026, 12, 3, 12),
        end: DateTime(2026, 12, 5, 12),
        customerUuid: 'cust-2',
      ),
    ];

    test('only that customer, ordered as in the All tab', () {
      expect(customerBookings(list, 'cust-1', now).map((b) => b.uuid), [
        // Active: soonest check-out first.
        'active-soon',
        'active-late',
        // Upcoming: soonest check-in first.
        'upcoming-soon',
        'upcoming-late',
        // The rest (cancelled, checked out, ended): newest check-in first.
        'cancelled',
        'checked-out',
        'ended',
      ]);
      expect(customerBookings(list, 'cust-2', now).map((b) => b.uuid), [
        'someone-else',
      ]);
      expect(customerBookings(list, 'cust-none', now), isEmpty);
    });

    test('owed text, as on the Bookings list', () {
      String money(double v) => v.toStringAsFixed(0);
      expect(bookingOwedText(booking(paid: 40000), money), 'Balance 60000');
      expect(bookingOwedText(booking(paid: 100000), money), 'Fully paid');
      expect(
        bookingOwedText(booking(amount: 80000, paid: 100000), money),
        'Overpaid by 20000',
      );
      expect(
        bookingOwedText(
          booking(paid: 30000, status: BookingStatus.cancelled),
          money,
        ),
        'Paid 30000',
      );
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

    test('All: active, upcoming, unpaid, then past', () {
      // ended is past but still owes money, so it sits with unpaid.
      expect(tab(BookingListTab.all), [
        'active',
        'upcoming',
        'ended',
        'cancelled',
        'checked-out',
      ]);
    });

    test('other tabs: newest check-in first', () {
      expect(tab(BookingListTab.past), ['cancelled', 'checked-out', 'ended']);
      expect(tab(BookingListTab.unpaid), ['upcoming', 'ended']);
    });

    test('All: soonest check-out, then soonest check-in, within groups', () {
      final list = [
        booking(
          uuid: 'active-late',
          start: DateTime(2026, 12, 1, 12),
          end: DateTime(2026, 12, 9, 12),
          paid: 100000,
        ),
        booking(
          uuid: 'active-soon',
          start: DateTime(2026, 12, 3, 12),
          end: DateTime(2026, 12, 5, 12),
          paid: 100000,
        ),
        booking(
          uuid: 'upcoming-late',
          start: DateTime(2026, 12, 20, 12),
          end: DateTime(2026, 12, 21, 12),
        ),
        booking(
          uuid: 'upcoming-soon',
          start: DateTime(2026, 12, 10, 12),
          end: DateTime(2026, 12, 11, 12),
        ),
      ];
      expect(
        filterBookings(
          bookings: list,
          tab: BookingListTab.all,
          search: '',
          now: now,
        ).map((b) => b.uuid),
        ['active-soon', 'active-late', 'upcoming-soon', 'upcoming-late'],
      );
    });

    List<String> dated(BookingListTab t, BookingDays days) =>
        filterBookings(
          bookings: all,
          tab: t,
          search: '',
          now: now,
          days: days,
        ).map((b) => b.uuid).toList();

    test('a date limits Past by stay overlap', () {
      // checked-out stayed Dec 3 12:00 to Dec 4 09:00.
      expect(
        dated(BookingListTab.past, BookingDays.single(DateTime(2026, 12, 4))),
        ['checked-out'],
      );
      expect(
        dated(BookingListTab.past, BookingDays.single(DateTime(2026, 11, 21))),
        ['ended'],
      );
      expect(
        dated(BookingListTab.past, BookingDays.single(DateTime(2026, 12, 5))),
        isEmpty,
      );
    });

    test('a range limits Past; either order works', () {
      final range = BookingDays.range(
        DateTime(2026, 12, 7),
        DateTime(2026, 12, 5),
      );
      expect(range.start, DateTime(2026, 12, 5));
      expect(range.end, DateTime(2026, 12, 8));
      expect(dated(BookingListTab.past, range), ['cancelled']);
      expect(
        dated(
          BookingListTab.past,
          BookingDays.range(DateTime(2026, 11, 1), DateTime(2026, 12, 31)),
        ),
        ['cancelled', 'checked-out', 'ended'],
      );
    });

    test('a date leaves Active, Upcoming and Unpaid alone', () {
      final far = BookingDays.single(DateTime(2027, 6, 1));
      expect(dated(BookingListTab.active, far), ['active']);
      expect(dated(BookingListTab.upcoming, far), ['upcoming']);
      expect(dated(BookingListTab.unpaid, far), ['upcoming', 'ended']);
    });

    test('All with a date: active, upcoming and unpaid, plus past that day', () {
      expect(
        dated(BookingListTab.all, BookingDays.single(DateTime(2026, 12, 4))),
        ['active', 'upcoming', 'ended', 'checked-out'],
      );
      expect(
        dated(BookingListTab.all, BookingDays.single(DateTime(2027, 6, 1))),
        ['active', 'upcoming', 'ended'],
      );
    });

    test('BookingDays: single day, today and a missing last day', () {
      final day = BookingDays.single(DateTime(2026, 12, 4, 15, 30));
      expect(day.start, DateTime(2026, 12, 4));
      expect(day.end, DateTime(2026, 12, 5));
      expect(day.isSingleDay, isTrue);
      expect(day.isToday(now), isTrue);
      expect(day.lastDay, DateTime(2026, 12, 4));
      final open = BookingDays.range(DateTime(2026, 12, 4), null);
      expect(open.isSingleDay, isTrue);
      final range = BookingDays.range(
        DateTime(2026, 12, 1),
        DateTime(2026, 12, 4, 23, 59, 59),
      );
      expect(range.isSingleDay, isFalse);
      expect(range.isToday(now), isFalse);
      expect(range.lastDay, DateTime(2026, 12, 4));
    });

    test('search matches customer or room', () {
      expect(tab(BookingListTab.all, search: 'bola'), ['upcoming']);
      expect(tab(BookingListTab.all, search: 'SUITE'), ['upcoming']);
    });
  });

  group('validation', () {
    test('dates: end after start; same day with a later hour is fine', () {
      expect(
        validateBookingDates(start: null, end: now),
        'Choose when the booking starts.',
      );
      expect(
        validateBookingDates(start: now, end: null),
        'Choose when the booking ends.',
      );
      expect(
        validateBookingDates(start: now, end: now),
        'The end must be after the start.',
      );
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
      expect(
        validatePartPayment(amount: null, total: 100),
        'Enter the part payment amount.',
      );
      expect(
        validatePartPayment(amount: 0, total: 100),
        'Enter the part payment amount.',
      );
      expect(
        validatePartPayment(amount: 120, total: 100),
        'The part payment can\'t be more than the booking amount.',
      );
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
      const percentError =
          'The discount must be a percentage between 0 and 100.';
      const noPrice =
          'This room has no price for this booking. Choose a price, add prices in Edit Room.';
      expect(check(discount: '120'), percentError);
      expect(check(discount: 'abc'), percentError);
      expect(
        check(custom: 'x', allowCustom: true),
        'Enter a valid custom amount.',
      );
      // No price for this booking: blocked unless a custom amount is typed.
      expect(check(hasRate: false), noPrice);
      expect(
        check(hasRate: false, allowCustom: true),
        'This room has no price for this booking. Choose a price, add prices in Edit Room, or type a custom amount.',
      );
      expect(check(hasRate: false, allowCustom: true, custom: '50,000'), isNull);
      // A custom amount on a room that doesn't allow it is ignored.
      expect(check(hasRate: false, custom: '50,000'), noPrice);
    });

    test('form: a fixed discount is 0 up to the total', () {
      String? fixed(String discount, {String custom = ''}) =>
          validateBookingForm(
            discountText: discount,
            discountType: BookingDiscountType.fixed,
            subtotal: 30000,
            customAmountText: custom,
            allowCustomAmount: true,
            hasRate: true,
          );
      expect(fixed('5,000'), isNull);
      // Above 100 is fine for an amount.
      expect(fixed('150'), isNull);
      expect(fixed('30,000'), isNull);
      expect(fixed('30,001'), 'The discount can\'t be more than the total.');
      expect(fixed('-1'), 'Enter a valid discount amount.');
      expect(fixed('abc'), 'Enter a valid discount amount.');
      // A custom amount takes no discount, so the cap doesn't apply.
      expect(fixed('40,000', custom: '25,000'), isNull);
    });

    test('a fixed discount is saved with its type and read back', () {
      final prices = [
        RoomPriceClass(
          uuid: 'daily',
          roomUuid: 'room-1',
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
        discount: 5000,
        discountType: BookingDiscountType.fixed,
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
      expect(saved.discount, 5000);
      expect(saved.discountType, BookingDiscountType.fixed);
      expect(saved.amount, 35000);
      final back = bookingPriceOf(saved);
      expect(back.isFixedDiscount, isTrue);
      expect(back.discount, 5000);
      expect(back.discountAmount, 5000);
      expect(back.total, 35000);
    });

    test('no discount saves no type; old bookings read as a percentage', () {
      final noDiscount = priceBooking(
        prices: [
          RoomPriceClass(
            uuid: 'daily',
            roomUuid: 'room-1',
            unit: RoomPriceUnit.daily,
            priceValue: 20000,
            createdAt: DateTime(2026),
          ),
        ],
        start: DateTime(2026, 12, 3, 12),
        end: DateTime(2026, 12, 5, 12),
        bookingType: BookingType.fullTime,
        discountType: BookingDiscountType.fixed,
      );
      final saved = applyBookingPrice(
        base: booking(),
        roomUuid: 'room-1',
        roomName: 'Room 101',
        start: DateTime(2026, 12, 3, 12),
        end: DateTime(2026, 12, 5, 12),
        bookingType: BookingType.fullTime,
        price: noDiscount,
      );
      expect(saved.discount, isNull);
      expect(saved.discountType, isNull);
      // Saved before discountType existed: 10 means 10%.
      final old = booking(amount: 90000)
        ..subtotal = 100000
        ..discount = 10;
      expect(bookingPriceOf(old).isFixedDiscount, isFalse);
      expect(bookingPriceOf(old).discountAmount, 10000);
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
        discount: 10,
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
        discount: 10,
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
      expect(back.discount, 10);
      expect(back.isFixedDiscount, isFalse);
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
      expect(check(0), 'Enter a refund amount above zero.');
      expect(
        check(20001),
        'The refund can\'t be more than the overpaid amount.',
      );
      expect(
        check(5000, method: PaymentMethods.split),
        'Choose how the refund is paid.',
      );
      expect(
        check(5000, method: PaymentMethods.account, account: false),
        'A refund to the customer\'s account needs a saved customer and Manage Customer Account turned on.',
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

    // Full-time, Dec 3 12:00 to Dec 6 12:00 at 30,000/day = 90,000.
    BookingRecord stay({
      double? paid,
      int unit = RoomPriceUnit.daily,
      double rate = 30000,
      double amount = 90000,
      double subtotal = 90000,
      double? discount,
      int? discountType,
      bool customAmount = false,
    }) {
      return booking(amount: amount, paid: paid, end: DateTime(2026, 12, 6, 12))
        ..billedHours = 72
        ..rateUnit = unit
        ..ratePriceUuid = 'rate-1'
        ..rateName = 'Daily'
        ..rateValue = rate
        ..subtotal = subtotal
        ..discount = discount
        ..discountType = discountType
        ..isCustomAmount = customAmount;
    }

    test('fully paid: the amount stays', () {
      final out = checkOutFor(stay(paid: 90000), DateTime(2026, 12, 4, 13));
      expect(out.recalculated, isFalse);
      expect(out.amount, 90000);
      expect(out.end, DateTime(2026, 12, 4, 13));
    });

    test('owing: recalculated for the time stayed (whole days)', () {
      // 25 hours = 2 days on full-time.
      final out = checkOutFor(stay(paid: 10000), DateTime(2026, 12, 4, 13));
      expect(out.recalculated, isTrue);
      expect(out.billedHours, 48);
      expect(out.subtotal, 60000);
      expect(out.amount, 60000);
      expect(out.keptAtPaid, isFalse);
    });

    test('never below what was paid', () {
      // 22 hours = 1 day = 30,000, but 70,000 was paid.
      final out = checkOutFor(stay(paid: 70000), DateTime(2026, 12, 4, 10));
      expect(out.recalculated, isTrue);
      expect(out.stayedAmount, 30000);
      expect(out.amount, 70000);
      expect(out.keptAtPaid, isTrue);
      expect(out.billedHours, 24);
      expect(out.subtotal, 30000);
    });

    test('at or after the booked end: unchanged', () {
      final out = checkOutFor(stay(paid: 0), DateTime(2026, 12, 6, 15));
      expect(out.recalculated, isFalse);
      expect(out.end, DateTime(2026, 12, 6, 12));
      expect(out.amount, 90000);
    });

    test('custom amount and custom named price: unchanged', () {
      final custom = checkOutFor(
        stay(paid: 0, customAmount: true, amount: 50000),
        DateTime(2026, 12, 4, 13),
      );
      expect(custom.recalculated, isFalse);
      expect(custom.amount, 50000);
      final named = checkOutFor(
        stay(paid: 0, unit: RoomPriceUnit.custom, rate: 50000, amount: 50000),
        DateTime(2026, 12, 4, 13),
      );
      expect(named.recalculated, isFalse);
      expect(named.amount, 50000);
    });

    test('a percentage discount still applies', () {
      final out = checkOutFor(
        stay(paid: 0, discount: 10, amount: 81000),
        DateTime(2026, 12, 4, 13),
      );
      expect(out.subtotal, 60000);
      expect(out.amount, 54000);
    });

    test('a fixed discount is kept whole, capped at the new subtotal', () {
      final kept = checkOutFor(
        stay(
          paid: 0,
          discount: 20000,
          discountType: BookingDiscountType.fixed,
          amount: 70000,
        ),
        DateTime(2026, 12, 4, 13),
      );
      expect(kept.amount, 40000);
      final capped = checkOutFor(
        stay(
          paid: 0,
          discount: 50000,
          discountType: BookingDiscountType.fixed,
          amount: 40000,
        ),
        DateTime(2026, 12, 3, 15),
      );
      expect(capped.subtotal, 30000);
      expect(capped.amount, 0);
    });

    test('short-time: the hours stayed, a part hour as a full hour', () {
      final b =
          booking(
              amount: 16000,
              start: DateTime(2026, 12, 3, 10),
              end: DateTime(2026, 12, 3, 18),
            )
            ..bookingType = BookingType.shortTime
            ..billedHours = 8
            ..rateUnit = RoomPriceUnit.hourly
            ..ratePriceUuid = 'hourly'
            ..rateValue = 2000
            ..subtotal = 16000;
      final out = checkOutFor(b, DateTime(2026, 12, 3, 12, 10));
      expect(out.billedHours, 3);
      expect(out.amount, 6000);
    });

    test('the booking keeps its unit (a weekly rate is pro-rated)', () {
      final b =
          booking(
              amount: 100000,
              start: DateTime(2026, 12, 1, 12),
              end: DateTime(2026, 12, 11, 12),
            )
            ..billedHours = 240
            ..rateUnit = RoomPriceUnit.weekly
            ..ratePriceUuid = 'weekly'
            ..rateValue = 70000
            ..subtotal = 100000;
      // Just over 3 days = 4 days = 4/7 of a week.
      final out = checkOutFor(b, DateTime(2026, 12, 4, 12, 1));
      expect(out.billedHours, 96);
      expect(out.amount, 40000);
    });

    test('the saved price shows what was kept at the amount paid', () {
      final b = stay(paid: 70000);
      final out = checkOutFor(b, DateTime(2026, 12, 4, 10));
      final saved = b.copyWith(
        status: BookingStatus.checkedOut,
        end: out.end,
        amount: out.amount,
        billedHours: out.billedHours,
        subtotal: out.subtotal,
      );
      final price = bookingPriceOf(saved);
      expect(price.subtotal, 30000);
      expect(price.total, 70000);
      expect(bookingBalance(saved), 0);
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

  group('changing the customer', () {
    // A booking payment (4) or refund (5) by [customerUuid].
    TempMainReceipt byCustomer(
      String uuid, {
      String customerUuid = 'cust-1',
      double cash = 0,
      double account = 0,
      int type = 4,
      String? bookingUuid = 'b1',
    }) => receipt(
      uuid,
      cash: cash,
      account: account,
      type: type,
      bookingUuid: bookingUuid,
    )..customerUuid = customerUuid;

    test('the account part of payments, minus account refunds', () {
      final b = booking(paid: 70000);
      expect(
        accountRefundOnRemove(b, [
          // A split: only the account part counts.
          byCustomer('p1', cash: 10000, account: 30000),
          byCustomer('p2', account: 20000),
          byCustomer('p3', cash: 10000),
          // Refunded to the account earlier (negative).
          byCustomer('r1', account: -5000, type: 5),
          // Refunded in cash: not an account amount.
          byCustomer('r2', cash: -2000, type: 5),
        ]),
        45000,
      );
    });

    test('only this customer\'s payments on this booking count', () {
      final b = booking(paid: 100000);
      expect(
        accountRefundOnRemove(b, [
          byCustomer('p1', account: 20000),
          byCustomer('other-customer', customerUuid: 'cust-2', account: 9000),
          byCustomer('other-booking', bookingUuid: 'b2', account: 9000),
          // A sale with the same booking uuid isn't a booking payment.
          byCustomer('sale', type: 1, account: 9000),
        ]),
        20000,
      );
    });

    test('never more than the amount paid; nothing below zero', () {
      expect(
        accountRefundOnRemove(booking(paid: 15000), [
          byCustomer('p1', account: 20000),
        ]),
        15000,
      );
      expect(
        accountRefundOnRemove(booking(paid: 0), [
          byCustomer('p1', account: 5000),
          byCustomer('r1', account: -5000, type: 5),
        ]),
        0,
      );
    });

    test('nothing without a saved customer', () {
      expect(
        accountRefundOnRemove(booking(paid: 20000, customerUuid: null), [
          byCustomer('p1', account: 20000),
        ]),
        0,
      );
    });

    test('only while the booking holds the room', () {
      // During the booking's stay.
      final now = DateTime(2026, 12, 4, 10);
      expect(customerChangeBlockedReason(booking(), now: now), isNull);
      expect(
        customerChangeBlockedReason(
          booking(status: BookingStatus.checkedOut),
          now: now,
        ),
        isNotNull,
      );
      expect(
        customerChangeBlockedReason(
          booking(status: BookingStatus.cancelled),
          now: now,
        ),
        isNotNull,
      );
    });

    test('copyWith(clearCustomer) clears both fields; otherwise kept', () {
      final b = booking();
      final cleared = b.copyWith(clearCustomer: true, comment: 'x');
      expect(cleared.customerUuid, isNull);
      expect(cleared.customerName, isNull);
      expect(cleared.comment, 'x');
      expect(b.copyWith(comment: 'y').customerUuid, 'cust-1');
    });
  });

  group('room service', () {
    BookingRoomService record(
      String uuid,
      DateTime time, {
      String note = 'Cleaning',
      DateTime? createdAt,
    }) => BookingRoomService(
      uuid: uuid,
      time: time,
      note: note,
      createdAt: createdAt ?? DateTime(2026, 12, 1),
    );

    test('a new record is added at the end; an edited one keeps its place', () {
      final a = record('a', DateTime(2026, 12, 3, 9));
      final b = record('b', DateTime(2026, 12, 3, 15));
      final added = withRoomService([a], b);
      expect(added.map((r) => r.uuid), ['a', 'b']);
      final edited = withRoomService(
        added,
        record('a', DateTime(2026, 12, 3, 10), note: 'Towels'),
      );
      expect(edited.map((r) => r.uuid), ['a', 'b']);
      expect(edited.first.note, 'Towels');
      // The list given isn't changed.
      expect(added.first.note, 'Cleaning');
    });

    test('listed latest time first, then the latest added', () {
      final b =
          booking()
            ..roomServices = [
              record('early', DateTime(2026, 12, 3, 9)),
              record('late', DateTime(2026, 12, 4, 9)),
              record(
                'same-older',
                DateTime(2026, 12, 3, 12),
                createdAt: DateTime(2026, 12, 1),
              ),
              record(
                'same-newer',
                DateTime(2026, 12, 3, 12),
                createdAt: DateTime(2026, 12, 2),
              ),
            ];
      expect(roomServicesNewestFirst(b).map((r) => r.uuid), [
        'late',
        'same-newer',
        'same-older',
        'early',
      ]);
      expect(roomServicesNewestFirst(booking()), isEmpty);
    });

    test('a new record goes to the room\'s first attendant still on staff', () {
      expect(
        defaultRoomServiceAttendant(['gone', 'sub-2', 'sub-1'], ['sub-1', 'sub-2']),
        'sub-2',
      );
      expect(defaultRoomServiceAttendant([], ['sub-1']), isNull);
      expect(defaultRoomServiceAttendant(['gone'], ['sub-1']), isNull);
    });

    test('a cancelled or checked-out booking blocks room service', () {
      // During the booking's stay.
      final now = DateTime(2026, 12, 4, 10);
      expect(roomServiceBlockedReason(booking(), now: now), isNull);
      expect(
        roomServiceBlockedReason(
          booking(status: BookingStatus.checkedOut),
          now: now,
        ),
        isNotNull,
      );
      expect(
        roomServiceBlockedReason(
          booking(status: BookingStatus.cancelled),
          now: now,
        ),
        isNotNull,
      );
    });

    test('editing dates or price keeps the room service', () {
      final base =
          booking()..roomServices = [record('a', DateTime(2026, 12, 3, 9))];
      final price = priceBooking(
        prices: [
          RoomPriceClass(
            uuid: 'daily',
            roomUuid: 'room-1',
            unit: RoomPriceUnit.daily,
            priceValue: 20000,
            createdAt: DateTime(2026),
          ),
        ],
        start: DateTime(2026, 12, 3, 12),
        end: DateTime(2026, 12, 5, 12),
        bookingType: BookingType.fullTime,
      );
      final saved = applyBookingPrice(
        base: base,
        roomUuid: 'room-1',
        roomName: 'Room 101',
        start: DateTime(2026, 12, 3, 12),
        end: DateTime(2026, 12, 5, 12),
        bookingType: BookingType.fullTime,
        price: price,
      );
      expect(saved.getRoomServices().single.uuid, 'a');
    });
  });
}
