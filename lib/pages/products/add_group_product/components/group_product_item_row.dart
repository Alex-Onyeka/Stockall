import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/theme_provider.dart';

// One item of a Group Product on the Add Group Product page:
// its name, the unit it is counted in, how many go in one
// group, and a remove button.
class GroupProductItemRow extends StatefulWidget {
  final ThemeProvider theme;
  final GroupProductItem item;

  // The item in stock, or null if it was deleted.
  final TempProductClass? product;
  final GroupProductLookup lookup;
  final Function(GroupProductItem item) onChanged;
  final Function() onRemove;

  const GroupProductItemRow({
    super.key,
    required this.theme,
    required this.item,
    required this.product,
    required this.lookup,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<GroupProductItemRow> createState() =>
      _GroupProductItemRowState();
}

class _GroupProductItemRowState
    extends State<GroupProductItemRow> {
  late final TextEditingController quantityController;

  @override
  void initState() {
    super.initState();
    quantityController = TextEditingController(
      text: formatDimension(
        widget.item.quantity,
      ).replaceAll(',', ''),
    );
  }

  @override
  void dispose() {
    quantityController.dispose();
    super.dispose();
  }

  List<ProductUnitsClass> units() {
    return widget.product?.getUnitsList() ?? [];
  }

  String unitName() {
    final name = widget.item.unitName;
    if (name == null || name.isEmpty || name == 'Others') {
      return 'Unit(s)';
    }
    return name;
  }

  String detail(BuildContext context) {
    final product = widget.product;
    if (product == null) {
      return 'This item was deleted. Remove it from the group.';
    }
    if (!canBeGroupProductItem(product)) {
      return 'This item cannot be part of a group. Remove it.';
    }
    final price = groupProductSumPrice(
      items: [widget.item],
      lookup: widget.lookup,
    );
    return [
      formatMoneyMid(amount: price, context: context),
      if (!product.isManaged) 'stock not managed',
    ].join('  |  ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final product = widget.product;
    final hasProblem =
        product == null || !canBeGroupProductItem(product);
    final itemUnits = units();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color:
              hasProblem
                  ? Colors.red.shade300
                  : Colors.grey.shade300,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product?.name ?? widget.item.productName,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b2.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  detail(context),
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color:
                        hasProblem
                            ? Colors.red.shade700
                            : Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8),
          SizedBox(
            width: 70,
            child: TextField(
              key: ValueKey(
                'group-item-quantity-${widget.item.productUuid}',
              ),
              controller: quantityController,
              enabled: !hasProblem,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.numberWithOptions(
                decimal: true,
              ),
              style: TextStyle(
                fontSize: theme.mobileTexts.b2.fontSize,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Qty',
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
              onChanged: (value) {
                widget.onChanged(
                  widget.item.copyWith(
                    quantity:
                        double.tryParse(
                          value.replaceAll(',', '').trim(),
                        ) ??
                        0,
                  ),
                );
              },
            ),
          ),
          SizedBox(width: 6),
          itemUnits.length > 1
              ? PopupMenuButton<ProductUnitsClass>(
                tooltip: 'Change unit',
                onSelected: (unit) {
                  widget.onChanged(
                    newGroupProductItem(
                      product!,
                      unit: unit,
                      quantity: widget.item.quantity,
                    ),
                  );
                },
                itemBuilder: (context) {
                  return itemUnits
                      .map(
                        (unit) => PopupMenuItem(
                          value: unit,
                          child: Text(unit.name),
                        ),
                      )
                      .toList();
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      cutLongText(unitName(), 9),
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Icon(Icons.arrow_drop_down, size: 18),
                  ],
                ),
              )
              : Text(
                cutLongText(unitName(), 9),
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                ),
              ),
          IconButton(
            tooltip: 'Remove from group',
            mouseCursor: SystemMouseCursors.click,
            onPressed: widget.onRemove,
            icon: Icon(
              Icons.delete_outline,
              size: 20,
              color: Colors.red.shade400,
            ),
          ),
        ],
      ),
    );
  }
}
