import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/cart_pin_settings/cart_pin_settings.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/components/pin_code_widget/my_pin_code_widget.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/pages/products/compnents/deleted_cart_item_tile.dart';
import 'package:stockall/pages/settings/components/toggle_track_cart.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import 'hotel_screen_harness.dart';

Widget _dialogApp() => MultiProvider(
  providers: [
    ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
    ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
  ],
  child: const MaterialApp(
    home: Scaffold(body: Center(child: ManageCartOperationsDialog())),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpHotelHarness);
  tearDownAll(tearDownHotelHarness);

  setUp(() {
    final shop = ShopProvider().userShop()!;
    shop
      ..trackCart = false
      ..bulkSale = false
      ..cartPinRules = null;
  });

  group('cart PIN rules logic', () {
    test('returns none for all activities when trackCart is false', () {
      final shop = ShopProvider().userShop()!
        ..trackCart = false
        ..cartPinRules = {
          CartPinActivity.deleteItem.key: CartPinRequirement.admin.key,
        };
      for (final activity in CartPinActivity.values) {
        expect(
          effectiveCartPinRequirement(shop, activity),
          CartPinRequirement.none,
        );
      }
    });

    test('falls back to activity defaults when trackCart is true and no rules saved', () {
      final shop = ShopProvider().userShop()!
        ..trackCart = true
        ..cartPinRules = null;
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.deductItemQuantity),
        CartPinRequirement.activeStaff,
      );
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.deleteItem),
        CartPinRequirement.activeStaff,
      );
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.clearCart),
        CartPinRequirement.admin,
      );
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.deleteCart),
        CartPinRequirement.admin,
      );
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.deleteSalesTerminal),
        CartPinRequirement.admin,
      );
    });

    test('obeys per-activity overrides when trackCart is true', () {
      final shop = ShopProvider().userShop()!
        ..trackCart = true
        ..cartPinRules = {
          CartPinActivity.deductItemQuantity.key: CartPinRequirement.none.key,
          CartPinActivity.deleteItem.key: CartPinRequirement.none.key,
          CartPinActivity.deleteCart.key: CartPinRequirement.activeStaff.key,
          CartPinActivity.renameCart.key: CartPinRequirement.admin.key,
        };
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.deductItemQuantity),
        CartPinRequirement.none,
      );
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.deleteItem),
        CartPinRequirement.none,
      );
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.deleteCart),
        CartPinRequirement.activeStaff,
      );
      expect(
        effectiveCartPinRequirement(shop, CartPinActivity.renameCart),
        CartPinRequirement.admin,
      );
    });

    test('visibleCartPinActivities hides Sales Terminal rows unless bulkSale is on', () {
      final shop = ShopProvider().userShop()!;
      shop.bulkSale = false;
      final withoutBulk = visibleCartPinActivities(shop);
      expect(withoutBulk, isNot(contains(CartPinActivity.deleteSalesTerminal)));
      expect(
        withoutBulk,
        isNot(contains(CartPinActivity.removeSubStaffFromTerminal)),
      );
      expect(withoutBulk, isNot(contains(CartPinActivity.addSubStaffToTerminal)));
      expect(withoutBulk, hasLength(5));

      shop.bulkSale = true;
      final withBulk = visibleCartPinActivities(shop);
      expect(withBulk, contains(CartPinActivity.deleteSalesTerminal));
      expect(withBulk, contains(CartPinActivity.removeSubStaffFromTerminal));
      expect(withBulk, contains(CartPinActivity.addSubStaffToTerminal));
      expect(withBulk, hasLength(8));
    });
  });

  group('ManageCartOperationsDialog', () {
    testWidgets('hides Cart PIN Management when off, shows it when toggled on, '
        'and gates Sales Terminal rows on bulkSale', (tester) async {
      await tester.pumpWidget(_dialogApp());
      expect(find.text('Manage Cart Operations'), findsAtLeastNWidgets(1));
      expect(find.text('Cart PIN Management'), findsNothing);

      await tester.tap(find.byType(MyToggleButton));
      await tester.pumpAndSettle();

      expect(find.text('Cart PIN Management'), findsOneWidget);
      expect(
        find.text(CartPinActivity.deductItemQuantity.label),
        findsOneWidget,
      );
      expect(find.text(CartPinActivity.deleteItem.label), findsOneWidget);
      expect(find.text(CartPinActivity.clearCart.label), findsOneWidget);
      expect(find.text(CartPinActivity.deleteCart.label), findsOneWidget);
      expect(find.text(CartPinActivity.renameCart.label), findsOneWidget);
      expect(
        find.text(CartPinActivity.deleteSalesTerminal.label),
        findsNothing,
      );

      // Open PopupMenuButton on first row (deduct item quantity) and choose None.
      await tester.tap(find.byType(PopupMenuButton<CartPinRequirement>).first);
      await tester.pumpAndSettle();
      expect(find.text('None'), findsOneWidget);
      expect(find.text('Active Staff PIN'), findsAtLeastNWidgets(1));
      expect(find.text('Admin PIN'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('None').last);
      await tester.pumpAndSettle();
      expect(find.text('None'), findsOneWidget);
    });

    testWidgets('shows Sales Terminal rows when bulkSale is enabled', (
      tester,
    ) async {
      ShopProvider().userShop()!
        ..trackCart = true
        ..bulkSale = true;

      await tester.pumpWidget(_dialogApp());
      await tester.pumpAndSettle();

      expect(find.text('Cart PIN Management'), findsOneWidget);
      expect(
        find.text(CartPinActivity.deleteSalesTerminal.label),
        findsOneWidget,
      );
      expect(
        find.text(CartPinActivity.removeSubStaffFromTerminal.label),
        findsOneWidget,
      );
      expect(
        find.text(CartPinActivity.addSubStaffToTerminal.label),
        findsOneWidget,
      );
    });
  });

  group('verifyCartPinActionWithComment without PIN', () {
    testWidgets('shows optional comment-only dialog (no PIN) when trackCart is '
        'on and activity rule is none', (tester) async {
      ShopProvider().userShop()!
        ..trackCart = true
        ..cartPinRules = {
          CartPinActivity.deductItemQuantity.key: CartPinRequirement.none.key,
        };

      late Future<({bool verified, String? comment})> resultFuture;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
            ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder:
                    (ctx) => ElevatedButton(
                      onPressed: () {
                        resultFuture = verifyCartPinActionWithComment(
                          context: ctx,
                          activity: CartPinActivity.deductItemQuantity,
                        );
                      },
                      child: const Text('Trigger'),
                    ),
              ),
            ),
          ),
        ),
      );

      // 1. Optional empty comment succeeds without showing MyPinCodeWidget.
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      expect(find.text('Add Comment'), findsOneWidget);
      expect(find.byType(MyPinCodeWidget), findsNothing);
      await tester.tap(find.text('Proceed'));
      await tester.pumpAndSettle();
      final emptyRes = await resultFuture;
      expect(emptyRes.verified, isTrue);
      expect(emptyRes.comment, isNull);

      // 2. Entered comment is returned for voidReason.
      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Customer changed mind');
      await tester.tap(find.text('Proceed'));
      await tester.pumpAndSettle();
      final filledRes = await resultFuture;
      expect(filledRes.verified, isTrue);
      expect(filledRes.comment, 'Customer changed mind');
    });
  });

  group('voidedByName on voided/deleted cart items', () {
    test('TempCartItem and TempProductSaleRecord round-trip voided_by_name', () {
      final product = TempProductClass(
        uuid: 'prod-1',
        name: 'Coffee',
        shopId: 1,
        unit: 'Cup',
        isRefundable: false,
        costPrice: 500,
        sellingPrice: 1000,
        quantity: 10,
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
      );
      final cartItem = TempCartItem(
        item: product,
        itemUuid: 'prod-1',
        quantity: 2,
        discount: null,
        addToStock: false,
        setTotalPrice: false,
        useWholeSalePrice: false,
        useGroupQuantity: false,
        qttyPerGroup: null,
        isVoid: true,
        uuid: 'void-1',
        unitUuid: null,
        priceUuid: null,
        widthDimension: null,
        heightDimension: null,
        quantityType: 1,
        manageSalesWastage: false,
        isPercentageWastage: false,
        wastageAmount: null,
        voidReason: 'Wrong item',
        voidedByName: 'Ada Lovelace',
      );
      final cartJson = cartItem.toJson();
      expect(cartJson['voided_by_name'], 'Ada Lovelace');
      final cartRestored = TempCartItem.fromJson(cartJson);
      expect(cartRestored.voidedByName, 'Ada Lovelace');
      expect(cartRestored.copyWith().voidedByName, 'Ada Lovelace');

      final saleRecord = TempProductSaleRecord(
        createdAt: DateTime.utc(2026, 12, 16),
        productId: 1,
        productName: 'Coffee',
        shopId: 1,
        staffId: 'staff-1',
        staffName: 'Cashier',
        recepitId: 1,
        quantity: 2,
        revenue: 2000,
        discountedAmount: 0,
        originalCost: 1000,
        discount: 0,
        customPriceSet: false,
        departmentName: null,
        departmentUuid: null,
        isProductManaged: false,
        useGroupQuantity: false,
        qttyPerGroup: null,
        isVoid: true,
        unitsList: const [],
        unitUuid: null,
        pricesList: const [],
        priceUuid: null,
        widthDimension: null,
        heightDimension: null,
        quantityType: 1,
        manageSalesWastage: false,
        isPercentageWastage: false,
        wastageAmount: null,
        voidReason: 'Wrong item',
        voidedByName: 'Ada Lovelace',
      );
      final recJson =
          jsonDecode(jsonEncode(saleRecord.toJson())) as Map<String, dynamic>;
      expect(recJson['voided_by_name'], 'Ada Lovelace');
      final recRestored = TempProductSaleRecord.fromJson(recJson);
      expect(recRestored.voidedByName, 'Ada Lovelace');
    });

    testWidgets('DeletedCartItemTile renders voidedByName', (tester) async {
      final product = TempProductClass(
        uuid: 'prod-1',
        name: 'Coffee',
        shopId: 1,
        unit: 'Cup',
        isRefundable: false,
        costPrice: 500,
        sellingPrice: 1000,
        quantity: 10,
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
      );
      final cartItem = TempCartItem(
        item: product,
        itemUuid: 'prod-1',
        quantity: 1,
        discount: null,
        addToStock: false,
        setTotalPrice: false,
        useWholeSalePrice: false,
        useGroupQuantity: false,
        qttyPerGroup: null,
        isVoid: true,
        uuid: 'void-2',
        unitUuid: null,
        priceUuid: null,
        widthDimension: null,
        heightDimension: null,
        quantityType: 1,
        manageSalesWastage: false,
        isPercentageWastage: false,
        wastageAmount: null,
        voidReason: 'Spoiled',
        voidedByName: 'Ada Lovelace',
      );
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
            ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: DeletedCartItemTile(
                cartItem: cartItem,
                theme: ThemeProvider(),
              ),
            ),
          ),
        ),
      );
      expect(find.text('By: Ada Lovelace'), findsOneWidget);
      expect(find.text('Reason: Spoiled'), findsOneWidget);
    });
  });
}
