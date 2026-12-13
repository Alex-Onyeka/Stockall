import 'package:flutter/material.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/suppliers/supplier_list/supplier_list.dart';

class PurchaseSelectSupplierWidget extends StatelessWidget {
  const PurchaseSelectSupplierWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final prColor = theme.lightModeColor.prColor300;
    final supplier =
        returnPurchaseActionProvider(
          context: context,
        ).tempSupplier;
    final hasSupplier = supplier != null;

    return Material(
      color:
          hasSupplier
              ? prColor.withValues(alpha: 0.05)
              : const Color(0xFFFAFAFB),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) {
                return SupplierList(isPurchase: true);
              },
            ),
          );
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 38,
          padding: const EdgeInsets.only(left: 10, right: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color:
                  hasSupplier
                      ? prColor.withValues(alpha: 0.45)
                      : Colors.grey.shade300,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.local_shipping_outlined,
                size: 15,
                color:
                    hasSupplier
                        ? prColor
                        : Colors.grey.shade500,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  supplier?.name ??
                      'Select Supplier (Optional)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight:
                        hasSupplier
                            ? FontWeight.w700
                            : FontWeight.w500,
                    color:
                        hasSupplier
                            ? Colors.black87
                            : Colors.grey.shade600,
                  ),
                ),
              ),
              InkWell(
                mouseCursor: SystemMouseCursors.click,
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  if (hasSupplier) {
                    returnPurchaseActionProvider()
                        .selectSupplier();
                  } else {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) {
                          return SupplierList(isPurchase: true);
                        },
                      ),
                    );
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    hasSupplier
                        ? Icons.close_rounded
                        : Icons.chevron_right_rounded,
                    size: 16,
                    color: Colors.grey.shade600,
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
