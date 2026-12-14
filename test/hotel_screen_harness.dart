import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/classes/temp_current_shop/temp_current_shop.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_room_categories/room_category_class.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/main_database.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/local_database/shop_current/current_shop_func.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/comp_provider.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/document_template_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/nav_provider.dart';
import 'package:stockall/providers/notifications_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/room_categories_provider.dart';
import 'package:stockall/providers/room_service_records_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/sub_staff_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Shared set-up for the hotel screen tests (hotel_pages_narrow_test.dart):
// real Hive boxes in a temp folder, a shop with Manage Hotel on, rooms,
// categories and one booking of each kind made through the provider (so
// their receipts are real), and a MultiProvider of the singletons the
// hotel pages read. Not a test file itself (no _test suffix).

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

// Long but realistic names, so tight rows show up.
const longRoomName = 'Executive Presidential Suite 101';
const longCustomerName = 'Adaeze Okonkwo-Williamson';

final gtbBank = PaymentMethod(uuid: 'bank-gtb', bankName: 'Guaranty Trust Bank');
final opayPos = PaymentMethod(uuid: 'bank-opay', bankName: 'Opay POS', type: 2);

// The seeded records, by what the tests need.
class HotelFixture {
  final String suiteUuid = 'room-suite';
  final String standardUuid = 'room-standard';
  final String chaletUuid = 'room-chalet';
  late String activeBookingUuid;
  late String upcomingBookingUuid;
  late String overpaidBookingUuid;
  late String checkedOutBookingUuid;
  late String cancelledBookingUuid;
  // Bola's (a second saved customer, so Ada's lists are unchanged).
  late String accountPaidBookingUuid;
  late String noCustomerBookingUuid;
  // Made from the active booking (_seedBookingOrders).
  final String bookingSaleUuid = 'a5a1e001-0000-0000-0000-000000000001';
  final String bookingInvoiceUuid = 'b1e0ce01-0000-0000-0000-000000000001';
  final String bookingOrderUuid = 'c0de0001-0000-0000-0000-000000000001';

  RoomClass get suite => RoomsProvider().roomByUuid(suiteUuid)!;
  BookingRecord booking(String uuid) =>
      BookingRecordsProvider().bookingByUuid(uuid)!;
}

final hotel = HotelFixture();

// A saved customer: the active, upcoming, overpaid and cancelled bookings
// are theirs (the checked-out one is a walk-in name only).
const adaUuid = 'cust-ada';
const bolaUuid = 'cust-bola';
const bolaName = 'Bolanle Adeyemi-Okafor';

TempCustomersClass customerFixture({
  String uuid = adaUuid,
  String name = longCustomerName,
}) {
  return TempCustomersClass(
    uuid: uuid,
    name: name,
    email: '',
    phone: '08000000000',
    address: '',
    city: '',
    state: '',
    dateAdded: DateTime.utc(2026),
    shopId: 1,
    departmentName: null,
    departmentUuid: null,
    balance: 5000,
    cashReward: 0,
  );
}

// Sub-staff: the suite's attendant has a long name; the other is free to
// assign.
const attendantUuid = 'sub-chiamaka';
const longAttendantName = 'Chiamaka Oluwaseun-Abubakar';
const spareSubStaffUuid = 'sub-tunde';

TempSubStaff subStaffFixture(String uuid, String name) => TempSubStaff(
  uuid: uuid,
  staffName: name,
  phone: '08011112222',
  createdAt: DateTime.utc(2026),
  shopId: 1,
  departmentName: null,
  departmentUuid: null,
);

RoomPriceClass _price(String uuid, int unit, double value, {String? name}) =>
    RoomPriceClass(
      uuid: uuid,
      roomUuid: 'room-suite',
      unit: unit,
      name: name,
      priceValue: value,
      createdAt: DateTime.utc(2026),
    );

