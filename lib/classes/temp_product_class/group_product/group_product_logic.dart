import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';

// Rules for Group Products (a bundle of items sold as one line).
// Nothing here reads a provider: callers pass [GroupProductLookup]
// to find an item in stock, so the same rules run in tests.
//
// A group never changes stock itself. Each stock path expands a
// group line into one ordinary line per item (expandGroupLines)
// and then runs as it does for any other line.

// The item in stock with this uuid, or null if it was deleted.
typedef GroupProductLookup =
    TempProductClass? Function(String productUuid);

bool isGroupProductLine(TempCartItem line) {
  return line.item.isGroupProduct == true ||
      line.groupProductItems != null;
}

// Groups are sold whole: 1, 2, 3, never 0.5.
bool isWholeGroupQuantity(double quantity) {
  return quantity > 0 &&
      (quantity - quantity.roundToDouble()).abs() < 1e-9;
}

double _validConversion(double? conversion) {
  if (conversion == null ||
      !conversion.isFinite ||
      conversion <= 0) {
    return 1;
  }
  return conversion;
}

// Base units of the item in one group, from the stored unit
// conversion. Used when the item is no longer in stock.
double groupProductStoredBaseQuantity(GroupProductItem item) {
  return item.quantity * _validConversion(item.unitConversion);
}

// A group's item with today's name, unit conversion, cost and
// managed flag filled in from [live]. A line snapshot (isManaged
// already set) is returned unchanged: it records what was sold.
// A deleted item ([live] == null) keeps isManaged == null.
GroupProductItem resolveGroupProductItem(
  GroupProductItem item,
  TempProductClass? live,
) {
  if (item.isManaged != null || live == null) {
    return item.copyWith();
  }
  final liveUnit =
      (live.unitsList ?? [])
          .where((unit) => unit.uuid == item.unitUuid)
          .firstOrNull;
  double? conversion = liveUnit?.conversion;
  // Items without stored units: the pack unit follows the
  // item's quantity per pack.
  if (conversion == null &&
      item.unitUuid == '${live.uuid ?? ''}_group_unit' &&
      live.useGroupUnit == true &&
      (live.qttyPerGroup ?? 0) > 0) {
    conversion = live.qttyPerGroup;
  }
  return GroupProductItem(
    productUuid: item.productUuid,
    productName: live.name,
    quantity: item.quantity,
    unitUuid: item.unitUuid,
    unitName: liveUnit?.name ?? item.unitName,
    unitConversion: _validConversion(
      conversion ?? item.unitConversion,
    ),
    costPrice: live.costPrice,
    isManaged: live.isManaged,
  );
}

List<GroupProductItem> resolveGroupProductItems({
  required List<GroupProductItem>? items,
  required GroupProductLookup lookup,
}) {
  return (items ?? [])
      .map(
        (item) => resolveGroupProductItem(
          item,
          lookup(item.productUuid),
        ),
      )
      .toList();
}

// The items a group line is made of. A line reopened from a
// receipt, invoice or order carries its own snapshot. A new line
// reads the group as it is in stock today (the copy on the line
// may be older), with today's cost and managed flag.
List<GroupProductItem> groupProductLineItems({
  required TempCartItem line,
  required GroupProductLookup lookup,
}) {
  if (line.groupProductItems != null) {
    return resolveGroupProductItems(
      items: line.groupProductItems,
      lookup: lookup,
    );
  }
  final groupUuid = line.itemUuid ?? line.item.uuid;
  final liveGroup =
      groupUuid == null ? null : lookup(groupUuid);
  return resolveGroupProductItems(
    items:
        liveGroup?.isGroupProduct == true
            ? liveGroup!.groupProductItems
            : line.item.groupProductItems,
    lookup: lookup,
  );
}

