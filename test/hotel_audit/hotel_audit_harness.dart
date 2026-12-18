import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_current_department/temp_current_department.dart';
import 'package:stockall/classes/temp_current_shop/temp_current_shop.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/department_current/current_department_func.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/main_database.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/local_database/shop_current/current_shop_func.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/user_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Shared set-up for the hotel audit tests (test/hotel_audit/*_test.dart).
// Not a test file itself (no _test suffix).
//
// Real Hive boxes in a temp folder, Supabase pointed at localhost and the
// app offline (the connectivity plugin isn't mocked, so isOnline() falls
// back to isConnected = false and never looks anything up). A Gold-like
// shop with Manage Hotel and Manage Departments on, the departments
// Reception, Bar, Kitchen and Laundry, three rooms with daily rates, a
// saved customer, and the four roles with the access lists ASSUMED in
// the audit (Alex to confirm against public.permissions).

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

const auditShopId = 1;

final reception = DepartmentClass(
  uuid: 'dept-reception',
  createdAt: DateTime.utc(2026),
  shopId: auditShopId,
  name: 'Reception',
);
final bar = DepartmentClass(
  uuid: 'dept-bar',
  createdAt: DateTime.utc(2026),
  shopId: auditShopId,
  name: 'Bar',
);
final kitchen = DepartmentClass(
  uuid: 'dept-kitchen',
  createdAt: DateTime.utc(2026),
  shopId: auditShopId,
  name: 'Kitchen',
);
final laundry = DepartmentClass(
  uuid: 'dept-laundry',
  createdAt: DateTime.utc(2026),
  shopId: auditShopId,
  name: 'Laundry',
);
final allDepartments = [reception, bar, kitchen, laundry];

const room101 = 'room-101';
const room102 = 'room-102';
const room201 = 'room-201';
const savedCustomerUuid = 'cust-saved';

RoomPriceClass dailyPrice(String roomUuid, double value) => RoomPriceClass(
  uuid: 'price-$roomUuid-daily',
  roomUuid: roomUuid,
  unit: RoomPriceUnit.daily,
  priceValue: value,
  createdAt: DateTime.utc(2026),
);

RoomClass auditRoom(String uuid, String name, double daily) => RoomClass(
  uuid: uuid,
  shopId: auditShopId,
  name: name,
  pricesList: [dailyPrice(uuid, daily)],
  createdAt: DateTime.utc(2026),
);

TempCustomersClass savedCustomer() => TempCustomersClass(
  uuid: savedCustomerUuid,
  name: 'Ngozi Saved',
  email: '',
  phone: '08000000000',
  address: '',
  city: '',
  state: '',
  dateAdded: DateTime.utc(2026),
  shopId: auditShopId,
  departmentName: null,
  departmentUuid: null,
  balance: 50000,
  cashReward: 0,
);

// The shop. Sessions off unless [sessions]; [perDept] is
// sessionPerDepartment (only used when Manage Departments is on);
// [controlled] null means every record type is controlled.
TempShopClass auditShop({
  bool sessions = false,
  bool perDept = true,
  List<String>? controlled,
  bool manageDepartments = true,
  bool manageServices = false,
  bool manageCustomerAccount = true,
}) => TempShopClass(
  shopId: auditShopId,
  createdAt: DateTime.utc(2026),
  userId: 'owner-1',
  name: 'Gold Hotel',
  currency: 'NGN',
  isVerified: true,
  applyVAT: false,
  manageInventoryStorage: false,
  wholeSale: false,
  manageDepartments: manageDepartments,
  printSalesDocket: false,
  closeSaleTimeString: null,
  trackCart: false,
  accessPin: null,
  manageProductions: false,
  manageProductionsStorage: false,
  manageProductionItems: false,
  customerPercentageReward: 0,
  manageCustomerReward: false,
  manageCustomerAccount: manageCustomerAccount,
  manageHotel: true,
  manageServices: manageServices,
  enableBusinessSessions: sessions,
  sessionPerDepartment: perDept,
  sessionControlledRecords: controlled,
);

void useShop(TempShopClass shop) {
  ShopProvider().userShops = [shop];
}

//
// Roles (ASSUMED access lists: see the audit's walkthrough table)
//

enum AuditRole { owner, manager, receptionist, waiter }

