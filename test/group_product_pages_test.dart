import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/components/major/items_summary.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/created_products/created_product_func.dart';
import 'package:stockall/pages/products/add_group_product/add_group_product.dart';
import 'package:stockall/pages/products/add_group_product/components/group_product_item_picker.dart';
import 'package:stockall/pages/products/compnents/group_product_badge.dart';
import 'package:stockall/pages/products/compnents/product_tile_main.dart';
import 'package:stockall/pages/products/platforms/product_page_mobile.dart';
import 'package:stockall/pages/products/product_details/platforms/components/group_product_items_section.dart';
import 'package:stockall/pages/products/product_details/product_details_page.dart';
import 'package:stockall/pages/products/total_products/platforms/components/group_product_bulk_guard.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import 'hotel_screen_harness.dart';

// Creating and editing a Group Product, and where a group shows
// on the Items pages. "Food Basket" is 2 Bread + 1 Milk.
//
// The two tests that save run first and call the page's save on
// the real clock (tester.runAsync); the rest stop short of
// saving. See booking_cart_session_test.dart.

const desktop = Size(1400, 900);

ProductUnitsClass unit(
  String productUuid, {
  String name = 'Unit(s)',
  double conversion = 1,
  bool isPrimary = true,
  String suffix = 'unit',
}) => ProductUnitsClass(
  uuid: '$productUuid-$suffix',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  conversion: conversion,
  name: name,
  isPrimary: isPrimary,
  productUuid: productUuid,
);

ProductPricesClass price(String productUuid, double value) =>
    ProductPricesClass(
      uuid: '$productUuid-price',
      staffUuid: null,
      createdAt: DateTime.utc(2026),
      staffName: null,
      priceValue: value,
      name: 'Price',
      isPrimary: true,
      itemUuid: productUuid,
    );

TempProductClass product({
  required String uuid,
  required String name,
  required double? quantity,
  required double costPrice,
  required double sellingPrice,
  bool isManaged = true,
  int quantityType = 1,
  String? barcode,
  List<ProductUnitsClass>? units,
  List<GroupProductItem>? groupProductItems,
}) => TempProductClass(
  uuid: uuid,
  name: name,
  shopId: 1,
  unit: 'Unit(s)',
  isRefundable: false,
  costPrice: costPrice,
  sellingPrice: sellingPrice,
  quantity: quantity,
  lowQtty: 0,
  barcode: barcode,
  createdAt: DateTime.utc(2026),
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
  unitsList: units ?? [unit(uuid)],
  pricesList: [price(uuid, sellingPrice)],
  widthDimension: quantityType == 2 ? 2 : null,
  heightDimension: quantityType == 2 ? 3 : null,
  quantityType: quantityType,
  manageSalesWastage: false,
  isGroupProduct: groupProductItems == null ? null : true,
  groupProductItems: groupProductItems,
);

TempProductClass bread() => product(
  uuid: 'bread',
  name: 'Bread',
  quantity: 20,
  costPrice: 300,
  sellingPrice: 500,
  units: [
    unit('bread'),
    unit(
      'bread',
      name: 'Crate',
      conversion: 10,
      isPrimary: false,
      suffix: 'crate',
    ),
  ],
);

TempProductClass milk() => product(
  uuid: 'milk',
  name: 'Milk',
  quantity: 6,
  costPrice: 800,
  sellingPrice: 1000,
);

TempProductClass wrapping() => product(
  uuid: 'wrapping',
  name: 'Wrapping',
  quantity: null,
  costPrice: 50,
  sellingPrice: 100,
  isManaged: false,
);

TempProductClass banner() => product(
  uuid: 'banner',
  name: 'Banner Roll',
  quantity: 4,
  costPrice: 100,
  sellingPrice: 200,
  quantityType: 2,
);

GroupProductItem item(String productUuid, double quantity) =>
    GroupProductItem(
      productUuid: productUuid,
      productName: productUuid,
      quantity: quantity,
      unitUuid: '$productUuid-unit',
      unitName: 'Unit(s)',
      unitConversion: 1,
    );