// An ordinary cart line for [groups] groups' worth of one item.
// [item] must be resolved. Null when the item is not in stock:
// there is nothing to check or deduct.
TempCartItem? _itemLine({
  required GroupProductItem item,
  required double groups,
  required GroupProductLookup lookup,
  bool? isVoid,
  String? groupLineUuid,
  String? groupName,
}) {
  final live = lookup(item.productUuid);
  if (live == null) {
    return null;
  }
  final conversion = _validConversion(item.unitConversion);
  final liveUnits = live.getUnitsList();
  final unitUuid =
      item.unitUuid ??
      '${item.productUuid}_group_product_unit';
  final sameUnit =
      liveUnits
          .where((unit) => unit.uuid == unitUuid)
          .firstOrNull;
  List<ProductUnitsClass> units;
  if (sameUnit == null) {
    // The unit was removed from the item: add it back for this
    // line only, with the conversion the group stored.
    units = [
      ...liveUnits,
      ProductUnitsClass(
        uuid: unitUuid,
        staffUuid: null,
        createdAt: live.createdAt ?? DateTime.now(),
        staffName: null,
        conversion: conversion,
        name:
            item.unitName ??
            ProductUnitsClass.primaryOf(liveUnits)?.name ??
            'Unit(s)',
        isPrimary: false,
        productUuid: item.productUuid,
      ),
    ];
  } else if ((sameUnit.conversion - conversion).abs() >
      1e-9) {
    units =
        liveUnits
            .map(
              (unit) =>
                  unit.uuid == unitUuid
                      ? unit.copyWith(conversion: conversion)
                      : unit,
            )
            .toList();
  } else {
    units = liveUnits;
  }
  final product = live.copyWith(
    isManaged: item.isManaged ?? live.isManaged,
    costPrice: item.costPrice ?? live.costPrice,
    unitsList: units,
  );
  return TempCartItem(
      item: product,
      itemUuid: item.productUuid,
      quantity: groups * item.quantity,
      discount: null,
      setCustomPrice: false,
      addToStock: false,
      setTotalPrice: false,
      useWholeSalePrice: false,
      useGroupQuantity: false,
      qttyPerGroup: product.qttyPerGroup,
      isVoid: isVoid ?? false,
      uuid:
          groupLineUuid == null
              ? null
              : '${groupLineUuid}_${item.productUuid}',
      unitUuid: unitUuid,
      priceUuid: null,
      widthDimension: null,
      heightDimension: null,
      quantityType: product.quantityType,
      manageSalesWastage: null,
      isPercentageWastage: null,
      wastageAmount: null,
    )
    ..groupProductLineUuid = groupLineUuid ?? ''
    ..groupProductName = groupName;
}

// One ordinary line per item of a group line, for the line's
// quantity: 2 baskets with 2 breads each give one bread line of
// 4. Items no longer in stock are left out.
List<TempCartItem> groupProductItemLines({
  required TempCartItem line,
  required GroupProductLookup lookup,
}) {
  final lines = <TempCartItem>[];
  for (final item in groupProductLineItems(
    line: line,
    lookup: lookup,
  )) {
    final itemLine = _itemLine(
      item: item,
      groups: line.quantity,
      lookup: lookup,
      isVoid: line.isVoid,
      groupLineUuid: line.uuid,
      groupName: line.item.name,
    );
    if (itemLine != null) {
      lines.add(itemLine);
    }
  }
  return lines;
}

// [lines] with every group line followed by its item lines. The
// group line stays: it is an unmanaged item and gets its own
// "sold" history. Stock loops run on the result unchanged.
// A list that is already expanded comes back as it is, so its
// items are never counted twice.
List<TempCartItem> expandGroupLines(
  Iterable<TempCartItem> lines, {
  required GroupProductLookup lookup,
}) {
  final alreadyExpanded =
      lines
          .map((line) => line.groupProductLineUuid)
          .whereType<String>()
          .toSet();
  final expanded = <TempCartItem>[];
  for (final line in lines) {
    expanded.add(line);
    if (line.groupProductLineUuid == null &&
        !alreadyExpanded.contains(line.uuid) &&
        isGroupProductLine(line)) {
      expanded.addAll(
        groupProductItemLines(line: line, lookup: lookup),
      );
    }
  }
  return expanded;
}

