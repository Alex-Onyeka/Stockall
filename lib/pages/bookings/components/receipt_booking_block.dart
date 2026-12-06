import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// Shown on the receipt page for a booking payment (type 4) or refund (5)
// instead of the item list, which is empty for them: the room, check-in,
// check-out, customer, this amount and (for a payment) what was still
// owed after it, with a link to the booking.
class ReceiptBookingBlock extends StatelessWidget {
  final TempMainReceipt receipt;
  final ThemeProvider theme;

  const ReceiptBookingBlock({
    super.key,
    required this.receipt,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final isRefund = receipt.salesTypeIndex == BookingReceiptType.refund;
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final start = receipt.bookingStart;
    final end = receipt.bookingEnd;
    final bookingUuid = receipt.bookingUuid;
    final booking =
        bookingUuid == null
            ? null
            : returnBookingRecordsProvider(
              context: context,
            ).bookingByUuid(bookingUuid);
    final rows = <(String, String)>[
      ('Room', receipt.roomName ?? '-'),
      if (start != null) ('Check-in', formatDateWithTime(start)),
      if (end != null) ('Check-out', formatDateWithTime(end)),
      if (receipt.customerName != null) ('Customer', receipt.customerName!),
      (
        isRefund ? 'Amount refunded' : 'Amount paid',
        money(receipt.getTotalRevenue().abs()),
      ),
      if (!isRefund && receipt.balance != null)
        ('Booking balance', money(receipt.balance!)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          isRefund ? 'Booking Refund' : 'Booking Payment',
          style: TextStyle(
            fontSize: theme.mobileTexts.b3.fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: Colors.grey.shade100,
          ),
          child: Column(
            spacing: 6,
            children: [
              for (final row in rows)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        row.$2,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
        if (booking != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder:
                          (_) => BookingDetailsPage(bookingUuid: booking.uuid),
                    ),
                  ),
              icon: const Icon(Icons.event_note_rounded, size: 18),
              label: Text(
                'View Booking',
                style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              ),
            ),
          ),
      ],
    );
  }
}
