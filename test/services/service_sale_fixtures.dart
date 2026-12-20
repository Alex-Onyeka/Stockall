import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/local_database/item_history/item_histories_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/local_database/shop/shop_func.dart';
import 'package:stockall/local_database/users/user_func.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/providers/app_version_provider.dart';
import 'package:stockall/providers/categories_provider.dart';
import 'package:stockall/providers/comp_provider.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/document_template_provider.dart';
import 'package:stockall/providers/drafts_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/nav_provider.dart';
import 'package:stockall/providers/notifications_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/service_attendants_provider.dart';
import 'package:stockall/providers/service_categories_provider.dart';
import 'package:stockall/providers/service_records_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import '../hotel_screen_harness.dart';

// Shared fixtures for the Phase 3 tests (selling services from the
// cart): services, a managed item, carts, and a host with the
// providers the sale pages read. Built on hotel_screen_harness.dart
// (Hive in a temp directory, shop 1, staff Ada).

final sales = SalesProvider();

const consultUuid = 'svc-consult';
const washUuid = 'svc-wash';
const repairUuid = 'svc-repair';
const closedUuid = 'svc-closed';
const deptBUuid = 'svc-dept-b';
const sodaUuid = 'soda-managed';

final created = DateTime.utc(2026);

// Unit-based, ₦5,000 per Hour, cost ₦2,000 per Hour, sold from
// Pending (statuses Pending and Completed).
ServiceModel consultation({
  bool active = true,
  List<String>? departments,
  bool statuses = true,
}) {
  final service = ServiceModel(
    uuid: consultUuid,
    shopId: 1,
    name: 'Consultation',
    cost: 2000,
    price: 5000,
    pricingMethod: ServicePricingMethod.unitBased.value,
    unitName: 'Hour',
    unitPrice: 5000,
    isActive: active,
    categories: const ['cat-svc'],
    departmentUuids: departments,
    createdAt: created,
    updatedAt: created,
  );
  if (statuses) {
    service.allowedStatuses = [
      ServiceStatusCatalog.pending,
      ServiceStatusCatalog.completed,
    ];
  }
  return service;
}

final standardWash = ProductPricesClass(
  uuid: 'wash-standard',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  priceValue: 3000,
  name: 'Standard',
  isPrimary: true,
  itemUuid: washUuid,
);

final expressWash = ProductPricesClass(
  uuid: 'wash-express',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  priceValue: 4500,
  name: 'Express',
  isPrimary: false,
  itemUuid: washUuid,
);

// Fixed price with two prices (Standard ₦3,000, Express ₦4,500).
ServiceModel carWash() => ServiceModel(
  uuid: washUuid,
  shopId: 1,
  name: 'Car Wash',
  cost: 1000,
  price: 3000,
  pricingMethod: ServicePricingMethod.fixed.value,
  useMultiplePrices: true,
  pricesList: [standardWash.copyWith(), expressWash.copyWith()],
  createdAt: created,
  updatedAt: created,
);

// Custom: the price is set at sale.
ServiceModel repair() => ServiceModel(
  uuid: repairUuid,
  shopId: 1,
  name: 'Phone Repair',
  pricingMethod: ServicePricingMethod.custom.value,
  createdAt: created,
  updatedAt: created,
);

// Unavailable.
ServiceModel closedService() => ServiceModel(
  uuid: closedUuid,
  shopId: 1,
  name: 'Closed Tailoring',
  price: 1500,
  pricingMethod: ServicePricingMethod.fixed.value,
  isActive: false,
  createdAt: created,
  updatedAt: created,
);

// Only in department B.
ServiceModel deptBService() => ServiceModel(
  uuid: deptBUuid,
  shopId: 1,
  name: 'Dept B Styling',
  price: 2500,
  pricingMethod: ServicePricingMethod.fixed.value,
  departmentUuids: const ['dept-b'],
  createdAt: created,
  updatedAt: created,
);

List<ServiceModel> allServices() => [
  consultation(),
  carWash(),
  repair(),
  closedService(),
  deptBService(),
];

// Stores [services] on the device and loads them, as the app does
// offline. New objects each time: a HiveObject belongs to one box.
Future<void> loadServices(List<ServiceModel> services) async {
  await ServicesFunc().insertAllServices(1, services);
  await ServicesProvider().loadServicesOffline(1);
}

void setServicesOn(bool on) {
  ShopProvider().userShops.first.manageServices = on;
}

final sodaUnit = ProductUnitsClass(
  uuid: 'unit-soda',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  conversion: 1,
  name: 'Bottle',
  isPrimary: true,
  productUuid: sodaUuid,
);

final sodaPrice = ProductPricesClass(
  uuid: 'price-soda-managed',
  staffUuid: null,
  createdAt: DateTime.utc(2026),
  staffName: null,
  priceValue: 500,
  name: 'Retail',
  isPrimary: true,
  itemUuid: sodaUuid,
);

// A managed item with [quantity] in stock.
TempProductClass managedSoda({double quantity = 50}) => TempProductClass(
  uuid: sodaUuid,
  name: 'Managed Soda',
  shopId: 1,
  unit: 'Bottle',
  isRefundable: false,
  costPrice: 300,
  sellingPrice: 500,
  quantity: quantity,
  setCustomPrice: false,
  departmentName: null,
  departmentUuid: null,
  isManaged: true,
  lowQtty: 5,
  groupUnit: null,
  qttyPerGroup: null,
  wholeSalePrice: null,
  storageUuid: null,
  categories: [],
  useGroupUnit: false,
  unitsList: [sodaUnit.copyWith()],
  pricesList: [sodaPrice.copyWith()],
  widthDimension: null,
  heightDimension: null,
  manageSalesWastage: false,
);