BookingRecord _booking({
  required String uuid,
  required String roomUuid,
  required String roomName,
  required DateTime start,
  required int days,
  required double dayRate,
  String? customer = longCustomerName,
  String? customerUuid = adaUuid,
}) {
  final amount = dayRate * days;
  return BookingRecord(
    uuid: uuid,
    shopId: 1,
    roomUuid: roomUuid,
    roomName: roomName,
    customerName: customer,
    customerUuid: customerUuid,
    start: start,
    end: start.add(Duration(days: days)),
    bookingType: BookingType.fullTime,
    billedHours: days * 24,
    rateUnit: RoomPriceUnit.daily,
    ratePriceUuid: 'daily',
    rateName: 'Daily',
    rateValue: dayRate,
    subtotal: amount,
    amount: amount,
    createdAt: DateTime.now(),
  );
}

List<PaymentEntry> _cash(double amount) => [
  PaymentEntry(method: PaymentMethods.cash, amount: amount),
];

// The app's font (ThemeData.fontFamily in main.dart). Tests otherwise
// draw every letter as a 1em square, which makes text far wider than on
// a phone; with the real font, text that overflows here overflows there.
const appFontFamily = 'Plus Jakarta Sans';

Future<void> _loadAppFont() async {
  final loader =
      FontLoader(appFontFamily)
        ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Regular.ttf'))
        ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans-Bold.ttf'));
  await loader.load();
}