TempProductClass basket() => product(
  uuid: 'basket',
  name: 'Food Basket',
  quantity: 0,
  costPrice: 1400,
  sellingPrice: 2000,
  isManaged: false,
  barcode: 'BASKET-1',
  groupProductItems: [item('bread', 2), item('milk', 1)],
)..groupProductUseSumPrice = true;

TempProductClass? lookupIn(
  List<TempProductClass> products,
  String uuid,
) => products.where((p) => p.uuid == uuid).firstOrNull;

TempProductClass? stored(String uuid) =>
    ProductsFunc().getSingleProduct(uuid: uuid);

// Runs [body] on the real clock (Hive), then lets anything it
// started without waiting finish.
Future<T?> real<T>(
  WidgetTester tester,
  Future<T> Function() body,
) async {
  final result = await tester.runAsync(body);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  return result;
}

// The page's own save, past its "are you sure?" dialog.
Future<void> savePage(WidgetTester tester) async {
  final dynamic state = tester.state(find.byType(AddGroupProduct));
  await tester.runAsync(() async {
    await state.saveConfirmed();
    // The page closes itself two seconds after saving.
    await Future<void>.delayed(const Duration(milliseconds: 2300));
  });
  await tester.pump();
}

Future<void> addFromPicker(
  WidgetTester tester,
  List<String> uuids,
) async {
  await tester.tap(find.text('Add Items').first);
  await settle(tester);
  for (final uuid in uuids) {
    await tester.tap(find.byKey(ValueKey('group-picker-$uuid')));
    await settle(tester);
  }
  await tester.tap(find.byIcon(Icons.check));
  await settle(tester);
}