// Puts the managed item on the device with [quantity] in stock and
// reloads the product list, as the app does offline.
Future<void> storeSoda({double quantity = 50}) async {
  await ProductsFunc().createProduct(managedSoda(quantity: quantity));
  await DataProvider().getProductsOffline(1);
}

double sodaStock() =>
    ProductsFunc().getSingleProduct(uuid: sodaUuid)!.quantity ?? 0;

int historyCount(String itemUuid) => ItemHistoriesFunc()
    .getItemHistories()
    .where((history) => history.itemUuid == itemUuid)
    .length;

var _line = 0;
TempCartItem sodaLine(double quantity, {String? uuid}) => TempCartItem(
  item: managedSoda(),
  itemUuid: sodaUuid,
  quantity: quantity,
  discount: null,
  addToStock: false,
  setTotalPrice: false,
  useWholeSalePrice: false,
  useGroupQuantity: false,
  qttyPerGroup: null,
  isVoid: false,
  uuid: uuid ?? 'soda-line-${_line++}',
  unitUuid: sodaUnit.uuid,
  priceUuid: sodaPrice.uuid,
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: null,
  isPercentageWastage: null,
  wastageAmount: null,
);

TempCart cart(
  String id, {
  int type = 1,
  List<TempCartItem>? items,
  String? customerUuid,
  String? customerName,
}) => TempCart(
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
  id: id,
  orderUuidEdit: null,
  selectedCustomer: customerUuid,
  selectedCustomerName: customerName,
);

// Replaces every stored cart with one cart and makes it current.
Future<void> storeCart(TempCart c) async {
  await sales.deleteAllCarts();
  await CartFunc().createMainCart(
    TempMainCart(mainCartId: 'main-${c.id}', cartQueue: [c]),
  );
  await sales.fetchMainCart();
}

List<PaymentEntry> cash(double amount) => [
  PaymentEntry(method: PaymentMethods.cash, amount: amount),
];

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

const desktop = Size(1400, 900);
const narrow = Size(400, 860);

// The providers the sale pages, the picker and the service dialog
// read, around [home] at [size].
Future<void> pumpSales(
  WidgetTester tester,
  Widget home, {
  Size size = narrow,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<CompProvider>(create: (_) => CompProvider()),
        ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
        ChangeNotifierProvider<NavProvider>.value(value: NavProvider()),
        ChangeNotifierProvider<UserProvider>.value(value: UserProvider()),
        ChangeNotifierProvider<DepartmentProvider>.value(
          value: DepartmentProvider(),
        ),
        ChangeNotifierProvider<CustomersProvider>.value(
          value: CustomersProvider(),
        ),
        ChangeNotifierProvider<SalesProvider>.value(value: sales),
        ChangeNotifierProvider<ReceiptsProvider>.value(
          value: ReceiptsProvider(),
        ),
        ChangeNotifierProvider<InvoicesProvider>.value(
          value: InvoicesProvider(),
        ),
        ChangeNotifierProvider<OrdersProvider>.value(value: OrdersProvider()),
        ChangeNotifierProvider<DraftsProvider>.value(value: DraftsProvider()),
        ChangeNotifierProvider<DataProvider>.value(value: DataProvider()),
        ChangeNotifierProvider<SubscriptionProvider>.value(
          value: SubscriptionProvider(),
        ),
        ChangeNotifierProvider<CategoriesProvider>.value(
          value: CategoriesProvider(),
        ),
        ChangeNotifierProvider<ServicesProvider>.value(
          value: ServicesProvider(),
        ),
        ChangeNotifierProvider<ServiceRecordsProvider>.value(
          value: ServiceRecordsProvider(),
        ),
        ChangeNotifierProvider<ServiceAttendantsProvider>.value(
          value: ServiceAttendantsProvider(),
        ),
        ChangeNotifierProvider<ServiceCategoriesProvider>.value(
          value: ServiceCategoriesProvider(),
        ),
        ChangeNotifierProvider<AppVersionProvider>.value(
          value: appVersionProvider,
        ),
        ChangeNotifierProvider<NotificationProvider>(
          create: (_) => NotificationProvider(),
        ),
        ChangeNotifierProvider<DocumentTemplateProvider>.value(
          value: DocumentTemplateProvider(),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          scaffoldBackgroundColor: Colors.white,
          fontFamily: appFontFamily,
          primaryColor: const Color.fromRGBO(25, 43, 117, 1),
        ),
        home: home,
      ),
    ),
  );
  await settle(tester);
}

// Not a singleton in the app: one shared instance for the tests, so
// a test can set the published version.
final appVersionProvider = AppVersionProvider();

// Harness setup plus what selling services needs: no customer
// display, Services on, the services and the managed item stored.
Future<void> setUpServiceSales() async {
  await setUpHotelHarness();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('screen_retriever'),
        (call) async => {'displays': <Object>[]},
      );
  setServicesOn(true);
  await loadServices(allServices());
  await storeSoda();
}

// Stores the harness's shop on the device too. A page that runs to the
// end on the real clock (the receipt page's logo load) reloads the
// shops from the device when offline, and would otherwise lose it.
// The offline reload keeps the shops whose employees include the
// signed-in user (staff-a) as found in the users box.
Future<void> storeShopOffline() async {
  final shop = ShopProvider().userShops.first;
  shop.employees = [...?shop.employees, 'staff-a'];
  await ShopFunc().insertShops([shop]);
  await UserFunc().insertUser(
    TempUserClass(
      userId: 'staff-a',
      password: '',
      name: 'Ada',
      email: '',
      role: 'Staff',
      departmentUuids: const [],
      access: const [],
    ),
  );
}
