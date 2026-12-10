import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Compact, slim section displaying voided / deleted items on the Receipt Page.
class DeletedReceiptItemsSection extends StatelessWidget {
  final TempMainReceipt mainReceipt;
  final List<TempProductSaleRecord> recordsVoid;
  final ThemeProvider theme;

  const DeletedReceiptItemsSection({
    super.key,
    required this.mainReceipt,
    required this.recordsVoid,
    required this.theme,
  });

  double _displayAmount(TempProductSaleRecord record) {
    final hasNoDocDiscount =
        mainReceipt.fixedDiscount == null &&
        mainReceipt.generalDiscount == null;
    if (hasNoDocDiscount && record.discount != null) {
      return (record.originalCost ?? 0) - (record.discountedAmount ?? 0);
    }
    return record.originalCost ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    if (recordsVoid.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Icon(
              Icons.remove_circle_outline,
              size: 14,
              color: Colors.red.shade600,
            ),
            const SizedBox(width: 6),
            Text(
              'Deleted Items (${recordsVoid.length})',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.bold,
                color: Colors.red.shade700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Column(
          children:
              recordsVoid.map((record) {
                final unit =
                    record.unit == 'Others' || record.unit == null
                        ? 'Unit(s)'
                        : record.unit!;
                final reason = record.voidReason?.trim();
                final wastage = record.wastageNote();

                return Container(
                  margin: const EdgeInsets.only(bottom: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.red.shade100),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 3,
                          decoration: BoxDecoration(
                            color: Colors.red.shade300,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(6),
                              bottomLeft: Radius.circular(6),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: Colors.red.shade100,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 12,
                                    color: Colors.red.shade700,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${record.productName}${record.dimensionsLabel()}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b4.fontSize,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey.shade800,
                                          decoration:
                                              TextDecoration.lineThrough,
                                          decorationColor: Colors.grey.shade500,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Row(
                                        children: [
                                          Text(
                                            'Qty: ${record.quantityText()} $unit',
                                            style: TextStyle(
                                              fontSize:
                                                  theme.mobileTexts.b5.fontSize,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                          if (wastage.isNotEmpty) ...[
                                            Text(
                                              '  •  $wastage',
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b5
                                                        .fontSize,
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                          if (reason != null &&
                                              reason.isNotEmpty) ...[
                                            Text(
                                              '  •  ',
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b5
                                                        .fontSize,
                                                color: Colors.grey.shade500,
                                              ),
                                            ),
                                            Expanded(
                                              child: Text(
                                                'Reason: $reason',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize:
                                                      theme
                                                          .mobileTexts
                                                          .b5
                                                          .fontSize,
                                                  color: Colors.red.shade700,
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  formatMoneyMid(
                                    amount: _displayAmount(record),
                                    context: context,
                                  ),
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade700,
                                    decoration: TextDecoration.lineThrough,
                                    decorationColor: Colors.grey.shade500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
        ),
      ],
    );
  }
}
