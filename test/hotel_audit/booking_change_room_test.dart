import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/providers/rooms_provider.dart';

import 'hotel_audit_harness.dart';

void main() {
  setUpAll(setUpHotelAudit);
  tearDownAll(tearDownHotelAudit);

  setUp(() async {
    resetSessions();
    useShop(auditShop());
    await loginAs(AuditRole.receptionist, department: reception);
  });

  test(
    'Simple Room Swap upgrade updates room & amount, keeps payments, '
    'and leaves Balance Due',
    () async {
      final created = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(
          roomUuid: room101,
          roomName: 'Room 101',
          nights: 2,
          rate: 50000,
          status: BookingStatus.active,
          department: reception,
        ),
        entries: cash(100000),
      );
      expect(created.isOk, isTrue);
      final booking = created.booking!;
      final newRoom = RoomsProvider().roomByUuid(room201)!;

      final res = await bookingsProvider.changeRoom(
        booking: booking,
        newRoom: newRoom,
        newSubtotal: 160000,
        newAmount: 160000,
        transferNote: 'Room changed: Room 101 → ${newRoom.name} · Simple Swap',
      );
      expect(res.isOk, isTrue);
      final updated = bookingsProvider.bookingByUuid(booking.uuid)!;
      expect(updated.roomUuid, newRoom.uuid);
      expect(updated.roomName, newRoom.name);
      expect(updated.amount, 160000);
      expect(updated.paid, 100000);
      expect(bookingsProvider.bookingMoneyFor(updated).balance, 60000);
      expect(updated.comment, contains('Room changed: Room 101'));
    },
  );

  test(
    'Simple Room Swap downgrade keeps payments and shows Overpaid amount',
    () async {
      final created = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(
          roomUuid: room201,
          roomName: 'Room 201',
          nights: 2,
          rate: 80000,
          status: BookingStatus.active,
          department: reception,
        ),
        entries: cash(160000),
      );
      expect(created.isOk, isTrue);
      final booking = created.booking!;
      final cheaperRoom = RoomsProvider().roomByUuid(room102)!;

      final res = await bookingsProvider.changeRoom(
        booking: booking,
        newRoom: cheaperRoom,
        newSubtotal: 60000,
        newAmount: 60000,
        transferNote: 'Room changed: Room 201 → ${cheaperRoom.name} · Downgrade',
      );
      expect(res.isOk, isTrue);
      final updated = bookingsProvider.bookingByUuid(booking.uuid)!;
      expect(updated.roomUuid, cheaperRoom.uuid);
      expect(updated.amount, 60000);
      expect(updated.paid, 160000);
      expect(bookingsProvider.refundableOverpayment(updated), 100000);
    },
  );

  test(
    'Split Billing combines old room + new room charges and appends breakdown',
    () async {
      final created = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(
          roomUuid: room101,
          roomName: 'Room 101',
          nights: 2,
          rate: 50000,
          status: BookingStatus.active,
          department: reception,
        ),
        entries: cash(100000),
      );
      expect(created.isOk, isTrue);
      final booking = created.booking!;
      final newRoom = RoomsProvider().roomByUuid(room201)!;

      // 1 night old room (50k) + 1 night new room (80k) = 130k.
      final res = await bookingsProvider.changeRoom(
        booking: booking,
        newRoom: newRoom,
        newSubtotal: 130000,
        newAmount: 130000,
        isCustomRate: true,
        isCustomAmount: true,
        transferNote:
            'Room changed: Room 101 → ${newRoom.name} · Split Billing (50,000 + 80,000 = 130,000)',
      );
      expect(res.isOk, isTrue);
      final updated = bookingsProvider.bookingByUuid(booking.uuid)!;
      expect(updated.amount, 130000);
      expect(updated.paid, 100000);
      expect(bookingsProvider.bookingMoneyFor(updated).balance, 30000);
      expect(updated.comment, contains('Split Billing'));
    },
  );

  test(
    'RoomChangeBillingPolicy defaults to chooseDuringChange and persists in '
    'TempShopClass JSON / copyWith',
    () {
      final shop = auditShop();
      expect(
        shop.effectiveRoomChangeBillingPolicy,
        RoomChangeBillingPolicy.chooseDuringChange,
      );

      final swapped = shop.copyWith(
        roomChangeBillingPolicy: RoomChangeBillingPolicy.alwaysSimpleSwap,
      );
      expect(
        swapped.effectiveRoomChangeBillingPolicy,
        RoomChangeBillingPolicy.alwaysSimpleSwap,
      );
      expect(
        swapped.toJson()['room_change_billing_policy'],
        RoomChangeBillingPolicy.alwaysSimpleSwap,
      );

      final split = shop.copyWith(
        roomChangeBillingPolicy: RoomChangeBillingPolicy.alwaysSplitBilling,
      );
      expect(
        split.effectiveRoomChangeBillingPolicy,
        RoomChangeBillingPolicy.alwaysSplitBilling,
      );
      expect(
        split.toJson()['room_change_billing_policy'],
        RoomChangeBillingPolicy.alwaysSplitBilling,
      );
    },
  );

  test(
    'waiveBalance reduces balance cleanly (partial and full) and rejects amounts above balance',
    () async {
      final created = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(
          roomUuid: room101,
          roomName: 'Room 101',
          nights: 2,
          rate: 50000,
          status: BookingStatus.active,
          department: reception,
        ),
        entries: cash(60000),
      );
      expect(created.isOk, isTrue);
      final booking = created.booking!;
      expect(bookingsProvider.waivableBalanceFor(booking), 40000);

      // Exceeding balance is rejected.
      final tooHigh = await bookingsProvider.waiveBalance(
        booking: booking,
        amount: 50000,
      );
      expect(tooHigh.isOk, isFalse);

      // Partial waive of 15,000 leaves 25,000 balance.
      final partial = await bookingsProvider.waiveBalance(
        booking: booking,
        amount: 15000,
      );
      expect(partial.isOk, isTrue);
      var updated = bookingsProvider.bookingByUuid(booking.uuid)!;
      expect(updated.amount, 85000);
      expect(updated.paid, 60000);
      expect(bookingsProvider.bookingMoneyFor(updated).balance, 25000);
      expect(updated.comment, contains('Balance waived:'));

      // Waiving remaining 25,000 clears the balance to 0.
      final full = await bookingsProvider.waiveBalance(
        booking: updated,
        amount: 25000,
      );
      expect(full.isOk, isTrue);
      updated = bookingsProvider.bookingByUuid(booking.uuid)!;
      expect(updated.amount, 60000);
      expect(bookingsProvider.bookingMoneyFor(updated).balance, 0);
      expect(bookingsProvider.bookingMoneyFor(updated).owes, isFalse);
    },
  );
}