// Call from setUpAll.
Future<void> setUpHotelHarness() async {
  await _loadAppFont();
  final dir = Directory.systemTemp.createTempSync('stockall_hotel_screens');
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
  await CurrentShopFunc().currentShopBox.add(TempCurrentShop(currentShopId: 1));
  ShopProvider().userShops = [
    TempShopClass(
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
      manageCustomerAccount: true,
      manageHotel: true,
      // Auto-ready off: the room checked out below would otherwise keep
      // the rooms' status timer waiting for it in every screen test.
      roomCleaningMinutes: null,
      customPaymentMethods: [gtbBank, opayPos],
    ),
  ];
  await LoggedInUserFunc().insertLoggedInUser(
    LoggedInUser(
      loggedInUser: TempUserClass(
        userId: 'staff-a',
        password: '',
        name: 'Ada',
        email: '',
        role: 'Owner',
        departmentUuids: const [],
        access: [Authorizations().viewDate, Authorizations().makeSale],
      ),
    ),
  );
  await UserProvider().fetchCurrentUserOffline();

  // A plan that includes Manage Hotel, so isHotelOn() is true as in the
  // app (it checks the shop setting and the plan).
  SubscriptionProvider().subscription = SubscriptionClass(
    plan: 5,
    oldPlan: 5,
    email: '',
  );
  CustomersProvider().customers = [
    customerFixture(),
    customerFixture(uuid: bolaUuid, name: bolaName),
  ];
  SubStaffProvider().subStaffsMain = [
    subStaffFixture(attendantUuid, longAttendantName),
    subStaffFixture(spareSubStaffUuid, 'Tunde Bello'),
  ];
  RoomCategoriesProvider().categoriesMain = [
    RoomCategoryClass(uuid: 'cat-top', shopId: 1, name: 'Top Floor'),
    RoomCategoryClass(
      uuid: 'cat-wing',
      shopId: 1,
      name: 'Left Wing Executive Rooms',
    ),
  ];
  final now = DateTime.now();
  RoomsProvider().roomsMain = [
    RoomClass(
      uuid: hotel.suiteUuid,
      shopId: 1,
      name: longRoomName,
      pricesList: [
        _price('hourly', RoomPriceUnit.hourly, 5000),
        _price('daily', RoomPriceUnit.daily, 45000),
        _price('weekly', RoomPriceUnit.weekly, 280000),
        _price('monthly', RoomPriceUnit.monthly, 1000000),
        _price('promo', RoomPriceUnit.custom, 80000, name: 'Weekend Promo'),
      ],
      setCustomPrice: true,
      discount: 10,
      categories: const ['cat-top', 'cat-wing'],
      attendantUuids: const [attendantUuid],
      unavailablePeriods: [
        RoomUnavailablePeriod(
          uuid: 'period-1',
          start: now.add(const Duration(days: 30)),
          end: now.add(const Duration(days: 33)),
          reason: 'Bathroom renovation and repainting',
          createdAt: now,
        ),
      ],
      createdAt: DateTime.utc(2026),
    ),
    RoomClass(
      uuid: hotel.standardUuid,
      shopId: 1,
      name: 'Standard Room 202',
      pricesList: [_price('std-daily', RoomPriceUnit.daily, 25000)],
      manageAvailability: false,
      createdAt: DateTime.utc(2026),
    ),
    RoomClass(
      uuid: hotel.chaletUuid,
      shopId: 1,
      name: 'Garden Chalet 303',
      pricesList: [_price('chalet-daily', RoomPriceUnit.daily, 60000)],
      isAvailable: false,
      unavailableReason: 'Under maintenance',
      createdAt: DateTime.utc(2026),
    ),
  ];

  final provider = BookingRecordsProvider();
  Future<String> create(BookingRecord b, double paid) async {
    final result = await provider.createBookingWithPayment(
      booking: b,
      entries: paid > 0 ? _cash(paid) : const [],
    );
    if (!result.isOk) throw StateError('Harness booking: ${result.error}');
    return result.booking!.uuid;
  }

  // Active: started an hour ago, part paid, then a split payment.
  hotel.activeBookingUuid = await create(
    _booking(
      uuid: 'bk-active-0000-0000-0000-000000000001',
      roomUuid: hotel.suiteUuid,
      roomName: longRoomName,
      start: now.subtract(const Duration(hours: 1)),
      days: 2,
      dayRate: 45000,
    ),
    30000,
  );
  await provider.addPayment(
    booking: provider.bookingByUuid(hotel.activeBookingUuid)!,
    entries: [
      PaymentEntry(method: gtbBank.displayName, amount: 10000),
      PaymentEntry(method: PaymentMethods.cash, amount: 5000),
    ],
    selectedBank: gtbBank,
  );
  // A room service record with a long note and attendant name.
  await provider.saveRoomService(
    hotel.activeBookingUuid,
    BookingRoomService(
      uuid: 'rs-active-1',
      time: now.subtract(const Duration(minutes: 30)),
      note: 'Full cleaning, fresh towels and bedding changed for two guests',
      subStaffUuid: attendantUuid,
      subStaffName: longAttendantName,
      createdAt: now,
    ),
  );
  // Upcoming, unpaid.
  hotel.upcomingBookingUuid = await create(
    _booking(
      uuid: 'bk-upcoming-0000-0000-0000-000000000002',
      roomUuid: hotel.standardUuid,
      roomName: 'Standard Room 202',
      start: now.add(const Duration(days: 5)),
      days: 2,
      dayRate: 25000,
    ),
    0,
  );
  // Overpaid: paid in full, then shortened.
  final overpaid = await create(
    _booking(
      uuid: 'bk-overpaid-0000-0000-0000-000000000003',
      roomUuid: hotel.suiteUuid,
      roomName: longRoomName,
      start: now.add(const Duration(days: 10)),
      days: 3,
      dayRate: 45000,
    ),
    135000,
  );
  final shortened = provider.bookingByUuid(overpaid)!;
  await provider.editBooking(
    shortened.copyWith(
      end: shortened.start.add(const Duration(days: 2)),
      billedHours: 48,
      subtotal: 90000,
      amount: 90000,
    ),
  );
  hotel.overpaidBookingUuid = overpaid;
  // Past: checked out.
  hotel.checkedOutBookingUuid = await create(
    _booking(
      uuid: 'bk-past-0000-0000-0000-000000000004',
      roomUuid: hotel.standardUuid,
      roomName: 'Standard Room 202',
      start: now.subtract(const Duration(days: 5)),
      days: 2,
      dayRate: 25000,
      customer: 'Walk-in Guest',
      customerUuid: null,
    ),
    50000,
  );
  await provider.checkOut(provider.bookingByUuid(hotel.checkedOutBookingUuid)!);
  // Cancelled with a refund to a custom bank.
  hotel.cancelledBookingUuid = await create(
    _booking(
      uuid: 'bk-cancel-0000-0000-0000-000000000005',
      roomUuid: hotel.standardUuid,
      roomName: 'Standard Room 202',
      start: now.add(const Duration(days: 15)),
      days: 2,
      dayRate: 25000,
    ),
    20000,
  );
  await provider.cancelWithRefund(
    booking: provider.bookingByUuid(hotel.cancelledBookingUuid)!,
    reason: 'Guest changed travel plans at the last minute',
    refundAmount: 10000,
    refundMethod: gtbBank.displayName,
    selectedBank: gtbBank,
  );
  // Bola's: paid ₦3,000 from their account (balance ₦5,000) and ₦2,000
  // cash, so removing the customer offers the refund.
  final bolaBooking = await provider.createBookingWithPayment(
    booking: _booking(
      uuid: 'bk-account-0000-0000-0000-000000000006',
      roomUuid: hotel.standardUuid,
      roomName: 'Standard Room 202',
      start: now.add(const Duration(days: 40)),
      days: 2,
      dayRate: 25000,
      customer: bolaName,
      customerUuid: bolaUuid,
    ),
    entries: [
      PaymentEntry(method: PaymentMethods.account, amount: 3000),
      PaymentEntry(method: PaymentMethods.cash, amount: 2000),
    ],
  );
  if (!bolaBooking.isOk) {
    throw StateError('Harness booking: ${bolaBooking.error}');
  }
  hotel.accountPaidBookingUuid = bolaBooking.booking!.uuid;
  // Upcoming with no customer at all.
  hotel.noCustomerBookingUuid = await create(
    _booking(
      uuid: 'bk-nocust-0000-0000-0000-000000000007',
      roomUuid: hotel.standardUuid,
      roomName: 'Standard Room 202',
      start: now.add(const Duration(days: 50)),
      days: 2,
      dayRate: 25000,
      customer: null,
      customerUuid: null,
    ),
    0,
  );
  await _seedBookingOrders(now);
}

