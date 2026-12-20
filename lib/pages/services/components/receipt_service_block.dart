import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// Shown on the receipt page for a service booking's payment (type 6) or
// refund (7) instead of the item list, which is empty for them: the service,
// its time, the attendant, the customer and this amount, with a link to the
// booking. As ReceiptBookingBlock for a room booking.
class ReceiptServiceBlock extends StatelessWidget {
  final TempMainReceipt receipt;
  final ThemeProvider theme;

  const ReceiptServiceBlock({
    super.key,
    required this.receipt,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final isRefund = receipt.isServiceRecordRefund;
    final start = receipt.serviceRecordStart;
    final end = receipt.serviceRecordEnd;
    final recordUuid = receipt.serviceRecordUuid;
    final record =
        recordUuid == null
            ? null
            : returnServiceRecordsProvider(
              context: context,
            ).recordByUuid(recordUuid);
    final rows = <(String, String)>[
      ('Service', receipt.serviceRecordServiceName ?? '-'),
      if (start != null) ('Start', formatDateWithTime(start)),
      if (end != null) ('End', formatDateWithTime(end)),
      if (receipt.serviceRecordAttendantName != null)
        ('Attendant', receipt.serviceRecordAttendantName!),
      if (receipt.customerName != null) ('Customer', receipt.customerName!),
      (
        isRefund ? 'Amount refunded' : 'Amount paid',
        formatMoneyMid(
          amount: receipt.getTotalRevenue().abs(),
          context: context,
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          isRefund ? 'Service Refund' : 'Service Payment',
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
              for (final (label, value) in rows)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        value,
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
        if (record != null)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder:
                          (_) =>
                              ServiceRecordDetailsPage(recordUuid: record.uuid),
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
