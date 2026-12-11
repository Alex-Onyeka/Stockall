import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';

// Availability rules for the Room Details page and the room calendar.
// Pure functions, tested in test/hotel_room_availability_test.dart.

DateTime roomDayStart(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day);

// Midnight of the next day (built from the date, so DST-safe).
DateTime roomNextDayStart(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day + 1);

class RoomDayInfo {
  final DateTime day;
  final RoomStatus status;

  // Bookings touching this day (not cancelled), earliest first. Shown even
  // when the day is Unavailable.
  final List<BookingRecord> bookings;

  // Unavailable periods touching this day, earliest first.
  final List<RoomUnavailablePeriod> periods;

  // The room's Available switch is off. It has no dates, so it applies
  // from now until it's turned back on: today and later days only.
  final bool switchedOff;
  final String? switchedOffReason;

  // Rooms Stockall doesn't manage: staff marked the room Booked (today).
  final bool manualBooked;

  const RoomDayInfo({
    required this.day,
    required this.status,
    required this.bookings,
    required this.periods,
    required this.switchedOff,
    this.switchedOffReason,
    required this.manualBooked,
  });
}

// One calendar day. Same priority as the room status: Unavailable wins
// over Booked. Any part of a day counts, so a booking from Mon 12:00 to
// Wed 12:00 colours Mon, Tue and Wed. Checked-out bookings still colour
// their days; cancelled ones don't.
RoomDayInfo roomDayInfo({
  required RoomClass room,
  required Iterable<BookingRecord> bookings,
  required DateTime day,
  required DateTime now,
}) {
  final dayStart = roomDayStart(day);
  final dayEnd = roomNextDayStart(day);

  // A guest overstaying at [now] holds the room through today too.
  final dayBookings =
      bookings
          .where(
            (b) =>
                b.roomUuid == room.uuid &&
                !b.isCancelled &&
                (b.overlaps(dayStart, dayEnd) ||
                    (isOverstaying(b, now) &&
                        b.start.isBefore(dayEnd) &&
                        !now.isBefore(dayStart) &&
                        now.isBefore(dayEnd))),
          )
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  final periods =
      room
          .getUnavailablePeriods()
          .where((p) => p.overlaps(dayStart, dayEnd))
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));

  final switchedOff = !room.isAvailable && dayEnd.isAfter(now);
  final isToday = !now.isBefore(dayStart) && now.isBefore(dayEnd);
  final manualBooked =
      !room.manageAvailability && room.manualBooked && isToday;

  final RoomStatus status;
  if (switchedOff || periods.isNotEmpty) {
    status = RoomStatus.unavailable;
  } else if (dayBookings.isNotEmpty || manualBooked) {
    status = RoomStatus.booked;
  } else {
    status = RoomStatus.available;
  }

  return RoomDayInfo(
    day: dayStart,
    status: status,
    bookings: dayBookings,
    periods: periods,
    switchedOff: switchedOff,
    switchedOffReason: switchedOff ? room.unavailableReason : null,
    manualBooked: manualBooked,
  );
}

// Periods still to come or in progress (past ones stay stored but are
// not listed), earliest first.
List<RoomUnavailablePeriod> currentAndUpcomingPeriods(
  RoomClass room,
  DateTime now,
) {
  return room
      .getUnavailablePeriods()
      .where((p) => p.end == null || p.end!.isAfter(now))
      .toList()
    ..sort((a, b) => a.start.compareTo(b.start));
}

// Active bookings (not cancelled or checked out) overlapping
// [start, end), earliest first. A null [end] means open-ended, as when the
// room's Available switch is turned off from [start] onwards.
List<BookingRecord> activeBookingsInRange({
  required RoomClass room,
  required Iterable<BookingRecord> bookings,
  required DateTime start,
  DateTime? end,
}) {
  return bookings
      .where(
        (b) =>
            b.roomUuid == room.uuid &&
            b.holdsRoom &&
            b.end.isAfter(start) &&
            (end == null || b.start.isBefore(end)),
      )
      .toList()
    ..sort((a, b) => a.start.compareTo(b.start));
}

// Null when the period can be saved, otherwise the message to show.
String? validateUnavailablePeriod({
  required DateTime? start,
  required DateTime? end,
  required DateTime now,
}) {
  if (start == null) return 'Choose when the room becomes unavailable.';
  if (end == null) return 'Choose when the room is available again.';
  if (!end.isAfter(start)) return 'The end must be after the start.';
  if (!end.isAfter(now)) {
    return 'This period has already ended. Choose an end in the future.';
  }
  return null;
}
