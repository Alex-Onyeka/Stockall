import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';

BookingRecord _activeBooking() {
  final start = DateTime.now().subtract(const Duration(hours: 2));
  final end = DateTime.now().add(const Duration(days: 1));
  return BookingRecord(
    uuid: 'booking-1',
    shopId: 1,
    roomUuid: 'room-1',
    roomName: 'Room 101',
    bookingType: BookingType.fullTime,
    billedHours: 24,
    start: start,
    end: end,
    subtotal: 20000,
    amount: 20000,
    createdAt: start,
  );
}

void main() {
  group('RoomClass order restriction serialization', () {
    test('defaults to not restricted when keys are missing', () {
      final room = RoomClass(
        uuid: 'room-1',
        shopId: 1,
        name: 'Room 101',
        createdAt: DateTime.utc(2026, 12, 8),
      );
      expect(room.ordersRestricted, isFalse);
      expect(room.restrictedReason, isNull);

      final json = room.toJson()
        ..remove('orders_restricted')
        ..remove('restricted_reason');
      final parsed = RoomClass.fromJson(json);
      expect(parsed.ordersRestricted, isFalse);
      expect(parsed.restrictedReason, isNull);
    });

    test('round-trips ordersRestricted and restrictedReason', () {
      final room = RoomClass(
        uuid: 'room-1',
        shopId: 1,
        name: 'Room 101',
        createdAt: DateTime.utc(2026, 12, 8),
        ordersRestricted: true,
        restrictedReason: 'Unpaid balance',
      );
      final json = room.toJson();
      expect(json['orders_restricted'], isTrue);
      expect(json['restricted_reason'], 'Unpaid balance');

      final parsed = RoomClass.fromJson(json);
      expect(parsed.ordersRestricted, isTrue);
      expect(parsed.restrictedReason, 'Unpaid balance');

      final lifted = parsed.copyWith(
        ordersRestricted: false,
        restrictedReason: null,
      );
      expect(lifted.ordersRestricted, isFalse);
    });
  });

  group('Order and service blocking when room is restricted', () {
    test('newOrderBlockedReason blocks restricted active bookings', () {
      expect(
        newOrderBlockedReason(
          holdsRoom: true,
          isCancelled: false,
          isRoomRestricted: false,
        ),
        isNull,
      );

      final noReason = newOrderBlockedReason(
        holdsRoom: true,
        isCancelled: false,
        isRoomRestricted: true,
      );
      expect(noReason, isNotNull);
      expect(noReason, contains('restricted'));

      final withReason = newOrderBlockedReason(
        holdsRoom: true,
        isCancelled: false,
        isRoomRestricted: true,
        restrictedReason: 'Unpaid balance',
      );
      expect(withReason, contains('Unpaid balance'));
    });

    test('roomServiceBlockedReason blocks restricted active bookings', () {
      final booking = _activeBooking();
      expect(
        roomServiceBlockedReason(booking, isRoomRestricted: false),
        isNull,
      );

      final noReason = roomServiceBlockedReason(
        booking,
        isRoomRestricted: true,
      );
      expect(noReason, isNotNull);
      expect(noReason, contains('restricted'));

      final withReason = roomServiceBlockedReason(
        booking,
        isRoomRestricted: true,
        restrictedReason: 'Manager hold',
      );
      expect(withReason, contains('Manager hold'));
    });
  });
}