// Orders made from the active booking (New Order): a sale (₦12,000), an
// invoice (₦30,000, ₦10,000 paid) and an order (₦20,000, ₦5,000
// delivered). Stored directly, as checkout would have saved them.
Future<void> _seedBookingOrders(DateTime now) async {
  final booking = hotel.activeBookingUuid;
  TempMainReceipt receipt(
    String uuid, {
    required int type,
    required double cash,
    required DateTime at,
    String? bookingUuid,
    String? invoiceUuid,
    String? orderUuid,
  }) => TempMainReceipt(
    uuid: uuid,
    barcode: '123456789012',
    createdAt: at,
    shopId: 1,
    staffId: 'staff-a',
    staffName: 'Ada',
    paymentMethod: PaymentMethods.cash,
    bank: 0,
    cashAlt: cash,
    customerAccount: 0,
    isInvoice: type == 2,
    salesTypeIndex: type,
    departmentName: null,
    departmentUuidNew: null,
    cartName: null,
    subStaffName: null,
    comment: null,
    customerName: longCustomerName,
    customerUuid: adaUuid,
    bookingUuid: bookingUuid,
    invoiceUuid: invoiceUuid,
    orderUuid: orderUuid,
  );
  await MainReceiptFunc().createReceipt(
    receipt(
      hotel.bookingSaleUuid,
      type: 1,
      cash: 12000,
      at: now.subtract(const Duration(minutes: 50)),
      bookingUuid: booking,
    ),
  );
  await InvoicesFunc().createInvoices(
    TempInvoice(
      uuid: hotel.bookingInvoiceUuid,
      createdAt: now.subtract(const Duration(minutes: 40)),
      shopId: 1,
      staffId: 'staff-a',
      staffName: 'Ada',
      paymentMethod: PaymentMethods.cash,
      bank: 0,
      cashAlt: 30000,
      customerName: longCustomerName,
      customerUuid: adaUuid,
      departmentName: null,
      departmentUuidNew: null,
      cartName: null,
      subStaffName: null,
      comment: null,
      bookingUuid: booking,
    ),
  );
  await MainReceiptFunc().createReceipt(
    receipt(
      'inv-pay-0000-0000-0000-000000000001',
      type: 2,
      cash: 10000,
      at: now.subtract(const Duration(minutes: 35)),
      invoiceUuid: hotel.bookingInvoiceUuid,
    ),
  );
  await OrdersFunc().createOrder(
    Orders(
      uuid: hotel.bookingOrderUuid,
      createdAt: now.subtract(const Duration(minutes: 30)),
      shopId: 1,
      customerName: longCustomerName,
      customerId: adaUuid,
      orderItems: [],
      updatedAt: null,
      barcode: null,
      vat: null,
      comment: null,
      originalCost: 20000,
      balance: 20000,
      total: 20000,
      cartName: null,
      fixedDiscount: null,
      generalDiscount: null,
      subStaffName: null,
      subStaffUuid: null,
      bookingUuid: booking,
    ),
  );
  await MainReceiptFunc().createReceipt(
    receipt(
      'ord-del-0000-0000-0000-000000000001',
      type: 3,
      cash: 5000,
      at: now.subtract(const Duration(minutes: 20)),
      orderUuid: hotel.bookingOrderUuid,
    ),
  );
  await ReceiptsProvider().loadReceiptsOffline(1);
  await InvoicesProvider().loadInvoicesOffline(1);
  await OrdersProvider().loadOrdersOffline(1);
}

