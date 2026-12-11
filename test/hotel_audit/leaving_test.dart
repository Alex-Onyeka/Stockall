import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';

import 'hotel_audit_harness.dart';

// Leaving: check-out with a balance and with credit, early and late
// check-out, no-show, cancel with refund, and Delete Booking with its
// records (offline). Receptionist in Reception, sessions off. Each test
// uses its own room so the stays (which start in the past) don't clash.

Future<BookingRecord> stay({
  required String room,
  required Duration startIn,
  int nights = 2,
  int status = BookingStatus.active,
  double pay = 0,
}) async {
  final res = await bookingsProvider.createBookingWithPayment(
    booking: auditBooking(
      roomUuid: room,
      startIn: startIn,
      nights: nights,
      status: status,
      department: reception,
    ),
    entries: pay > 0 ? cash(pay) : const [],
  );
  expect(res.isOk, isTrue, reason: res.error);
  return res.booking!;
}

void main() {
  setUpAll(() async {
    await setUpHotelAudit();
    await loginAs(AuditRole.receptionist, department: reception);
    // One more room per test.
    final extra = [
      for (var i = 1; i <= 9; i++) auditRoom('room-l$i', 'Room L$i', 50000),
    ];
    await RoomsFunc().insertAll(extra);
    RoomsProvider().roomsMain.addAll(extra);
  });
  tearDownAll(tearDownHotelAudit);

  test('check-out on time with a balance: the amount stays, the balance '
      'is still owed, the room is no longer clean', () async {
    final b = await stay(
      room: 'room-l1',
      startIn: const Duration(days: -2, minutes: 1),
      pay: 40000,
    );
    final res = await bookingsProvider.checkOut(storedBooking(b.uuid));
    expect(res.isOk, isTrue, reason: res.error);
    final s = storedBooking(b.uuid);
    expect(s.status, BookingStatus.checkedOut);
    expect(s.amount, 100000);
    expect(bookingsProvider.bookingMoneyFor(s).owes, isTrue);
    // Cleaning (with a cleaning time set) or Needs Cleaning.
    expect(
      RoomsProvider().roomByUuid('room-l1')!.housekeeping,
      isNot(RoomHousekeepingStatus.clean),
    );
  });

  test('early check-out re-prices for the nights stayed, never below what '
      'was paid', () async {
    final b = await stay(
      room: 'room-l2',
      startIn: const Duration(days: -1, hours: -1),
      nights: 4,
      pay: 30000,
    );
    final res = await bookingsProvider.checkOut(storedBooking(b.uuid));
    expect(res.isOk, isTrue, reason: res.error);
    final s = storedBooking(b.uuid);
    // 2 started days x 50,000.
    expect(s.amount, 100000);
    expect(s.end.isBefore(b.end), isTrue);
  });

  test('check-out with credit: the overpayment can be refunded', () async {
    final b = await stay(
      room: 'room-l3',
      startIn: const Duration(days: -1, hours: -1),
      nights: 4,
      pay: 200000,
    );
    final res = await bookingsProvider.checkOut(storedBooking(b.uuid));
    expect(res.isOk, isTrue, reason: res.error);
    final s = storedBooking(b.uuid);
    // Not below what was paid.
    expect(s.amount, 200000);
    expect(overpaidAmount(s), 0);
    // Lower the amount (an edit before check-out would) to make credit.
    final credit = s.copyWith(amount: 150000);
    expect(overpaidAmount(credit), 50000);
    expect(canRefundOverpayment(credit), isTrue);
  });

  test('late check-out: the end stays the booked end and nothing is added '
      'for the extra time', () async {
    final b = await stay(
      room: 'room-l4',
      startIn: const Duration(days: -2, hours: -5),
      pay: 100000,
    );
    final res = await bookingsProvider.checkOut(storedBooking(b.uuid));
    expect(res.isOk, isTrue, reason: res.error);
    final s = storedBooking(b.uuid);
    // Booked end was 5 hours ago; the guest left now.
    expect(s.end, b.end);
    expect(s.amount, 100000);
    expect(bookingsProvider.bookingMoneyFor(s).owes, isFalse);
  });

  test('no-show keeps the deposit; nothing is refunded', () async {
    final b = await stay(
      room: 'room-l5',
      startIn: const Duration(days: 3),
      status: BookingStatus.reserved,
      pay: 25000,
    );
    final res = await bookingsProvider.markNoShow(storedBooking(b.uuid));
    expect(res.isOk, isTrue, reason: res.error);
    final s = storedBooking(b.uuid);
    expect(s.status, BookingStatus.noShow);
    expect(s.paid, 25000);
    expect(
      ReceiptsProvider().receipts.where(
        (r) => r.bookingUuid == b.uuid && r.isBookingRefund,
      ),
      isEmpty,
    );
  });

  test('cancel with refund: a refund receipt (type 5), paid lowered', () async {
    final b = await stay(
      room: 'room-l6',
      startIn: const Duration(days: 3),
      status: BookingStatus.reserved,
      pay: 25000,
    );
    final res = await bookingsProvider.cancelWithRefund(
      booking: storedBooking(b.uuid),
      refundAmount: 20000,
      reason: 'Flight cancelled',
    );
    expect(res.isOk, isTrue, reason: res.error);
    final s = storedBooking(b.uuid);
    expect(s.status, BookingStatus.cancelled);
    expect(s.paid, 5000);
    final refund = ReceiptsProvider().receipts.firstWhere(
      (r) => r.bookingUuid == b.uuid && r.isBookingRefund,
    );
    expect(refund.getTotalRevenue(), -20000);
  });

  test('H11/H15: a cancelled booking is deleted with its payments only '
      'online and with Delete Sales; on its own it works offline', () async {
    final b = await stay(
      room: 'room-l7',
      startIn: const Duration(days: 3),
      status: BookingStatus.reserved,
      pay: 10000,
    );
    await bookingsProvider.cancelWithRefund(booking: storedBooking(b.uuid));
    final records = bookingsProvider.deleteRecordsFor(b.uuid);
    expect(records.bookingReceipts, hasLength(1));
    Iterable<Object> receiptsLeft() =>
        ReceiptsProvider().receipts.where((r) => r.bookingUuid == b.uuid);

    // The receptionist hasn't got Delete Sales: refused, nothing deleted.
    expect(currentUser().access.contains(Authorizations().deleteSale), isFalse);
    var res = await bookingsProvider.deleteBooking(
      storedBooking(b.uuid),
      withRecords: true,
    );
    expect(res.isOk, isFalse);
    expect(res.error, contains('needs Delete Sales'));
    expect(bookingsProvider.bookingByUuid(b.uuid), isNotNull);
    expect(receiptsLeft(), isNotEmpty);

    // With it, but offline (tests run offline): refused, nothing deleted.
    currentUser().access.add(Authorizations().deleteSale);
    addTearDown(() => currentUser().access.remove(Authorizations().deleteSale));
    expect(await bookingsProvider.canDeleteRecordsOnline(), isFalse);
    res = await bookingsProvider.deleteBooking(
      storedBooking(b.uuid),
      withRecords: true,
    );
    expect(res.isOk, isFalse);
    expect(res.error, BookingRecordsProvider.deleteRecordsOfflineMessage);
    expect(bookingsProvider.bookingByUuid(b.uuid), isNotNull);
    expect(receiptsLeft(), isNotEmpty);

    // Online: the booking and its payment go.
    bookingsProvider.deleteRecordsOnlineCheck = () async => true;
    addTearDown(() => bookingsProvider.deleteRecordsOnlineCheck = null);
    res = await bookingsProvider.deleteBooking(
      storedBooking(b.uuid),
      withRecords: true,
    );
    expect(res.isOk, isTrue, reason: res.error);
    expect(bookingsProvider.bookingByUuid(b.uuid), isNull);
    expect(receiptsLeft(), isEmpty);
  });

  test('H11: offline, a cancelled booking can still be deleted on its own; '
      'its payments stay', () async {
    final b = await stay(
      room: 'room-l9',
      startIn: const Duration(days: 3),
      status: BookingStatus.reserved,
      pay: 5000,
    );
    await bookingsProvider.cancelWithRefund(booking: storedBooking(b.uuid));
    expect(await bookingsProvider.canDeleteRecordsOnline(), isFalse);
    final res = await bookingsProvider.deleteBooking(storedBooking(b.uuid));
    expect(res.isOk, isTrue, reason: res.error);
    expect(bookingsProvider.bookingByUuid(b.uuid), isNull);
    expect(
      ReceiptsProvider().receipts.where((r) => r.bookingUuid == b.uuid),
      isNotEmpty,
    );
  });

  test('an active booking can\'t be deleted', () async {
    final b = await stay(
      room: 'room-l8',
      startIn: const Duration(hours: -1),
    );
    final res = await bookingsProvider.deleteBooking(storedBooking(b.uuid));
    expect(res.isOk, isFalse);
  });
}
