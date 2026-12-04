import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';

// Room status worked out from local data only (room + its bookings), so
// it is correct offline and every device agrees without a sync.
// Pure functions, tested in test/hotel_room_status_test.dart.

enum RoomStatus { available, booked, unavailable }

class RoomStatusInfo {
  final RoomStatus status;

  // The booking holding the room now (Booked, managed rooms only).
  final BookingRecord? booking;

  // The unavailable period covering now, if that's why it's Unavailable.
  final RoomUnavailablePeriod? period;

  final String? reason;

  const RoomStatusInfo({
    required this.status,
    this.booking,
    this.period,
    this.reason,
  });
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
// booking or unavailable period starting or ending), or null if none.
// Used to refresh room tiles exactly when a booking starts or ends.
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
BookingConflicts bookingConflicts({
  required RoomClass room,
  required Iterable<BookingRecord> bookings,
  required DateTime start,
  required DateTime end,
  String? ignoreBookingUuid,
}) {
  final clashing =
      bookings
          .where(
            (b) =>
                b.roomUuid == room.uuid &&
                b.holdsRoom &&
                b.uuid != ignoreBookingUuid &&
                b.overlaps(start, end),
          )
          .toList();
  final periods =
      room
          .getUnavailablePeriods()
          .where((p) => p.overlaps(start, end))
          .toList();
  return BookingConflicts(bookings: clashing, periods: periods);
}