List<String> hotelPermissions() {
  final a = Authorizations();
  return [
    a.viewRooms,
    a.createRooms,
    a.updateRooms,
    a.deleteRooms,
    a.manageRoomAvailability,
    a.updateRoomHousekeeping,
    a.assignRoomAttendants,
    a.createRoomCategories,
    a.updateRoomCategories,
    a.deleteRoomCategories,
    a.viewRoomAttendants,
    a.createRoomAttendants,
    a.updateRoomAttendants,
    a.deleteRoomAttendants,
    a.viewBookings,
    a.createBookings,
    a.updateBookings,
    a.deleteBookings,
    a.checkInBookings,
    a.checkOutBookings,
    a.cancelBookings,
    a.applyBookingDiscount,
    a.manageBookingPayments,
    a.manageBookingExtraServices,
    a.manageBookingRoomServices,
    a.printBookingDetails,
    a.viewHotelReport,
    a.toggleManageHotel,
    a.restrictRoomOrders,
    a.manageRoomSettings,
  ];
}

List<String> accessFor(AuditRole role) {
  final a = Authorizations();
  switch (role) {
    case AuditRole.owner:
      return [
        ...hotelPermissions(),
        a.makeSale,
        a.manageOrders,
        a.addOrders,
        a.deleteSale,
        a.deleteInvoice,
        a.deleteOrders,
        a.viewAllDepartments,
        a.openCloseBusiness,
        a.manageBusinessSessionSettings,
        a.viewReports,
        a.addServices,
        a.updateServiceStatus,
        a.addCustomer,
      ];
    case AuditRole.manager:
      // "All hotel permissions" plus what running the floor needs.
      return [
        ...hotelPermissions(),
        a.makeSale,
        a.viewAllDepartments,
        a.openCloseBusiness,
        a.viewReports,
        a.updateServiceStatus,
      ];
    case AuditRole.receptionist:
      // Bookings, payments, check-in/out, rooms view, availability.
      return [
        a.viewBookings,
        a.createBookings,
        a.updateBookings,
        a.cancelBookings,
        a.checkInBookings,
        a.checkOutBookings,
        a.manageBookingPayments,
        a.viewRooms,
        a.manageRoomAvailability,
      ];
    case AuditRole.waiter:
      // Make Sale (room orders are Make Sale in code), View Bookings.
      // The Services migration adds Update Service Status to every
      // Make Sale holder.
      return [a.makeSale, a.viewBookings, a.updateServiceStatus];
  }
}

String roleName(AuditRole role) => switch (role) {
  AuditRole.owner => 'Owner',
  AuditRole.manager => 'Manager',
  AuditRole.receptionist => 'Receptionist',
  AuditRole.waiter => 'Waiter',
};

// Logs [role] in (offline) and makes [department] its current one.
// Owner and Manager can view all departments; the others are assigned to
// [department] only.
Future<void> loginAs(AuditRole role, {DepartmentClass? department}) async {
  final viewAll =
      role == AuditRole.owner || role == AuditRole.manager;
  await LoggedInUserFunc().insertLoggedInUser(
    LoggedInUser(
      loggedInUser: TempUserClass(
        userId: 'user-${role.name}',
        password: '',
        name: roleName(role),
        email: '',
        role: roleName(role),
        departmentUuids: viewAll || department == null ? const [] : [department.uuid],
        access: accessFor(role),
      ),
    ),
  );
  await UserProvider().fetchCurrentUserOffline();
  DepartmentProvider().departments =
      viewAll || department == null ? [...allDepartments] : [department];
  await CurrentDepartmentFunc().clearCurrentDepartment();
  if (department != null) {
    await CurrentDepartmentFunc().createCurrentDepartment(
      TempCurrentDepartment(currentDepartmentId: department.uuid),
    );
  }
}

//
// Sessions (provider cache = what this device believes)
//

BusinessSessionProvider get sessions => BusinessSessionProvider();

Future<BusinessSession> openScope(DepartmentClass? dept) async {
  final s = await sessions.openSession(
    shopId: auditShopId,
    departmentUuid: dept?.uuid,
    departmentName: dept?.name,
  );
  return s!;
}

Future<BusinessSession> closeScope(BusinessSession s) async {
  return (await sessions.closeSession(
    session: s,
    allowAutoImmediateOpen: false,
  ))!;
}

void resetSessions() => sessions.clearSessions();

//
// Bookings
//

var _n = 0;
String nextUuid(String prefix) =>
    '$prefix-${++_n}-0000-0000-0000-000000000000';

var _bookingSeq = 0;