// Sale records with every group record followed by one record
// per item it was sold with, taken from the record's snapshot.
// Deleting a receipt or invoice restores stock from these.
List<TempProductSaleRecord> expandGroupSaleRecords(
  Iterable<TempProductSaleRecord> records,
) {
  final expanded = <TempProductSaleRecord>[];
  for (final record in records) {
    expanded.add(record);
    for (final item in record.groupProductItems ?? []) {
      final unitUuid =
          item.unitUuid ??
          '${item.productUuid}_group_product_unit';
      expanded.add(
        TempProductSaleRecord(
          createdAt: record.createdAt,
          productId: null,
          productName: item.productName,
          shopId: record.shopId,
          staffId: record.staffId,
          customerId: record.customerId,
          customerName: record.customerName,
          customerUuid: record.customerUuid,
          staffName: record.staffName,
          recepitId: record.recepitId,
          receiptUuid: record.receiptUuid,
          invoiceUuid: record.invoiceUuid,
          quantity: record.quantity * item.quantity,
          revenue: 0,
          discountedAmount: null,
          originalCost: null,
          discount: null,
          costPrice: null,
          customPriceSet: false,
          departmentName: record.departmentName,
          departmentUuid: record.departmentUuid,
          uuid: '${record.uuid}_${item.productUuid}',
          productUuid: item.productUuid,
          isProductManaged: item.isManaged ?? false,
          unit: item.unitName,
          useGroupQuantity: false,
          qttyPerGroup: null,
          isVoid: record.isVoid,
          unitsList: [
            ProductUnitsClass(
              uuid: unitUuid,
              staffUuid: null,
              createdAt: record.createdAt,
              staffName: null,
              conversion: _validConversion(
                item.unitConversion,
              ),
              name: item.unitName ?? 'Unit(s)',
              isPrimary: true,
              productUuid: item.productUuid,
            ),
          ],
          unitUuid: unitUuid,
          pricesList: null,
          priceUuid: null,
          widthDimension: null,
          heightDimension: null,
          quantityType: null,
          manageSalesWastage: null,
          isPercentageWastage: null,
          wastageAmount: null,
        )..groupProductName = record.productName,
      );
    }
  }
  return expanded;
}

// Order lines with every group line followed by one line per
// item it was ordered with, taken from the order's snapshot.
// Delivery takes these out of stock.
List<OrderItems> expandGroupOrderItems(
  Iterable<OrderItems> orderItems,
) {
  final expanded = <OrderItems>[];
  for (final orderItem in orderItems) {
    expanded.add(orderItem);
    for (final item in orderItem.groupProductItems ?? []) {
      final unitUuid =
          item.unitUuid ??
          '${item.productUuid}_group_product_unit';
      expanded.add(
        OrderItems(
          uuid: '${orderItem.uuid}_${item.productUuid}',
          orderId: orderItem.orderId,
          productName: item.productName,
          productUuid: item.productUuid,
          createdAt: orderItem.createdAt,
          staffName: orderItem.staffName,
          staffId: orderItem.staffId,
          costPrice: item.costPrice,
          customerName: orderItem.customerName,
          customerUuid: orderItem.customerUuid,
          departmentName: orderItem.departmentName,
          departmentUuid: orderItem.departmentUuid,
          qttyPerGroup: null,
          quantity: orderItem.quantity * item.quantity,
          revenue: 0,
          unit: item.unitName,
          useGroupQuantity: false,
          useWholeSalePrice: false,
          groupUnit: null,
          addToStock: false,
          customPriceSet: false,
          discount: null,
          discountedAmount: null,
          fixedDiscount: null,
          isProductManaged: item.isManaged ?? false,
          originalCost: null,
          setTotalPrice: false,
          remainingQuantity: null,
          originalUseGroupQuantity: false,
          tempUseGroupQuantity: false,
          unitsList: [
            ProductUnitsClass(
              uuid: unitUuid,
              staffUuid: null,
              createdAt: orderItem.createdAt,
              staffName: null,
              conversion: _validConversion(
                item.unitConversion,
              ),
              name: item.unitName ?? 'Unit(s)',
              isPrimary: true,
              productUuid: item.productUuid,
            ),
          ],
          unitUuid: unitUuid,
          pricesList: null,
          priceUuid: null,
          widthDimension: null,
          heightDimension: null,
          quantityType: null,
          manageSalesWastage: null,
          isPercentageWastage: null,
          wastageAmount: null,
        )..groupProductName = orderItem.productName,
      );
    }
  }
  return expanded;
}

