import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';

import 'documents/document_fixtures.dart';

// A Group Product on documents: one line, and, when the group is
// set to "Show items on receipt", what one group contains written
// under it. "Food Basket" is 2 Bread + 1 Carton Milk + 1 Wrapping.

const basketUuid = 'product-Food Basket';

GroupProductItem item(
  String name,
  double quantity, {
  String? unitName,
}) => GroupProductItem(
  productUuid: name.toLowerCase(),
  productName: name,
  quantity: quantity,
  unitUuid: '${name.toLowerCase()}-unit',
  unitName: unitName ?? 'Unit(s)',
  unitConversion: 1,
  costPrice: 100,
  isManaged: true,
);

List<GroupProductItem> basketItems() => [
  item('Bread', 2),
  item('Milk', 1, unitName: 'Carton'),
  item('Wrapping', 1),
];

const oneBasket = 'Contains: 2 Bread, 1 Carton Milk, 1 Wrapping';
const eachBasket = 'Each contains: 2 Bread, 1 Carton Milk, 1 Wrapping';

TempProductSaleRecord basketSold(double quantity) => saleLine(
  name: 'Food Basket',
  quantity: quantity,
  originalCost: 5000 * quantity,
)..groupProductItems = basketItems();

OrderItems basketOrdered(double quantity, {double? remaining}) => orderLine(
  name: 'Food Basket',
  quantity: quantity,
  remaining: remaining,
  originalCostPerBase: 5000,
  units: const [],
  unitUuid: '',
)..groupProductItems = basketItems();

final _shop = docShopFrom(shopOf(), reference: '00007');

SalesDocument receipt({Set<String> listing = const {}, double quantity = 2}) =>
    receiptDocument(
      receipt: receiptOf(cash: 5000 * quantity, originalCost: 5000 * quantity),
      records: [basketSold(quantity), sodaCrates()],
      staffName: 'Ada',
      shop: _shop,
      fmt: naira,
      groupProductsListingItems: listing,
    );

SalesDocument invoice({Set<String> listing = const {}}) => invoiceDocument(
  invoice: invoiceOf(total: 10000, originalCost: 10000),
  records: [basketSold(2)],
  receipts: const [],
  shop: _shop,
  fmt: naira,
  groupProductsListingItems: listing,
);

SalesDocument order({Set<String> listing = const {}}) => orderDocument(
  order: orderOf(
    items: [basketOrdered(3, remaining: 2)],
    total: 15000,
    originalCost: 15000,
  ),
  receipts: const [],
  shop: _shop,
  fmt: naira,
  groupProductsListingItems: listing,
);

DocLine basketLine(SalesDocument doc) =>
    doc.lines.firstWhere((line) => line.name == 'Food Basket');

// The notes printed under the basket's row on the A4 page.
List<String> a4Notes(SalesDocument doc) {
  final table =
      salesDocumentLayout(
        doc,
        naira,
      ).sections.whereType<DocTableSection>().first;
  return table.rows
      .firstWhere((row) => row.cells.contains('Food Basket'))
      .notes;
}

List<String> rollLines(SalesDocument doc, PosPaper paper) =>
    buildRollEscPos(
      doc,
      naira,
      paper: paper,
      cut: false,
    ).preview.split('\n').map((line) => line.trim()).toList();

TempProductClass basketGroup({required bool showItems}) => TempProductClass(
  uuid: basketUuid,
  name: 'Food Basket',
  shopId: 1,
  unit: 'Unit(s)',
  isRefundable: false,
  costPrice: 0,
  sellingPrice: 5000,
  quantity: 0,
  lowQtty: 0,
  createdAt: DateTime.utc(2026),
  setCustomPrice: false,
  departmentName: null,
  departmentUuid: null,
  isManaged: false,
  groupUnit: null,
  qttyPerGroup: null,
  wholeSalePrice: null,
  storageUuid: null,
  categories: [],
  useGroupUnit: false,
  unitsList: [],
  pricesList: [],
  widthDimension: null,
  heightDimension: null,
  manageSalesWastage: false,
  isGroupProduct: true,
  groupProductItems: basketItems(),
  groupProductShowItems: showItems,
);

