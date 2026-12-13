import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_purchase/purchase_list_item/purchase_list_item.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/purchases/create_purchase/components/select_product_purchase.dart';

class PurchaseCartListItemWidget extends StatelessWidget {
  final TextEditingController quantityController;
  final TextEditingController priceController;
  final PurchaseListItem item;
  const PurchaseCartListItemWidget({
    super.key,
    required this.item,
    required this.quantityController,
    required this.priceController,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final prColor = theme.lightModeColor.prColor300;
    final isStorage = item.storageItemUuid != null;
    final unitLabel = returnPurchaseActionProvider().itemUnit(
      purchaseItem: item,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(
        vertical: 8,
        horizontal: 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color:
                  isStorage
                      ? Colors.amber.shade50
                      : prColor.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(
              isStorage
                  ? Icons.warehouse_outlined
                  : Icons.inventory_2_outlined,
              size: 14,
              color:
                  isStorage ? Colors.amber.shade800 : prColor,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.itemName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 5,
                  runSpacing: 3,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: prColor.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${formatLargeNumberDouble(item.quantity)} $unitLabel',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: prColor,
                        ),
                      ),
                    ),
                    if (isStorage)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: Colors.amber.shade200,
                          ),
                        ),
                        child: Text(
                          'Storage',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: Colors.amber.shade900,
                          ),
                        ),
                      ),
                    if (item.customPrice != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.purple.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Custom Price',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: Colors.purple.shade700,
                          ),
                        ),
                      ),
                  ],
                ),
                if (item.supplierName != null ||
                    (item.trackingNumber != null &&
                        item.trackingNumber!.isNotEmpty)) ...[
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      if (item.supplierName != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 2,
                          children: [
                            Icon(
                              Icons.local_shipping_outlined,
                              size: 10,
                              color: Colors.grey.shade600,
                            ),
                            Text(
                              item.supplierName!,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      if (item.trackingNumber != null &&
                          item.trackingNumber!.isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 2,
                          children: [
                            Icon(
                              Icons.tag_rounded,
                              size: 10,
                              color: Colors.grey.shade600,
                            ),
                            Text(
                              item.trackingNumber!,
                              style: TextStyle(
                                fontSize: 9.5,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatMoneyBig(
                  amount: item.getPrice(),
                  context: context,
                ),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Material(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(5),
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(5),
                      onTap: () {
                        selectProductPurchase(
                          isEdit: true,
                          closeAction: () {},
                          priceController: priceController,
                          quantityController:
                              quantityController,
                          context: context,
                          purchaseItem: item,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4.5),
                        child: Icon(
                          Icons.mode_edit_outlined,
                          size: 13.5,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                  ),
                  Material(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(5),
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(5),
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (confirmContext) {
                            return ConfirmationAlert(
                              theme: theme,
                              message:
                                  'You are about to remove this item from purchase list. Are you sure you want to proceed?',
                              title: 'Remove From List',
                              action: () {
                                returnPurchaseActionProvider()
                                    .addItemToList(item: item);
                                Navigator.of(
                                  confirmContext,
                                ).pop();
                              },
                            );
                          },
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4.5),
                        child: Icon(
                          Icons.delete_outline_rounded,
                          size: 13.5,
                          color: Colors.red.shade600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
