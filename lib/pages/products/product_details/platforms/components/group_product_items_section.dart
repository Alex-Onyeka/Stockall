import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

// Takes the place of the Quantity Section on the details page
// of a Group Product: what is in one group, and how many groups
// the items in stock allow.
Widget groupProductItemsSection(
  BuildContext context,
  TempProductClass product,
) {
  var theme = returnTheme(context, listen: false);
  final lookup = returnSalesProvider().groupProductLookup;
  final items = resolveGroupProductItems(
    items: product.groupProductItems,
    lookup: lookup,
  );
  final availability = product.groupProductAvailabilityNow(
    afterCarts: false,
  );
  final canSeeQuantity = authorization(
    authorized: Authorizations().viewItemQuantity,
  );

  String summary() {
    if (availability.isEmpty) {
      return 'This group has no items yet. Edit it and add its items before selling it.';
    }
    if (availability.missing.isNotEmpty) {
      return '${availability.missing.first.productName} was deleted. Edit this group before selling it.';
    }
    if (availability.expired != null) {
      return '${availability.expired!.name} has expired, so this group cannot be sold.';
    }
    if (!canSeeQuantity) {
      return 'Selling one group takes these items out of stock.';
    }
    if (availability.maxGroups == null) {
      return 'None of these items manage stock, so this group is always available.';
    }
    final shortest = availability.shortest?.name ?? 'an item';
    if (availability.maxGroups! <= 0) {
      return 'Out of stock: there is not enough $shortest for one group.';
    }
    return '${formatDimension(availability.maxGroups!)} can be sold. $shortest runs out first.';
  }

  return Container(
    padding: EdgeInsets.all(10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: Colors.grey.shade300),
      color: const Color.fromARGB(255, 255, 255, 255),
    ),
    child: Column(
      spacing: 5,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.bold,
              ),
              'Items in one group'.toUpperCase(),
            ),
          ],
        ),
        for (final item in items)
          Builder(
            builder: (context) {
              final live = lookup(item.productUuid);
              final unit =
                  item.unitName == null ||
                          item.unitName!.isEmpty ||
                          item.unitName == 'Others'
                      ? ''
                      : ' ${item.unitName}';
              return Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 3.0,
                ),
                child: Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        live?.name ?? item.productName,
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b2.fontSize,
                          fontWeight: FontWeight.bold,
                          color:
                              live == null
                                  ? Colors.red.shade700
                                  : null,
                        ),
                      ),
                    ),
                    Text(
                      live == null
                          ? 'Deleted'
                          : '${formatDimension(item.quantity)}$unit${live.isManaged ? '' : '  |  not managed'}',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        color:
                            live == null
                                ? Colors.red.shade700
                                : Colors.grey.shade800,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        Divider(height: 10, color: Colors.grey.shade200),
        Text(
          summary(),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: theme.mobileTexts.b3.fontSize,
            fontWeight: FontWeight.w600,
            color:
                availability.canSell
                    ? Colors.grey.shade800
                    : Colors.red.shade700,
          ),
        ),
      ],
    ),
  );
}

// Added to the "delete this item?" message when the item is
// part of Group Products, which stop selling until edited.
// [alsoDeleting] (bulk Delete on All Items): the uuids being
// deleted with it. A group among them is not named, since it
// goes too.
String groupProductDeleteWarning(
  TempProductClass product, {
  Set<String?> alsoDeleting = const {},
}) {
  final groups =
      groupProductsContaining(
        product.uuid,
        returnData().productListMain,
      ).where((group) => !alsoDeleting.contains(group.uuid)).toList();
  if (groups.isEmpty) {
    return '';
  }
  final names = groups.map((group) => group.name).join(', ');
  return ' ${product.name} is part of ${groups.length == 1 ? 'the group' : 'these groups'}: $names. ${groups.length == 1 ? 'It' : 'They'} cannot be sold until you edit ${groups.length == 1 ? 'it' : 'them'}.';
}