void main() {
  group('what is written under a group line', () {
    test('says what one group contains', () {
      expect(groupProductDocumentNote(basketItems(), quantity: 1), oneBasket);
      // More than one: each of them contains this.
      expect(groupProductDocumentNote(basketItems(), quantity: 2), eachBasket);
      // Not a group line.
      expect(groupProductDocumentNote(null, quantity: 2), '');
      expect(groupProductDocumentNote([], quantity: 2), '');
    });

    test('follows the group\'s "Show items on receipt" setting', () {
      TempProductClass? shown(String uuid) =>
          uuid == basketUuid ? basketGroup(showItems: true) : null;
      TempProductClass? hidden(String uuid) =>
          uuid == basketUuid ? basketGroup(showItems: false) : null;
      expect(groupProductListsItems(basketUuid, lookup: shown), true);
      expect(groupProductListsItems(basketUuid, lookup: hidden), false);
      // The group has been deleted since the sale.
      expect(groupProductListsItems('gone', lookup: shown), false);
      expect(groupProductListsItems(null, lookup: shown), false);
      // An ordinary item never lists anything.
      expect(
        groupProductListsItems(
          basketUuid,
          lookup:
              (uuid) =>
                  basketGroup(showItems: true)
                    ..isGroupProduct = false,
        ),
        false,
      );
    });
  });

  group('receipt, invoice and order lines', () {
    test('a group is one line at its own price', () {
      for (final doc in [receipt(), invoice()]) {
        final line = basketLine(doc);
        expect(line.quantity, 2);
        expect(line.amount, 10000);
        expect(line.unitPrice, 5000);
        // Its items are not lines of their own.
        expect(doc.lines.map((line) => line.name), isNot(contains('Bread')));
      }
      final ordered = basketLine(order());
      expect(ordered.quantity, 3);
      expect(ordered.amount, 15000);
      expect(ordered.delivered, 1);
      expect(ordered.outstanding, 2);
    });

    test('its items are left out unless the group shows them', () {
      for (final doc in [receipt(), invoice(), order()]) {
        expect(basketLine(doc).notes, isEmpty);
      }
      // Another group is set to show its items: not this one.
      expect(basketLine(receipt(listing: {'other'})).notes, isEmpty);
    });

    test('a group that shows its items says what each contains', () {
      const listing = {basketUuid};
      expect(basketLine(receipt(listing: listing)).notes, [eachBasket]);
      expect(basketLine(invoice(listing: listing)).notes, [eachBasket]);
      expect(basketLine(order(listing: listing)).notes, [eachBasket]);
      // One basket.
      expect(basketLine(receipt(listing: listing, quantity: 1)).notes, [
        oneBasket,
      ]);
      // Ordinary lines are unchanged.
      final soda = receipt(
        listing: listing,
      ).lines.firstWhere((line) => line.name == 'Soda');
      expect(
        soda.notes,
        receipt().lines.firstWhere((line) => line.name == 'Soda').notes,
      );
    });

    test('an order delivery receipt lists them too', () {
      final delivery = receiptDocument(
        receipt: receiptOf(
          cash: 5000,
          originalCost: 15000,
          orderUuid: orderUuid,
          balance: 10000,
          salesTypeIndex: 3,
        ),
        records: [basketSold(1)],
        staffName: 'Ada',
        shop: _shop,
        fmt: naira,
        groupProductsListingItems: const {basketUuid},
      );
      expect(basketLine(delivery).notes, [oneBasket]);
    });

    test('the download buttons pass on which groups show their items', () {
      final assets = const DocShopAssets(
        groupProductsListingItems: {basketUuid},
      );
      final shop = shopOf();
      expect(
        basketLine(
          receiptDownloadDocument(
            receipt: receiptOf(cash: 10000, originalCost: 10000),
            records: [basketSold(2)],
            staffName: 'Ada',
            shop: shop,
            assets: assets,
          ),
        ).notes,
        [eachBasket],
      );
      expect(
        basketLine(
          invoiceDownloadDocument(
            invoice: invoiceOf(total: 10000, originalCost: 10000),
            records: [basketSold(2)],
            receipts: const [],
            staffName: 'Ada',
            shop: shop,
            assets: assets,
          ),
        ).notes,
        [eachBasket],
      );
      expect(
        basketLine(
          orderDownloadDocument(
            order: orderOf(
              items: [basketOrdered(3, remaining: 3)],
              total: 15000,
              originalCost: 15000,
            ),
            receipts: const [],
            shop: shop,
            assets: assets,
          ),
        ).notes,
        [eachBasket],
      );
      // With nothing set, as before.
      expect(const DocShopAssets().groupProductsListingItems, isEmpty);
    });
  });

  group('on the page and the roll', () {
    test('the A4 row carries the note under the group\'s name', () {
      const listing = {basketUuid};
      expect(a4Notes(receipt(listing: listing)), [eachBasket]);
      expect(a4Notes(invoice(listing: listing)), [eachBasket]);
      expect(a4Notes(order(listing: listing)), [eachBasket]);
      expect(a4Notes(receipt()), isEmpty);
    });

    for (final paper in PosPaper.values) {
      test('the ${paper.label} roll prints it under the line', () {
        const listing = {basketUuid};
        for (final doc in [
          receipt(listing: listing),
          invoice(listing: listing),
          order(listing: listing),
        ]) {
          final text = rollLines(doc, paper).join(' ');
          expect(text, contains('Food Basket'));
          // It may wrap on narrow paper: every word is there, in
          // order, after the group's name.
          final after = text.substring(text.indexOf('Food Basket'));
          expect(
            after.replaceAll(RegExp(r'\s+'), ' '),
            contains(eachBasket),
          );
        }
        for (final doc in [receipt(), invoice(), order()]) {
          expect(
            rollLines(doc, paper).join(' '),
            isNot(contains('contains')),
          );
        }
      });
    }
  });

  group('item history', () {
    test('says when an item left stock inside a group', () {
      expect(
        groupProductHistoryNote(['Food Basket']),
        ' (as part of Food Basket)',
      );
      // Sold on its own.
      expect(groupProductHistoryNote([null]), '');
      expect(groupProductHistoryNote([]), '');
      // Sold on its own and inside a basket in the same sale.
      expect(
        groupProductHistoryNote([null, 'Food Basket']),
        ' (some as part of Food Basket)',
      );
      // Inside two different groups.
      expect(
        groupProductHistoryNote(['Food Basket', 'Gift Box', 'Food Basket']),
        ' (as part of Food Basket, Gift Box)',
      );
    });

    test('is added to the entry\'s text, or leaves it alone', () {
      expect(
        groupProductHistoryDesc('4 Unit(s) of This Item was Sold', [
          'Food Basket',
        ]),
        '4 Unit(s) of This Item was Sold (as part of Food Basket)',
      );
      expect(groupProductHistoryDesc('Sold', [null]), 'Sold');
      expect(groupProductHistoryDesc(null, [null]), isNull);
    });

    test('each item line of a group carries the group\'s name', () {
      TempProductClass? lookup(String uuid) => switch (uuid) {
        basketUuid => basketGroup(showItems: false),
        'bread' || 'milk' || 'wrapping' =>
          basketGroup(showItems: false)
            ..uuid = uuid
            ..name = uuid
            ..isGroupProduct = false
            ..groupProductItems = null
            ..isManaged = true
            ..quantity = 50
            ..unitsList = [
              unit('$uuid-unit', 'Unit(s)', primary: true, productUuid: uuid),
            ],
        _ => null,
      };
      final line = TempCartItem.forProduct(
        basketGroup(showItems: false),
        quantity: 2,
      )..groupProductItems = basketItems();
      final expanded = expandGroupLines([line], lookup: lookup);
      expect(expanded.first.groupProductName, isNull);
      expect(expanded.skip(1).map((line) => line.groupProductName), [
        'Food Basket',
        'Food Basket',
        'Food Basket',
      ]);

      final records = expandGroupSaleRecords([basketSold(2), sodaCrates()]);
      expect(records.map((record) => record.groupProductName), [
        null,
        'Food Basket',
        'Food Basket',
        'Food Basket',
        null,
      ]);

      final ordered = expandGroupOrderItems([basketOrdered(3)]);
      expect(ordered.map((item) => item.groupProductName), [
        null,
        'Food Basket',
        'Food Basket',
        'Food Basket',
      ]);
    });
  });
}