// Added to an item's history when it left stock, or came back,
// inside a group: " (as part of Food Basket)". [groupNames] has
// one entry for each line the history covers: the group's name,
// or null for the item sold on its own. When only some of the
// lines came from a group: " (some as part of Food Basket)".
String groupProductHistoryNote(Iterable<String?> groupNames) {
  final names =
      groupNames
          .whereType<String>()
          .where((name) => name.isNotEmpty)
          .toSet();
  if (names.isEmpty) {
    return '';
  }
  final all = groupNames.every(
    (name) => name != null && name.isNotEmpty,
  );
  return ' (${all ? 'as part of' : 'some as part of'} ${names.join(', ')})';
}

// [desc] with groupProductHistoryNote added; unchanged when no
// line came from a group.
String? groupProductHistoryDesc(
  String? desc,
  Iterable<String?> groupNames,
) {
  final note = groupProductHistoryNote(groupNames);
  return note.isEmpty ? desc : '${desc ?? ''}$note';
}

// Whether a group can be sold now, and how many.
class GroupProductAvailability {
  // Most groups the shortest managed item allows. Null when no
  // managed item limits it (all items unmanaged).
  final int? maxGroups;

  // The managed item that sets maxGroups.
  final TempProductClass? shortest;

  // Items that are no longer in stock (deleted). The group
  // cannot be sold until it is edited.
  final List<GroupProductItem> missing;

  // First managed item that is past its expiry date.
  final TempProductClass? expired;

  // A group with no items at all.
  final bool isEmpty;

  const GroupProductAvailability({
    required this.maxGroups,
    required this.shortest,
    required this.missing,
    required this.expired,
    required this.isEmpty,
  });

  bool get needsAttention => isEmpty || missing.isNotEmpty;

  bool get isOutOfStock =>
      expired != null ||
      (maxGroups != null && maxGroups! <= 0);

  bool get canSell => !needsAttention && !isOutOfStock;

  // Whether [groups] more can be sold.
  bool allows(double groups) {
    return canSell &&
        (maxGroups == null || groups <= maxGroups! + 1e-9);
  }
}

// [remainingOf] is the item's stock still free, in base units:
// what is in stock less what open receipt and invoice carts hold,
// directly or inside group lines. [items] may be unresolved.
GroupProductAvailability groupProductAvailability({
  required List<GroupProductItem>? items,
  required GroupProductLookup lookup,
  required double Function(TempProductClass product)
  remainingOf,
}) {
  final resolved = resolveGroupProductItems(
    items: items,
    lookup: lookup,
  );
  final missing = <GroupProductItem>[];
  // Base units one group needs, per managed item. An item
  // listed twice is added up.
  final needed = <String, double>{};
  final products = <String, TempProductClass>{};
  TempProductClass? expired;

  for (final item in resolved) {
    final itemLine = _itemLine(
      item: item,
      groups: 1,
      lookup: lookup,
    );
    if (itemLine == null) {
      missing.add(item);
      continue;
    }
    if (!itemLine.item.isManaged) {
      continue;
    }
    final live = lookup(item.productUuid)!;
    if (expired == null && live.isExpiredReal()) {
      expired = live;
    }
    products[item.productUuid] = live;
    needed[item.productUuid] =
        (needed[item.productUuid] ?? 0) +
        itemLine.getStockQuantity();
  }

  int? maxGroups;
  TempProductClass? shortest;
  for (final entry in needed.entries) {
    if (entry.value <= 0) {
      continue;
    }
    final product = products[entry.key]!;
    final remaining = remainingOf(product);
    final groups =
        remaining <= 0
            ? 0
            : (remaining / entry.value + 1e-9).floor();
    if (maxGroups == null || groups < maxGroups) {
      maxGroups = groups;
      shortest = product;
    }
  }

  return GroupProductAvailability(
    maxGroups: maxGroups,
    shortest: shortest,
    missing: missing,
    expired: expired,
    isEmpty: resolved.isEmpty,
  );
}

