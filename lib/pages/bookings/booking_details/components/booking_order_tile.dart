import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/theme_provider.dart';

// A row of Booking Details' Orders: type, number, date, items, amount and
// where it stands (Paid / Balance / Delivered). Tapping opens its receipt,
// invoice or order page.
class BookingOrderTile extends StatelessWidget {
  final ThemeProvider theme;
  final BookingOrderEntry entry;
  final VoidCallback onTap;

  const BookingOrderTile({
    super.key,
    required this.theme,
    required this.entry,
    required this.onTap,
  });

  IconData get _icon {
    switch (entry.kind) {
      case BookingOrderKind.sale:
        return Icons.receipt_long_outlined;
      case BookingOrderKind.invoice:
        return Icons.request_quote_outlined;
      case BookingOrderKind.order:
        return Icons.inventory_2_outlined;
    }
  }

  Color get _statusColor {
    switch (bookingOrderStatus(entry)) {
      case BookingOrderStatus.paid:
      case BookingOrderStatus.delivered:
        return Colors.green.shade800;
      case BookingOrderStatus.partPaid:
      case BookingOrderStatus.partDelivered:
      case BookingOrderStatus.notDelivered:
        return Colors.orange.shade800;
      case BookingOrderStatus.unpaid:
        return Colors.red.shade700;
    }
  }

  @override
  Widget build(BuildContext context) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final items = entry.itemCount == 1 ? '1 item' : '${entry.itemCount} items';
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          spacing: 10,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.grey.shade100,
              ),
              child: Icon(_icon, size: 18, color: Colors.grey.shade700),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    '${entry.kind.label}  #${entry.number}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${formatDateWithTime(entry.createdAt)}  |  $items',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  if ((entry.invoice?.staffName ??
                          entry.receipt?.staffName ??
                          entry.order?.staffName ??
                          '')
                      .trim()
                      .isNotEmpty)
                    Text(
                      'Created by: ${(entry.invoice?.staffName ?? entry.receipt?.staffName ?? entry.order?.staffName ?? '').trim()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 2,
                children: [
                  Text(
                    money(entry.total),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    bookingOrderStatusText(entry, money),
                    maxLines: 2,
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b5.fontSize,
                      fontWeight: FontWeight.w600,
                      color: _statusColor,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Colors.grey.shade500,
            ),
          ],
        ),
      ),
    );
  }
}