// Call from tearDownAll: stops the rooms' status timer.
void tearDownHotelHarness() => RoomsProvider().clearRooms();

const phone = Size(360, 740);

// Pumps [page] at phone size inside the providers the hotel pages read.
Future<void> pumpHotel(
  WidgetTester tester,
  Widget page, {
  Size size = phone,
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
        ChangeNotifierProvider<SalesProvider>.value(value: SalesProvider()),
        ChangeNotifierProvider<ReceiptsProvider>.value(
          value: ReceiptsProvider(),
        ),
        ChangeNotifierProvider<RoomsProvider>.value(value: RoomsProvider()),
        ChangeNotifierProvider<RoomCategoriesProvider>.value(
          value: RoomCategoriesProvider(),
        ),
        ChangeNotifierProvider<BookingRecordsProvider>.value(
          value: BookingRecordsProvider(),
        ),
        // Room Details' Room Services.
        ChangeNotifierProvider<RoomServiceRecordsProvider>.value(
          value: RoomServiceRecordsProvider(),
        ),
        ChangeNotifierProvider<SubStaffProvider>.value(
          value: SubStaffProvider(),
        ),
        // Booking Details' Orders and its New Order dialog.
        ChangeNotifierProvider<InvoicesProvider>.value(
          value: InvoicesProvider(),
        ),
        ChangeNotifierProvider<OrdersProvider>.value(value: OrdersProvider()),
        // Extra Services' Order Service picker.
        ChangeNotifierProvider<ServicesProvider>.value(
          value: ServicesProvider(),
        ),
        ChangeNotifierProvider<DataProvider>.value(value: DataProvider()),
        ChangeNotifierProvider<SubscriptionProvider>.value(
          value: SubscriptionProvider(),
        ),
        // The desktop hotel frame's drawer badge.
        ChangeNotifierProvider<NotificationProvider>(
          create: (_) => NotificationProvider(),
        ),
        // The receipt page's header and remark follow its template.
        ChangeNotifierProvider<DocumentTemplateProvider>.value(
          value: DocumentTemplateProvider(),
        ),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        // As in main.dart.
        theme: ThemeData(
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            centerTitle: true,
            elevation: 0,
            toolbarHeight: 80,
          ),
          scaffoldBackgroundColor: Colors.white,
          fontFamily: appFontFamily,
          primaryColor: const Color.fromRGBO(25, 43, 117, 1),
        ),
        home: page,
      ),
    ),
  );
  await settle(tester);
}

// pumpAndSettle can wait forever on a spinner, so pump a fixed time.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

// Scrolls every vertical list on screen to its end, a screen at a time,
// so rows built lazily are laid out too.
Future<void> scrollToEnd(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    final scrollables = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    if (scrollables.evaluate().isEmpty) return;
    var moved = false;
    for (final element in scrollables.evaluate().toList()) {
      final state = (element as StatefulElement).state as ScrollableState;
      final position = state.position;
      if (position.pixels < position.maxScrollExtent) {
        position.jumpTo(
          (position.pixels + position.viewportDimension * 0.8).clamp(
            0,
            position.maxScrollExtent,
          ),
        );
        moved = true;
      }
    }
    await tester.pump(const Duration(milliseconds: 50));
    if (!moved) return;
  }
}

// A page with one button that runs [open], for dialogs.
Widget dialogHost(Future<void> Function(BuildContext context) open) {
  return Scaffold(
    body: Center(
      child: Builder(
        builder:
            (context) => TextButton(
              onPressed: () => open(context),
              child: const Text('open'),
            ),
      ),
    ),
  );
}

Future<void> openDialog(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await settle(tester);
}
