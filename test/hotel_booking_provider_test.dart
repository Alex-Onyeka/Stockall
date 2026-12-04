import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/classes/temp_current_shop/temp_current_shop.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_main_receipt/unsynced/created_receipts/created_receipts.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/local_database/booking_records/booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/created/created_booking_records_func.dart';
import 'package:stockall/local_database/customer_account_receipts/customer_account_receipts_func.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/main_database.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/created/created_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/rejected/rejected_receipts_func.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/local_database/shop_current/current_shop_func.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/user_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// BookingRecordsProvider against real Hive boxes (temp directory),
// offline: create with payment, cancel with refund, deleting a booking
// receipt and the amount-paid repair. The server side of the repair is
// passed in through applyAmountPaidRepair.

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

final provider = BookingRecordsProvider();
var _n = 0;

// A full-time booking of Room 101 starting tomorrow, ₦100,000.
BookingRecord newBooking() {
  _n++;
  final start = DateTime.now().add(Duration(days: 1 + _n * 3));
  return BookingRecord(
    uuid: 'b-$_n-0000-0000-0000-000000000000',
    shopId: 1,
    roomUuid: 'room-1',
    roomName: 'Room 101',
    customerUuid: 'cust-1',
    customerName: 'Bola',
    start: start,
    end: start.add(const Duration(days: 2)),
    bookingType: BookingType.fullTime,
    billedHours: 48,
    subtotal: 100000,
    amount: 100000,
    createdAt: DateTime.now(),
  );
}

List<TempMainReceipt> queuedReceiptsOf(String bookingUuid) =>
    CreatedReceiptsFunc()
        .getReceipts()
        .map((c) => c.receipt)
        .where((r) => r.bookingUuid == bookingUuid)
        .toList();

BookingRecord stored(String uuid) =>
    BookingRecordsFunc().getAll().firstWhere((b) => b.uuid == uuid);

List<PaymentEntry> cash(double amount) => [
  PaymentEntry(method: PaymentMethods.cash, amount: amount),
];