// A full-time booking of [roomUuid] for [nights] nights at [rate] a night,
// starting [startIn] from now (negative = already started). Without
// [startIn] each booking gets its own dates (4 days apart), so bookings
// made by different tests never clash.
BookingRecord auditBooking({
  String roomUuid = room101,
  String roomName = 'Room 101',
  Duration? startIn,
  int nights = 2,
  double rate = 50000,
  int status = BookingStatus.reserved,
  DepartmentClass? department,
  String? customerUuid = savedCustomerUuid,
  String? customerName = 'Ngozi Saved',
}) {
  final seq = ++_bookingSeq;
  final start = DateTime.now().add(startIn ?? Duration(days: 1 + 4 * seq));
  return BookingRecord(
    uuid: nextUuid('bk'),
    shopId: auditShopId,
    roomUuid: roomUuid,
    roomName: roomName,
    customerUuid: customerUuid,
    customerName: customerName,
    start: start,
    end: start.add(Duration(days: nights)),
    bookingType: BookingType.fullTime,
    billedHours: 24 * nights,
    rateUnit: RoomPriceUnit.daily,
    ratePriceUuid: 'price-$roomUuid-daily',
    rateValue: rate,
    subtotal: rate * nights,
    amount: rate * nights,
    status: status,
    departmentUuid: department?.uuid,
    departmentName: department?.name,
    createdAt: DateTime.now(),
  );
}

List<PaymentEntry> cash(double amount) => [
  PaymentEntry(method: PaymentMethods.cash, amount: amount),
];

BookingRecordsProvider get bookingsProvider => BookingRecordsProvider();

BookingRecord storedBooking(String uuid) =>
    bookingsProvider.bookingByUuid(uuid)!;

//
// Set-up
//

// [httpClient]: a fake server, for the upload tests.
Future<void> setUpHotelAudit({
  TempShopClass? shop,
  http.Client? httpClient,
}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dir = Directory.systemTemp.createTempSync('stockall_hotel_audit');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (MethodCall methodCall) async => dir.path,
      );
  try {
    await Supabase.initialize(
      url: 'http://localhost',
      anonKey: 'test-anon-key',
      httpClient: httpClient,
      authOptions: FlutterAuthClientOptions(
        localStorage: const EmptyLocalStorage(),
        pkceAsyncStorage: _MemoryAsyncStorage(),
        detectSessionInUri: false,
        autoRefreshToken: false,
      ),
    );
  } catch (_) {}
  ConnectivityProvider().isConnected = false;
  await MainDatabase().initHive();
  await CurrentShopFunc().currentShopBox.add(
    TempCurrentShop(currentShopId: auditShopId),
  );
  useShop(shop ?? auditShop());
  // A plan that includes Manage Hotel (isHotelOn checks shop and plan).
  SubscriptionProvider().subscription = SubscriptionClass(
    plan: 5,
    oldPlan: 5,
    email: '',
  );
  CustomersProvider().customers = [savedCustomer()];
  final rooms = [
    auditRoom(room101, 'Room 101', 50000),
    auditRoom(room102, 'Room 102', 50000),
    auditRoom(room201, 'Suite 201', 120000),
  ];
  // In Hive too: housekeeping changes reload the rooms from the box.
  await RoomsFunc().insertAll(rooms);
  RoomsProvider().roomsMain = [...rooms];
  await loginAs(AuditRole.owner);
}

void tearDownHotelAudit() {
  // Stops the room status timer and the session schedule timer.
  RoomsProvider().clearRooms();
  BusinessSessionProvider().clearSessions();
}

// A cart line (one Soda) for the open-cart checks: only its presence
// matters there.
TempCartItem auditCartLine() => TempCartItem(
  item: TempProductClass(
    uuid: 'soda-1',
    name: 'Soda',
    shopId: auditShopId,
    unit: 'Each',
    isRefundable: false,
    costPrice: 300,
    sellingPrice: 500,
    quantity: 50,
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
  ),
  itemUuid: 'soda-1',
  quantity: 1,
  discount: null,
  addToStock: false,
  setTotalPrice: false,
  useWholeSalePrice: false,
  useGroupQuantity: false,
  qttyPerGroup: null,
  isVoid: false,
  uuid: nextUuid('line'),
  unitUuid: null,
  priceUuid: null,
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: null,
  isPercentageWastage: null,
  wastageAmount: null,
);

// A Make Sales cart (in memory) with [lines] lines; [department] its own
// department, or none (as Make Sales creates it).
TempMainCart auditMainCart(
  String id, {
  required int lines,
  DepartmentClass? department,
}) => TempMainCart(
  mainCartId: id,
  cartQueue: [
    TempCart(
      tempCartItems: null,
      comment: null,
      timeOfDay: null,
      hasPrintedDocket: false,
      subStaffName: null,
      customDate: null,
      departmentName: department?.name,
      departmentUuid: department?.uuid,
      staffId: 'staff-audit',
      staffName: 'Audit',
      cartItems: [for (var i = 0; i < lines; i++) auditCartLine()],
      cartItemTypeIndex: 1,
      id: '$id-cart',
      orderUuidEdit: null,
    ),
  ],
);