// Cost of one group: each item's cost per base unit × the base
// units one group takes. Unmanaged items count too.
double groupProductCost({
  required List<GroupProductItem>? items,
  required GroupProductLookup lookup,
}) {
  double total = 0;
  for (final item in resolveGroupProductItems(
    items: items,
    lookup: lookup,
  )) {
    final itemLine = _itemLine(
      item: item,
      groups: 1,
      lookup: lookup,
    );
    final baseQuantity =
        itemLine?.getStockQuantity() ??
        groupProductStoredBaseQuantity(item);
    total += (item.costPrice ?? 0) * baseQuantity;
  }
  return total;
}

// Price of one group when it is "sum of items": each item at its
// current primary price, for the quantity in one group.
double groupProductSumPrice({
  required List<GroupProductItem>? items,
  required GroupProductLookup lookup,
}) {
  double total = 0;
  for (final item in resolveGroupProductItems(
    items: items,
    lookup: lookup,
  )) {
    final itemLine = _itemLine(
      item: item,
      groups: 1,
      lookup: lookup,
    );
    if (itemLine != null) {
      total += itemLine.totalCost();
    }
  }
  return total;
}

// The group as it goes on a sale line: cost is what its items
// cost today, and a "sum of items" group is priced at today's
// sum. Other items are returned unchanged.
TempProductClass groupProductForSale(
  TempProductClass group, {
  required GroupProductLookup lookup,
}) {
  if (group.isGroupProduct != true) {
    return group;
  }
  final cost = groupProductCost(
    items: group.groupProductItems,
    lookup: lookup,
  );
  if (group.groupProductUseSumPrice != true) {
    return group.copyWith(costPrice: cost);
  }
  final sum = groupProductSumPrice(
    items: group.groupProductItems,
    lookup: lookup,
  );
  final primary = ProductPricesClass.primaryOf(
    group.pricesList,
  );
  return group.copyWith(
    costPrice: cost,
    sellingPrice: sum,
    pricesList:
        primary == null
            ? null
            : [
              primary.copyWith(
                priceValue: sum,
                isPrimary: true,
                priceType: 1,
              ),
            ],
  );
}

String _plainNumber(double value) {
  if ((value - value.roundToDouble()).abs() < 1e-9) {
    return value.round().toString();
  }
  return value.toString();
}

// "2 Bread, 1 Carton Milk": what one group is made of, shown
// under its name on a cart line and in the sale dialog.
String groupProductItemsNote(List<GroupProductItem>? items) {
  return (items ?? [])
      .map((item) {
        final unit = item.unitName;
        final showUnit =
            unit != null &&
            unit.isNotEmpty &&
            unit != 'Others' &&
            unit != 'Unit(s)';
        return '${_plainNumber(item.quantity)}${showUnit ? ' $unit' : ''} ${item.productName}';
      })
      .join(', ');
}

// What a group line is made of, as written under it on a
// receipt, invoice, order or docket: "Contains: 2 Bread, 1 Milk"
// for one group, "Each contains: 2 Bread, 1 Milk" for more.
// Empty for a line that is not a group.
String groupProductDocumentNote(
  List<GroupProductItem>? items, {
  required double quantity,
}) {
  final note = groupProductItemsNote(items);
  if (note.isEmpty) {
    return '';
  }
  return '${quantity > 1 ? 'Each contains' : 'Contains'}: $note';
}

