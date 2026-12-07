import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/pages/products/compnents/group_product_badge.dart';
import 'package:stockall/pages/products/compnents/product_tile_cart_search.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/right_bar_section.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import 'hotel_screen_harness.dart';

// Selling a Group Product from the Sales page: the item picker,
// the sale dialog, the cart line and a barcode scan. "Food
// Basket" is 2 Bread + 1 Milk, priced at the sum of its items.
//
// Tests that write (carts, stock) come first and do it on the
// real clock (tester.runAsync). See booking_cart_session_test.dart.

const desktop = Size(1400, 900);

final sales = SalesProvider();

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

TempProductClass bread({double quantity = 20}) => product(
  uuid: 'bread',
  name: 'Bread',
  quantity: quantity,
  costPrice: 300,
  sellingPrice: 500,
);

TempProductClass milk({double quantity = 6}) => product(
  uuid: 'milk',
  name: 'Milk',
  quantity: quantity,
  costPrice: 800,
  sellingPrice: 1000,
);

GroupProductItem item(
  String productUuid,
  double quantity, {
  String? name,
  String unitName = 'Unit(s)',
}) => GroupProductItem(
  productUuid: productUuid,
  productName: name ?? productUuid,
  quantity: quantity,
  unitUuid: '$productUuid-unit',
  unitName: unitName,
  unitConversion: 1,
);

// Stored with an old price (1), so anything showing 2,000 is
// showing today's sum.
TempProductClass basket() => product(
  uuid: 'basket',
  name: 'Food Basket',
  quantity: 0,
  costPrice: 0,
  sellingPrice: 1,
  isManaged: false,
  groupProductItems: [item('bread', 2), item('milk', 1)],
)..groupProductUseSumPrice = true;

TempCartItem lineOf(
  TempProductClass item,
  double quantity, {
  String uuid = 'line-1',
}) => TempCartItem.forProduct(item, quantity: quantity)..uuid = uuid;

TempCart cart({List<TempCartItem>? items, int type = 1}) => TempCart(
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
  cartItems: items ?? [],
  cartItemTypeIndex: type,
  id: 'aaaaaaaa-0000-0000-0000-000000000001',
  orderUuidEdit: null,
  receiptUuidEdit: null,
);

Future<void> storeCart(TempCart value) async {
  await sales.deleteAllCarts();
  await CartFunc().createMainCart(
    TempMainCart(mainCartId: 'gp-ui-main', cartQueue: [value]),
  );
  await sales.fetchMainCart();
}

Future<void> seed(List<TempProductClass> products) async {
  await ProductsFunc().clearProducts();
  for (final entry in products) {
    await ProductsFunc().createProduct(entry);
  }
  await DataProvider().getProductsOffline(1);
}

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

// A page whose button taps [product] in the item picker.
Widget pickerHost(TempProductClass product) {
  final quantityController = TextEditingController(text: '1');
  final priceController = TextEditingController();
  final searchController = TextEditingController();
  final qttyNode = FocusNode();
  final priceNode = FocusNode();
  return dialogHost((context) async {
    addItemToCartFromCartItemList(
      useTempCart: false,
      product: product.copyWith(),
      context: context,
      qttyNode: qttyNode,
      priceNode: priceNode,
      quantityController: quantityController,
      searchController: searchController,
      closeAction: () {},
      priceController: priceController,
    );
  });
}

Future<BuildContext> pumpContext(WidgetTester tester) async {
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
  return context;
}

List<TempCartItem> cartLines() =>
    sales.currentCart().getCartItems().toList();

