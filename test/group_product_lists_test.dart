import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/bulk_upload/bulk_product_validator.dart';
import 'package:stockall/bulk_upload/spreadsheet_reader.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/components/major/items_summary.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/pages/products/bulk_upload/bulk_upload_products_page.dart';
import 'package:stockall/pages/products/compnents/product_tile_cart_search.dart';
import 'package:stockall/pages/products/compnents/product_tile_main.dart';
import 'package:stockall/pages/products/platforms/product_page_desktop.dart';
import 'package:stockall/pages/products/platforms/product_page_mobile.dart';
import 'package:stockall/pages/products/product_details/platforms/components/price_section_widget.dart';
import 'package:stockall/pages/products/product_details/product_details_page.dart';
import 'package:stockall/pages/products/total_products/platforms/components/group_product_bulk_guard.dart';
import 'package:stockall/pages/products/total_products/platforms/total_products_desktop.dart';
import 'package:stockall/pages/products/total_products/platforms/total_products_mobile.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/departments_dashboard_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/shop_dashboard_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import 'hotel_screen_harness.dart';

// Where a Group Product must not be taken for stock, or for an
// ordinary item: the price on the sales picker tile, bulk upload
// name matching, the stock counts and totals, and bulk Delete.
// "Food Basket" is 2 Bread + 1 Milk.
//
// The picker test runs first and stores items on the real clock
// (tester.runAsync); the rest only read. The Items pages come
// last: they load notifications when they open.

const desktop = Size(1400, 900);

final sales = SalesProvider();
final data = DataProvider();

ProductUnitsClass unit(String productUuid) => ProductUnitsClass(
  uuid: '$productUuid-unit',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  conversion: 1,
  name: 'Unit(s)',
  isPrimary: true,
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
  unitsList: [unit(uuid)],
  pricesList: [price(uuid, sellingPrice)],
  widthDimension: null,
  heightDimension: null,
  manageSalesWastage: false,
  isGroupProduct: groupProductItems == null ? null : true,
  groupProductItems: groupProductItems,
);

TempProductClass bread({double sellingPrice = 500}) => product(
  uuid: 'bread',
  name: 'Bread',
  quantity: 20,
  costPrice: 300,
  sellingPrice: sellingPrice,
);

