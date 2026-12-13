import 'package:flutter/material.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/pages/services/components/service_line_info.dart';
import 'package:stockall/pages/services/components/service_status_control.dart';
import 'package:stockall/providers/theme_provider.dart';

// One sold service line on the Sales page's Services view: service,
// status, quantity, customer, amount, document number, date and
// staff. Tapping it opens the receipt or invoice.
class SoldServiceTile extends StatelessWidget {
  final SoldServiceLine sold;
  final ThemeProvider theme;
  final VoidCallback onTap;
  final void Function(String statusKey)? onStatusChanged;

  const SoldServiceTile({
    super.key,
    required this.sold,
    required this.theme,
    required this.onTap,
    this.onStatusChanged,
  });

  @override
  Widget build(BuildContext context) {
    final small = TextStyle(
      fontSize: theme.mobileTexts.b4.fontSize,
      color: Colors.grey.shade700,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Ink(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(5),
          color: Colors.white,
        ),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        sold.serviceName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b2.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Flexible(
                      child: ServiceStatusControl(
                        line: sold.line,
                        receiptUuid: sold.receipt?.uuid,
                        invoiceUuid: sold.invoice?.uuid,
                        theme: theme,
                        onChanged: onStatusChanged,
                      ),
                    ),
                  ],
                ),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        '${sold.quantityLabel()} · '
                        '${sold.customerName ?? 'Walk-in'}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                        ),
                      ),
                    ),
                    Text(
                      formatMoneyMid(amount: sold.amount, context: context),
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                ServiceLineInfo(
                  line: sold.line,
                  receiptUuid: sold.receipt?.uuid,
                  invoiceUuid: sold.invoice?.uuid,
                  theme: theme,
                ),
                Text(
                  '${sold.documentLabel} #${sold.number} · '
                  '${formatDateWithDay(sold.date)} | ${formatTime(sold.date)}'
                  '${sold.staffName.isEmpty ? '' : ' · ${sold.staffName}'}',
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                  style: small,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
