import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';

BookingRecord _booking({
  required DateTime start,
  required DateTime end,
  int status = BookingStatus.active,
}) {
  return BookingRecord(
    uuid: 'b1',
    shopId: 1,
    roomUuid: 'r1',
    roomName: 'Room 101',
    bookingType: BookingType.fullTime,
    billedHours: 24,
    start: start,
    end: end,
    subtotal: 10000,
    amount: 10000,
    status: status,
    createdAt: start,
  );
}

void main() {
  test('BookingListTab.active excludes due-for-checkout (ended) bookings', () {
    final now = DateTime(2026, 12, 8, 16, 0);

    final activeNow = _booking(
      start: DateTime(2026, 12, 7, 12, 0),
      end: DateTime(2026, 12, 9, 12, 0),
    );
    final dueForCheckout = _booking(
      start: DateTime(2026, 12, 7, 12, 0),
      end: DateTime(2026, 12, 8, 12, 0),
    );

    expect(bookingInTab(activeNow, BookingListTab.active, now), isTrue);
    expect(bookingInTab(dueForCheckout, BookingListTab.active, now), isFalse);
    expect(bookingInTab(dueForCheckout, BookingListTab.past, now), isTrue);
    expect(activeAndUpcomingBookings([activeNow, dueForCheckout], now), 1);
  });
}
