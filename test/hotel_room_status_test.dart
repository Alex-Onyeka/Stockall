import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';

RoomClass room({
  bool manageAvailability = true,
  bool isAvailable = true,
  String? unavailableReason,
  bool manualBooked = false,
  List<RoomUnavailablePeriod>? periods,
}) {
  return RoomClass(
    uuid: 'room-1',
    shopId: 1,
    name: 'Room 101',
    manageAvailability: manageAvailability,
    isAvailable: isAvailable,
    unavailableReason: unavailableReason,
    manualBooked: manualBooked,
    unavailablePeriods: periods,
    createdAt: DateTime(2026),
  );
}

BookingRecord booking(
  String uuid,
  DateTime start,
  DateTime end, {
  int status = BookingStatus.active,
  String roomUuid = 'room-1',
}) {
  return BookingRecord(
    uuid: uuid,
    shopId: 1,
    roomUuid: roomUuid,
    roomName: 'Room 101',
    customerName: 'Ada',
    start: start,
    end: end,
    bookingType: BookingType.fullTime,
    billedHours: 0,
    subtotal: 0,
    amount: 0,
    status: status,
    createdAt: DateTime(2026),
  );
}

RoomUnavailablePeriod period(
  DateTime start,
  DateTime? end, {
  String reason = 'Undergoing construction',
}) {
  return RoomUnavailablePeriod(
    uuid: 'period-1',
    start: start,
    end: end,
    reason: reason,
    createdAt: DateTime(2026),
  );
}

final now = DateTime(2026, 12, 10, 15);
final dec5 = DateTime(2026, 12, 5, 12);
final dec12 = DateTime(2026, 12, 12, 12);

