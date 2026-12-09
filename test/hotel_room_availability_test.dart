import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_availability.dart';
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
  String uuid,
  DateTime start,
  DateTime? end, {
  String? reason = 'Renovation',
}) {
  return RoomUnavailablePeriod(
    uuid: uuid,
    start: start,
    end: end,
    reason: reason,
    createdAt: DateTime(2026),
  );
}

void main() {
  // Tue Dec 1 2026, 10:00.
  final now = DateTime(2026, 12, 1, 10);

  group('calendar day colour', () {
    test('a day with no bookings or periods is available', () {
      final info = roomDayInfo(
        room: room(),
        bookings: [],
        day: DateTime(2026, 12, 10),
        now: now,
      );
      expect(info.status, RoomStatus.available);
      expect(info.bookings, isEmpty);
    });

    test('any part of a day counts: check-in, middle and check-out days', () {
      final b = booking(
        'b1',
        DateTime(2026, 12, 7, 12),
        DateTime(2026, 12, 9, 12),
      );
      for (final d in [7, 8, 9]) {
        final info = roomDayInfo(
          room: room(),
          bookings: [b],
          day: DateTime(2026, 12, d),
          now: now,
        );
        expect(info.status, RoomStatus.booked, reason: 'Dec $d');
        expect(info.bookings.single.uuid, 'b1');
      }
      expect(
        roomDayInfo(
          room: room(),
          bookings: [b],
          day: DateTime(2026, 12, 10),
          now: now,
        ).status,
        RoomStatus.available,
      );
    });

    test('a booking ending exactly at midnight leaves the next day free', () {
      final b = booking('b1', DateTime(2026, 12, 7, 12), DateTime(2026, 12, 8));
      expect(
        roomDayInfo(
          room: room(),
          bookings: [b],
          day: DateTime(2026, 12, 8),
          now: now,
        ).status,
        RoomStatus.available,
      );
    });

    test('cancelled bookings and other rooms are ignored; checked-out kept', () {
      final day = DateTime(2026, 11, 20);
      final cancelled = booking(
        'c',
        DateTime(2026, 11, 20, 12),
        DateTime(2026, 11, 21, 12),
        status: BookingStatus.cancelled,
      );
      final other = booking(
        'o',
        DateTime(2026, 11, 20, 12),
        DateTime(2026, 11, 21, 12),
        roomUuid: 'room-2',
      );
      expect(
        roomDayInfo(
          room: room(),
          bookings: [cancelled, other],
          day: day,
          now: now,
        ).status,
        RoomStatus.available,
      );
      final checkedOut = booking(
        'k',
        DateTime(2026, 11, 20, 12),
        DateTime(2026, 11, 21, 12),
        status: BookingStatus.checkedOut,
      );
      expect(
        roomDayInfo(
          room: room(),
          bookings: [checkedOut],
          day: day,
          now: now,
        ).status,
        RoomStatus.booked,
      );
    });

    test('an unavailable period wins over a booking, which is still listed', () {
      final r = room(
        periods: [
          period('p1', DateTime(2026, 12, 8), DateTime(2026, 12, 9)),
        ],
      );
      final b = booking(
        'b1',
        DateTime(2026, 12, 7, 12),
        DateTime(2026, 12, 9, 12),
      );
      final info = roomDayInfo(
        room: r,
        bookings: [b],
        day: DateTime(2026, 12, 8),
        now: now,
      );
      expect(info.status, RoomStatus.unavailable);
      expect(info.periods.single.uuid, 'p1');
      expect(info.bookings.single.uuid, 'b1');
    });

    test('the Available switch colours today and later days, not the past', () {
      final r = room(isAvailable: false, unavailableReason: 'Maintenance');
      final today = roomDayInfo(
        room: r,
        bookings: [],
        day: DateTime(2026, 12, 1),
        now: now,
      );
      expect(today.status, RoomStatus.unavailable);
      expect(today.switchedOff, isTrue);
      expect(today.switchedOffReason, 'Maintenance');
      expect(
        roomDayInfo(
          room: r,
          bookings: [],
          day: DateTime(2027, 1, 15),
          now: now,
        ).status,
        RoomStatus.unavailable,
      );
      final yesterday = roomDayInfo(
        room: r,
        bookings: [],
        day: DateTime(2026, 11, 30),
        now: now,
      );
      expect(yesterday.status, RoomStatus.available);
      expect(yesterday.switchedOff, isFalse);
    });

    test('manual Booked (room not managed by Stockall) colours today only', () {
      final r = room(manageAvailability: false, manualBooked: true);
      final today = roomDayInfo(
        room: r,
        bookings: [],
        day: DateTime(2026, 12, 1),
        now: now,
      );
      expect(today.status, RoomStatus.booked);
      expect(today.manualBooked, isTrue);
      expect(
        roomDayInfo(
          room: r,
          bookings: [],
          day: DateTime(2026, 12, 2),
          now: now,
        ).status,
        RoomStatus.available,
      );
    });

    test('a day\'s bookings are listed earliest first', () {
      final morning = booking(
        'morning',
        DateTime(2026, 12, 4, 12),
        DateTime(2026, 12, 7, 12),
      );
      final afternoon = booking(
        'afternoon',
        DateTime(2026, 12, 7, 14),
        DateTime(2026, 12, 8, 12),
      );
      final info = roomDayInfo(
        room: room(),
        bookings: [afternoon, morning],
        day: DateTime(2026, 12, 7),
        now: now,
      );
      expect(info.bookings.map((b) => b.uuid), ['morning', 'afternoon']);
    });
  });

  group('unavailable periods list', () {
    test('shows current and upcoming periods, earliest first; hides past', () {
      final r = room(
        periods: [
          period('later', DateTime(2026, 12, 20), DateTime(2026, 12, 22)),
          period('past', DateTime(2026, 11, 1), DateTime(2026, 11, 3)),
          period('current', DateTime(2026, 11, 30), DateTime(2026, 12, 2)),
          period('open', DateTime(2026, 12, 10), null),
          period('ended-now', DateTime(2026, 11, 30), now),
        ],
      );
      expect(currentAndUpcomingPeriods(r, now).map((p) => p.uuid), [
        'current',
        'open',
        'later',
      ]);
    });
  });

  group('bookings covered when making the room unavailable', () {
    final bookings = [
      booking('past', DateTime(2026, 11, 20), DateTime(2026, 11, 22)),
      booking('current', DateTime(2026, 11, 30), DateTime(2026, 12, 2)),
      booking('soon', DateTime(2026, 12, 5), DateTime(2026, 12, 6)),
      booking('far', DateTime(2027, 2, 1), DateTime(2027, 2, 3)),
      booking(
        'cancelled',
        DateTime(2026, 12, 5),
        DateTime(2026, 12, 6),
        status: BookingStatus.cancelled,
      ),
      booking(
        'checked-out',
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 2),
        status: BookingStatus.checkedOut,
      ),
      booking(
        'other-room',
        DateTime(2026, 12, 5),
        DateTime(2026, 12, 6),
        roomUuid: 'room-2',
      ),
    ];

    test('a date range covers active bookings overlapping it', () {
      final covered = activeBookingsInRange(
        room: room(),
        bookings: bookings,
        start: DateTime(2026, 12, 1),
        end: DateTime(2026, 12, 10),
      );
      expect(covered.map((b) => b.uuid), ['current', 'soon']);
    });

    test('back-to-back with a booking is not a clash', () {
      final covered = activeBookingsInRange(
        room: room(),
        bookings: bookings,
        start: DateTime(2026, 12, 6),
        end: DateTime(2026, 12, 8),
      );
      expect(covered, isEmpty);
    });

    test('the Available switch (open-ended from now) covers all later ones', () {
      final covered = activeBookingsInRange(
        room: room(),
        bookings: bookings,
        start: now,
      );
      expect(covered.map((b) => b.uuid), ['current', 'soon', 'far']);
    });
  });

  group('unavailable period validation', () {
    test('start and end are required', () {
      expect(
        validateUnavailablePeriod(
          start: null,
          end: DateTime(2026, 12, 5),
          now: now,
        ),
        isNotNull,
      );
      expect(
        validateUnavailablePeriod(
          start: DateTime(2026, 12, 3),
          end: null,
          now: now,
        ),
        isNotNull,
      );
    });

    test('end must be after start', () {
      expect(
        validateUnavailablePeriod(
          start: DateTime(2026, 12, 5),
          end: DateTime(2026, 12, 5),
          now: now,
        ),
        isNotNull,
      );
    });

    test('a period that has already ended is refused', () {
      expect(
        validateUnavailablePeriod(
          start: DateTime(2026, 11, 1),
          end: DateTime(2026, 11, 30),
          now: now,
        ),
        isNotNull,
      );
    });

    test('a current or future period is fine', () {
      expect(
        validateUnavailablePeriod(
          start: DateTime(2026, 11, 30),
          end: DateTime(2026, 12, 3),
          now: now,
        ),
        isNull,
      );
      expect(
        validateUnavailablePeriod(
          start: DateTime(2026, 12, 3),
          end: DateTime(2026, 12, 5, 23, 59),
          now: now,
        ),
        isNull,
      );
    });
  });
}