Finder quantityField(String uuid) =>
    find.byKey(ValueKey('group-item-quantity-$uuid'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    UserProvider().currentUserMain!.access = [
      Authorizations().addProduct,
      Authorizations().updateProduct,
      Authorizations().deleteProduct,
      Authorizations().editSellingPrice,
      Authorizations().manageCostPrice,
      Authorizations().viewItemQuantity,
    ];
    await ProductsFunc().clearProducts();
    for (final entry in [
      bread(),
      milk(),
      wrapping(),
      banner(),
      basket(),
    ]) {
      await ProductsFunc().createProduct(entry);
    }
    await DataProvider().getProductsOffline(1);
    // An open (empty) sale, as the app always has: item tiles
    // read the current cart.
    await SalesProvider().deleteAllCarts();
    await CartFunc().createMainCart(
      TempMainCart(
        mainCartId: 'gp-pages-main',
        cartQueue: [
          TempCart(
            tempCartItems: null,
            comment: null,
            timeOfDay: null,
            hasPrintedDocket: false,
            subStaffName: null,
            customDate: null,
            departmentName: null,
            departmentUuid: null,
            staffId: 'staff-a',
            staffName: 'Ada',
            cartItems: [],
            cartItemTypeIndex: 1,
            id: 'aaaaaaaa-0000-0000-0000-000000000001',
            orderUuidEdit: null,
            receiptUuidEdit: null,
          ),
        ],
      ),
    );
    await SalesProvider().fetchMainCart();
  });
  tearDownAll(tearDownHotelHarness);

  group('saving from the page', () {
    testWidgets('a new group is stored and queued (desktop)', (
      tester,
    ) async {
      await pumpHotel(
        tester,
        const AddGroupProduct(),
        size: desktop,
      );
      expect(find.text('New Group'), findsOneWidget);
      expect(find.text('Create Group'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).first,
        'Breakfast Pack',
      );
      await addFromPicker(tester, ['bread', 'milk', 'wrapping']);
      await tester.enterText(quantityField('bread'), '2');
      await settle(tester);
      expect(tester.takeException(), isNull);

      await savePage(tester);

      final saved =
          DataProvider().productListMain
              .where((p) => p.name == 'Breakfast Pack')
              .single;
      final onDisk = stored(saved.uuid!)!;
      expect(onDisk.isGroupProduct, true);
      expect(onDisk.isManaged, false);
      expect(onDisk.quantity, 0);
      expect(onDisk.groupProductUseSumPrice, true);
      expect(onDisk.groupProductShowItems, false);
      expect(
        onDisk.groupProductItems!
            .map((i) => '${i.productUuid}:${i.quantity}')
            .toList(),
        ['bread:2.0', 'milk:1.0', 'wrapping:1.0'],
      );
      // Names come from the items, and nothing of a sale
      // snapshot is stored on the group.
      expect(onDisk.groupProductItems!.first.productName, 'Bread');
      expect(
        onDisk.groupProductItems!.every(
          (i) => i.costPrice == null && i.isManaged == null,
        ),
        true,
      );
      // 2 × 500 + 1000 + 100, and 2 × 300 + 800 + 50.
      expect(onDisk.getPrimaryPrice().priceValue, 2100);
      expect(onDisk.sellingPrice, 2100);
      expect(onDisk.costPrice, 1450);

      // Queued for upload with the group columns.
      final queued =
          CreatedProductFunc()
              .getProducts()
              .where((c) => c.product.uuid == saved.uuid)
              .single;
      final json = queued.product.toJson(isIncludeQuantity: true);
      expect(json['is_group_product'], true);
      expect(json['group_product_use_sum_price'], true);
      expect((json['group_product_items'] as List).length, 3);
      // An ordinary item still sends none of them.
      expect(
        bread()
            .toJson(isIncludeQuantity: true)
            .containsKey('is_group_product'),
        false,
      );

      // Out of the way of the tests below.
      await real(tester, () async {
        await ProductsFunc().deleteProduct(saved.uuid!);
        await DataProvider().getProductsOffline(1);
      });
    });

    testWidgets('editing keeps the group and what the form does not show '
        '(mobile)', (tester) async {
      await pumpHotel(tester, AddGroupProduct(product: basket()));
      expect(find.text('Edit Group'), findsOneWidget);
      expect(find.text('Update Group'), findsOneWidget);
      expect(quantityField('bread'), findsOneWidget);
      expect(quantityField('milk'), findsOneWidget);

      // Own price, and one milk more.
      await tester.tap(find.text('Price is the sum of its items'));
      await settle(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter the price of one group'),
        '2500',
      );
      await tester.enterText(quantityField('milk'), '2');
      await settle(tester);
      expect(tester.takeException(), isNull);

      await savePage(tester);

      final onDisk = stored('basket')!;
      expect(onDisk.name, 'Food Basket');
      expect(onDisk.barcode, 'BASKET-1');
      expect(onDisk.isGroupProduct, true);
      expect(onDisk.groupProductUseSumPrice, false);
      expect(onDisk.getPrimaryPrice().priceValue, 2500);
      expect(onDisk.getPrimaryPrice().uuid, 'basket-price');
      expect(
        onDisk.groupProductItems!
            .map((i) => '${i.productUuid}:${i.quantity}')
            .toList(),
        ['bread:2.0', 'milk:2.0'],
      );
      expect(onDisk.costPrice, 2200);

      // Back to how the other tests expect it.
      await real(tester, () async {
        await ProductsFunc().updateProduct(basket());
        await DataProvider().getProductsOffline(1);
      });
    });
  });

  group('the form', () {
    for (final size in [phone, desktop]) {
      final where = size == phone ? 'mobile' : 'desktop';

      testWidgets('starts empty and says what is missing ($where)', (
        tester,
      ) async {
        await pumpHotel(tester, const AddGroupProduct(), size: size);
        expect(find.textContaining('No items yet'), findsOneWidget);
        expect(find.text('Show items on receipt'), findsOneWidget);

        await tester.tap(find.text('Create Group'));
        await settle(tester);
        expect(find.text('Group Not Ready'), findsOneWidget);
        expect(find.text('Enter a name for the group.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('items are picked, counted and priced ($where)', (
        tester,
      ) async {
        await pumpHotel(tester, const AddGroupProduct(), size: size);
        await tester.enterText(
          find.byType(TextField).first,
          'Breakfast Pack',
        );
        await tester.tap(find.text('Add Items').first);
        await settle(tester);

        // Groups are not offered; a 2D item is, but cannot be
        // picked.
        expect(
          find.byKey(const ValueKey('group-picker-basket')),
          findsNothing,
        );
        expect(
          tester
              .widget<ListTile>(
                find.byKey(const ValueKey('group-picker-banner')),
              )
              .enabled,
          false,
        );
        await tester.tap(
          find.byKey(const ValueKey('group-picker-bread')),
        );
        await settle(tester);
        // Picked once only.
        expect(
          tester
              .widget<ListTile>(
                find.byKey(const ValueKey('group-picker-bread')),
              )
              .enabled,
          false,
        );
        await tester.tap(
          find.byKey(const ValueKey('group-picker-milk')),
        );
        await settle(tester);
        await tester.tap(find.byIcon(Icons.check));
        await settle(tester);

        expect(quantityField('bread'), findsOneWidget);
        expect(quantityField('milk'), findsOneWidget);
        await tester.enterText(quantityField('bread'), '2');
        await settle(tester);
        // Sum 2 × 500 + 1000, cost 2 × 300 + 800, profit 600.
        expect(find.textContaining('2,000'), findsNWidgets(2));
        expect(find.textContaining('1,400'), findsOneWidget);
        expect(find.textContaining('600'), findsOneWidget);

        // A quantity of nothing is caught before saving.
        await tester.enterText(quantityField('milk'), '');
        await settle(tester);
        await tester.tap(find.text('Create Group'));
        await settle(tester);
        expect(
          find.text('Enter how many Milk go in one group.'),
          findsOneWidget,
        );
        await tester.tap(find.text('Close').last);
        await settle(tester);

        await tester.enterText(quantityField('milk'), '1');
        await settle(tester);
        await tester.tap(find.text('Create Group'));
        await settle(tester);
        expect(find.text('Are you sure?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await settle(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('on the Items pages', () {
    testWidgets('the tile shows the badge and how many can be sold', (
      tester,
    ) async {
      await pumpHotel(
        tester,
        Scaffold(
          body: Builder(
            builder:
                (context) => Column(
                  children: [
                    ProductTileMain(
                      theme: ThemeProvider(),
                      product: basket(),
                      action: () {},
                    ),
                  ],
                ),
          ),
        ),
      );
      expect(find.byType(GroupProductBadge), findsOneWidget);
      // Bread allows 10 baskets, milk 6.
      expect(find.text('6 available'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the phone header keeps to Add Item at 360 wide', (
      tester,
    ) async {
      await pumpHotel(
        tester,
        Scaffold(
          body: ItemsSummary(
            searchController: TextEditingController(),
            mainTitle: 'Items Summary',
            hintText: 'Search Item Name',
            firsRow: true,
            secondRow: false,
            title1: 'In Stock',
            title2: 'Out of Stock',
            value1: 3,
            value2: 0,
            color1: Colors.green,
            color2: Colors.amber,
            isProduct: true,
          ),
        ),
      );
      expect(find.text('Add Item'), findsOneWidget);
      expect(find.text('Add Group'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the wide header has Add Group beside Add Item', (
      tester,
    ) async {
      await pumpHotel(
        tester,
        Scaffold(
          body: ItemsSummary(
            searchController: TextEditingController(),
            mainTitle: 'Items Summary',
            hintText: 'Search Item Name',
            firsRow: true,
            secondRow: false,
            title1: 'In Stock',
            title2: 'Out of Stock',
            value1: 3,
            value2: 0,
            color1: Colors.green,
            color2: Colors.amber,
            isProduct: true,
          ),
        ),
        size: desktop,
      );
      expect(find.text('Add Item'), findsOneWidget);
      expect(find.text('Add Group'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the header still fits with Store shown at 360 wide', (
      tester,
    ) async {
      final shop = ShopProvider().userShops.first;
      final access = UserProvider().currentUserMain!.access;
      shop.manageInventoryStorage = true;
      access.add(Authorizations().manageInventoryStorage);
      addTearDown(() {
        shop.manageInventoryStorage = false;
        access.remove(Authorizations().manageInventoryStorage);
      });
      await pumpHotel(
        tester,
        Scaffold(
          body: ItemsSummary(
            searchController: TextEditingController(),
            mainTitle: 'Items Summary',
            hintText: 'Search Item Name',
            firsRow: true,
            secondRow: false,
            title1: 'In Stock',
            title2: 'Out of Stock',
            value1: 3,
            value2: 0,
            color1: Colors.green,
            color2: Colors.amber,
            isProduct: true,
            refreshAction: () {},
          ),
        ),
      );
      expect(find.text('Add Item'), findsOneWidget);
      expect(find.text('Store'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final size in [phone, desktop]) {
      final where = size == phone ? 'mobile' : 'desktop';
      testWidgets('details list the items and hide stock actions ($where)', (
        tester,
      ) async {
        await pumpHotel(
          tester,
          const ProductDetailsPage(productUuid: 'basket'),
          size: size,
        );
        expect(find.text('ITEMS IN ONE GROUP'), findsOneWidget);
        expect(find.text('Bread'), findsOneWidget);
        expect(find.text('Milk'), findsOneWidget);
        expect(
          find.text('6 can be sold. Milk runs out first.'),
          findsOneWidget,
        );
        expect(find.text('QUANTITY SECTION'), findsNothing);
        expect(find.text('Manage this Item?'), findsNothing);
        expect(find.text('Transfer'), findsNothing);
        expect(find.text('Edit Price'), findsNothing);
        expect(find.text('Edit'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('deleting an item names the groups it is in', (
      tester,
    ) async {
      await pumpHotel(tester, const Scaffold());
      expect(
        groupProductDeleteWarning(bread()),
        ' Bread is part of the group: Food Basket. It cannot be sold until you edit it.',
      );
      expect(groupProductDeleteWarning(wrapping()), '');
    });

    testWidgets('bulk stock actions stop when a group is selected', (
      tester,
    ) async {
      late BuildContext context;
      await pumpHotel(
        tester,
        Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      final data = DataProvider();
      data.selectedProducts = [bread(), milk()];
      expect(
        groupProductsBlockBulkAction(
          context: context,
          action: 'Transfer',
        ),
        false,
      );
      data.selectedProducts = [bread(), basket()];
      expect(
        groupProductsBlockBulkAction(
          context: context,
          action: 'Transfer',
        ),
        true,
      );
      await settle(tester);
      expect(find.text('Groups Selected'), findsOneWidget);
      expect(find.textContaining('Unselect Food Basket'), findsOneWidget);
      data.selectedProducts = [];
    });
  });

  group('rules', () {
    final products = [bread(), milk(), wrapping(), banner(), basket()];
    TempProductClass? lookup(String uuid) => lookupIn(products, uuid);
    ProductPricesClass newPrice() => price('new', 0);

    test('what can go in a group', () {
      expect(canBeGroupProductItem(bread()), true);
      expect(canBeGroupProductItem(wrapping()), true);
      expect(canBeGroupProductItem(banner()), false);
      expect(canBeGroupProductItem(basket()), false);
    });

    test('the picker offers items, not groups, and searches by name', () {
      List<String> names(String search, {String? groupUuid}) =>
          groupProductPickerItems(
            products: products,
            groupUuid: groupUuid,
            search: search,
          ).map((p) => p.name).toList();
      expect(names(''), ['Banner Roll', 'Bread', 'Milk', 'Wrapping']);
      expect(names('  mIl '), ['Milk']);
      expect(names('', groupUuid: 'milk'), [
        'Banner Roll',
        'Bread',
        'Wrapping',
      ]);
    });

    test('a new entry starts at one of the primary unit', () {
      final entry = newGroupProductItem(bread());
      expect(entry.productUuid, 'bread');
      expect(entry.quantity, 1);
      expect(entry.unitUuid, 'bread-unit');
      expect(entry.unitConversion, 1);
      expect(entry.costPrice, isNull);
      expect(entry.isManaged, isNull);

      final crate = newGroupProductItem(
        bread(),
        unit: bread().unitsList!.last,
        quantity: 2,
      );
      expect(crate.unitName, 'Crate');
      expect(crate.unitConversion, 10);
      expect(crate.quantity, 2);
    });

    test('groups that contain an item', () {
      expect(
        groupProductsContaining(
          'milk',
          products,
        ).map((p) => p.name).toList(),
        ['Food Basket'],
      );
      expect(groupProductsContaining('wrapping', products), isEmpty);
      expect(groupProductsContaining(null, products), isEmpty);
    });

    test('what stops a save', () {
      String? problem({
        String name = 'Pack',
        List<GroupProductItem>? items,
        bool useSumPrice = true,
        double? customPrice,
      }) => groupProductSaveProblem(
        name: name,
        items: items ?? [item('bread', 1)],
        useSumPrice: useSumPrice,
        customPrice: customPrice,
        lookup: lookup,
      );
      expect(problem(), isNull);
      expect(problem(name: '  '), 'Enter a name for the group.');
      expect(problem(items: []), 'Add at least one item to the group.');
      expect(
        problem(items: [item('gone', 1)]),
        'gone was deleted. Remove it from the group.',
      );
      expect(
        problem(items: [item('banner', 1)]),
        'Banner Roll cannot be part of a group. Remove it from the group.',
      );
      expect(
        problem(items: [item('bread', 0)]),
        'Enter how many Bread go in one group.',
      );
      expect(
        problem(useSumPrice: false),
        'Enter a price for the group, or use the sum of its items.',
      );
      expect(problem(useSumPrice: false, customPrice: 900), isNull);
      // A sum group needs no price of its own.
      expect(problem(useSumPrice: true, customPrice: null), isNull);
    });

    test('a new group is unmanaged, with cost and price from its items', () {
      final group = groupProductToSave(
        existing: null,
        uuid: 'pack',
        shopId: 1,
        name: ' Pack ',
        items: [item('bread', 2), item('wrapping', 1)],
        useSumPrice: true,
        showItems: true,
        customPrice: null,
        lookup: lookup,
        newPrice: newPrice,
      );
      expect(group.uuid, 'pack');
      expect(group.name, 'Pack');
      expect(group.isGroupProduct, true);
      expect(group.isManaged, false);
      expect(group.quantity, 0);
      expect(group.quantityType, 1);
      expect(group.groupProductShowItems, true);
      expect(group.costPrice, 650);
      expect(group.sellingPrice, 1100);
      expect(group.pricesList!.single.priceValue, 1100);
      expect(group.pricesList!.single.isPrimary, true);
    });

    test('a custom price is stored as entered', () {
      final group = groupProductToSave(
        existing: null,
        uuid: 'pack',
        shopId: 1,
        name: 'Pack',
        items: [item('bread', 2)],
        useSumPrice: false,
        showItems: false,
        customPrice: 950,
        lookup: lookup,
        newPrice: newPrice,
      );
      expect(group.groupProductUseSumPrice, false);
      expect(group.sellingPrice, 950);
      expect(group.pricesList!.single.priceValue, 950);
      expect(group.costPrice, 600);
    });

    test('editing keeps the uuid, barcode and price entry', () {
      final group = groupProductToSave(
        existing: basket(),
        uuid: 'ignored',
        shopId: 1,
        name: 'Big Basket',
        items: [item('bread', 3)],
        useSumPrice: true,
        showItems: false,
        customPrice: null,
        lookup: lookup,
        newPrice: newPrice,
      );
      expect(group.uuid, 'basket');
      expect(group.barcode, 'BASKET-1');
      expect(group.name, 'Big Basket');
      expect(group.pricesList!.single.uuid, 'basket-price');
      expect(group.pricesList!.single.priceValue, 1500);
      expect(group.costPrice, 900);
      expect(group.groupProductItems!.single.quantity, 3);
    });
  });

  // Last: the Items page loads notifications when it opens.
  group('the phone Items page', () {
    testWidgets('has Add Group beside See All, and badges the group', (
      tester,
    ) async {
      await pumpHotel(tester, ProductPageMobile(theme: ThemeProvider()));
      expect(find.text('See All'), findsOneWidget);
      expect(find.text('Add Group'), findsOneWidget);
      expect(find.byType(GroupProductBadge), findsOneWidget);
      expect(find.text('6 available'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
