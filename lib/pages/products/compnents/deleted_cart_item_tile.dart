import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Compact, slim tile used in the cart list for deleted / voided lines.
class DeletedCartItemTile extends StatelessWidget {
  final TempCartItem cartItem;
  final ThemeProvider theme;

  const DeletedCartItemTile({
    super.key,
    required this.cartItem,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final qtyText = formatLargeNumberDouble(
      cartItem.displayQuantity(),
    );
    final unitText = cutLongText(
      cartItem.displayUnitName(),
      10,
    );
    final qtyWithUnit =
        unitText.isEmpty ? qtyText : '$qtyText $unitText';
    final reason = cartItem.voidReason?.trim();
    final voidedBy = cartItem.voidedByName?.trim();
    final voidedAt = cartItem.voidedAt?.toLocal();
    final voidTimeText =
        voidedAt != null ? formatTime(voidedAt) : null;

    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: () {
        showDialog(
          context: context,
          builder: (context) {
            return DialogTemplate(
              theme: theme,
              message: 'Deleted Item Details',
              title: 'Details',
              action: () {},
              showBottomActionButtons: false,
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        5,
                      ),
                      border: Border.all(
                        color: Colors.grey.shade400,
                      ),
                      color: Colors.grey.shade100,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                ),
                                'Deleted By: ${voidedBy != null && voidedBy.isNotEmpty ? voidedBy : '—'}',
                              ),
                            ),
                          ],
                        ),
                        if (voidedAt != null)
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                  ),
                                  'Time: ${formatDateWithTime(voidedAt)}',
                                ),
                              ),
                            ],
                          ),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                ),
                                'Reason: ${reason != null && reason.isNotEmpty ? reason : '—'}',
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
      child: Container(
        margin: const EdgeInsets.symmetric(
          horizontal: 5,
          vertical: 2,
        ),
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
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: Colors.red.shade100,
                          borderRadius:
                              BorderRadius.circular(5),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 13,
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
                              '${cartItem.getItem()?.name ?? 'Item Name'}${cartItem.dimensionsLabel()}',
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade800,
                                decoration:
                                    TextDecoration
                                        .lineThrough,
                                decorationColor:
                                    Colors.grey.shade500,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      'Qty: $qtyWithUnit',
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b5
                                                .fontSize,
                                        color:
                                            Colors
                                                .grey
                                                .shade700,
                                        fontWeight:
                                            FontWeight.w500,
                                      ),
                                    ),
                                    if (voidTimeText !=
                                        null) ...[
                                      Text(
                                        '  •  $voidTimeText',
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b5
                                                  .fontSize,
                                          color:
                                              Colors
                                                  .grey
                                                  .shade600,
                                          fontWeight:
                                              FontWeight
                                                  .w500,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                Row(
                                  children: [
                                    if (voidedBy != null &&
                                        voidedBy
                                            .isNotEmpty) ...[
                                      Flexible(
                                        child: Text(
                                          'By: $voidedBy',
                                          maxLines: 1,
                                          overflow:
                                              TextOverflow
                                                  .ellipsis,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b5
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .w600,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (reason != null &&
                                        reason
                                            .isNotEmpty) ...[
                                      Text(
                                        '  •  ',
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b5
                                                  .fontSize,
                                          color:
                                              Colors
                                                  .grey
                                                  .shade500,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          '"$reason"',
                                          maxLines: 1,
                                          overflow:
                                              TextOverflow
                                                  .ellipsis,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b5
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .bold,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade800,
                                            fontStyle:
                                                FontStyle
                                                    .italic,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment:
                            CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatMoneyMid(
                              amount:
                                  cartItem
                                      .getItemDiscountedRemainingCost(),
                              context: context,
                            ),
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                              decoration:
                                  TextDecoration
                                      .lineThrough,
                              decorationColor:
                                  Colors.grey.shade500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(3),
                              border: Border.all(
                                color: Colors.red.shade200,
                              ),
                            ),
                            child: Text(
                              'Deleted',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                color: Colors.red.shade600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
