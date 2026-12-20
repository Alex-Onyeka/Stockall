import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';

// Room status worked out from local data only (room + its bookings), so
// it is correct offline and every device agrees without a sync.
// Pure functions, tested in test/hotel_room_status_test.dart.

enum RoomStatus { available, booked, unavailable }

// A checked-in guest whose stay end has passed and who hasn't been checked
// out ("Due for Check-Out"). They still hold the room until checked out.
bool isOverstaying(BookingRecord booking, DateTime now) =>
    booking.isCheckedIn &&
    !now.isBefore(booking.start) &&
    !booking.end.isAfter(now);

// The guest overstaying in [roomUuid] at [now], if any.
BookingRecord? overstayingBookingFor({
  required String roomUuid,
  required Iterable<BookingRecord> bookings,
  required DateTime now,
}) {
  for (final booking in bookings) {
    if (booking.roomUuid == roomUuid && isOverstaying(booking, now)) {
      return booking;
    }
  }
  return null;
}

// Midnight starting the day after [moment] (built from the date, so
// DST-safe).
DateTime _nextDayStart(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day + 1);

class RoomStatusInfo {
  final RoomStatus status;

  // The booking holding the room now (Booked, managed rooms only).
  final BookingRecord? booking;

  // The unavailable period covering now, if that's why it's Unavailable.
  final RoomUnavailablePeriod? period;

  final String? reason;

  // Booked by a guest past check-out who hasn't been checked out: shown
  // as "Due for Check-Out".
  final bool isOverdue;

  const RoomStatusInfo({
    required this.status,
    this.booking,
    this.period,
    this.reason,
    this.isOverdue = false,
  });

  // Booked by a reservation whose guest hasn't been checked in: the room
  // is held, shown as "Booked · Awaiting Check-In".
  bool get awaitingCheckIn => booking?.isReserved ?? false;
}

// Unavailable wins over Booked when both apply.
RoomStatusInfo roomStatusAt({
  required RoomClass room,
  required Iterable<BookingRecord> bookings,
  required DateTime at,
}) {
  if (!room.isAvailable) {
    return RoomStatusInfo(
      status: RoomStatus.unavailable,
      reason: room.unavailableReason,
    );
  }
  for (final period in room.getUnavailablePeriods()) {
    if (period.covers(at)) {
      return RoomStatusInfo(
        status: RoomStatus.unavailable,
        period: period,
        reason: period.reason,
      );
    }
  }

  if (!room.manageAvailability) {
    return RoomStatusInfo(
      status:
          room.manualBooked ? RoomStatus.booked : RoomStatus.available,
    );
  }

  // An overstaying guest keeps the room until checked out, and is the
  // one in it even when the next booking has started.
  final overstay = overstayingBookingFor(
    roomUuid: room.uuid,
    bookings: bookings,
    now: at,
  );
  if (overstay != null) {
    return RoomStatusInfo(
      status: RoomStatus.booked,
      booking: overstay,
      isOverdue: true,
    );
  }
  for (final booking in bookings) {
    if (booking.roomUuid == room.uuid &&
        booking.holdsRoom &&
        booking.covers(at)) {
      return RoomStatusInfo(
        status: RoomStatus.booked,
        booking: booking,
      );
    }
  }
  return const RoomStatusInfo(status: RoomStatus.available);
}

// The next moment after [now] at which any room's status can change (a
// booking or unavailable period starting or ending, or a room becoming
// ready by itself), or null if none. Used to refresh room tiles exactly
// when that happens.
DateTime? nextStatusChange({
  required Iterable<RoomClass> rooms,
  required Iterable<BookingRecord> bookings,
  required DateTime now,
}) {
  DateTime? next;
  void consider(DateTime? moment) {
    if (moment == null || !moment.isAfter(now)) return;
    if (next == null || moment.isBefore(next!)) next = moment;
  }

  final managedRooms = <String>{};
  for (final room in rooms) {
    if (room.manageAvailability) managedRooms.add(room.uuid);
    consider(room.housekeepingReadyAt);
    for (final period in room.getUnavailablePeriods()) {
      consider(period.start);
      consider(period.end);
    }
  }
  for (final booking in bookings) {
    if (!booking.holdsRoom || !managedRooms.contains(booking.roomUuid)) {
      continue;
    }
    consider(booking.start);
    consider(booking.end);
  }
  return next;
}

// Bookings that stop a room being deleted: active (not cancelled or
// checked out) and ending after [now], i.e. current or upcoming.
// Rooms with only past bookings can be deleted; those bookings stay.
List<BookingRecord> bookingsBlockingDelete({
  required RoomClass room,
  required Iterable<BookingRecord> bookings,
  required DateTime now,
}) {
  final blocking =
      bookings
          .where(
            (b) =>
                b.roomUuid == room.uuid &&
                b.status == BookingStatus.active &&
                b.end.isAfter(now),
          )
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));
  return blocking;
}

class BookingConflicts {
  final List<BookingRecord> bookings;
  final List<RoomUnavailablePeriod> periods;

  const BookingConflicts({
    required this.bookings,
    required this.periods,
  });

  bool get isEmpty => bookings.isEmpty && periods.isEmpty;
}

// What blocks booking the room for [start, end). Back-to-back bookings
// (one ends at 12:00, the next starts at 12:00) don't clash. Cancelled
// bookings and the booking being edited (ignoreBookingUuid) are skipped.
// A guest overstaying at [now] (default: now) holds the room until
// checked out: anything starting today or earlier clashes with them;
// later dates don't (Book Room warns instead).
BookingConflicts bookingConflicts({
  required RoomClass room,
  required Iterable<BookingRecord> bookings,
  required DateTime start,
  required DateTime end,
  String? ignoreBookingUuid,
  DateTime? now,
}) {
  final at = now ?? DateTime.now();
  final tomorrow = _nextDayStart(at);
  final clashing =
      bookings
          .where(
            (b) =>
                b.roomUuid == room.uuid &&
                b.holdsRoom &&
                b.uuid != ignoreBookingUuid &&
                (b.overlaps(start, end) ||
                    (isOverstaying(b, at) &&
                        start.isBefore(tomorrow) &&
                        end.isAfter(b.start))),
          )
          .toList();
  final periods =
      room
          .getUnavailablePeriods()
          .where((p) => p.overlaps(start, end))
          .toList();
  return BookingConflicts(bookings: clashing, periods: periods);
}
