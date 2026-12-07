import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/app_version/app_version.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/components/major/items_summary.dart';
import 'package:stockall/constants/constants_main.dart'
    show appVersionDesktop, appVersionMobile;
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/pages/products/add_group_product/add_group_product.dart';
import 'package:stockall/pages/products/platforms/product_page_mobile.dart';
import 'package:stockall/pages/products/total_products/total_products_page.dart';
import 'package:stockall/providers/app_version_provider.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import 'hotel_screen_harness.dart';

// Who may create a Group Product: the plan must include Group
// Products, its item limit (a group counts as an item) must not
// be reached, and this device's version must not be older than
// the published one.
//
// Nothing here saves: items are put in the provider's list, and
// the tests stop at the dialog or at the opened page.

const desktop = Size(1400, 900);

TempProductClass product(
  String uuid, {
  String? name,
  List<GroupProductItem>? groupProductItems,
}) => TempProductClass(
  uuid: uuid,
  name: name ?? uuid,
  shopId: 1,
  unit: 'Unit(s)',
  isRefundable: false,
  costPrice: 300,
  sellingPrice: 500,
  quantity: groupProductItems == null ? 20 : 0,
  lowQtty: 0,
  barcode: null,
  createdAt: DateTime.utc(2026),
  setCustomPrice: false,
  departmentName: null,
  departmentUuid: null,
  isManaged: groupProductItems == null,
  groupUnit: null,
  qttyPerGroup: null,
  wholeSalePrice: null,
  storageUuid: null,
  categories: [],
  useGroupUnit: false,
  unitsList: [
    ProductUnitsClass(
      uuid: '$uuid-unit',
      staffUuid: null,
      createdAt: DateTime.utc(2026),
      staffName: null,
      conversion: 1,
      name: 'Unit(s)',
      isPrimary: true,
      productUuid: uuid,
    ),
  ],
  pricesList: [
    ProductPricesClass(
      uuid: '$uuid-price',
      staffUuid: null,
      createdAt: DateTime.utc(2026),
      staffName: null,
      priceValue: 500,
      name: 'Price',
      isPrimary: true,
      itemUuid: uuid,
    ),
  ],
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: false,
  isGroupProduct: groupProductItems == null ? null : true,
  groupProductItems: groupProductItems,
);

TempProductClass basket([String uuid = 'basket']) => product(
  uuid,
  name: 'Food Basket',
  groupProductItems: [
    GroupProductItem(
      productUuid: 'bread',
      productName: 'Bread',
      quantity: 2,
      unitUuid: 'bread-unit',
      unitName: 'Unit(s)',
      unitConversion: 1,
    ),
  ],
)..groupProductUseSumPrice = true;

List<TempProductClass> shopItems() => [
  product('bread', name: 'Bread'),
  basket(),
];

void usePlan(int? plan) {
  SubscriptionProvider().subscription =
      plan == null
          ? null
          : SubscriptionClass(plan: plan, oldPlan: plan, email: '');
}

AppVersionProvider versions(WidgetTester tester) =>
    Provider.of<AppVersionProvider>(
      tester.element(find.byType(MaterialApp)),
      listen: false,
    );

// The published versions, as fetched from the server.
void publish(
  WidgetTester tester, {
  required String mobile,
  required String desktop,
}) {
  versions(tester).appVersion = AppVersion(
    id: 1,
    mobileVersion: mobile,
    desktopVersion: desktop,
  );
}

// A published version far above, and far below, this build's.
const newerVersion = '999.0.0';
const olderVersion = '0.0.1';

// As when the store has a newer version than this build.
void updateWaiting(WidgetTester tester) =>
    publish(tester, mobile: newerVersion, desktop: newerVersion);

Widget itemsHeader() => Scaffold(
  body: ItemsSummary(
    searchController: TextEditingController(),
    mainTitle: 'Items Summary',
    hintText: 'Search Item Name',
    firsRow: true,
    secondRow: false,
    title1: 'In Stock',
    title2: 'Out of Stock',
    value1: 1,
    value2: 0,
    color1: Colors.green,
    color2: Colors.amber,
    isProduct: true,
  ),
);

// The page each size offers "Add Group" on: beside "See All" on
// a phone, in the Items header on a wide screen.
Widget addGroupPage(Size size) =>
    size == phone
        ? ProductPageMobile(theme: ThemeProvider())
        : itemsHeader();

