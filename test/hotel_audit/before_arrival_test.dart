import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';

import 'hotel_audit_harness.dart';

// Before arrival: availability, a reservation with and without a
// deposit, the room's price, and a saved versus a temporary customer.
// Receptionist in Reception, sessions off.

void main() {
  setUpAll(() async {
    await setUpHotelAudit();
    await loginAs(AuditRole.receptionist, department: reception);
  });
  tearDownAll(tearDownHotelAudit);

  test('a reserved room shows Booked over its dates and clashes with an '
      'overlapping booking; back-to-back is allowed', () async {
    final res = await bookingsProvider.createBookingWithPayment(
      booking: auditBooking(),
    );
    expect(res.isOk, isTrue, reason: res.error);
    final b = res.booking!;
    final room = RoomsProvider().roomByUuid(room101)!;
    final status = roomStatusAt(
      room: room,
      bookings: bookingsProvider.bookingsForRoom(room101),
      at: b.start.add(const Duration(hours: 1)),
    );
    expect(status.status, RoomStatus.booked);
    final overlapping = auditBooking(startIn: b.start.difference(DateTime.now()) + const Duration(hours: 12));
    final clash = await bookingsProvider.createBookingWithPayment(
      booking: overlapping,
    );
    expect(clash.conflicts?.isEmpty, isFalse);
    final backToBack = auditBooking(startIn: b.end.difference(DateTime.now()));
    expect(bookingsProvider.conflictsFor(backToBack).isEmpty, isTrue);
  });

  test('reservation without a deposit: nothing paid, no receipt', () async {
    final res = await bookingsProvider.createBookingWithPayment(
      booking: auditBooking(),
    );
    expect(res.isOk, isTrue, reason: res.error);
    expect(res.receipt, isNull);
    expect(storedBooking(res.booking!.uuid).paid, 0);
    expect(storedBooking(res.booking!.uuid).status, BookingStatus.reserved);
  });

  test('reservation with a deposit: a payment receipt (type 4) in the '
      "booking's department; the balance is what's left", () async {
    final res = await bookingsProvider.createBookingWithPayment(
      booking: auditBooking(department: reception),
      entries: cash(30000),
    );
    expect(res.isOk, isTrue, reason: res.error);
    final r = ReceiptsProvider().receipts.firstWhere(
      (x) => x.uuid == res.receipt!.uuid,
    );
    expect(r.salesTypeIndex, BookingReceiptType.payment);
    expect(r.departmentUuidNew, reception.uuid);
    expect(r.balance, 70000);
    expect(bookingBalance(storedBooking(res.booking!.uuid)), 70000);
  });

  test('a deposit above the amount saves nothing', () async {
    final before = bookingsProvider.bookingsMain.length;
    final res = await bookingsProvider.createBookingWithPayment(
      booking: auditBooking(),
      entries: cash(100001),
    );
    expect(res.isOk, isFalse);
    expect(bookingsProvider.bookingsMain.length, before);
  });

  test('the room\'s daily rate prices the stay (2 nights x 120,000)', () {
    final start = DateTime(2027, 3, 1, 14);
    final price = priceBooking(
      prices: RoomsProvider().roomByUuid(room201)!.getPrices(),
      start: start,
      end: start.add(const Duration(days: 2)),
      bookingType: BookingType.fullTime,
    );
    expect(price.hasRate, isTrue);
    expect(price.total, 240000);
  });

  test('a temporary customer (name only) can\'t pay from an account; a '
      'saved one can up to their balance', () async {
    final temp = auditBooking(customerUuid: null, customerName: 'Walk-in Tolu');
    expect(bookingsProvider.accountBalanceFor(temp.customerUuid), isNull);
    final tempRes = await bookingsProvider.createBookingWithPayment(
      booking: temp,
      entries: [PaymentEntry(method: PaymentMethods.account, amount: 1000)],
    );
    expect(tempRes.isOk, isFalse);
    final saved = auditBooking();
    final savedRes = await bookingsProvider.createBookingWithPayment(
      booking: saved,
      entries: [PaymentEntry(method: PaymentMethods.account, amount: 10000)],
    );
    expect(savedRes.isOk, isTrue, reason: savedRes.error);
  });
}