void main() {
  group('roomStatusAt', () {
    test('available with no bookings', () {
      final info = roomStatusAt(room: room(), bookings: [], at: now);
      expect(info.status, RoomStatus.available);
    });

    test('booked while now is inside an active booking', () {
      final b = booking('b1', dec5, dec12);
      final info = roomStatusAt(room: room(), bookings: [b], at: now);
      expect(info.status, RoomStatus.booked);
      expect(info.booking, same(b));
    });

    test('a booking months ahead does not change today', () {
      final b = booking(
        'b1',
        DateTime(2027, 3, 1, 12),
        DateTime(2027, 3, 5, 12),
      );
      final info = roomStatusAt(room: room(), bookings: [b], at: now);
      expect(info.status, RoomStatus.available);
    });

    test('available again at the moment a booking ends, once checked out '
        '(or never checked in)', () {
      for (final status in [BookingStatus.checkedOut, BookingStatus.reserved]) {
        final b = booking('b1', dec5, now, status: status);
        final info = roomStatusAt(room: room(), bookings: [b], at: now);
        expect(info.status, RoomStatus.available, reason: '$status');
        expect(info.isOverdue, isFalse);
      }
    });

    test('a checked-in guest past the end, not checked out, keeps the room: '
        'Booked, Due for Check-Out', () {
      final b = booking('b1', dec5, now);
      final info = roomStatusAt(room: room(), bookings: [b], at: now);
      expect(info.status, RoomStatus.booked);
      expect(info.booking?.uuid, 'b1');
      expect(info.isOverdue, isTrue);
    });

    test('booked from the moment a booking starts', () {
      final b = booking('b1', now, dec12);
      final info = roomStatusAt(room: room(), bookings: [b], at: now);
      expect(info.status, RoomStatus.booked);
    });

    test('cancelled bookings never hold the room', () {
      final b = booking(
        'b1',
        dec5,
        dec12,
        status: BookingStatus.cancelled,
      );
      final info = roomStatusAt(room: room(), bookings: [b], at: now);
      expect(info.status, RoomStatus.available);
    });

    test("another room's booking is ignored", () {
      final b = booking('b1', dec5, dec12, roomUuid: 'room-2');
      final info = roomStatusAt(room: room(), bookings: [b], at: now);
      expect(info.status, RoomStatus.available);
    });

    test('staff-set unavailable wins over a booking, with reason', () {
      final info = roomStatusAt(
        room: room(isAvailable: false, unavailableReason: 'Repairs'),
        bookings: [booking('b1', dec5, dec12)],
        at: now,
      );
      expect(info.status, RoomStatus.unavailable);
      expect(info.reason, 'Repairs');
    });

    test('unavailable while a date range covers now', () {
      final p = period(dec5, dec12);
      final info = roomStatusAt(
        room: room(periods: [p]),
        bookings: [],
        at: now,
      );
      expect(info.status, RoomStatus.unavailable);
      expect(info.period, same(p));
      expect(info.reason, 'Undergoing construction');
    });

    test('an open-ended range covers every later moment', () {
      final info = roomStatusAt(
        room: room(periods: [period(dec5, null)]),
        bookings: [],
        at: DateTime(2030),
      );
      expect(info.status, RoomStatus.unavailable);
    });

    test('a range that has ended no longer applies', () {
      final info = roomStatusAt(
        room: room(periods: [period(DateTime(2026, 11, 1), dec5)]),
        bookings: [],
        at: now,
      );
      expect(info.status, RoomStatus.available);
    });

    test('not managed: staff choose booked/available, bookings ignored',
        () {
      final b = booking('b1', dec5, dec12);
      expect(
        roomStatusAt(
          room: room(manageAvailability: false),
          bookings: [b],
          at: now,
        ).status,
        RoomStatus.available,
      );
      expect(
        roomStatusAt(
          room: room(manageAvailability: false, manualBooked: true),
          bookings: [],
          at: now,
        ).status,
        RoomStatus.booked,
      );
    });
  });

  group('bookingConflicts', () {
    test('an overlapping active booking clashes', () {
      final result = bookingConflicts(
        room: room(),
        bookings: [booking('b1', dec5, dec12)],
        start: now,
        end: now.add(const Duration(days: 5)),
      );
      expect(result.bookings.map((b) => b.uuid), ['b1']);
      expect(result.isEmpty, isFalse);
    });

    test('back-to-back bookings do not clash', () {
      final result = bookingConflicts(
        room: room(),
        bookings: [booking('b1', dec5, dec12)],
        start: dec12,
        end: dec12.add(const Duration(days: 1)),
        // Before b1 ends, so its guest isn't overstaying.
        now: now,
      );
      expect(result.isEmpty, isTrue);
    });

    test('cancelled bookings and the booking being edited are skipped',
        () {
      final result = bookingConflicts(
        room: room(),
        bookings: [
          booking('b1', dec5, dec12, status: BookingStatus.cancelled),
          booking('b2', dec5, dec12),
        ],
        start: now,
        end: now.add(const Duration(hours: 3)),
        ignoreBookingUuid: 'b2',
      );
      expect(result.isEmpty, isTrue);
    });

    test('an unavailable range in the way clashes', () {
      final result = bookingConflicts(
        room: room(periods: [period(dec5, dec12)]),
        bookings: [],
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 6),
      );
      expect(result.periods.length, 1);
    });

    test('a future booking does not clash with an earlier stay', () {
      final result = bookingConflicts(
        room: room(),
        bookings: [
          booking(
            'b1',
            DateTime(2027, 3, 1, 12),
            DateTime(2027, 3, 5, 12),
          ),
        ],
        start: now,
        end: dec12,
      );
      expect(result.isEmpty, isTrue);
    });
  });

  group('bookingsBlockingDelete', () {
    test('a current booking blocks deleting the room', () {
      final blocking = bookingsBlockingDelete(
        room: room(),
        bookings: [booking('b1', dec5, dec12)],
        now: now,
      );
      expect(blocking.map((b) => b.uuid), ['b1']);
    });

    test('an upcoming booking blocks deleting the room', () {
      final blocking = bookingsBlockingDelete(
        room: room(),
        bookings: [
          booking('b1', DateTime(2027, 3, 1), DateTime(2027, 3, 5)),
        ],
        now: now,
      );
      expect(blocking, hasLength(1));
    });

    test('only past, cancelled or checked-out bookings: can delete', () {
      final blocking = bookingsBlockingDelete(
        room: room(),
        bookings: [
          booking('past', DateTime(2026, 11, 1), DateTime(2026, 11, 3)),
          booking(
            'cancelled',
            dec5,
            dec12,
            status: BookingStatus.cancelled,
          ),
          booking(
            'checked-out',
            dec5,
            dec12,
            status: BookingStatus.checkedOut,
          ),
          booking('other-room', dec5, dec12, roomUuid: 'room-2'),
        ],
        now: now,
      );
      expect(blocking, isEmpty);
    });

    test('a booking ending exactly now no longer blocks', () {
      expect(
        bookingsBlockingDelete(
          room: room(),
          bookings: [booking('b1', dec5, now)],
          now: now,
        ),
        isEmpty,
      );
    });

    test('blocking bookings come earliest first', () {
      final blocking = bookingsBlockingDelete(
        room: room(),
        bookings: [
          booking('later', DateTime(2027, 3, 1), DateTime(2027, 3, 5)),
          booking('now', dec5, dec12),
        ],
        now: now,
      );
      expect(blocking.map((b) => b.uuid), ['now', 'later']);
    });
  });
}
