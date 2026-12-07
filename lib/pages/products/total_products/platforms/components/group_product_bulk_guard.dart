import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/product_details/platforms/components/group_product_items_section.dart';

// A Group Product holds no stock of its own, so the bulk stock
// actions on All Items (transfer, stock adjustment, duplicate,
// generate storage) do not apply to it. When the selection has
// one, this says so and returns true; the caller then stops.
bool groupProductsBlockBulkAction({
  required BuildContext context,
  required String action,
}) {
  final groups =
      returnData().selectedProducts
          .where((product) => product.isGroupProduct == true)
          .toList();
  if (groups.isEmpty) {
    return false;
  }
  showDialog(
    context: context,
    builder:
        (_) => InfoAlert(
          theme: returnTheme(context, listen: false),
          title: 'Groups Selected',
          message:
              '$action does not apply to groups, which hold no stock of their own. Unselect ${groups.map((group) => group.name).join(', ')} and try again.',
        ),
  );
  return true;
}

// Added to the bulk Delete message on All Items: the warning a
// single delete gives (groupProductDeleteWarning), for each
// selected item that is part of a Group Product. Past 5 items
// the rest are counted, not named.
String groupProductBulkDeleteWarning() {
  final selected = returnData().selectedProducts;
  final deleting = selected.map((product) => product.uuid).toSet();
  final warnings =
      selected
          .where((product) => product.isGroupProduct != true)
          .map(
            (product) => groupProductDeleteWarning(
              product,
              alsoDeleting: deleting,
            ),
          )
          .where((warning) => warning.isNotEmpty)
          .toList();
  const shown = 5;
  if (warnings.length <= shown) {
    return warnings.join();
  }
  final more = warnings.length - shown;
  return '${warnings.take(shown).join()} $more more selected ${more == 1 ? 'item is' : 'items are'} also part of groups.';
}
