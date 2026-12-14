import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

// Warning shown on the dashboard while any receipt the server rejected
// (23514, e.g. a booking refund's negative amounts) is still waiting to
// upload. The receipts are kept on this device and retried every sync.
// Hidden when there are none.
class RejectedReceiptsBanner extends StatelessWidget {
  const RejectedReceiptsBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final receiptsProvider = returnReceiptProvider(context);
    // Rebuild after a sync.
    returnData(context: context);
    final rejected = receiptsProvider.rejectedReceipts();
    if (rejected.isEmpty) return const SizedBox.shrink();
    final theme = returnTheme(context);
    final count = rejected.length;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Material(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            final lines = rejected.map((r) {
              final type = switch (r.salesTypeIndex) {
                4 => 'Booking payment',
                5 when r.isServiceRefund => 'Service refund',
                5 => 'Booking refund',
                2 => 'Invoice payment',
                3 => 'Order delivery',
                _ => 'Sale',
              };
              return '• $type, ${formatDateWithTime(r.createdAt)}: ${formatMoneyMid(amount: r.getTotalRevenue(), context: context)}${r.roomName == null ? '' : ' (${r.roomName})'}';
            });
            showDialog(
              context: context,
              builder:
                  (_) => InfoAlert(
                    theme: theme,
                    title: 'Receipts Rejected by the Server',
                    message:
                        'The server refused ${count == 1 ? 'this receipt' : 'these receipts'}. ${count == 1 ? 'It is' : 'They are'} kept on this device and sent again on every sync, and other receipts still update. Please contact support.\n\n${lines.join('\n')}',
                  ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.red.shade300),
            ),
            child: Row(
              spacing: 10,
              children: [
                Icon(Icons.error_outline, color: Colors.red.shade700),
                Expanded(
                  child: Text(
                    '$count receipt${count == 1 ? ' was' : 's were'} rejected by the server and ${count == 1 ? 'is' : 'are'} waiting on this device. Tap for details.',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade900,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