bool canAdd(TempCartItem line) => sales.canAddProductToCart(
  isEdit: false,
  newCartItem: line,
  quantityToAdd: line.quantity,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('screen_retriever'),
          (call) async => {'displays': <Object>[]},
        );
    UserProvider().currentUserMain!.access = [
      Authorizations().makeSale,
      Authorizations().viewItemQuantity,
      Authorizations().editSellingPrice,
    ];
    await seed([bread(), milk(), basket()]);
    await storeCart(cart());
  });
  tearDownAll(tearDownHotelHarness);

  group('adding to a sale', () {
    testWidgets('a scan adds one group, priced and costed from its items', (
      tester,
    ) async {
      final context = await pumpContext(tester);
      await real(tester, () => storeCart(cart()));

      final first = await real(
        tester,
        () => sales.addItemToCart(
          context: context,
          newItem: TempCartItem.forProduct(basket()),
          isCustomEdit: false,
        ),
      );
      expect(first, isNot('Quantity Limit Exceeded'));
      var line = cartLines().single;
      expect(line.itemUuid, 'basket');
      expect(line.quantity, 1);
      // Today's sum (2 × 500 + 1000) and cost (2 × 300 + 800),
      // not the 1 stored on the group.
      expect(line.totalCost(), 2000);
      expect(sales.lineCostPrice(line), 1400);
      expect(sales.groupProductLineNote(line), '2 Bread, 1 Milk');

      // A second scan is one more of the same line.
      await real(
        tester,
        () => sales.addItemToCart(
          context: context,
          newItem: TempCartItem.forProduct(basket()),
          isCustomEdit: false,
        ),
      );
      line = cartLines().single;
      expect(line.quantity, 2);
      expect(line.totalCost(), 4000);
    });

    testWidgets('no more than its items allow, and the alert says which', (
      tester,
    ) async {
      final context = await pumpContext(tester);
      // Milk (6) allows six baskets.
      await real(
        tester,
        () => storeCart(cart(items: [lineOf(basket(), 6)])),
      );
      final result = await real(
        tester,
        () => sales.addItemToCart(
          context: context,
          newItem: TempCartItem.forProduct(basket()),
          isCustomEdit: false,
        ),
      );
      expect(result, 'Quantity Limit Exceeded');
      expect(cartLines().single.quantity, 6);
      await settle(tester);
      expect(find.text('Quantity Limit Reached'), findsOneWidget);
      expect(find.textContaining('not enough Milk'), findsOneWidget);
    });

    testWidgets('part of a group is refused', (tester) async {
      await pumpContext(tester);
      await real(tester, () => storeCart(cart()));
      final half = lineOf(basket(), 1.5);
      // A refusal is logged, so it is asked on the real clock.
      expect(await real(tester, () async => canAdd(half)), false);
      expect(
        sales.quantityLimitMessage(half),
        'Food Basket is sold whole. Enter 1, 2, 3 and so on.',
      );
      expect(
        await real(tester, () async => canAdd(lineOf(basket(), 2))),
        true,
      );
    });
  });

  group('the item picker', () {
    testWidgets('shows the badge and what open sales leave', (
      tester,
    ) async {
      await real(tester, () => storeCart(cart()));
      Future<void> pumpTile() => pumpHotel(
        tester,
        Scaffold(
          body: ProductTileCartSearch(
            theme: ThemeProvider(),
            product: basket(),
            action: () {},
          ),
        ),
      );
      await pumpTile();
      expect(find.byType(GroupProductBadge), findsOneWidget);
      expect(find.text('6 available'), findsOneWidget);
      expect(basket().canSelectForCart(), true);
      expect(tester.takeException(), isNull);

      // Two baskets in the open sale hold 4 bread and 2 milk.
      await real(
        tester,
        () => storeCart(cart(items: [lineOf(basket(), 2)])),
      );
      await pumpTile();
      expect(find.text('4 available'), findsOneWidget);
      expect(sales.itemStockHeldInCarts('bread'), 4);
      expect(sales.itemStockHeldInCarts('milk'), 2);

      // Bread sold on its own line counts too: 20 − 4 − 14
      // leaves 2, enough for one more basket.
      await real(
        tester,
        () => storeCart(
          cart(
            items: [
              lineOf(basket(), 2),
              lineOf(bread(), 14, uuid: 'line-2'),
            ],
          ),
        ),
      );
      await pumpTile();
      expect(find.text('1 available'), findsOneWidget);
    });

    testWidgets('a group short of an item cannot be picked, and says why', (
      tester,
    ) async {
      await real(tester, () async {
        await storeCart(cart());
        await seed([bread(), milk(quantity: 0), basket()]);
      });

      await pumpHotel(
        tester,
        Scaffold(
          body: ProductTileCartSearch(
            theme: ThemeProvider(),
            product: basket(),
            action: () {},
          ),
        ),
      );
      expect(find.text('Stock Out'), findsOneWidget);
      expect(basket().canSelectForCart(), false);

      await pumpHotel(tester, pickerHost(basket()));
      await openDialog(tester);
      expect(find.text('Group Cannot Be Sold'), findsOneWidget);
      expect(
        find.text('Food Basket is out of stock: there is not enough Milk.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('an order takes a group whatever is in stock', (
      tester,
    ) async {
      await real(tester, () async {
        await seed([bread(), milk(quantity: 0), basket()]);
        await storeCart(cart(type: 3));
      });
      await pumpContext(tester);
      expect(basket().canSelectForCart(), true);
      expect(
        await real(tester, () async => canAdd(lineOf(basket(), 3))),
        true,
      );
    });
  });

  group('the sale dialog', () {
    for (final size in [phone, desktop]) {
      final where = size == phone ? 'mobile' : 'desktop';
      testWidgets('lists what one group is made of ($where)', (
        tester,
      ) async {
        await real(tester, () async {
          await seed([bread(), milk(), basket()]);
          await storeCart(cart());
        });
        await pumpHotel(tester, pickerHost(basket()), size: size);
        await openDialog(tester);
        expect(find.text('Enter Item Sales'), findsOneWidget);
        expect(find.text('One Food Basket is:'), findsOneWidget);
        expect(find.text('2 Bread, 1 Milk'), findsOneWidget);
        expect(
          find.text('Sold whole: 1, 2, 3 and so on.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('an ordinary item has no group note ($where)', (
        tester,
      ) async {
        await pumpHotel(tester, pickerHost(bread()), size: size);
        await openDialog(tester);
        expect(find.text('Enter Item Sales'), findsOneWidget);
        expect(find.textContaining('Sold whole'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('the cart line', () {
    testWidgets('shows what the group is made of under its name', (
      tester,
    ) async {
      final line = lineOf(basket(), 2);
      sales.prepareGroupProductLine(line);
      await pumpHotel(
        tester,
        Scaffold(
          body: Column(
            children: [
              CartItemMain(theme: ThemeProvider(), cartItem: line),
              CartItemMain(
                theme: ThemeProvider(),
                cartItem: lineOf(bread(), 1, uuid: 'line-2'),
              ),
            ],
          ),
        ),
      );
      expect(find.text('Food Basket'), findsOneWidget);
      expect(find.text('2 Bread, 1 Milk'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a line reopened from a receipt keeps what it was sold with', (
      tester,
    ) async {
      await pumpContext(tester);
      // Sold when the basket was one bread; it is 2 bread and
      // 1 milk today.
      final reopened =
          lineOf(basket(), 1)
            ..groupProductItems = [
              GroupProductItem(
                productUuid: 'bread',
                productName: 'Bread',
                quantity: 1,
                unitUuid: 'bread-unit',
                unitName: 'Unit(s)',
                unitConversion: 1,
                costPrice: 250,
                isManaged: true,
              ),
            ];
      expect(isGroupProductLine(reopened), true);
      expect(sales.groupProductLineNote(reopened), '1 Bread');
      expect(sales.lineCostPrice(reopened), 250);
    });
  });

  group('the note', () {
    test('names the unit when it is not the plain one', () {
      expect(
        groupProductItemsNote([
          item('bread', 2, name: 'Bread'),
          item('milk', 1, name: 'Milk', unitName: 'Carton'),
          item('ink', 0.5, name: 'Ink', unitName: 'Others'),
        ]),
        '2 Bread, 1 Carton Milk, 0.5 Ink',
      );
      expect(groupProductItemsNote(null), '');
      expect(groupProductItemsNote([]), '');
    });
  });
}
