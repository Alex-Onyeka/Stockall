import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_drafts/draft_items.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';

// A "Food Basket" group made of Bread (managed, sold by loaf or
// by tray of 10), Milk (managed) and Wrapping (not managed).

ProductUnitsClass unit(
  String uuid,
  String name,
  double conversion,
  String productUuid, {
  bool isPrimary = false,
}) {
  return ProductUnitsClass(
    uuid: uuid,
    staffUuid: null,
    createdAt: DateTime.utc(2026),
    staffName: null,
    conversion: conversion,
    name: name,
    isPrimary: isPrimary,
    productUuid: productUuid,
  );
}

ProductPricesClass price(
  String uuid,
  double value,
  String itemUuid, {
  int priceType = 1,
}) {
  return ProductPricesClass(
    uuid: uuid,
    staffUuid: null,
    createdAt: DateTime.utc(2026),
    staffName: null,
    priceValue: value,
    name: 'Price',
    isPrimary: true,
    itemUuid: itemUuid,
    priceType: priceType,
  );
}

TempProductClass product({
  required String uuid,
  required String name,
  required double? quantity,
  required double costPrice,
  required double sellingPrice,
  bool isManaged = true,
  List<ProductUnitsClass>? units,
  DateTime? expiryDate,
  bool? isGroupProduct,
  List<GroupProductItem>? groupProductItems,
  bool? groupProductUseSumPrice,
}) {
  return TempProductClass(
    name: name,
    shopId: 1,
    unit: 'Unit(s)',
    isRefundable: false,
    costPrice: costPrice,
    sellingPrice: sellingPrice,
    setCustomPrice: false,
    departmentName: null,
    departmentUuid: null,
    isManaged: isManaged,
    groupUnit: null,
    qttyPerGroup: null,
    wholeSalePrice: null,
    storageUuid: null,
    categories: [],
    useGroupUnit: false,
    unitsList:
        units ??
        [unit('$uuid-unit', 'Unit(s)', 1, uuid, isPrimary: true)],
    pricesList: [price('$uuid-price', sellingPrice, uuid)],
    uuid: uuid,
    quantity: quantity,
    expiryDate: expiryDate,
    widthDimension: null,
    heightDimension: null,
    manageSalesWastage: false,
    isGroupProduct: isGroupProduct,
    groupProductItems: groupProductItems,
    groupProductUseSumPrice: groupProductUseSumPrice,
  );
}

TempProductClass bread({double quantity = 20}) {
  return product(
    uuid: 'bread',
    name: 'Bread',
    quantity: quantity,
    costPrice: 300,
    sellingPrice: 500,
    units: [
      unit('bread-loaf', 'Loaf', 1, 'bread', isPrimary: true),
      unit('bread-tray', 'Tray', 10, 'bread'),
    ],
  );
}

TempProductClass milk({double quantity = 6}) {
  return product(
    uuid: 'milk',
    name: 'Milk',
    quantity: quantity,
    costPrice: 800,
    sellingPrice: 1000,
  );
}

TempProductClass wrapping() {
  return product(
    uuid: 'wrapping',
    name: 'Wrapping',
    quantity: null,
    costPrice: 50,
    sellingPrice: 100,
    isManaged: false,
  );
}

GroupProductItem breadItem(double quantity) {
  return GroupProductItem(
    productUuid: 'bread',
    productName: 'Bread',
    quantity: quantity,
    unitUuid: 'bread-loaf',
    unitName: 'Loaf',
    unitConversion: 1,
  );
}

final milkItem = GroupProductItem(
  productUuid: 'milk',
  productName: 'Milk',
  quantity: 1,
  unitUuid: 'milk-unit',
  unitName: 'Unit(s)',
  unitConversion: 1,
);

final wrappingItem = GroupProductItem(
  productUuid: 'wrapping',
  productName: 'Wrapping',
  quantity: 1,
  unitUuid: 'wrapping-unit',
  unitName: 'Unit(s)',
  unitConversion: 1,
);

TempProductClass basket(
  List<GroupProductItem> items, {
  bool useSumPrice = false,
}) {
  return product(
    uuid: 'basket',
    name: 'Food Basket',
    quantity: null,
    costPrice: 0,
    sellingPrice: 5000,
    isManaged: false,
    isGroupProduct: true,
    groupProductItems: items,
    groupProductUseSumPrice: useSumPrice,
  );
}

