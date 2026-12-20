import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/providers/rooms_provider.dart';

import 'hotel_audit_harness.dart';

// Check-in separate from creating a booking: a booking is saved not
// checked in (reserved); Check In records the time. Receptionist in
// Reception, sessions off.

Future<BookingRecord> book({
  Duration? startIn,
  String room = room101,
  int status = BookingStatus.reserved,
  int nights = 2,
  double pay = 0,
}) async {
  final res = await bookingsProvider.createBookingWithPayment(
    booking: auditBooking(
      roomUuid: room,
      startIn: startIn,
      status: status,
      nights: nights,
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
  });
  tearDownAll(tearDownHotelAudit);

  group('Check In', () {
    test('a walk-in not checked in, checked in later: start and amount '
        'stay, the time is recorded', () async {
      final b = await book(
        room: room102,
        startIn: const Duration(minutes: -50),
        nights: 1,
      );
      expect(storedBooking(b.uuid).checkedInAt, isNull);
      final before = DateTime.now();
      final res = await bookingsProvider.checkIn(storedBooking(b.uuid));
      expect(res.isOk, isTrue, reason: res.error);
      final s = storedBooking(b.uuid);
      expect(s.status, BookingStatus.active);
      expect(s.start, b.start);
      expect(s.amount, b.amount);
      expect(s.checkedInAt!.isBefore(before), isFalse);
      expect(checkInTimeOf(s), s.checkedInAt);
    });

    test('a start up to 5 minutes ahead is on time: start and amount stay',
        () async {
      final b = await book(
        room: room201,
        startIn: const Duration(minutes: 3),
        nights: 1,
      );
      expect(startsNow(b.start, DateTime.now()), isTrue);
      final res = await bookingsProvider.checkIn(storedBooking(b.uuid));
      expect(res.isOk, isTrue, reason: res.error);
      final s = storedBooking(b.uuid);
      expect(s.status, BookingStatus.active);
      expect(s.start, b.start);
      expect(s.amount, b.amount);
      expect(s.checkedInAt, isNotNull);
    });

    test('further ahead it is still an early check-in that moves the start',
        () async {
      final b = await book(startIn: const Duration(minutes: 30), nights: 1);
      final res = await bookingsProvider.checkIn(storedBooking(b.uuid));
      expect(res.isOk, isTrue, reason: res.error);
      final s = storedBooking(b.uuid);
      expect(s.start.isBefore(b.start), isTrue);
      expect(s.checkedInAt, isNotNull);
      // Tidy: free the room for later tests.
      await bookingsProvider.cancelWithRefund(booking: s);
    });
  });

  group('A guest not checked in', () {
    test('can\'t be checked out', () async {
      final b = await book(startIn: const Duration(hours: -2), nights: 1);
      final s = storedBooking(b.uuid);
      expect(canCheckOut(s, DateTime.now()), isFalse);
      final res = await bookingsProvider.checkOut(s);
      expect(res.isOk, isFalse);
      expect(storedBooking(b.uuid).status, BookingStatus.reserved);
      await bookingsProvider.cancelWithRefund(booking: s);
    });

    test('cancel leaves the room\'s housekeeping alone', () async {
      final b = await book(
        room: room102,
        startIn: const Duration(days: 3),
        nights: 1,
      );
      // Pretend it started an hour ago, so this is a walk-in in the room.
      final started = storedBooking(b.uuid)
        ..start = DateTime.now().subtract(const Duration(hours: 1));
      final before = RoomsProvider().roomByUuid(room102)!.housekeeping;
      final res = await bookingsProvider.cancelWithRefund(booking: started);
      expect(res.isOk, isTrue, reason: res.error);
      expect(RoomsProvider().roomByUuid(room102)!.housekeeping, before);
      expect(before, RoomHousekeepingStatus.clean);
    });

    test('no-show works on a walk-in never checked in; deposit kept',
        () async {
      final b = await book(
        startIn: const Duration(hours: -2),
        nights: 1,
        pay: 10000,
      );
      final res = await bookingsProvider.markNoShow(storedBooking(b.uuid));
      expect(res.isOk, isTrue, reason: res.error);
      final s = storedBooking(b.uuid);
      expect(s.status, BookingStatus.noShow);
      expect(s.paid, 10000);
      expect(s.checkedInAt, isNull);
      expect(checkInTimeOf(s), isNull);
    });
  });

  group('States, tabs and room status', () {
    final now = DateTime(2026, 12, 19, 14);
    BookingRecord at(
      Duration startIn,
      Duration length, {
      int status = BookingStatus.reserved,
      DateTime? checkedInAt,
    }) => auditBooking(status: status)
      ..start = now.add(startIn)
      ..end = now.add(startIn + length)
      ..createdAt = now.subtract(const Duration(days: 3))
      ..checkedInAt = checkedInAt;

    test('reserved: Reserved before its start, Awaiting Check-In from it, '
        'Not Checked In once it ended', () {
      final future = at(const Duration(hours: 5), const Duration(days: 1));
      final started = at(const Duration(hours: -1), const Duration(days: 1));
      final soon = at(const Duration(minutes: 4), const Duration(days: 1));
      final ended = at(const Duration(days: -2), const Duration(days: 1));
      expect(bookingStateOf(future, now), BookingState.reserved);
      expect(bookingStateOf(started, now), BookingState.awaitingCheckIn);
      expect(bookingStateOf(soon, now), BookingState.awaitingCheckIn);
      expect(bookingStateOf(ended, now), BookingState.notCheckedIn);
      expect(BookingState.awaitingCheckIn.label, 'Awaiting Check-In');
      expect(BookingState.notCheckedIn.label, 'Not Checked In');

      bool inTab(BookingRecord b, BookingListTab t) => bookingInTab(b, t, now);
      for (final b in [future, started, soon]) {
        expect(inTab(b, BookingListTab.upcoming), isTrue);
        expect(inTab(b, BookingListTab.past), isFalse);
        expect(inTab(b, BookingListTab.active), isFalse);
      }
      expect(inTab(ended, BookingListTab.upcoming), isFalse);
      expect(inTab(ended, BookingListTab.past), isTrue);
      expect(inTab(ended, BookingListTab.active), isFalse);
      // The dashboard's count no longer includes the lapsed one.
      expect(activeAndUpcomingBookings([future, started, ended], now), 2);
    });

    test('an active booking with no recorded time is never "not checked '
        'in": it shows the backfill\'s estimate', () {
      final createdBeforeStart =
          at(const Duration(hours: -1), const Duration(days: 1),
              status: BookingStatus.active)
            ..createdAt = now.subtract(const Duration(days: 2));
      final createdAfterStart =
          at(const Duration(hours: -3), const Duration(days: 1),
              status: BookingStatus.active)
            ..createdAt = now.subtract(const Duration(hours: 2));
      final checkedOut =
          at(const Duration(days: -3), const Duration(days: 1),
              status: BookingStatus.checkedOut);
      expect(checkInTimeOf(createdBeforeStart), createdBeforeStart.start);
      expect(checkInTimeOf(createdAfterStart), createdAfterStart.createdAt);
      expect(checkInTimeOf(checkedOut), checkedOut.start);
      expect(bookingStateOf(createdBeforeStart, now), BookingState.active);
      expect(isAwaitingCheckIn(createdBeforeStart, now), isFalse);
      expect(canCheckOut(createdBeforeStart, now), isTrue);
      // A recorded time wins over the estimate.
      final recorded = now.subtract(const Duration(minutes: 20));
      expect(
        checkInTimeOf(createdBeforeStart..checkedInAt = recorded),
        recorded,
      );
      // Cancelled before check-in: no time.
      expect(
        checkInTimeOf(at(Duration.zero, const Duration(days: 1),
            status: BookingStatus.cancelled)),
        isNull,
      );
    });

    test('a reserved guest holds the room: Booked, awaiting check-in; '
        'the Active Booking card finds them, activeBookingFor doesn\'t',
        () {
      final room = RoomsProvider().roomByUuid(room101)!;
      final reserved = at(const Duration(hours: -1), const Duration(days: 1))
        ..roomUuid = room101;
      final info = roomStatusAt(room: room, bookings: [reserved], at: now);
      expect(info.status, RoomStatus.booked);
      expect(info.awaitingCheckIn, isTrue);
      expect(info.isOverdue, isFalse);
      expect(activeBookingFor([reserved], now), isNull);
      expect(currentBookingFor([reserved], now), same(reserved));

      final active = at(const Duration(hours: -1), const Duration(days: 1),
          status: BookingStatus.active)
        ..roomUuid = room101;
      final activeInfo = roomStatusAt(room: room, bookings: [active], at: now);
      expect(activeInfo.status, RoomStatus.booked);
      expect(activeInfo.awaitingCheckIn, isFalse);
      expect(currentBookingFor([reserved, active], now), same(active));

      // Past its end a reservation never checked in is not overstaying.
      final lapsed = at(const Duration(days: -2), const Duration(days: 1))
        ..roomUuid = room101;
      expect(isOverstaying(lapsed, now), isFalse);
      expect(
        roomStatusAt(room: room, bookings: [lapsed], at: now).status,
        RoomStatus.available,
      );
      expect(currentBookingFor([lapsed], now), isNull);
    });
  });
}
