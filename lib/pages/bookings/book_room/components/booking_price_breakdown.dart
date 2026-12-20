import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';

String _unitSuffix(int? unit) {
  switch (unit) {
    case RoomPriceUnit.hourly:
      return '/hour';
    case RoomPriceUnit.daily:
      return '/day';
    case RoomPriceUnit.weekly:
      return '/week';
    case RoomPriceUnit.monthly:
      return '/month';
    default:
      return '';
  }
}

// "26 hours" (short-time), "2 days" (full-time), or "1 day, 2 hours" (full-time + extra hours).
String billedTimeText(BookingPrice price, int bookingType) {
  final hours = price.billedHours;
  if (bookingType == BookingType.fullTime) {
    final days = hours ~/ 24;
    final remHours = hours % 24;
    if (days > 0 && remHours > 0) {
      return '$days day${days == 1 ? '' : 's'}, $remHours hour${remHours == 1 ? '' : 's'}';
    }
    if (days > 0) {
      return '$days day${days == 1 ? '' : 's'}';
    }
  }
  return '$hours hour${hours == 1 ? '' : 's'}';
}

// How the booking amount is made up, updated as the form changes.
class BookingPriceBreakdown extends StatelessWidget {
  final ThemeProvider theme;
  final BookingPrice price;
  final int bookingType;

  const BookingPriceBreakdown({
    super.key,
    required this.theme,
    required this.price,
    required this.bookingType,
  });

  @override
  Widget build(BuildContext context) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final isUnit =
        price.rateUnit != null && price.rateUnit != RoomPriceUnit.custom;
    // An early check out can't go below what was paid (checkOutFor), so
    // the total may be more than the price for the time stayed.
    final keptAtPaid =
        price.hasRate && !price.isCustomAmount
            ? roundMoney(price.total - (price.subtotal - price.discountAmount))
            : 0.0;
    final rows = <(String, String)>[
      (
        'Charged time',
        '${billedTimeText(price, bookingType)} (${BookingType.label(bookingType)})',
      ),
      if (price.hasRate)
        (
          'Rate${price.isCustomRate ? '' : ' (default)'}',
          '${price.rateName}: ${money(price.rateValue!)}${_unitSuffix(price.rateUnit)}',
        )
      else
        ('Rate', 'No price'),
      if (price.hasRate && isUnit)
        ('Quantity', '× ${formatLargeNumberDouble(roundMoney(price.quantity))}'),
      if (price.extraHoursAmount > 0)
        (
          price.extraChargeLabel ??
              'Extra hours (${price.extraHours} hr${price.extraHours == 1 ? '' : 's'})',
          '+ ${money(price.extraHoursAmount)}',
        ),
      if (price.hasRate) ('Subtotal', money(price.subtotal)),
      if (price.discountAmount > 0)
        (
          price.isFixedDiscount
              ? 'Discount (fixed)'
              : 'Discount (${formatLargeNumberDouble(price.discount)}%)',
          '- ${money(price.discountAmount)}',
        ),
      if (price.isCustomAmount) ('Custom amount', 'Replaces the price above'),
      if (keptAtPaid > bookingMoneyTolerance)
        ('Kept at amount paid', '+ ${money(keptAtPaid)}'),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.grey.shade100,
      ),
      child: Column(
        spacing: 6,
        children: [
          for (final row in rows) _row(row.$1, row.$2),
          Divider(height: 10, color: Colors.grey.shade300),
          _row('Total', money(price.total), bold: true),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    final style = TextStyle(
      fontSize:
          bold ? theme.mobileTexts.b1.fontSize : theme.mobileTexts.b3.fontSize,
      fontWeight: bold ? FontWeight.bold : null,
      color: bold ? theme.lightModeColor.prColor300 : Colors.grey.shade800,
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        Expanded(child: Text(label, style: style)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: style.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

// What blocks the chosen dates: active bookings and unavailable periods.
class BookingClashBox extends StatelessWidget {
  final ThemeProvider theme;
  final BookingConflicts conflicts;

  const BookingClashBox({
    super.key,
    required this.theme,
    required this.conflicts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.red.shade50,
        border: Border.all(color: Colors.red.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            'The room isn\'t free for these dates:',
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
              color: Colors.red.shade900,
            ),
          ),
          for (final line in bookingClashLines(conflicts))
            Text(
              line,
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.red.shade900,
              ),
            ),
        ],
      ),
    );
  }
}

// One line per clashing booking or unavailable period.
List<String> bookingClashLines(BookingConflicts conflicts) {
  return [
    for (final booking in conflicts.bookings)
      isOverstaying(booking, DateTime.now())
          ? '${bookingLineText(booking)} (past check-out, still in the room)'
          : '${bookingLineText(booking)} (booked)',
    for (final period in conflicts.periods)
      '• ${period.reason?.trim().isNotEmpty == true ? period.reason!.trim() : 'Unavailable'}: ${periodDatesText(period)}',
  ];
}