GroupProductLookup lookupOf(List<TempProductClass> products) {
  return (uuid) =>
      products.where((item) => item.uuid == uuid).firstOrNull;
}

TempCartItem line(
  TempProductClass item, {
  double quantity = 1,
  String uuid = 'line-1',
  String? unitUuid,
  List<GroupProductItem>? snapshot,
}) {
  return TempCartItem(
    item: item,
    itemUuid: item.uuid,
    quantity: quantity,
    discount: null,
    addToStock: false,
    setTotalPrice: false,
    useWholeSalePrice: false,
    useGroupQuantity: false,
    qttyPerGroup: null,
    isVoid: false,
    uuid: uuid,
    unitUuid: unitUuid,
    priceUuid: null,
    widthDimension: null,
    heightDimension: null,
    quantityType: null,
    manageSalesWastage: null,
    isPercentageWastage: null,
    wastageAmount: null,
    groupProductItems: snapshot,
  );
}

// Stock quantity per item uuid, group lines left out.
Map<String?, double> stockByItem(List<TempCartItem> lines) {
  final totals = <String?, double>{};
  for (final item in lines) {
    if (isGroupProductLine(item)) continue;
    totals[item.itemUuid] =
        (totals[item.itemUuid] ?? 0) + item.getStockQuantity();
  }
  return totals;
}