// Whether receipts, invoices and orders list a group's items
// under its line: the group's own "Show items on receipt"
// setting, as it is today. A group that has since been deleted
// lists none.
bool groupProductListsItems(
  String? productUuid, {
  required GroupProductLookup lookup,
}) {
  if (productUuid == null) {
    return false;
  }
  final group = lookup(productUuid);
  return group?.isGroupProduct == true &&
      group?.groupProductShowItems == true;
}

// Whether an item can be put in a Group Product. A group cannot
// hold another group, and 2D items are not supported yet.
bool canBeGroupProductItem(TempProductClass product) {
  return product.isGroupProduct != true &&
      product.quantityType != 2;
}

// A new entry for [product] in a group, in [unit] (the item's
// primary unit when none is given). Cost and managed flag are
// left empty: they are read when the group is sold.
GroupProductItem newGroupProductItem(
  TempProductClass product, {
  ProductUnitsClass? unit,
  double quantity = 1,
}) {
  final chosen =
      unit ?? ProductUnitsClass.primaryOf(product.getUnitsList());
  return GroupProductItem(
    productUuid: product.uuid ?? '',
    productName: product.name,
    quantity: quantity,
    unitUuid: chosen?.uuid,
    unitName: chosen?.name,
    unitConversion: _validConversion(chosen?.conversion),
  );
}

// The groups in [products] that contain the item.
List<TempProductClass> groupProductsContaining(
  String? productUuid,
  Iterable<TempProductClass> products,
) {
  if (productUuid == null) {
    return [];
  }
  return products
      .where(
        (product) =>
            product.isGroupProduct == true &&
            (product.groupProductItems ?? []).any(
              (item) => item.productUuid == productUuid,
            ),
      )
      .toList();
}

// Why a new Group Product cannot be created now.
enum GroupProductCreateBlock {
  // No active plan.
  noPlan,
  // The plan does not include Group Products.
  planWithoutGroupProducts,
  // The plan's item limit is reached (a group counts as an item).
  itemLimitReached,
  // This device's version is older than the published one. An
  // older version sells a group without taking its items out of
  // stock, so groups wait until this device is up to date.
  appNeedsUpdate,
}

// The numbers in a version, in order: "1.1.11+107" is
// [1, 1, 11, 107]. Empty when there are none.
List<int> appVersionNumbers(String? version) {
  return RegExp(r'\d+')
      .allMatches(version ?? '')
      .map((match) => int.tryParse(match.group(0)!) ?? 0)
      .toList();
}

// True only when [running] is known to be older than
// [published], number by number ("1.9.3" is older than
// "1.10.0"; a missing number counts as 0). False when they are
// equal, when [running] is ahead, and when either is unknown
// (not fetched yet, or with no numbers in it).
bool appVersionIsOlder({
  required String? running,
  required String? published,
}) {
  final mine = appVersionNumbers(running);
  final theirs = appVersionNumbers(published);
  if (mine.isEmpty || theirs.isEmpty) {
    return false;
  }
  final length =
      mine.length > theirs.length ? mine.length : theirs.length;
  for (var i = 0; i < length; i++) {
    final a = i < mine.length ? mine[i] : 0;
    final b = i < theirs.length ? theirs[i] : 0;
    if (a != b) {
      return a < b;
    }
  }
  return false;
}

// What stops a new Group Product from being created, or null.
// [itemCount] is every item the shop has, groups included.
GroupProductCreateBlock? groupProductCreateBlock({
  required bool hasPlan,
  required bool planHasGroupProducts,
  required int itemLimit,
  required int itemCount,
  required bool appNeedsUpdate,
}) {
  if (!hasPlan) {
    return GroupProductCreateBlock.noPlan;
  }
  if (!planHasGroupProducts) {
    return GroupProductCreateBlock.planWithoutGroupProducts;
  }
  if (itemCount >= itemLimit) {
    return GroupProductCreateBlock.itemLimitReached;
  }
  if (appNeedsUpdate) {
    return GroupProductCreateBlock.appNeedsUpdate;
  }
  return null;
}

