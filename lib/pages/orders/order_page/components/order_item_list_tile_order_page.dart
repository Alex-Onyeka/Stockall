import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/pages/services/components/service_line_info.dart';
import 'package:stockall/pages/services/components/service_status_control.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/classes/services/service_line_status.dart';

class OrderItemListTileOrderPage extends StatelessWidget {
  const OrderItemListTileOrderPage({
    super.key,
    required this.theme,
    required this.record,
    this.orderUuid,
    this.onChanged,
  });

  final ThemeProvider theme;
  final OrderItems record;
  // The order the line is on; after its status or staff changes,
  // [onChanged].
  final String? orderUuid;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(
        15.0,
        10.0,
        15.0,
        10.0,
      ),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 10,
        children: [
          Expanded(
            flex: 10,
            child: Column(
              spacing: 2,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  '${record.productName}${record.dimensionsLabel()}',
                ),
                if (record.isServiceLine)
                  ServiceLineInfo(
                    line: record,
                    orderUuid: orderUuid,
                    readOnly: orderUuid == null,
                    theme: theme,
                    onChanged: onChanged,
                  ),
                // A walk-in service gets its status when delivered.
                if (record.isServiceLine &&
                    record.isAppointment &&
                    !isDeliveredOrderLine(record))
                  ServiceStatusControl(
                    line: record,
                    orderUuid: orderUuid,
                    theme: theme,
                    onChanged: (_) => onChanged?.call(),
                  ),
                Column(
                  spacing: 3,
                  children: [
                    Row(
                      spacing: 3,
                      children: [
                        Text(
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b5
                                    .fontSize,
                            fontWeight: FontWeight.normal,
                          ),
                          'Original Qtty: ',
                        ),
                        Text(
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                          record.isServiceLine
                              ? serviceQuantityLabel(
                                record.quantity,
                                record.getUnit(),
                              )
                              : "${formatLargeNumberDouble(record.quantity)} ${record.getUnit()}${record.wastageNote().isNotEmpty ? ' (${record.wastageNote()})' : ''}",
                        ),
                      ],
                    ),
                    Visibility(
                      visible:
                          (record.quantity >
                              (record.remainingQuantity ??
                                  record.quantity)),
                      child: Row(
                        spacing: 3,
                        children: [
                          Text(
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b5
                                      .fontSize,
                              fontWeight: FontWeight.normal,
                            ),
                            'Remaining Qtty: ',
                          ),
                          Text(
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                            record.isServiceLine
                                ? serviceQuantityLabel(
                                  record.remainingQuantity ??
                                      record.quantity,
                                  record.getUnit(),
                                )
                                : "${formatLargeNumberDouble(record.remainingQuantity ?? record.quantity)} ${record.getUnit()}",
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  formatMoneyBig(
                    amount: record.getTotalRevenue(),
                    context: context,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
