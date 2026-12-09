import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/classes/temp_current_shop/temp_current_shop.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/local_database/shop_current/current_shop_func.dart';
import 'package:stockall/local_database/main_database.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MemoryAsyncStorage extends GotrueAsyncStorage {
  final _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _items[key] = value;

  @override
  Future<void> removeItem({required String key}) async => _items.remove(key);
}

TempShopClass _shop({required bool manageServices}) => TempShopClass(
  shopId: 1,
  createdAt: DateTime.utc(2026),
  userId: 'owner-1',
  name: 'Shop',
  currency: 'NGN',
  isVerified: true,
  applyVAT: false,
  manageInventoryStorage: false,
  wholeSale: false,
  manageDepartments: false,
  printSalesDocket: false,
  closeSaleTimeString: null,
  trackCart: false,
  accessPin: null,
  manageProductions: false,
  manageProductionsStorage: false,
  manageProductionItems: false,
  customerPercentageReward: 0,
  manageCustomerReward: false,
  manageCustomerAccount: false,
  manageServices: manageServices,
);

void _setPlan(int? plan) {
  SubscriptionProvider().subscription =
      plan == null
          ? null
          : SubscriptionClass(plan: plan, oldPlan: plan, email: '');
}

// Services on the plans (GeneralSettingsAuth.manageServices), the
// ShopProvider.isServicesOn gate, and services kept out of the item limit.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('stockall_services_gate');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async => dir.path,
        );
    try {
      await Supabase.initialize(
        url: 'http://localhost',
        anonKey: 'test-anon-key',
        authOptions: FlutterAuthClientOptions(
          localStorage: const EmptyLocalStorage(),
          pkceAsyncStorage: _MemoryAsyncStorage(),
          detectSessionInUri: false,
          autoRefreshToken: false,
        ),
      );
    } catch (_) {}
    await MainDatabase().initHive();
    await CurrentShopFunc().currentShopBox.add(
      TempCurrentShop(currentShopId: 1),
    );
    for (final uuid in ['svc-a', 'svc-b']) {
      await ServicesFunc().putService(
        ServiceModel(
          uuid: uuid,
          shopId: 1,
          name: uuid,
          createdAt: DateTime.utc(2026),
          updatedAt: DateTime.utc(2026),
        ),
      );
    }
    await ServicesProvider().loadServicesOffline(1);
  });

  tearDown(() => _setPlan(null));

  test('Services is on every paid plan and off on Free', () {
    for (final plan in subPlans) {
      expect(
        plan.generalSettingsAuth.manageServices,
        plan.plan != 0,
        reason: '${plan.planName} (plan ${plan.plan})',
      );
    }
    expect(subPlans.map((p) => p.plan).toSet(), {0, 1, 2, 3, 4, 5});
    // Hotel is unchanged: still off on Free only.
    final free = subPlans.firstWhere((p) => p.plan == 0);
    expect(free.generalSettingsAuth.manageHotel, isFalse);
  });

  test('GeneralSettingsAuthAction.manageServices follows the plan', () {
    final auth = GeneralSettingsAuthAction();
    _setPlan(null);
    expect(auth.manageServices(context: null), isFalse);
    _setPlan(0);
    expect(auth.manageServices(context: null), isFalse);
    _setPlan(1);
    expect(auth.manageServices(context: null), isTrue);
    _setPlan(5);
    expect(auth.manageServices(context: null), isTrue);
  });

  test('isServicesOn needs the shop switch and a plan with Services', () {
    final shop = ShopProvider();
    shop.userShops = [_shop(manageServices: true)];
    _setPlan(1);
    expect(shop.isServicesOn(), isTrue);
    _setPlan(0);
    expect(shop.isServicesOn(), isFalse);
    _setPlan(null);
    expect(shop.isServicesOn(), isFalse);

    shop.userShops = [_shop(manageServices: false)];
    _setPlan(5);
    expect(shop.isServicesOn(), isFalse);
  });

  test('Without departments every service counts on the dashboard', () {
    ShopProvider().userShops = [_shop(manageServices: true)];
    expect(ServicesProvider().services.length, 2);
    expect(ServicesProvider().servicesInCurrentDepartment.length, 2);
  });

  testWidgets('Services do not count toward the plan item limit', (
    tester,
  ) async {
    ShopProvider().userShops = [_shop(manageServices: true)];
    DataProvider().productListMain = [];
    late BuildContext ctx;
    await tester.pumpWidget(
      ChangeNotifierProvider<SubscriptionProvider>.value(
        value: SubscriptionProvider(),
        child: Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(ServicesProvider().services.length, 2);

    _setPlan(0);
    expect(ItemsAuthAction().itemsAllowedToAdd(ctx), 300);
    _setPlan(5);
    expect(ItemsAuthAction().itemsAllowedToAdd(ctx), 20000);
  });
}