Future<void> tapAddGroup(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Add Group'));
  await tester.tap(find.text('Add Group'));
  await settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    UserProvider().currentUserMain!.access = [
      Authorizations().addProduct,
      Authorizations().updateProduct,
      Authorizations().deleteProduct,
      Authorizations().viewItemQuantity,
    ];
    DataProvider().productListMain = shopItems();
    // An open (empty) sale, as the app always has: item tiles
    // read the current cart.
    await SalesProvider().deleteAllCarts();
    await CartFunc().createMainCart(
      TempMainCart(
        mainCartId: 'gp-gating-main',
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
            id: 'aaaaaaaa-0000-0000-0000-000000000002',
            orderUuidEdit: null,
            receiptUuidEdit: null,
          ),
        ],
      ),
    );
    await SalesProvider().fetchMainCart();
  });
  tearDownAll(tearDownHotelHarness);
  setUp(() {
    usePlan(5);
    DataProvider().productListMain = shopItems();
  });

  group('the rule', () {
    GroupProductCreateBlock? block({
      bool hasPlan = true,
      bool planHasGroupProducts = true,
      int itemLimit = 1000,
      int itemCount = 10,
      bool appNeedsUpdate = false,
    }) => groupProductCreateBlock(
      hasPlan: hasPlan,
      planHasGroupProducts: planHasGroupProducts,
      itemLimit: itemLimit,
      itemCount: itemCount,
      appNeedsUpdate: appNeedsUpdate,
    );

    test('allows a group when nothing is in the way', () {
      expect(block(), isNull);
      expect(block(itemCount: 999), isNull);
    });

    test('needs a plan that includes Group Products', () {
      expect(block(hasPlan: false), GroupProductCreateBlock.noPlan);
      expect(
        block(planHasGroupProducts: false),
        GroupProductCreateBlock.planWithoutGroupProducts,
      );
    });

    test('stops at the item limit', () {
      expect(
        block(itemCount: 1000),
        GroupProductCreateBlock.itemLimitReached,
      );
      expect(
        block(itemCount: 1200),
        GroupProductCreateBlock.itemLimitReached,
      );
    });

    test('waits for the app to be up to date', () {
      expect(
        block(appNeedsUpdate: true),
        GroupProductCreateBlock.appNeedsUpdate,
      );
    });

    test('names the plan first, then the limit, then the update', () {
      expect(
        block(
          planHasGroupProducts: false,
          itemCount: 1000,
          appNeedsUpdate: true,
        ),
        GroupProductCreateBlock.planWithoutGroupProducts,
      );
      expect(
        block(itemCount: 1000, appNeedsUpdate: true),
        GroupProductCreateBlock.itemLimitReached,
      );
    });
  });

  group('the app version', () {
    bool older(String? running, String? published) =>
        appVersionIsOlder(running: running, published: published);

    test('older: any earlier number, compared as numbers', () {
      expect(older('1.9.3', '1.10.0'), true);
      expect(older('1.9.9', '2.0.0'), true);
      expect(older('1.10.0', '1.10.1'), true);
      // The app's own formats: mobile with a build number,
      // desktop with four parts.
      expect(older('1.1.11+107', '1.1.11+108'), true);
      expect(older('1.1.9+200', '1.1.10+1'), true);
      expect(older('1.11.107.0', '1.12.0.0'), true);
      // A missing number counts as 0.
      expect(older('1.2', '1.2.1'), true);
    });

    test('equal: not older', () {
      expect(older('1.10.0', '1.10.0'), false);
      expect(older('1.1.11+107', '1.1.11+107'), false);
      expect(older('1.2', '1.2.0'), false);
      expect(older('1.02.0', '1.2.0'), false);
      expect(older(appVersionMobile, appVersionMobile), false);
      expect(older(appVersionDesktop, appVersionDesktop), false);
    });

    test('newer: a build ahead of the published version is not older', () {
      expect(older('1.10.0', '1.9.3'), false);
      expect(older('2.0.0', '1.99.99'), false);
      expect(older('1.1.11+108', '1.1.11+107'), false);
      expect(older('1.12.0.0', '1.11.107.0'), false);
      expect(older('1.2.1', '1.2'), false);
    });

    test('unknown: never fetched, or no numbers, is not older', () {
      expect(older('1.1.11+107', null), false);
      expect(older('1.1.11+107', ''), false);
      expect(older('1.1.11+107', 'latest'), false);
      expect(older(null, '1.1.11+107'), false);
      expect(older('', '1.1.11+107'), false);
      expect(older(null, null), false);
    });

    test('the numbers in a version', () {
      expect(appVersionNumbers('1.1.11+107'), [1, 1, 11, 107]);
      expect(appVersionNumbers('1.11.107.0'), [1, 11, 107, 0]);
      expect(appVersionNumbers('v2.0'), [2, 0]);
      expect(appVersionNumbers('latest'), isEmpty);
      expect(appVersionNumbers(null), isEmpty);
    });
  });

  group('plans', () {
    test('every paid plan has Group Products; Free does not', () {
      expect(subPlans.map((plan) => plan.plan).toSet(), {
        0,
        1,
        2,
        3,
        4,
        5,
      });
      for (final plan in subPlans) {
        expect(
          plan.itemsAuth.groupProducts,
          plan.price > 0,
          reason: plan.planName,
        );
      }
      expect(
        subPlans
            .firstWhere((plan) => plan.plan == 0)
            .itemsAuth
            .groupProducts,
        false,
      );
    });
  });

  group('what the shop is told', () {
    late BuildContext context;
    Future<void> pumpBare(WidgetTester tester) => pumpHotel(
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

    testWidgets('a group counts toward the item limit', (tester) async {
      await pumpBare(tester);
      // Basic allows 1,000 items.
      usePlan(1);
      final limit =
          subPlans
              .firstWhere((plan) => plan.plan == 1)
              .itemsAuth
              .numberOfItems;
      final data = DataProvider();
      // One short of the limit, one of them a group.
      data.productListMain = [
        for (var i = 0; i < limit - 2; i++) product('item-$i'),
        basket(),
      ];
      expect(data.productList().length, limit - 1);
      expect(ItemsAuthAction().groupProductCreateBlockNow(context), isNull);
      expect(ItemsAuthAction().groupProductNeedsUpgrade(context), false);

      // A second group fills the last place.
      data.productListMain.add(basket('basket-2'));
      expect(data.productList().length, limit);
      expect(
        ItemsAuthAction().groupProductCreateBlockNow(context),
        GroupProductCreateBlock.itemLimitReached,
      );
      expect(ItemsAuthAction().groupProductNeedsUpgrade(context), true);
      // An item is stopped by the same count.
      expect(
        ItemsAuthAction().numberOfItemsAction(context: context),
        false,
      );

      var ran = false;
      expect(
        ItemsAuthAction().createGroupProductAction(
          context: context,
          action: () => ran = true,
        ),
        false,
      );
      await settle(tester);
      expect(ran, false);
      expect(find.text('Plan Upgrade Required'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('each plan, and an update that is waiting', (tester) async {
      await pumpBare(tester);
      final auth = ItemsAuthAction();
      for (final plan in [1, 2, 3, 4, 5]) {
        usePlan(plan);
        expect(
          auth.groupProductCreateBlockNow(context),
          isNull,
          reason: 'plan $plan',
        );
      }
      usePlan(0);
      expect(
        auth.groupProductCreateBlockNow(context),
        GroupProductCreateBlock.planWithoutGroupProducts,
      );
      expect(auth.groupProductNeedsUpgrade(context), true);
      usePlan(null);
      expect(
        auth.groupProductCreateBlockNow(context),
        GroupProductCreateBlock.noPlan,
      );
      expect(auth.groupProductNeedsUpgrade(context), false);

      usePlan(5);
      updateWaiting(tester);
      expect(
        auth.groupProductCreateBlockNow(context),
        GroupProductCreateBlock.appNeedsUpdate,
      );
      // An update is not a plan matter: no upgrade badge.
      expect(auth.groupProductNeedsUpgrade(context), false);
      // Adding an ordinary item does not wait for the update.
      expect(auth.numberOfItemsAction(context: context), true);
    });

    for (final size in [phone, desktop]) {
      final where = size == phone ? 'mobile' : 'desktop';

      testWidgets('only an older device waits for the update ($where)', (
        tester,
      ) async {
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
          size: size,
        );
        final auth = ItemsAuthAction();

        // Unknown: the published version was never fetched.
        expect(versions(tester).appVersion, isNull);
        expect(auth.groupProductAppIsOlder(context), false);
        expect(auth.groupProductCreateBlockNow(context), isNull);
        // Unknown: fetched, but not a version number.
        publish(tester, mobile: 'latest', desktop: 'latest');
        expect(auth.groupProductAppIsOlder(context), false);
        expect(auth.groupProductCreateBlockNow(context), isNull);

        // Equal.
        publish(
          tester,
          mobile: appVersionMobile,
          desktop: appVersionDesktop,
        );
        expect(versions(tester).hasAvailableUpdate(context), false);
        expect(auth.groupProductAppIsOlder(context), false);
        expect(auth.groupProductCreateBlockNow(context), isNull);

        // Newer: this build is ahead of the published version.
        // The "update available" prompt still sees a difference,
        // as before; the group guard does not block.
        publish(tester, mobile: olderVersion, desktop: olderVersion);
        expect(versions(tester).hasAvailableUpdate(context), true);
        expect(auth.groupProductAppIsOlder(context), false);
        expect(auth.groupProductCreateBlockNow(context), isNull);
        var ran = false;
        expect(
          auth.createGroupProductAction(
            context: context,
            action: () => ran = true,
          ),
          true,
        );
        expect(ran, true);

        // Older: the published version is above this build's.
        publish(tester, mobile: newerVersion, desktop: newerVersion);
        expect(versions(tester).hasAvailableUpdate(context), true);
        expect(auth.groupProductAppIsOlder(context), true);
        expect(
          auth.groupProductCreateBlockNow(context),
          GroupProductCreateBlock.appNeedsUpdate,
        );

        // Each screen size reads its own published version.
        publish(
          tester,
          mobile: size == phone ? newerVersion : appVersionMobile,
          desktop: size == phone ? appVersionDesktop : newerVersion,
        );
        expect(auth.groupProductAppIsOlder(context), true);
        publish(
          tester,
          mobile: size == phone ? appVersionMobile : newerVersion,
          desktop: size == phone ? newerVersion : appVersionDesktop,
        );
        expect(auth.groupProductAppIsOlder(context), false);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('Add Group', () {
    for (final size in [phone, desktop]) {
      final where = size == phone ? 'mobile' : 'desktop';

      testWidgets('opens the page when nothing is in the way ($where)', (
        tester,
      ) async {
        await pumpHotel(tester, addGroupPage(size), size: size);
        await tapAddGroup(tester);
        expect(find.byType(AddGroupProduct), findsOneWidget);
        expect(find.text('New Group'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('asks for an upgrade on the Free plan ($where)', (
        tester,
      ) async {
        usePlan(0);
        await pumpHotel(tester, addGroupPage(size), size: size);
        await tapAddGroup(tester);
        expect(find.byType(AddGroupProduct), findsNothing);
        expect(find.text('Plan Upgrade Required'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('opens the page on a build ahead of the published '
          'version ($where)', (tester) async {
        await pumpHotel(tester, addGroupPage(size), size: size);
        publish(tester, mobile: olderVersion, desktop: olderVersion);
        await tapAddGroup(tester);
        expect(find.byType(AddGroupProduct), findsOneWidget);
        expect(find.text(groupProductUpdateTitle), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('asks for the update when one is waiting ($where)', (
        tester,
      ) async {
        await pumpHotel(tester, addGroupPage(size), size: size);
        updateWaiting(tester);
        await tapAddGroup(tester);
        expect(find.byType(AddGroupProduct), findsNothing);
        expect(find.text(groupProductUpdateTitle), findsOneWidget);
        expect(find.text(groupProductUpdateMessage), findsOneWidget);
        expect(find.text('Plan Upgrade Required'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the All Items page asks for the update too ($where)', (
        tester,
      ) async {
        await pumpHotel(
          tester,
          TotalProductsPage(theme: ThemeProvider()),
          size: size,
        );
        updateWaiting(tester);
        await tapAddGroup(tester);
        expect(find.byType(AddGroupProduct), findsNothing);
        expect(find.text(groupProductUpdateTitle), findsOneWidget);
        expect(tester.takeException(), isNull);
        // The page hides its floating buttons after five seconds:
        // let that timer run out.
        await tester.pump(const Duration(seconds: 6));
      });

      testWidgets('Create Group checks again on the page ($where)', (
        tester,
      ) async {
        await pumpHotel(tester, const AddGroupProduct(), size: size);
        updateWaiting(tester);
        await tester.tap(find.text('Create Group'));
        await settle(tester);
        expect(find.text(groupProductUpdateTitle), findsOneWidget);
        expect(find.text('Group Not Ready'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a group that exists can still be edited ($where)', (
        tester,
      ) async {
        usePlan(0);
        await pumpHotel(
          tester,
          AddGroupProduct(product: basket()),
          size: size,
        );
        updateWaiting(tester);
        await tester.tap(find.text('Update Group'));
        await settle(tester);
        expect(find.text(groupProductUpdateTitle), findsNothing);
        expect(find.text('Plan Upgrade Required'), findsNothing);
        expect(find.text('Proceed?'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