// What stops a group from being saved, or null. [customPrice]
// is the price typed in when the group is not "sum of items".
String? groupProductSaveProblem({
  required String name,
  required List<GroupProductItem> items,
  required bool useSumPrice,
  required double? customPrice,
  required GroupProductLookup lookup,
}) {
  if (name.trim().isEmpty) {
    return 'Enter a name for the group.';
  }
  if (items.isEmpty) {
    return 'Add at least one item to the group.';
  }
  for (final item in items) {
    final live = lookup(item.productUuid);
    if (live == null) {
      return '${item.productName} was deleted. Remove it from the group.';
    }
    if (!canBeGroupProductItem(live)) {
      return '${live.name} cannot be part of a group. Remove it from the group.';
    }
    if (!item.quantity.isFinite || item.quantity <= 0) {
      return 'Enter how many ${live.name} go in one group.';
    }
  }
  if (!useSumPrice && (customPrice == null || customPrice <= 0)) {
    return 'Enter a price for the group, or use the sum of its items.';
  }
  return null;
}

// The group as it is stored. It holds no stock of its own
// (unmanaged, quantity 0). Its cost is what its items cost
// today, and a "sum of items" group stores today's sum as its
// price, so screens that only read the stored price show a
// sensible figure. Both are worked out again when it is sold.
//
// [existing] is the group being edited: everything the form
// does not show (barcode, links, dates) is kept from it.
TempProductClass groupProductToSave({
  required TempProductClass? existing,
  required String uuid,
  required int shopId,
  required String name,
  required List<GroupProductItem> items,
  required bool useSumPrice,
  required bool showItems,
  required double? customPrice,
  required GroupProductLookup lookup,
  required ProductPricesClass Function() newPrice,
}) {
  final stored =
      items
          .map(
            (item) => GroupProductItem(
              productUuid: item.productUuid,
              productName:
                  lookup(item.productUuid)?.name ??
                  item.productName,
              quantity: item.quantity,
              unitUuid: item.unitUuid,
              unitName: item.unitName,
              unitConversion: _validConversion(
                item.unitConversion,
              ),
            ),
          )
          .toList();
  final price =
      useSumPrice
          ? groupProductSumPrice(items: stored, lookup: lookup)
          : (customPrice ?? 0);
  final cost = groupProductCost(items: stored, lookup: lookup);
  final prices = ProductPricesClass.singlePriceList(
    prices: existing?.pricesList ?? [],
    priceValue: price,
    newPrice: newPrice,
  ).map((item) => item.copyWith(priceType: 1)).toList();

  if (existing != null) {
    return existing.copyWith(
      name: name.trim(),
      costPrice: cost,
      sellingPrice: price,
      pricesList: prices,
      isManaged: false,
      quantityType: 1,
      isGroupProduct: true,
      groupProductItems: stored,
      groupProductUseSumPrice: useSumPrice,
      groupProductShowItems: showItems,
    );
  }
  return TempProductClass(
    uuid: uuid,
    shopId: shopId,
    name: name.trim(),
    unit: 'Unit(s)',
    isRefundable: false,
    costPrice: cost,
    sellingPrice: price,
    quantity: 0,
    lowQtty: 0,
    setCustomPrice: false,
    departmentName: null,
    departmentUuid: null,
    isManaged: false,
    groupUnit: null,
    qttyPerGroup: null,
    wholeSalePrice: null,
    storageUuid: null,
    categories: null,
    useGroupUnit: false,
    unitsList: null,
    pricesList: prices,
    widthDimension: null,
    heightDimension: null,
    quantityType: 1,
    manageSalesWastage: false,
    isGroupProduct: true,
    groupProductItems: stored,
    groupProductUseSumPrice: useSumPrice,
    groupProductShowItems: showItems,
  );
}
