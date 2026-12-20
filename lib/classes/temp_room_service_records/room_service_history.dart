import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_record.dart';

// Room services from both places they are kept: on a guest's booking, or
// on the room itself when no guest was in it. Pure functions, tested in
// test/hotel_audit/room_services_test.dart.

class RoomServiceEntry {
  final String roomUuid;
  final String? roomName;
  final BookingRoomService service;

  // Exactly one of these is set.
  final BookingRecord? booking;
  final RoomServiceRecord? record;

  RoomServiceEntry.onBooking(BookingRecord this.booking, this.service)
    : roomUuid = booking.roomUuid,
      roomName = booking.roomName,
      record = null;

  RoomServiceEntry.onRoom(RoomServiceRecord this.record)
    : roomUuid = record.roomUuid,
      roomName = record.roomName,
      service = record.toService(),
      booking = null;

  // The guest it was done for, "No customer" for a booking without one,
  // or "No booking".
  String get guestText {
    final on = booking;
    if (on == null) return 'No booking';
    final name = on.customerName?.trim();
    return name == null || name.isEmpty ? 'No customer' : name;
  }
}

// Newest first: latest time, then the latest added. Paid extra services
// aren't room services, so they are left out.
List<RoomServiceEntry> roomServiceHistory({
  required Iterable<BookingRecord> bookings,
  required Iterable<RoomServiceRecord> records,
}) {
  return [
    for (final booking in bookings)
      for (final service in booking.getRegularRoomServices())
        RoomServiceEntry.onBooking(booking, service),
    for (final record in records) RoomServiceEntry.onRoom(record),
  ]..sort((a, b) {
    final byTime = b.service.time.compareTo(a.service.time);
    return byTime != 0
        ? byTime
        : b.service.createdAt.compareTo(a.service.createdAt);
  });
}

// Why this entry can't be changed or removed, or null. A booking's
// follows its booking (so a past guest's is read-only); the room's own
// only needs the room not to be restricted.
String? roomServiceEntryBlockedReason(
  RoomServiceEntry entry, {
  DateTime? now,
  bool isRoomRestricted = false,
  String? restrictedReason,
}) {
  final booking = entry.booking;
  if (booking == null) {
    return isRoomRestricted ? restrictedRoomServiceReason(restrictedReason) : null;
  }
  return roomServiceBlockedReason(
    booking,
    now: now,
    isRoomRestricted: isRoomRestricted,
    restrictedReason: restrictedReason,
  );
}

// All room service entries from today (same calendar day as [now]); if fewer
// than [minCount] occurred today, returns the latest [minCount] entries
// overall so recent history stays visible. Expects [entries] newest-first.
List<RoomServiceEntry> recentRoomServiceEntries(
  List<RoomServiceEntry> entries, {
  DateTime? now,
  int minCount = 5,
}) {
  final ref = now ?? DateTime.now();
  final today = entries.where((e) {
    final t = e.service.time;
    return t.year == ref.year && t.month == ref.month && t.day == ref.day;
  }).toList();
  if (today.length >= minCount) return today;
  return entries.take(minCount).toList();
}

// Entries whose service time falls in [start, end).
List<RoomServiceEntry> filterRoomServiceEntriesByRange(
  List<RoomServiceEntry> entries, {
  required DateTime start,
  required DateTime end,
}) {
  return entries
      .where(
        (e) =>
            !e.service.time.isBefore(start) && e.service.time.isBefore(end),
      )
      .toList();
}
