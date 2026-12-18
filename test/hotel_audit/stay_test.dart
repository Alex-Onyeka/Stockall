import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/providers/rooms_provider.dart';

import 'hotel_audit_harness.dart';

// Check-in and the stay: early check-in, partial payments, extending,
// changing room, room service with an attendant (a record, no login),
// and an overstaying guest. Receptionist in Reception, sessions off.

Future<BookingRecord> book({
  Duration? startIn,
  String room = room101,
  int status = BookingStatus.reserved,
  double pay = 0,
}) async {
  final res = await bookingsProvider.createBookingWithPayment(
    booking: auditBooking(
      roomUuid: room,
      startIn: startIn,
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
  });
  tearDownAll(tearDownHotelAudit);

  test('early check-in moves the start to now and re-prices the stay', () async {
    final b = await book(startIn: const Duration(hours: 6), room: room102);
    final res = await bookingsProvider.checkIn(storedBooking(b.uuid));
    expect(res.isOk, isTrue, reason: res.error);
    final s = storedBooking(b.uuid);
    expect(s.status, BookingStatus.active);
    expect(s.start.isBefore(b.start), isTrue);
    expect(s.amount, greaterThanOrEqualTo(b.amount));
  });

  test('partial payments add up; a payment above the balance is refused',
      () async {
    final b = await book(pay: 20000);
    var res = await bookingsProvider.addPayment(
      booking: storedBooking(b.uuid),
      entries: cash(30000),
    );
    expect(res.isOk, isTrue, reason: res.error);
    expect(storedBooking(b.uuid).paid, 50000);
    res = await bookingsProvider.addPayment(
      booking: storedBooking(b.uuid),
      entries: cash(50001),
    );
    expect(res.isOk, isFalse);
    expect(bookingBalance(storedBooking(b.uuid)), 50000);
  });

  test('extending the stay keeps the payments and the session it was '
      'created in', () async {
    final b = await book(pay: 10000);
    final extended = storedBooking(b.uuid).copyWith(
      end: b.end.add(const Duration(days: 1)),
      amount: b.amount + 50000,
      subtotal: b.amount + 50000,
      billedHours: b.billedHours + 24,
    );
    final res = await bookingsProvider.editBooking(extended);
    expect(res.isOk, isTrue, reason: res.error);
    final s = storedBooking(b.uuid);
    expect(s.amount, 150000);
    expect(s.paid, 10000);
    expect(s.sessionUuid, b.sessionUuid);
  });

  test('H8: moving a guest to another room marks the room they left as '
      'needing cleaning', () async {
    final b = await book(
      startIn: const Duration(minutes: -30),
      room: room201,
      status: BookingStatus.active,
    );
    // Room 101 is free now (the other tests book it days ahead).
    final moved = storedBooking(b.uuid).copyWith(
      roomUuid: room101,
      roomName: 'Room 101',
    );
    final res = await bookingsProvider.editBooking(moved);
    expect(res.isOk, isTrue, reason: res.error);
    expect(storedBooking(b.uuid).roomUuid, room101);
    // As check-out does, so housekeeping sees it.
    expect(
      RoomsProvider().roomByUuid(room201)!.housekeeping,
      RoomHousekeepingStatus.dirty,
    );
    expect(
      RoomsProvider().roomByUuid(room101)!.housekeeping,
      RoomHousekeepingStatus.clean,
    );
  });

  test('a room service record names an attendant (sub-staff); no '
      'attendant login is involved', () async {
    final b = await book(startIn: const Duration(days: 300), room: room201);
    final res = await bookingsProvider.saveRoomService(
      b.uuid,
      BookingRoomService(
        uuid: nextUuid('rs'),
        time: DateTime.now(),
        note: 'Towels',
        subStaffUuid: 'attendant-1',
        subStaffName: 'Chika Attendant',
        createdAt: DateTime.now(),
      ),
    );
    expect(res.isOk, isTrue, reason: res.error);
    expect(storedBooking(b.uuid).getRoomServices().single.subStaffName,
        'Chika Attendant');
  });

  test('H9: an overstaying guest keeps the room until checked out: Due for '
      'Check-Out, nothing starting today or earlier, later dates allowed',
      () async {
    // A room of its own, so other tests' bookings don't matter.
    const roomUuid = 'room-o1';
    final extra = auditRoom(roomUuid, 'Room O1', 50000);
    await RoomsFunc().insertAll([extra]);
    RoomsProvider().roomsMain.add(extra);
    // A reservation that started 30 minutes ago, not checked in yet.
    final next = await bookingsProvider.createBookingWithPayment(
      booking: auditBooking(
        roomUuid: roomUuid,
        roomName: 'Room O1',
        startIn: const Duration(minutes: -30),
        nights: 1,
        department: reception,
      ),
    );
    expect(next.isOk, isTrue, reason: next.error);
    // Checked in, booked end 1 hour ago, not checked out.
    final res = await bookingsProvider.createBookingWithPayment(
      booking: auditBooking(
        roomUuid: roomUuid,
        roomName: 'Room O1',
        startIn: const Duration(days: -2, hours: -1),
        nights: 2,
        status: BookingStatus.active,
        department: reception,
      ),
    );
    expect(res.isOk, isTrue, reason: res.error);
    final overstay = res.booking!.uuid;
    final now = DateTime.now();
    final room = RoomsProvider().roomByUuid(roomUuid)!;

    final status = roomStatusAt(
      room: room,
      bookings: bookingsProvider.bookingsForRoom(roomUuid),
      at: now,
    );
    expect(status.status, RoomStatus.booked);
    expect(status.isOverdue, isTrue);
    expect(status.booking?.uuid, overstay);
    expect(RoomsProvider().statusOf(room).isOverdue, isTrue);
    expect(
      activeBookingFor(bookingsProvider.bookingsForRoom(roomUuid), now)?.uuid,
      overstay,
    );

    // A walk-in from now clashes with the overstaying guest.
    final walkIn = auditBooking(
      roomUuid: roomUuid,
      startIn: const Duration(minutes: 1),
      nights: 1,
    );
    expect(
      bookingsProvider.conflictsFor(walkIn).bookings.map((b) => b.uuid),
      contains(overstay),
    );
    // A reservation next week doesn't (Book Room warns instead).
    final later = auditBooking(
      roomUuid: roomUuid,
      startIn: const Duration(days: 7),
      nights: 1,
    );
    expect(bookingsProvider.conflictsFor(later).isEmpty, isTrue);
    // The next guest can't check in until the overstaying one leaves.
    final checkIn = await bookingsProvider.checkIn(
      storedBooking(next.booking!.uuid),
    );
    expect(checkIn.isOk, isFalse);
    expect(checkIn.error, contains('still occupied by Ngozi Saved'));
    expect(storedBooking(next.booking!.uuid).isReserved, isTrue);

    // Once checked out, the room is free from then.
    final out = await bookingsProvider.checkOut(storedBooking(overstay));
    expect(out.isOk, isTrue, reason: out.error);
    expect(
      roomStatusAt(
        room: room,
        bookings: [storedBooking(overstay)],
        at: DateTime.now(),
      ).status,
      RoomStatus.available,
    );
    final retry = await bookingsProvider.checkIn(
      storedBooking(next.booking!.uuid),
    );
    expect(retry.isOk, isTrue, reason: retry.error);
  });

  test('H9: the overstay rule as a pure function: today clashes, tomorrow '
      'doesn\'t, the overstaying booking itself can be extended', () {
    final now = DateTime(2026, 12, 11, 14);
    final room = auditRoom('room-pure', 'Room P', 50000);
    final guest = auditBooking(roomUuid: 'room-pure', status: BookingStatus.active)
      ..start = DateTime(2026, 12, 9, 12)
      ..end = DateTime(2026, 12, 11, 12);
    expect(isOverstaying(guest, now), isTrue);
    BookingConflicts clash(DateTime start, {String? ignore}) =>
        bookingConflicts(
          room: room,
          bookings: [guest],
          start: start,
          end: start.add(const Duration(days: 1)),
          ignoreBookingUuid: ignore,
          now: now,
        );
    expect(clash(DateTime(2026, 12, 11, 23)).bookings, [guest]);
    expect(clash(DateTime(2026, 12, 12)).isEmpty, isTrue);
    expect(clash(now, ignore: guest.uuid).isEmpty, isTrue);
    // Checked out: no longer holds the room.
    guest.status = BookingStatus.checkedOut;
    expect(isOverstaying(guest, now), isFalse);
    expect(clash(now).isEmpty, isTrue);
  });
}