TempProductClass milk({double quantity = 6}) => product(
  uuid: 'milk',
  name: 'Milk',
  quantity: quantity,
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

GroupProductItem item(String productUuid, double quantity) =>
    GroupProductItem(
      productUuid: productUuid,
      productName: productUuid,
      quantity: quantity,
      unitUuid: '$productUuid-unit',
      unitName: 'Unit(s)',
      unitConversion: 1,
    );

// [useSumPrice]: priced at the sum of its items. It is stored
// with an old price (1), so a tile showing 1 shows what was
// saved, not today's sum.
TempProductClass basket({
  bool useSumPrice = true,
  double sellingPrice = 1,
  String uuid = 'basket',
  String name = 'Food Basket',
  List<GroupProductItem>? items,
}) => product(
  uuid: uuid,
  name: name,
  quantity: 0,
  costPrice: 0,
  sellingPrice: sellingPrice,
  isManaged: false,
  groupProductItems: items ?? [item('bread', 2), item('milk', 1)],
)..groupProductUseSumPrice = useSumPrice;

Future<void> seed(List<TempProductClass> products) async {
  await ProductsFunc().clearProducts();
  for (final entry in products) {
    await ProductsFunc().createProduct(entry);
  }
  await data.getProductsOffline(1);
}

// Runs [body] on the real clock (Hive), then lets anything it
// started without waiting finish.
Future<T?> real<T>(WidgetTester tester, Future<T> Function() body) async {
  final result = await tester.runAsync(body);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pump();
  return result;
}

Future<void> pumpPickerTile(
  WidgetTester tester,
  TempProductClass product,
) => pumpHotel(
  tester,
  Scaffold(
    body: ProductTileCartSearch(
      theme: ThemeProvider(),
      product: product,
      action: () {},
    ),
  ),
);

Future<void> pumpItemsTile(
  WidgetTester tester,
  TempProductClass product,
) => pumpHotel(
  tester,
  Scaffold(
    body: Column(
      children: [
        ProductTileMain(
          theme: ThemeProvider(),
          product: product,
          action: () {},
        ),
      ],
    ),
  ),
);

// The texts inside the Food Basket tile on an Items page.
Finder inBasketTile(Finder matching) => find.descendant(
  of: find.widgetWithText(ProductTileMain, 'Food Basket'),
  matching: matching,
);

BulkValidationResult validateCsv(String text, {required Set<String> names}) =>
    BulkProductValidator.validate(
      table: SpreadsheetReader.read(
        bytes: Uint8List.fromList(utf8.encode(text)),
        fileName: 'p.csv',
      ),
      existingNames: names,
      existingBarcodes: const {},
    );

// The names on the item tiles now on screen.
Set<String> tileNames(WidgetTester tester) =>
    tester
        .widgetList<ProductTileMain>(find.byType(ProductTileMain))
        .map((tile) => tile.product.name)
        .toSet();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    UserProvider().currentUserMain!.access = [
      Authorizations().makeSale,
      Authorizations().addProduct,
      Authorizations().updateProduct,
      Authorizations().deleteProduct,
      Authorizations().viewItemQuantity,
      Authorizations().editSellingPrice,
    ];
    await seed([bread(), milk(), wrapping(), basket()]);
    // An open (empty) sale, as the app always has: item tiles
    // read the current cart.
    await sales.deleteAllCarts();
    await CartFunc().createMainCart(
      TempMainCart(
        mainCartId: 'gp-lists-main',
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
    await sales.fetchMainCart();
  });
  tearDownAll(tearDownHotelHarness);

  group('the price on the sales picker tile', () {
    testWidgets('is today\'s sum for a sum-priced group, as in the sale '
        'dialog and the cart', (tester) async {
      // 2 × 500 + 1,000; the stored price (1) is not shown.
      await pumpPickerTile(tester, basket());
      expect(find.textContaining('2,000'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Bread goes up to 600: the tile follows, without the group
      // being saved again.
      await real(
        tester,
        () => seed([
          bread(sellingPrice: 600),
          milk(),
          wrapping(),
          basket(),
        ]),
      );
      await pumpPickerTile(tester, basket());
      expect(find.textContaining('2,200'), findsOneWidget);
      expect(find.textContaining('2,000'), findsNothing);
      // The same price the sale dialog and the cart line use.
      final line = TempCartItem.forProduct(basket(), quantity: 1);
      sales.prepareGroupProductLine(line);
      expect(line.totalCost(), 2200);
      final context = tester.element(find.byType(ProductTileCartSearch));
      expect(
        find.text(line.item.getItemTilePriceNoDiscount(context: context)),
        findsOneWidget,
      );

      // With a discount on the group: 10% off today's sum, and
      // today's sum struck through.
      await pumpPickerTile(tester, basket()..discount = 10);
      expect(find.textContaining('1,980'), findsOneWidget);
      expect(find.textContaining('2,200'), findsOneWidget);

      // A group with its own price shows that price.
      await pumpPickerTile(
        tester,
        basket(useSumPrice: false, sellingPrice: 1500),
      );
      expect(find.textContaining('1,500'), findsOneWidget);
      expect(find.textContaining('2,200'), findsNothing);

      // An ordinary item is unchanged.
      await pumpPickerTile(tester, bread(sellingPrice: 600));
      expect(find.textContaining('600'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // What the tests below read: Bread 20, Milk out of stock,
      // Wrapping not managed, and the basket.
      await real(
        tester,
        () => seed([bread(), milk(quantity: 0), wrapping(), basket()]),
      );
    });
  });

  // Bread is 500 again here: one basket is 2 × 500 + 1,000.
  group('the price on the Items tile', () {
    testWidgets('is today\'s sum for a sum-priced group, as on the picker '
        'tile', (tester) async {
      // The stored price (1) is not shown.
      await pumpItemsTile(tester, basket());
      expect(find.textContaining('2,000'), findsOneWidget);
      final context = tester.element(find.byType(ProductTileMain));
      final line = TempCartItem.forProduct(basket(), quantity: 1);
      sales.prepareGroupProductLine(line);
      expect(line.totalCost(), 2000);
      expect(
        find.text(line.item.getItemTilePriceNoDiscount(context: context)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // With a discount on the group: 10% off today's sum, and
      // today's sum struck through, as the picker tile shows it.
      final discounted = basket()..discount = 10;
      await pumpItemsTile(tester, discounted);
      expect(find.textContaining('1,800'), findsOneWidget);
      expect(find.textContaining('2,000'), findsOneWidget);
      final itemsTileTexts =
          tester
              .widgetList<Text>(find.byType(Text))
              .map((text) => text.data)
              .toSet();
      await pumpPickerTile(tester, discounted);
      for (final shown in ['1,800', '2,000']) {
        final onPicker =
            tester
                .widgetList<Text>(find.textContaining(shown))
                .single
                .data;
        expect(itemsTileTexts, contains(onPicker));
      }

      // A group with its own price shows that price.
      await pumpItemsTile(
        tester,
        basket(useSumPrice: false, sellingPrice: 1500),
      );
      expect(find.textContaining('1,500'), findsOneWidget);
      expect(find.textContaining('2,000'), findsNothing);

      // An ordinary item is unchanged.
      await pumpItemsTile(tester, bread());
      expect(find.textContaining('500'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('bulk upload', () {
    test('never matches a group by name', () {
      final names = bulkUploadExistingNames([bread(), milk(), basket()]);
      expect(names, {'Bread', 'Milk'});

      const header =
          'name,quantity,cost_price,selling_price,barcode,expiry_date,low_qtty';
      final result = validateCsv(
        '$header\nFood Basket,1,,,,,\nBread,1,,,,,\n',
        names: names,
      );
      expect(result.hasErrors, isFalse);
      // A new item may share a group's name.
      expect(result.rows[0].hasWarnings, isFalse);
      expect(result.rows[1].warnings, [
        'A product with this name already exists.',
      ]);
    });
  });

  group('stock totals', () {
    test('the shop and department dashboards count no stock or value for a '
        'group', () {
      final items = [bread(), milk(), wrapping()];
      final shop = ShopDashboardProvider();
      final departments = DepartmentsDashboardProvider();
      final shopBefore = shop.allItems;
      final departmentsBefore = departments.allItems;
      addTearDown(() {
        shop.allItems = shopBefore;
        departments.allItems = departmentsBefore;
      });

      shop.allItems = items;
      departments.allItems = items;
      // 20 Bread + 6 Milk; 20 × 500 + 6 × 1,000.
      expect(shop.returnAllItems(), 26);
      expect(shop.returnAllItemsValeu(), 16000);
      expect(departments.returnAllItems(), 26);
      expect(departments.returnAllItemsValeu(), 16000);

      // With a group, priced or not: the same totals.
      for (final group in [
        basket(),
        basket(useSumPrice: false, sellingPrice: 5000),
      ]) {
        shop.allItems = [...items, group];
        departments.allItems = [...items, group];
        expect(shop.returnAllItems(), 26);
        expect(shop.returnAllItemsValeu(), 16000);
        expect(departments.returnAllItems(), 26);
        expect(departments.returnAllItemsValeu(), 16000);
      }
    });
  });

  group('bulk Delete', () {
    testWidgets('warns like a single delete, for each selected item in a '
        'group', (tester) async {
      await pumpHotel(tester, const Scaffold());
      addTearDown(() => data.selectedProducts = []);

      data.selectedProducts = [bread(), milk(quantity: 0), wrapping()];
      expect(
        groupProductBulkDeleteWarning(),
        ' Bread is part of the group: Food Basket. It cannot be sold until you edit it.'
        ' Milk is part of the group: Food Basket. It cannot be sold until you edit it.',
      );

      // Nothing selected is in a group.
      data.selectedProducts = [wrapping()];
      expect(groupProductBulkDeleteWarning(), '');

      // The group is deleted with its items: nothing is left to
      // stop selling.
      data.selectedProducts = [bread(), basket()];
      expect(groupProductBulkDeleteWarning(), '');
    });

    testWidgets('names 5 items, then counts the rest', (tester) async {
      await pumpHotel(tester, const Scaffold());
      final before = data.productListMain;
      addTearDown(() {
        data.productListMain = before;
        data.selectedProducts = [];
      });
      final items = [
        for (var i = 1; i <= 7; i++)
          product(
            uuid: 'item-$i',
            name: 'Item $i',
            quantity: 5,
            costPrice: 10,
            sellingPrice: 20,
          ),
      ];
      data.productListMain = [
        ...items,
        basket(
          uuid: 'box',
          name: 'Gift Box',
          items: [for (final entry in items) item(entry.uuid!, 1)],
        ),
      ];

      data.selectedProducts = items;
      final warning = groupProductBulkDeleteWarning();
      expect(warning, startsWith(' Item 1 is part of the group: Gift Box.'));
      expect(warning, contains('Item 5 is part of the group: Gift Box.'));
      expect(warning, isNot(contains('Item 6')));
      expect(
        warning,
        endsWith(' 2 more selected items are also part of groups.'),
      );

      data.selectedProducts = items.take(6).toList();
      expect(
        groupProductBulkDeleteWarning(),
        endsWith(' 1 more selected item is also part of groups.'),
      );
    });
  });

  group('the All Items page', () {
    for (final size in [phone, desktop]) {
      final where = size == phone ? 'mobile' : 'desktop';
      Widget page() =>
          size == phone
              ? TotalProductsMobile(theme: ThemeProvider())
              : TotalProductsDesktop(theme: ThemeProvider());

      testWidgets('keeps the group out of the stock filters ($where)', (
        tester,
      ) async {
        await pumpHotel(tester, page(), size: size);
        expect(tileNames(tester), {
          'Bread',
          'Milk',
          'Wrapping',
          'Food Basket',
        });
        // The basket's tile shows today's sum, not the stored 1.
        expect(inBasketTile(find.textContaining('2,000')), findsOneWidget);
        expect(tester.takeException(), isNull);

        Future<Set<String>> filter(String title) async {
          final button = find.text(title).first;
          await tester.ensureVisible(button);
          await settle(tester);
          await tester.tap(button);
          await settle(tester);
          return tileNames(tester);
        }

        expect(await filter('Out of Stock'), {'Milk'});
        expect(await filter('Low Stock'), isEmpty);
        // (Wrapping, not managed, is In Stock on mobile only.)
        final inStock = await filter('In Stock');
        expect(inStock, contains('Bread'));
        expect(inStock, isNot(contains('Food Basket')));
        expect(inStock, isNot(contains('Milk')));
        expect(await filter('UnManaged'), {'Wrapping'});
        expect(await filter('Groups'), {'Food Basket'});
        expect(tester.takeException(), isNull);
      });

      testWidgets('Delete names the groups the selected items are in '
          '($where)', (tester) async {
        data.isSelectProducts = true;
        data.selectedProducts = [bread()];
        addTearDown(() {
          data.isSelectProducts = false;
          data.selectedProducts = [];
        });
        await pumpHotel(tester, page(), size: size);

        final delete = find.text('Delete').first;
        await tester.ensureVisible(delete);
        await settle(tester);
        await tester.tap(delete);
        await settle(tester);
        expect(find.text('Delete Selected Items'), findsOneWidget);
        expect(
          find.textContaining(
            'Are you sure you want to proceed? Bread is part of the group: Food Basket. It cannot be sold until you edit it.',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Cancel').last);
        await settle(tester);
        expect(find.text('Delete Selected Items'), findsNothing);
        // The page's timer that hides its floating buttons.
        await tester.pump(const Duration(seconds: 6));
      });
    }
  });

  group('the details page', () {
    for (final size in [phone, desktop]) {
      final where = size == phone ? 'mobile' : 'desktop';
      testWidgets('shows today\'s sum for a sum-priced group ($where)', (
        tester,
      ) async {
        await pumpHotel(
          tester,
          const ProductDetailsPage(productUuid: 'basket'),
          size: size,
        );
        // The price box: 2 × 500 + 1,000, not the stored 1.
        expect(
          find.descendant(
            of: find.byType(PriceWidgetProductDetails),
            matching: find.textContaining('2,000'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  // Last: the Items page loads notifications when it opens.
  group('the Items page', () {
    testWidgets('counts no group in its stock figures (mobile)', (
      tester,
    ) async {
      await pumpHotel(tester, ProductPageMobile(theme: ThemeProvider()));
      final summary = tester.widget<ItemsSummary>(find.byType(ItemsSummary));
      expect(summary.title0, 'Total Stock');
      // Bread, Milk and Wrapping; not the basket.
      expect(summary.value0, 3);
      expect(summary.title1, 'In Stock');
      expect(summary.value1, 1);
      expect(summary.title2, 'Out of Stock');
      expect(summary.value2, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('counts no group in its stock figures (desktop)', (
      tester,
    ) async {
      await pumpHotel(
        tester,
        ProductPageDesktop(theme: ThemeProvider()),
        size: desktop,
      );
      final summary = tester.widget<ItemsSummary>(find.byType(ItemsSummary));
      expect(summary.title0, 'Total Stock');
      expect(summary.value0, 3);
      expect(summary.title00, 'Unmanaged');
      // Wrapping; not the basket.
      expect(summary.value00, 1);
      expect(summary.title1, 'In Stock');
      expect(summary.value1, 1);
      expect(summary.title2, 'Out of Stock');
      expect(summary.value2, 1);
      expect(tester.takeException(), isNull);
    });
  });
}