void main() {
  group('expandGroupLines', () {
    test('2 baskets with 1 bread each take 2 breads', () {
      final group = basket([breadItem(1)]);
      final lookup = lookupOf([bread(), group]);

      final lines = expandGroupLines([
        line(group, quantity: 2),
      ], lookup: lookup);

      expect(lines.length, 2);
      expect(lines.first.item.uuid, 'basket');
      expect(stockByItem(lines), {'bread': 2});
    });

    test('2 baskets with 2 breads each take 4 breads', () {
      final group = basket([breadItem(2)]);
      final lookup = lookupOf([bread(), group]);

      final lines = expandGroupLines([
        line(group, quantity: 2),
      ], lookup: lookup);

      expect(stockByItem(lines), {'bread': 4});
    });

    test('an item in a bigger unit is converted to base units', () {
      final group = basket([
        GroupProductItem(
          productUuid: 'bread',
          productName: 'Bread',
          quantity: 0.5,
          unitUuid: 'bread-tray',
          unitName: 'Tray',
          unitConversion: 10,
        ),
      ]);
      final lookup = lookupOf([bread(), group]);

      final lines = expandGroupLines([
        line(group, quantity: 3),
      ], lookup: lookup);

      // 3 groups × 0.5 tray × 10 loaves.
      expect(stockByItem(lines), {'bread': 15});
      expect(lines.last.getSelectedUnit().name, 'Tray');
    });

    test('a unit removed from the item keeps its stored conversion', () {
      final group = basket([
        GroupProductItem(
          productUuid: 'bread',
          productName: 'Bread',
          quantity: 1,
          unitUuid: 'bread-crate',
          unitName: 'Crate',
          unitConversion: 24,
        ),
      ]);
      final lookup = lookupOf([bread(), group]);

      final lines = expandGroupLines([
        line(group),
      ], lookup: lookup);

      expect(stockByItem(lines), {'bread': 24});
      expect(lines.last.getPrimaryUnit().name, 'Loaf');
    });

    test('unmanaged items get a line but stay unmanaged', () {
      final group = basket([breadItem(1), wrappingItem]);
      final lookup = lookupOf([bread(), wrapping(), group]);

      final lines = expandGroupLines([
        line(group, quantity: 2),
      ], lookup: lookup);

      final wrappingLine = lines.firstWhere(
        (item) => item.itemUuid == 'wrapping',
      );
      expect(wrappingLine.item.isManaged, false);
      expect(wrappingLine.quantity, 2);
      expect(
        lines
            .firstWhere((item) => item.itemUuid == 'bread')
            .item
            .isManaged,
        true,
      );
    });

    test('a group and the same item as its own line add up', () {
      final group = basket([breadItem(2)]);
      final lookup = lookupOf([bread(), group]);

      final lines = expandGroupLines([
        line(group, quantity: 2),
        line(bread(), quantity: 3, uuid: 'line-2'),
      ], lookup: lookup);

      expect(stockByItem(lines), {'bread': 7});
    });

    test('item lines name the group line they came from', () {
      final group = basket([breadItem(1)]);
      final lookup = lookupOf([bread(), group]);

      final lines = expandGroupLines([
        line(group, uuid: 'basket-line'),
        line(bread(), uuid: 'bread-line'),
      ], lookup: lookup);

      expect(lines[0].groupProductLineUuid, isNull);
      expect(lines[1].groupProductLineUuid, 'basket-line');
      expect(lines[2].groupProductLineUuid, isNull);
      // Expanding twice adds nothing more.
      expect(
        expandGroupLines(lines, lookup: lookup).length,
        3,
      );
    });

    test('a voided group line gives voided item lines', () {
      final group = basket([breadItem(1)]);
      final lookup = lookupOf([bread(), group]);
      final groupLine = line(group)..isVoid = true;

      final lines = expandGroupLines([
        groupLine,
      ], lookup: lookup);

      expect(lines.last.isVoid, true);
    });

    test('a deleted item gives no line', () {
      final group = basket([breadItem(1), milkItem]);
      final lookup = lookupOf([bread(), group]);

      final lines = expandGroupLines([
        line(group),
      ], lookup: lookup);

      expect(stockByItem(lines), {'bread': 1});
    });

    test('a new line reads the group as it is in stock today', () {
      final oldCopy = basket([breadItem(1)]);
      final liveGroup = basket([breadItem(3)]);
      final lookup = lookupOf([bread(), liveGroup]);

      final lines = expandGroupLines([
        line(oldCopy),
      ], lookup: lookup);

      expect(stockByItem(lines), {'bread': 3});
    });

    test('a reopened line uses its own snapshot', () {
      // Sold when the basket held 1 bread and bread was managed.
      // Today it holds 3 and bread is no longer managed.
      final liveGroup = basket([breadItem(3)]);
      final liveBread = bread().copyWith(isManaged: false);
      final lookup = lookupOf([liveBread, liveGroup]);

      final lines = expandGroupLines([
        line(
          liveGroup,
          quantity: 2,
          snapshot: [
            breadItem(
              1,
            ).copyWith(costPrice: 250, isManaged: true),
          ],
        ),
      ], lookup: lookup);

      expect(stockByItem(lines), {'bread': 2});
      expect(lines.last.item.isManaged, true);
      expect(lines.last.item.costPrice, 250);
    });
  });

  group('groupProductAvailability', () {
    double inStock(TempProductClass item) =>
        item.getActualQuantity() ?? 0;

    test('the shortest item sets how many can be sold', () {
      // Bread 20 ÷ 2 = 10, milk 6 ÷ 1 = 6.
      final items = [breadItem(2), milkItem];
      final result = groupProductAvailability(
        items: items,
        lookup: lookupOf([bread(), milk()]),
        remainingOf: inStock,
      );

      expect(result.maxGroups, 6);
      expect(result.shortest?.uuid, 'milk');
      expect(result.canSell, true);
      expect(result.allows(6), true);
      expect(result.allows(7), false);
    });

    test('part of a group does not count', () {
      final result = groupProductAvailability(
        items: [breadItem(3)],
        lookup: lookupOf([bread(quantity: 8)]),
        remainingOf: inStock,
      );

      expect(result.maxGroups, 2);
    });

    test('unmanaged items never limit it', () {
      final result = groupProductAvailability(
        items: [wrappingItem],
        lookup: lookupOf([wrapping()]),
        remainingOf: inStock,
      );

      expect(result.maxGroups, isNull);
      expect(result.canSell, true);
      expect(result.allows(1000), true);
    });

    test('an item out of stock stops the group', () {
      final result = groupProductAvailability(
        items: [breadItem(1), milkItem],
        lookup: lookupOf([bread(), milk(quantity: 0)]),
        remainingOf: inStock,
      );

      expect(result.maxGroups, 0);
      expect(result.isOutOfStock, true);
      expect(result.canSell, false);
    });

    test('stock held in other carts is taken off', () {
      final result = groupProductAvailability(
        items: [breadItem(2)],
        lookup: lookupOf([bread()]),
        // 20 in stock, 15 already in open carts.
        remainingOf: (item) => inStock(item) - 15,
      );

      expect(result.maxGroups, 2);
    });

    test('a deleted item blocks the group', () {
      final result = groupProductAvailability(
        items: [breadItem(1), milkItem],
        lookup: lookupOf([bread()]),
        remainingOf: inStock,
      );

      expect(result.missing.single.productUuid, 'milk');
      expect(result.needsAttention, true);
      expect(result.canSell, false);
    });

    test('an expired item stops the group', () {
      final expiredMilk = product(
        uuid: 'milk',
        name: 'Milk',
        quantity: 6,
        costPrice: 800,
        sellingPrice: 1000,
        expiryDate: DateTime(2020),
      );
      final result = groupProductAvailability(
        items: [milkItem],
        lookup: lookupOf([expiredMilk]),
        remainingOf: inStock,
      );

      expect(result.expired?.uuid, 'milk');
      expect(result.canSell, false);
    });

    test('a group with no items cannot be sold', () {
      final result = groupProductAvailability(
        items: [],
        lookup: lookupOf([]),
        remainingOf: inStock,
      );

      expect(result.isEmpty, true);
      expect(result.canSell, false);
    });

    test('an item listed twice is added up', () {
      final result = groupProductAvailability(
        items: [breadItem(2), breadItem(3)],
        lookup: lookupOf([bread()]),
        remainingOf: inStock,
      );

      expect(result.maxGroups, 4);
    });
  });

  group('cost and price', () {
    test('cost is the items\' cost, unmanaged included', () {
      // 2 × 300 + 1 × 800 + 1 × 50.
      expect(
        groupProductCost(
          items: [breadItem(2), milkItem, wrappingItem],
          lookup: lookupOf([bread(), milk(), wrapping()]),
        ),
        1450,
      );
    });

    test('cost of a bigger unit uses its conversion', () {
      expect(
        groupProductCost(
          items: [
            GroupProductItem(
              productUuid: 'bread',
              productName: 'Bread',
              quantity: 1,
              unitUuid: 'bread-tray',
              unitName: 'Tray',
              unitConversion: 10,
            ),
          ],
          lookup: lookupOf([bread()]),
        ),
        3000,
      );
    });

    test('sum price is the items\' current prices', () {
      // 2 × 500 + 1 × 1000 + 1 × 100.
      expect(
        groupProductSumPrice(
          items: [breadItem(2), milkItem, wrappingItem],
          lookup: lookupOf([bread(), milk(), wrapping()]),
        ),
        2100,
      );
    });

    test('a custom-price group keeps its price on a sale line', () {
      final group = basket([breadItem(2), milkItem]);
      final forSale = groupProductForSale(
        group,
        lookup: lookupOf([bread(), milk(), group]),
      );
      final cartLine = line(forSale, quantity: 2);

      expect(cartLine.totalCost(), 10000);
      // (2 × 300 + 800) × 2 groups.
      expect(cartLine.costPrice(), 2800);
    });

    test('a sum-price group is priced at today\'s sum', () {
      final group = basket([
        breadItem(2),
        milkItem,
      ], useSumPrice: true);
      final forSale = groupProductForSale(
        group,
        lookup: lookupOf([bread(), milk(), group]),
      );
      final cartLine = line(forSale, quantity: 2);

      // (2 × 500 + 1000) × 2 groups.
      expect(cartLine.totalCost(), 4000);
      expect(forSale.sellingPrice, 2000);
    });

    test('other items are returned unchanged', () {
      final item = bread();
      expect(
        identical(
          groupProductForSale(item, lookup: lookupOf([item])),
          item,
        ),
        true,
      );
    });
  });

  group('whole groups', () {
    test('only whole numbers above zero', () {
      expect(isWholeGroupQuantity(1), true);
      expect(isWholeGroupQuantity(12), true);
      expect(isWholeGroupQuantity(0), false);
      expect(isWholeGroupQuantity(0.5), false);
      expect(isWholeGroupQuantity(2.5), false);
      expect(isWholeGroupQuantity(-1), false);
    });
  });

  group('expandGroupSaleRecords', () {
    TempProductSaleRecord record({
      List<GroupProductItem>? snapshot,
    }) {
      return TempProductSaleRecord(
        createdAt: DateTime.utc(2026),
        productId: 0,
        productName: 'Food Basket',
        shopId: 1,
        staffId: 'staff-1',
        staffName: 'Staff',
        recepitId: 0,
        quantity: 2,
        revenue: 10000,
        discountedAmount: null,
        originalCost: 10000,
        discount: null,
        customPriceSet: false,
        departmentName: null,
        departmentUuid: null,
        uuid: 'record-1',
        productUuid: 'basket',
        receiptUuid: 'receipt-1',
        isProductManaged: false,
        useGroupQuantity: false,
        qttyPerGroup: null,
        isVoid: false,
        unitsList: [
          unit('basket-unit', 'Unit(s)', 1, 'basket', isPrimary: true),
        ],
        unitUuid: 'basket-unit',
        pricesList: null,
        priceUuid: null,
        widthDimension: null,
        heightDimension: null,
        quantityType: null,
        manageSalesWastage: null,
        isPercentageWastage: null,
        wastageAmount: null,
        groupProductItems: snapshot,
      );
    }

    test('a group record restores what it sold', () {
      final records = expandGroupSaleRecords([
        record(
          snapshot: [
            GroupProductItem(
              productUuid: 'bread',
              productName: 'Bread',
              quantity: 0.5,
              unitUuid: 'bread-tray',
              unitName: 'Tray',
              unitConversion: 10,
              costPrice: 300,
              isManaged: true,
            ),
            wrappingItem.copyWith(
              costPrice: 50,
              isManaged: false,
            ),
          ],
        ),
      ]);

      expect(records.length, 3);
      expect(records[0].productUuid, 'basket');
      expect(records[1].productUuid, 'bread');
      // 2 groups × 0.5 tray × 10 loaves.
      expect(records[1].getStockQuantity(), 10);
      expect(records[1].isProductManaged, true);
      expect(records[1].receiptUuid, 'receipt-1');
      expect(records[2].productUuid, 'wrapping');
      expect(records[2].isProductManaged, false);
    });

    test('other records are left as they are', () {
      final records = expandGroupSaleRecords([record()]);
      expect(records.length, 1);
    });
  });

  group('expandGroupOrderItems', () {
    test('a delivery of 2 baskets takes its items for 2', () {
      final orderLine = OrderItems.fromJson({
        'uuid': 'order-line-1',
        'order_id': 'order-1',
        'created_at': DateTime.utc(2026).toIso8601String(),
        'product_name': 'Food Basket',
        'product_uuid': 'basket',
        'staff_name': 'Staff',
        'staff_uuid': 'staff-1',
        'quantity': 2,
        'revenue': 5000,
        'custom_price_set': false,
        'is_product_managed': false,
        'set_total_price': false,
        'group_product_items': GroupProductItem.listToJson([
          GroupProductItem(
            productUuid: 'bread',
            productName: 'Bread',
            quantity: 0.5,
            unitUuid: 'bread-tray',
            unitName: 'Tray',
            unitConversion: 10,
            costPrice: 300,
            isManaged: true,
          ),
          wrappingItem.copyWith(costPrice: 50, isManaged: false),
        ]),
      });

      final lines = expandGroupOrderItems([orderLine]);

      expect(lines.length, 3);
      expect(lines[0].productUuid, 'basket');
      expect(lines[1].productUuid, 'bread');
      expect(lines[1].isProductManaged, true);
      // 2 baskets × 0.5 tray × 10 loaves.
      expect(lines[1].getActualQuantity(), 10);
      expect(lines[1].getSelectedUnit().name, 'Tray');
      expect(lines[2].isProductManaged, false);
    });
  });

  group('stored data', () {
    final snapshot = [
      breadItem(2).copyWith(costPrice: 300, isManaged: true),
    ];

    test('a group product keeps its items through JSON', () {
      final group = basket([breadItem(2), milkItem]);
      final json = group.toJson(isIncludeQuantity: true);

      expect(json['is_group_product'], true);
      expect(json['group_product_use_sum_price'], false);
      expect(json['group_product_show_items'], false);

      final back = TempProductClass.fromJson({
        ...json,
        'units_list':
            (json['units_list'] as List)
                .map((item) => item.toJson())
                .toList(),
        'prices_list':
            (json['prices_list'] as List)
                .map((item) => item.toJson())
                .toList(),
      });
      expect(back.isGroupProduct, true);
      expect(back.groupProductItems?.length, 2);
      expect(back.groupProductItems?.first.quantity, 2);
      expect(back.groupProductItems?.first.unitUuid, 'bread-loaf');
    });

    test('other items never send the group columns', () {
      final json = bread().toJson(isIncludeQuantity: false);

      expect(json.containsKey('is_group_product'), false);
      expect(json.containsKey('group_product_items'), false);
      expect(
        json.containsKey('group_product_use_sum_price'),
        false,
      );
      expect(
        json.containsKey('group_product_show_items'),
        false,
      );
    });

    test('a product row without the columns is not a group', () {
      final json = bread().toJson(isIncludeQuantity: true);
      final back = TempProductClass.fromJson({
        ...json,
        'units_list': <dynamic>[],
        'prices_list': <dynamic>[],
      });

      expect(back.isGroupProduct, isNull);
      expect(back.groupProductItems, isNull);
    });

    test('copyWith keeps the group fields', () {
      final copy = basket([breadItem(2)]).copyWith(name: 'Hamper');

      expect(copy.isGroupProduct, true);
      expect(copy.groupProductItems?.single.productUuid, 'bread');
    });

    test('a sale record keeps its snapshot through JSON', () {
      final cartLine = line(
        basket([breadItem(2)]),
        snapshot: snapshot,
      );
      expect(cartLine.copyWith().groupProductItems, snapshot);

      final json = {
        'created_at': DateTime.utc(2026).toIso8601String(),
        'product_name': 'Food Basket',
        'shop_id': 1,
        'staff_id': 'staff-1',
        'quantity': 2,
        'revenue': 10000,
        'custom_price_set': false,
        'group_product_items':
            GroupProductItem.listToJson(snapshot),
      };
      final record = TempProductSaleRecord.fromJson(json);

      expect(record.groupProductItems?.single.costPrice, 300);
      expect(record.groupProductItems?.single.isManaged, true);
      expect(record.copy().groupProductItems?.length, 1);
    });

    test('lines saved before group products read as before', () {
      final record = TempProductSaleRecord.fromJson({
        'created_at': DateTime.utc(2026).toIso8601String(),
        'product_name': 'Bread',
        'shop_id': 1,
        'staff_id': 'staff-1',
        'quantity': 2,
        'revenue': 1000,
        'custom_price_set': false,
      });
      expect(record.groupProductItems, isNull);

      final order = OrderItems.fromJson({
        'uuid': 'order-line-1',
        'order_id': 'order-1',
        'created_at': DateTime.utc(2026).toIso8601String(),
        'product_name': 'Bread',
        'product_uuid': 'bread',
        'staff_name': 'Staff',
        'staff_uuid': 'staff-1',
        'quantity': 2,
        'revenue': 1000,
        'custom_price_set': false,
        'is_product_managed': true,
        'set_total_price': false,
      });
      expect(order.groupProductItems, isNull);
      expect(order.copyWith().groupProductItems, isNull);

      final draft = DraftItems.fromJson({
        'uuid': 'draft-line-1',
        'draft_id': 'draft-1',
        'created_at': DateTime.utc(2026).toIso8601String(),
        'product_name': 'Bread',
        'quantity': 2,
      });
      expect(draft.groupProductItems, isNull);
      expect(
        draft.toJson().containsKey('group_product_items'),
        false,
      );
    });

    test('order and draft lines keep the snapshot through JSON', () {
      final order = OrderItems.fromJson({
        'uuid': 'order-line-1',
        'order_id': 'order-1',
        'created_at': DateTime.utc(2026).toIso8601String(),
        'product_name': 'Food Basket',
        'product_uuid': 'basket',
        'staff_name': 'Staff',
        'staff_uuid': 'staff-1',
        'quantity': 2,
        'revenue': 10000,
        'custom_price_set': false,
        'is_product_managed': false,
        'set_total_price': false,
        'group_product_items':
            GroupProductItem.listToJson(snapshot),
      });
      expect(order.groupProductItems?.single.quantity, 2);
      expect(
        order.copyWith().groupProductItems?.single.isManaged,
        true,
      );

      final draft = DraftItems.fromJson({
        'uuid': 'draft-line-1',
        'draft_id': 'draft-1',
        'created_at': DateTime.utc(2026).toIso8601String(),
        'product_name': 'Food Basket',
        'quantity': 2,
        'group_product_items':
            GroupProductItem.listToJson(snapshot),
      });
      expect(
        (draft.toJson()['group_product_items'] as List).length,
        1,
      );
    });

    test('unreadable items are left out', () {
      expect(GroupProductItem.listFromJson(null), isNull);
      expect(GroupProductItem.listFromJson([]), isNull);
      expect(
        GroupProductItem.listFromJson([
          {'product_name': 'No uuid'},
          {'product_uuid': 'bread', 'quantity': 2},
        ])?.single.productUuid,
        'bread',
      );
    });
  });
}