Future<BookingRecord> bookWithPayment(double amount) async {
  final result = await provider.createBookingWithPayment(
    booking: newBooking(),
    entries: cash(amount),
  );
  expect(result.isOk, isTrue, reason: result.error);
  return result.booking!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('stockall_hotel_provider');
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
        manageCustomerAccount: false,
        manageHotel: true,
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
          access: const [],
        ),
      ),
    );
    await UserProvider().fetchCurrentUserOffline();
    RoomsProvider().roomsMain = [
      RoomClass(
        uuid: 'room-1',
        shopId: 1,
        name: 'Room 101',
        createdAt: DateTime.utc(2026),
      ),
    ];
  });

  tearDownAll(() {
    // Stops the room status timer.
    RoomsProvider().clearRooms();
  });

  group('create with payment', () {
    test('saves the booking, the payment receipt and the amount paid', () async {
      final booking = await bookWithPayment(40000);
      expect(stored(booking.uuid).paid, 40000);
      expect(CreatedBookingRecordsFunc().contains(booking.uuid), isTrue);
      final receipts = queuedReceiptsOf(booking.uuid);
      expect(receipts, hasLength(1));
      expect(receipts.single.salesTypeIndex, BookingReceiptType.payment);
      expect(receipts.single.getTotalRevenue(), 40000);
      expect(receipts.single.balance, 60000);
    });

    test('without a payment: no receipt, nothing paid', () async {
      final result = await provider.createBookingWithPayment(
        booking: newBooking(),
      );
      expect(result.isOk, isTrue);
      expect(stored(result.booking!.uuid).paid, 0);
      expect(queuedReceiptsOf(result.booking!.uuid), isEmpty);
    });

    test('a payment above the amount saves nothing', () async {
      final booking = newBooking();
      final result = await provider.createBookingWithPayment(
        booking: booking,
        entries: cash(150000),
      );
      expect(result.isOk, isFalse);
      expect(
        result.error,
        'The payment can\'t be more than the balance on the booking.',
      );
      expect(
        BookingRecordsFunc().getAll().where((b) => b.uuid == booking.uuid),
        isEmpty,
      );
      expect(queuedReceiptsOf(booking.uuid), isEmpty);
    });
  });

  group('cancel with refund', () {
    test('cancels, saves the refund receipt, then lowers the amount paid', () async {
      final booking = await bookWithPayment(40000);
      final result = await provider.cancelWithRefund(
        booking: stored(booking.uuid),
        reason: 'Changed plans',
        refundAmount: 15000,
      );
      expect(result.isOk, isTrue, reason: result.error);
      final after = stored(booking.uuid);
      expect(after.isCancelled, isTrue);
      expect(after.cancelReason, 'Changed plans');
      expect(after.paid, 25000);
      final refund = queuedReceiptsOf(booking.uuid).singleWhere(
        (r) => r.salesTypeIndex == BookingReceiptType.refund,
      );
      expect(refund.getTotalRevenue(), -15000);
    });

    test('a refund above what was paid changes nothing', () async {
      final booking = await bookWithPayment(10000);
      final result = await provider.cancelWithRefund(
        booking: stored(booking.uuid),
        refundAmount: 20000,
      );
      expect(result.isOk, isFalse);
      expect(result.error, 'The refund can\'t be more than what was paid.');
      expect(stored(booking.uuid).holdsRoom, isTrue);
      expect(stored(booking.uuid).paid, 10000);
      expect(queuedReceiptsOf(booking.uuid), hasLength(1));
    });
  });

  group('deleting a booking receipt', () {
    test('deleting the refund puts its amount back', () async {
      final booking = await bookWithPayment(40000);
      await provider.cancelWithRefund(
        booking: stored(booking.uuid),
        refundAmount: 15000,
      );
      final refund = queuedReceiptsOf(booking.uuid).singleWhere(
        (r) => r.salesTypeIndex == BookingReceiptType.refund,
      );
      expect(await provider.deleteBookingReceipt(refund), 1);
      expect(stored(booking.uuid).paid, 40000);
      expect(queuedReceiptsOf(booking.uuid), hasLength(1));
    });

    test('a payment can\'t go while refunds would then exceed payments', () async {
      final booking = await bookWithPayment(40000);
      await provider.cancelWithRefund(
        booking: stored(booking.uuid),
        refundAmount: 15000,
      );
      final payment = queuedReceiptsOf(booking.uuid).singleWhere(
        (r) => r.salesTypeIndex == BookingReceiptType.payment,
      );
      expect(provider.deleteBlockedReason(payment), contains('refund'));
      expect(await provider.deleteBookingReceipt(payment), 0);
      expect(stored(booking.uuid).paid, 25000);
      expect(queuedReceiptsOf(booking.uuid), hasLength(2));
    });

    test('a payment with no refunds can go', () async {
      final booking = await bookWithPayment(40000);
      final payment = queuedReceiptsOf(booking.uuid).single;
      expect(provider.deleteBlockedReason(payment), isNull);
      expect(await provider.deleteBookingReceipt(payment), 1);
      expect(stored(booking.uuid).paid, 0);
    });

    test('a deleted rejected receipt leaves the rejected list', () async {
      final booking = await bookWithPayment(40000);
      final payment = queuedReceiptsOf(booking.uuid).single;
      await RejectedReceiptsFunc().add(payment.uuid!);
      expect(await provider.deleteBookingReceipt(payment), 1);
      expect(RejectedReceiptsFunc().contains(payment.uuid!), isFalse);
    });
  });

  group('repairAmountPaid', () {
    test('a receipt saved before the amount (app stopped) is counted', () async {
      final booking = await bookWithPayment(40000);
      // As if the app stopped after the receipt, before the amount.
      await provider.updateBooking(
        stored(booking.uuid).copyWith(amountPaid: 0),
        sync: false,
      );
      expect(stored(booking.uuid).paid, 0);
      final changed = await provider.applyAmountPaidRepair({
        booking.uuid,
      }, const []);
      expect(changed, 1);
      expect(stored(booking.uuid).paid, 40000);
    });

    test('server receipts from other devices are added; no change, no write', () async {
      final booking = await bookWithPayment(40000);
      final local = queuedReceiptsOf(booking.uuid).single;
      final otherDevice = buildBookingPaymentReceipt(
        booking: stored(booking.uuid),
        entries: cash(20000),
        uuid: 'other-device-payment-${booking.uuid}',
        createdAt: DateTime.now(),
        staffId: 'staff-b',
        staffName: 'Bayo',
      );
      expect(
        await provider.applyAmountPaidRepair({booking.uuid}, [otherDevice]),
        1,
      );
      expect(stored(booking.uuid).paid, 60000);
      // The local receipt has reached the server too: still 60,000.
      expect(
        await provider.applyAmountPaidRepair({booking.uuid}, [
          otherDevice,
          local,
        ]),
        0,
      );
      expect(stored(booking.uuid).paid, 60000);
    });
  });

  // Sales made from a booking (Booking Details' New Order) carry its uuid
  // too, but are sales (type 1), not payments on it.
  group('a sale linked to a booking is not a booking payment', () {
    TempMainReceipt sale(String uuid, String bookingUuid) => TempMainReceipt(
      uuid: uuid,
      barcode: '123456789012',
      createdAt: DateTime.now(),
      shopId: 1,
      staffId: 'staff-a',
      staffName: 'Ada',
      paymentMethod: PaymentMethods.cash,
      bank: 0,
      cashAlt: 15000,
      customerAccount: 0,
      isInvoice: false,
      salesTypeIndex: 1,
      departmentName: null,
      departmentUuidNew: null,
      cartName: null,
      subStaffName: null,
      comment: null,
      bookingUuid: bookingUuid,
    );

    // Saved and queued on this device, as checkout does.
    Future<TempMainReceipt> queueSale(String uuid, String bookingUuid) async {
      final r = sale(uuid, bookingUuid);
      await MainReceiptFunc().createReceipt(r);
      await CreatedReceiptsFunc().createReceipts(CreatedReceipts(receipt: r));
      await ReceiptsProvider().loadReceiptsOffline(1);
      return r;
    }

    test('not in the booking\'s payments; not counted by the repair', () async {
      final booking = await bookWithPayment(40000);
      final local = await queueSale('sale-local-${booking.uuid}', booking.uuid);
      final payments = provider.receiptsForBooking(booking.uuid);
      expect(payments.map((r) => r.uuid), isNot(contains(local.uuid)));
      expect(payments, hasLength(1));
      // A sale from the server too: still only the 40,000 payment.
      expect(
        await provider.applyAmountPaidRepair({booking.uuid}, [
          sale('sale-server-${booking.uuid}', booking.uuid),
          ...queuedReceiptsOf(
            booking.uuid,
          ).where((r) => r.isBookingReceipt),
        ]),
        0,
      );
      expect(stored(booking.uuid).paid, 40000);
      // The server copy isn't listed either.
      expect(
        provider
            .receiptsForBooking(booking.uuid)
            .map((r) => r.uuid),
        isNot(contains('sale-server-${booking.uuid}')),
      );
    });

    test('a queued sale doesn\'t mark its booking for repair', () async {
      final booking = await bookWithPayment(10000);
      // Only the payment marks it.
      expect(provider.bookingsWithQueuedReceipts(), contains(booking.uuid));
      final onlySales = newBooking();
      await provider.createBooking(onlySales, sync: false);
      await queueSale('sale-only-${onlySales.uuid}', onlySales.uuid);
      expect(
        provider.bookingsWithQueuedReceipts(),
        isNot(contains(onlySales.uuid)),
      );
    });
  });

  group('edit and check-out use the stored booking', () {
    test('editBooking keeps a payment saved after the form opened', () async {
      final booking = await bookWithPayment(10000);
      final formCopy = stored(booking.uuid).copyWith();
      await provider.addPayment(
        booking: stored(booking.uuid),
        entries: cash(20000),
      );
      final result = await provider.editBooking(
        formCopy.copyWith(comment: 'Late arrival'),
      );
      expect(result.isOk, isTrue, reason: result.error);
      expect(stored(booking.uuid).paid, 30000);
      expect(stored(booking.uuid).comment, 'Late arrival');
    });

    test('editBooking refuses a booking cancelled since the form opened', () async {
      final booking = await bookWithPayment(10000);
      final formCopy = stored(booking.uuid).copyWith();
      await provider.cancelWithRefund(booking: stored(booking.uuid));
      final result = await provider.editBooking(formCopy);
      expect(result.isOk, isFalse);
      expect(result.error, 'Only an active booking can be changed.');
      expect(stored(booking.uuid).isCancelled, isTrue);
    });

    test('checkOut keeps the stored amount paid', () async {
      // Started an hour ago, so it can be checked out.
      final start = DateTime.now().subtract(const Duration(hours: 1));
      final result = await provider.createBookingWithPayment(
        booking: newBooking().copyWith(
          start: start,
          end: start.add(const Duration(days: 1)),
        ),
        entries: cash(10000),
      );
      final booking = result.booking!;
      final shown = stored(booking.uuid).copyWith();
      await provider.addPayment(
        booking: stored(booking.uuid),
        entries: cash(5000),
      );
      final out = await provider.checkOut(shown);
      expect(out.isOk, isTrue, reason: out.error);
      expect(stored(booking.uuid).status, BookingStatus.checkedOut);
      expect(stored(booking.uuid).paid, 15000);
    });

    // Started an hour ago, 3 days at 30,000/day, with [paid] paid.
    Future<BookingRecord> dailyStay(double paid) async {
      final start = DateTime.now().subtract(const Duration(hours: 1));
      final result = await provider.createBookingWithPayment(
        booking: newBooking().copyWith(
          start: start,
          end: start.add(const Duration(days: 3)),
          rateUnit: RoomPriceUnit.daily,
          ratePriceUuid: 'daily',
          rateName: 'Daily',
          rateValue: 30000,
          billedHours: 72,
          subtotal: 90000,
          amount: 90000,
        ),
        entries: cash(paid),
      );
      expect(result.isOk, isTrue, reason: result.error);
      return result.booking!;
    }

    test('checkOut owing: saves the amount for the time stayed', () async {
      final booking = await dailyStay(10000);
      final out = await provider.checkOut(stored(booking.uuid));
      expect(out.isOk, isTrue, reason: out.error);
      final saved = stored(booking.uuid);
      expect(saved.status, BookingStatus.checkedOut);
      // An hour stayed = 1 day on full-time.
      expect(saved.billedHours, 24);
      expect(saved.subtotal, 30000);
      expect(saved.amount, 30000);
      expect(saved.paid, 10000);
      expect(bookingBalance(saved), 20000);
      expect(saved.end.isBefore(booking.end), isTrue);
    });

    test('checkOut never goes below what was paid', () async {
      final booking = await dailyStay(50000);
      final out = await provider.checkOut(stored(booking.uuid));
      expect(out.isOk, isTrue, reason: out.error);
      final saved = stored(booking.uuid);
      expect(saved.amount, 50000);
      expect(saved.subtotal, 30000);
      expect(bookingBalance(saved), 0);
    });
  });

  group('changing the customer', () {
    // Manage Customer Account on (with a plan that allows it) and Bola
    // (cust-1) with money on their account, for this group only.
    setUp(() {
      final shop = ShopProvider().userShops.first;
      shop.manageCustomerAccount = true;
      SubscriptionProvider().subscription = SubscriptionClass(
        plan: 5,
        oldPlan: 5,
        email: '',
      );
      CustomersProvider().customers = [
        TempCustomersClass(
          uuid: 'cust-1',
          name: 'Bola',
          email: '',
          phone: '',
          address: '',
          city: '',
          state: '',
          dateAdded: DateTime.utc(2026),
          shopId: 1,
          departmentName: null,
          departmentUuid: null,
          balance: 500000,
          cashReward: 0,
        ),
      ];
    });
    tearDown(() {
      ShopProvider().userShops.first.manageCustomerAccount = false;
      SubscriptionProvider().subscription = null;
      CustomersProvider().customers = [];
    });

    // Paid 30,000 from Bola's account and 10,000 cash.
    Future<BookingRecord> paidPartlyFromAccount() async {
      final result = await provider.createBookingWithPayment(
        booking: newBooking(),
        entries: [
          PaymentEntry(method: PaymentMethods.account, amount: 30000),
          PaymentEntry(method: PaymentMethods.cash, amount: 10000),
        ],
      );
      expect(result.isOk, isTrue, reason: result.error);
      return result.booking!;
    }

    test('the refund amount is what was paid from the account', () async {
      final booking = await paidPartlyFromAccount();
      expect(provider.accountRefundFor(stored(booking.uuid)), 30000);
      expect(provider.canRefundToAccount(stored(booking.uuid)), isTrue);
    });

    test('remove with refund: one type 5 Account refund, payments kept, '
        'customer cleared', () async {
      final booking = await paidPartlyFromAccount();
      final payment = queuedReceiptsOf(booking.uuid).single;
      final result = await provider.removeCustomer(
        stored(booking.uuid),
        refundAccount: true,
      );
      expect(result.isOk, isTrue, reason: result.error);
      final saved = stored(booking.uuid);
      expect(saved.customerUuid, isNull);
      expect(saved.customerName, isNull);
      expect(saved.paid, 10000);
      final receipts = queuedReceiptsOf(booking.uuid);
      expect(receipts.map((r) => r.uuid), contains(payment.uuid));
      final refund = receipts.singleWhere(
        (r) => r.salesTypeIndex == BookingReceiptType.refund,
      );
      expect(refund.uuid, result.receipt!.uuid);
      expect(refund.customerAccount, -30000);
      expect(refund.paymentMethod, PaymentMethods.account);
      // Made while Bola was still on the booking.
      expect(refund.customerUuid, 'cust-1');
      // Credited back to Bola's account: one new add-to-balance record.
      final credits = CustomerAccountReceiptsFunc()
          .getCustomerAccountReceipts()
          .where((a) => a.receiptUuid == refund.uuid)
          .toList();
      expect(credits, hasLength(1));
      expect(credits.single.isAdd, isTrue);
      expect(credits.single.isBalance, isTrue);
      expect(credits.single.amount, 30000);
      expect(credits.single.customerUuid, 'cust-1');
    });

    test('remove without refund: only the customer goes', () async {
      final booking = await paidPartlyFromAccount();
      final result = await provider.removeCustomer(stored(booking.uuid));
      expect(result.isOk, isTrue, reason: result.error);
      expect(result.receipt, isNull);
      expect(stored(booking.uuid).customerUuid, isNull);
      expect(stored(booking.uuid).paid, 40000);
      expect(queuedReceiptsOf(booking.uuid), hasLength(1));
    });

    test('nothing paid from the account: no refund even if asked', () async {
      final booking = await bookWithPayment(20000);
      final result = await provider.removeCustomer(
        stored(booking.uuid),
        refundAccount: true,
      );
      expect(result.isOk, isTrue, reason: result.error);
      expect(result.receipt, isNull);
      expect(stored(booking.uuid).paid, 20000);
    });

    test('then add another: saved or temporary', () async {
      final booking = await bookWithPayment(20000);
      // Not while one is on the booking.
      expect(
        (await provider.setCustomer(
          booking.uuid,
          customerName: 'Chidi',
        )).isOk,
        isFalse,
      );
      await provider.removeCustomer(stored(booking.uuid));
      var result = await provider.setCustomer(
        booking.uuid,
        customerUuid: 'cust-2',
        customerName: 'Chidi',
      );
      expect(result.isOk, isTrue, reason: result.error);
      expect(stored(booking.uuid).customerUuid, 'cust-2');
      expect(stored(booking.uuid).customerName, 'Chidi');
      await provider.removeCustomer(stored(booking.uuid));
      result = await provider.setCustomer(
        booking.uuid,
        customerName: '  Walk-in Guest ',
      );
      expect(result.isOk, isTrue, reason: result.error);
      expect(stored(booking.uuid).customerUuid, isNull);
      expect(stored(booking.uuid).customerName, 'Walk-in Guest');
    });

    test('a cancelled booking\'s customer can\'t change', () async {
      final booking = await bookWithPayment(20000);
      await provider.cancelWithRefund(booking: stored(booking.uuid));
      final result = await provider.removeCustomer(stored(booking.uuid));
      expect(result.isOk, isFalse);
      expect(
        result.error,
        'Only an active booking\'s customer can be changed.',
      );
      expect(stored(booking.uuid).customerUuid, 'cust-1');
    });

    test('editBooking keeps a customer change made after the form opened',
        () async {
      final booking = await bookWithPayment(20000);
      final formCopy = stored(booking.uuid).copyWith();
      await provider.removeCustomer(stored(booking.uuid));
      final result = await provider.editBooking(
        formCopy.copyWith(comment: 'Late arrival'),
      );
      expect(result.isOk, isTrue, reason: result.error);
      expect(stored(booking.uuid).customerUuid, isNull);
      expect(stored(booking.uuid).customerName, isNull);
      expect(stored(booking.uuid).comment, 'Late arrival');
    });
  });

  group('room service', () {
    BookingRoomService service(String uuid, {String note = 'Cleaning'}) =>
        BookingRoomService(
          uuid: uuid,
          time: DateTime.now(),
          note: note,
          subStaffUuid: 'sub-1',
          subStaffName: 'Chiamaka',
          createdAt: DateTime.now(),
        );

    test('add, edit in place, then remove; the booking is queued', () async {
      final booking = await bookWithPayment(10000);
      var result = await provider.saveRoomService(
        booking.uuid,
        service('rs-1'),
      );
      expect(result.isOk, isTrue, reason: result.error);
      await provider.saveRoomService(booking.uuid, service('rs-2'));
      await provider.saveRoomService(
        booking.uuid,
        service('rs-1', note: 'Fresh towels'),
      );
      expect(stored(booking.uuid).getRoomServices().map((r) => r.note), [
        'Fresh towels',
        'Cleaning',
      ]);
      // Still a pending create, so the create is replaced.
      expect(
        CreatedBookingRecordsFunc().getAll().any(
          (c) =>
              c.booking.uuid == booking.uuid &&
              c.booking.getRoomServices().length == 2,
        ),
        isTrue,
      );
      result = await provider.removeRoomService(booking.uuid, 'rs-1');
      expect(result.isOk, isTrue, reason: result.error);
      expect(stored(booking.uuid).getRoomServices().map((r) => r.uuid), [
        'rs-2',
      ]);
    });

    test('keeps the amount paid saved since the page opened', () async {
      final booking = await bookWithPayment(10000);
      await provider.addPayment(
        booking: stored(booking.uuid),
        entries: cash(20000),
      );
      await provider.saveRoomService(booking.uuid, service('rs-1'));
      expect(stored(booking.uuid).paid, 30000);
    });

    test('a cancelled booking refuses changes', () async {
      final booking = await bookWithPayment(10000);
      await provider.saveRoomService(booking.uuid, service('rs-1'));
      await provider.cancelWithRefund(booking: stored(booking.uuid));
      final add = await provider.saveRoomService(
        booking.uuid,
        service('rs-2'),
      );
      final remove = await provider.removeRoomService(booking.uuid, 'rs-1');
      const cancelled =
          'This booking is cancelled, so its room service can\'t be changed.';
      expect(add.isOk, isFalse);
      expect(add.error, cancelled);
      expect(remove.isOk, isFalse);
      expect(remove.error, cancelled);
      expect(stored(booking.uuid).getRoomServices().single.uuid, 'rs-1');
    });

    test('editBooking keeps room service added after the form opened', () async {
      final booking = await bookWithPayment(10000);
      final formCopy = stored(booking.uuid).copyWith();
      await provider.saveRoomService(booking.uuid, service('rs-1'));
      final result = await provider.editBooking(
        formCopy.copyWith(comment: 'Late arrival'),
      );
      expect(result.isOk, isTrue, reason: result.error);
      expect(stored(booking.uuid).getRoomServices().single.uuid, 'rs-1');
      expect(stored(booking.uuid).comment, 'Late arrival');
    });

    test('an unknown booking changes nothing', () async {
      const gone = 'This booking no longer exists.';
      final add = await provider.saveRoomService('b-none', service('rs-1'));
      expect(add.isOk, isFalse);
      expect(add.error, gone);
      final remove = await provider.removeRoomService('b-none', 'rs-1');
      expect(remove.isOk, isFalse);
      expect(remove.error, gone);
    });
  });

  // Room Details' Assign and remove (X) save through these. The adapter
  // (field 17) is covered in hotel_hive_adapters_test.dart.
  group('room attendants', () {
    // Called inside the tests: RoomsProvider needs Supabase, which
    // setUpAll initializes.
    RoomsProvider rooms() => RoomsProvider();
    List<String> stored() =>
        RoomsFunc().getByUuid('room-1')!.getAttendantUuids();

    test('assign adds new ones in order, each once', () async {
      expect(await rooms().assignAttendants('room-1', ['sub-1', 'sub-2']), 1);
      expect(stored(), ['sub-1', 'sub-2']);
      expect(await rooms().assignAttendants('room-1', ['sub-2', 'sub-3']), 1);
      expect(stored(), ['sub-1', 'sub-2', 'sub-3']);
      expect(rooms().roomByUuid('room-1')!.getAttendantUuids(), stored());
    });

    test('unassign removes one and keeps the rest', () async {
      expect(await rooms().unassignAttendant('room-1', 'sub-2'), 1);
      expect(stored(), ['sub-1', 'sub-3']);
    });

    test('the room\'s other settings are kept', () async {
      final before = rooms().roomByUuid('room-1')!;
      await rooms().assignAttendants('room-1', ['sub-4']);
      final after = rooms().roomByUuid('room-1')!;
      expect(after.name, before.name);
      expect(after.getPrices().length, before.getPrices().length);
      expect(after.isAvailable, before.isAvailable);
    });

    test('an unknown room changes nothing', () async {
      expect(await rooms().assignAttendants('room-none', ['sub-1']), 0);
      expect(await rooms().unassignAttendant('room-none', 'sub-1'), 0);
    });
  });
}
