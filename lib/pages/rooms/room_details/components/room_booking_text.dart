import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_availability.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';
import 'package:stockall/constants/calculations.dart';

// Text shown for bookings and unavailable periods on Room Details and in
// the room calendar.

String bookingCustomerText(BookingRecord booking) {
  final name = booking.customerName?.trim();
  return name == null || name.isEmpty ? 'No customer' : name;
}

String bookingDatesText(BookingRecord booking) =>
    '${formatDateWithTime(booking.start)} – ${formatDateWithTime(booking.end)}';

// "Checked in Dec 19, 2026 | 2:15 PM"; "Not checked in yet" for a
// reserved booking; null for a cancelled or no-show booking that was
// never checked in. Checked in or not comes from the status
// (checkInTimeOf), never from a missing time.
String? bookingCheckInText(BookingRecord booking) {
  final at = checkInTimeOf(booking);
  if (at != null) return 'Checked in ${formatDateWithTime(at)}';
  if (booking.isReserved) return 'Not checked in yet';
  return null;
}

// What is owed, as shown on booking rows (Bookings list, Customer
// Details, Room Details' Active Booking): "Paid X" for a cancelled
// booking, "Overpaid by X", "Balance X" or "Fully paid". [money] formats
// an amount. [totals]: the room plus its orders (bookingMoneyOf);
// without it, the room alone.
String bookingOwedText(
  BookingRecord booking,
  String Function(double amount) money, {
  BookingMoney? totals,
}) {
  final m = totals ?? bookingMoneyOf(booking, const []);
  final balance = m.balance;
  if (booking.isCancelled) {
    // Still in Unpaid while invoices made from it owe.
    return m.invoicesOwed > bookingMoneyTolerance
        ? 'Invoices owe ${money(m.invoicesOwed)}'
        : 'Paid ${money(m.paid)}';
  }
  if (m.status == BookingPaymentStatus.overpaid) {
    return 'Overpaid by ${money(-balance)}';
  }
  if (balance > bookingMoneyTolerance) return 'Balance ${money(balance)}';
  return 'Fully paid';
}

// e.g. "• Ada: Dec 3, 2026 | 12:00 PM – Dec 5, 2026 | 12:00 PM"
String bookingLineText(BookingRecord booking) =>
    '• ${bookingCustomerText(booking)}: ${bookingDatesText(booking)}';

String periodDatesText(RoomUnavailablePeriod period) {
  final end = period.end;
  return end == null
      ? 'From ${formatDateWithTime(period.start)}'
      : '${formatDateWithTime(period.start)} – ${formatDateWithTime(end)}';
}

String roomStatusLabel(RoomStatus status) {
  switch (status) {
    case RoomStatus.booked:
      return 'Booked';
    case RoomStatus.available:
      return 'Available';
    case RoomStatus.unavailable:
      return 'Unavailable';
  }
}

// What tapping or hovering a calendar day shows: the status, then why.
List<String> roomDayDetailLines(RoomDayInfo info, BuildContext context) {
  final lines = <String>[];
  if (info.switchedOff) {
    final reason = info.switchedOffReason;
    lines.add(
      reason == null
          ? 'Room switched to Unavailable (no reason given)'
          : 'Reason: $reason',
    );
  }
  for (final period in info.periods) {
    final reason = period.reason?.trim();
    lines.add(
      '${reason == null || reason.isEmpty ? 'Unavailable' : reason}: ${periodDatesText(period)}',
    );
  }
  if (info.manualBooked) {
    lines.add('Marked Booked by staff');
  }
  for (final booking in info.bookings) {
    final checkIn = bookingCheckInText(booking);
    lines.add(
      '${bookingCustomerText(booking)}\n${bookingDatesText(booking)}${checkIn == null ? '' : '\n$checkIn'}\n${formatMoneyMid(amount: booking.amount, context: context)}${booking.status == BookingStatus.checkedOut ? ' (checked out)' : ''}',
    );
  }
  return lines;
}
