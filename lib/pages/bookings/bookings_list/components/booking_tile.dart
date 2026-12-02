import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/pages/bookings/components/booking_chips.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';

// A booking in the Bookings list: room and customer, dates, amount with
// what is owed, and its state and payment chips.
class BookingTile extends StatelessWidget {
  final BookingRecord booking;
  final ThemeProvider theme;
  final DateTime now;
  final VoidCallback onTap;

  const BookingTile({
    super.key,
    required this.booking,
    required this.theme,
    required this.now,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final balance = bookingBalance(booking);
    final payment = bookingPaymentStatus(booking);
    final owedText =
        booking.isCancelled
            ? 'Paid ${money(booking.paid)}'
            : payment == BookingPaymentStatus.overpaid
            ? 'Overpaid by ${money(-balance)}'
            : balance > bookingMoneyTolerance
            ? 'Balance ${money(balance)}'
            : 'Fully paid';
    return Padding(
      padding: const EdgeInsets.all(5.0),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromARGB(24, 158, 158, 158),
                  blurRadius: 5,
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        '${booking.roomName}  |  ${bookingCustomerText(booking)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b2.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    BookingChip.state(bookingStateOf(booking, now), theme),
                  ],
                ),
                Text(
                  bookingDatesText(booking),
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.w600,
                    color: theme.lightModeColor.secColor200,
                  ),
                ),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: money(booking.amount),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: theme.lightModeColor.prColor300,
                              ),
                            ),
                            TextSpan(
                              text: '   $owedText',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                        ),
                      ),
                    ),
                    if (!booking.isCancelled)
                      BookingChip.payment(payment, theme),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
