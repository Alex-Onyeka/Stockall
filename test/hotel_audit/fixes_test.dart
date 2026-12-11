import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_details_state.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import 'hotel_audit_harness.dart';

// The fixes for H14, H15 and H17 at provider level (H1, H3, H6 are in
// sessions_test, H9 in stay_test, H11 in leaving_test; H16 and H17's
// buttons in fixes_widgets_test).

final _a = Authorizations();

// An entry of [kind] as deleteRecordsFor lists it (only its kind
// matters to missingDeletePermissions).
BookingOrderEntry _entry(BookingOrderKind kind, {bool service = false}) =>
    BookingOrderEntry(
      kind: kind,
      uuid: nextUuid('entry'),
      createdAt: DateTime.now(),
      itemCount: 1,
      total: 1000,
      settled: 0,
      isServiceOrder: service,
    );

// A service sale (Order Service) on [bookingUuid]: one Laundry line at
// 4,000. In memory only.
TempMainReceipt _serviceSale(String bookingUuid) => TempMainReceipt(
  uuid: nextUuid('svc-sale'),
  barcode: '987654321098',
  createdAt: DateTime.now(),
  shopId: auditShopId,
  staffId: 'user-owner',
  staffName: 'Owner',
  paymentMethod: PaymentMethods.cash,
  bank: 0,
  cashAlt: 4000,
  customerAccount: 0,
  isInvoice: false,
  salesTypeIndex: 1,
  departmentName: null,
  departmentUuidNew: null,
  cartName: null,
  subStaffName: null,
  comment: null,
  bookingUuid: bookingUuid,
  items: [
    TempProductSaleRecord(
      createdAt: DateTime.now(),
      productId: 0,
      productUuid: 'svc-laundry',
      productName: 'Laundry',
      shopId: auditShopId,
      staffId: 'user-owner',
      staffName: 'Owner',
      recepitId: 0,
      quantity: 1,
      revenue: 4000,
      discountedAmount: 0,
      originalCost: 4000,
      discount: null,
      customPriceSet: false,
      departmentName: null,
      departmentUuid: null,
      isProductManaged: false,
      useGroupQuantity: false,
      qttyPerGroup: null,
      isVoid: false,
      unitsList: const [],
      unitUuid: null,
      pricesList: const [],
      priceUuid: null,
      widthDimension: null,
      heightDimension: null,
      quantityType: 1,
      manageSalesWastage: null,
      isPercentageWastage: null,
      wastageAmount: null,
      unit: 'Service',
      serviceUuid: 'svc-laundry',
      serviceStatus: 'pending',
    ),
  ],
);

void main() {
  setUpAll(() async {
    await setUpHotelAudit();
  });
  tearDownAll(tearDownHotelAudit);

  group('H15: deleting a booking\'s records needs each kind\'s delete '
      'permission', () {
    final payment = buildBookingPaymentReceipt(
      booking: auditBooking(),
      entries: cash(1000),
      uuid: 'pay-1',
      createdAt: DateTime.now(),
      staffId: null,
      staffName: null,
    );
    bool none(String _) => false;

    test('only the kinds present are needed', () {
      expect(
        BookingDeleteRecords(
          bookingReceipts: [payment],
          orders: const [],
        ).missingDeletePermissions(none),
        [_a.deleteSale],
      );
      expect(
        BookingDeleteRecords(
          bookingReceipts: const [],
          orders: [_entry(BookingOrderKind.invoice)],
        ).missingDeletePermissions(none),
        [_a.deleteInvoice],
      );
      expect(
        BookingDeleteRecords(
          bookingReceipts: const [],
          orders: [_entry(BookingOrderKind.order)],
        ).missingDeletePermissions(none),
        [_a.deleteOrders],
      );
      // A service sale is a sale: Delete Sales.
      expect(
        BookingDeleteRecords(
          bookingReceipts: const [],
          orders: [_entry(BookingOrderKind.sale, service: true)],
        ).missingDeletePermissions(none),
        [_a.deleteSale],
      );
      expect(
        const BookingDeleteRecords(
          bookingReceipts: [],
          orders: [],
        ).missingDeletePermissions(none),
        isEmpty,
      );
    });

    test('names only what the user lacks', () {
      final all = BookingDeleteRecords(
        bookingReceipts: [payment],
        orders: [
          _entry(BookingOrderKind.sale),
          _entry(BookingOrderKind.invoice),
          _entry(BookingOrderKind.order),
        ],
      );
      final missing = all.missingDeletePermissions(
        (p) => p == _a.deleteSale,
      );
      expect(missing, [_a.deleteInvoice, _a.deleteOrders]);
      expect(permissionsText(missing), 'Delete Invoice and Delete Orders');
      expect(
        permissionsText(all.missingDeletePermissions(none)),
        'Delete Sales, Delete Invoice and Delete Orders',
      );
      expect(all.missingDeletePermissions((_) => true), isEmpty);
    });

    test('the provider refuses with only Delete Bookings, even online, and '
        'keeps everything', () async {
      await loginAs(AuditRole.manager);
      expect(authorization(authorized: _a.deleteBookings), isTrue);
      expect(authorization(authorized: _a.deleteSale), isFalse);
      bookingsProvider.deleteRecordsOnlineCheck = () async => true;
      addTearDown(() => bookingsProvider.deleteRecordsOnlineCheck = null);
      final res = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(),
        entries: cash(5000),
      );
      expect(res.isOk, isTrue, reason: res.error);
      final uuid = res.booking!.uuid;
      await bookingsProvider.cancelWithRefund(booking: storedBooking(uuid));
      final del = await bookingsProvider.deleteBooking(
        storedBooking(uuid),
        withRecords: true,
      );
      expect(del.isOk, isFalse);
      expect(del.error, contains('needs Delete Sales'));
      expect(bookingsProvider.bookingByUuid(uuid), isNotNull);
      expect(bookingsProvider.receiptsForBooking(uuid), isNotEmpty);
      // Without its records, Delete Bookings is enough.
      final alone = await bookingsProvider.deleteBooking(storedBooking(uuid));
      expect(alone.isOk, isTrue, reason: alone.error);
    });
  });

  group('H14: Add Payment after check-out needs Manage Booking Payments', () {
    BookingMoney owing() => bookingMoneyOf(
      auditBooking(status: BookingStatus.checkedOut),
      const [],
    );

    test('offered to roles with it when money is owed', () async {
      expect(owing().owes, isTrue);
      for (final role in [
        AuditRole.owner,
        AuditRole.manager,
        AuditRole.receptionist,
      ]) {
        await loginAs(role);
        expect(offerPaymentAfterCheckOut(owing()), isTrue, reason: '$role');
      }
    });

    test('not offered with Check Out Bookings but without Manage Booking '
        'Payments, nor when nothing is owed', () async {
      await loginAs(AuditRole.receptionist);
      currentUser().access.remove(_a.manageBookingPayments);
      expect(authorization(authorized: _a.checkOutBookings), isTrue);
      expect(offerPaymentAfterCheckOut(owing()), isFalse);
      await loginAs(AuditRole.waiter);
      expect(offerPaymentAfterCheckOut(owing()), isFalse);
      await loginAs(AuditRole.receptionist);
      final paid = auditBooking(status: BookingStatus.checkedOut)
        ..amountPaid = 100000;
      expect(offerPaymentAfterCheckOut(bookingMoneyOf(paid, const [])), isFalse);
    });
  });

  group('H17: manual extra services with Services off', () {
    setUp(() async {
      await loginAs(AuditRole.receptionist);
    });
    tearDown(() => useShop(auditShop()));

    test('Add to bill and Pay now are recorded and counted in the room '
        'balance; turning Services on and off neither hides nor double-'
        'counts them', () async {
      useShop(auditShop(manageServices: false));
      expect(ShopProvider().isServicesOn(), isFalse);
      final res = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(
          startIn: const Duration(hours: -2),
          status: BookingStatus.active,
        ),
      );
      expect(res.isOk, isTrue, reason: res.error);
      final uuid = res.booking!.uuid;
      BookingRoomService extra(String note, double amount) =>
          BookingRoomService(
            uuid: nextUuid('extra'),
            time: DateTime.now(),
            note: note,
            createdAt: DateTime.now(),
            amount: amount,
            isExtra: true,
          );
      final toBill = await bookingsProvider.addExtraService(
        bookingUuid: uuid,
        service: extra('Ironing', 5000),
      );
      expect(toBill.isOk, isTrue, reason: toBill.error);
      final paidNow = await bookingsProvider.addExtraService(
        bookingUuid: uuid,
        service: extra('Airport pickup', 3000),
        payNow: true,
        entries: cash(3000),
      );
      expect(paidNow.isOk, isTrue, reason: paidNow.error);
      expect(paidNow.receipt, isNotNull);

      // A service order made while Services was on, on the same booking.
      final serviceSale = _serviceSale(uuid);
      ReceiptsProvider().receipts.add(serviceSale);
      addTearDown(() => ReceiptsProvider().receipts.remove(serviceSale));

      ({List<String> names, double extras, double paid, double balance})
      shown() {
        final booking = storedBooking(uuid);
        final lines = bookingExtraServiceLines(
          booking,
          bookingsProvider.ordersForBooking(uuid),
        );
        final money = bookingsProvider.bookingMoneyFor(booking);
        return (
          names: [for (final l in lines) l.name]..sort(),
          extras: money.extraServicesTotal,
          paid: money.paid,
          balance: money.balance,
        );
      }

      final off = shown();
      expect(off.names, ['Airport pickup', 'Ironing', 'Laundry']);
      expect(off.extras, 5000 + 3000 + 4000);
      expect(off.paid, 3000 + 4000);
      void expectSame(String when) {
        final now = shown();
        expect(now.names, off.names, reason: when);
        expect(now.extras, off.extras, reason: when);
        expect(now.paid, off.paid, reason: when);
        expect(now.balance, off.balance, reason: when);
      }

      useShop(auditShop(manageServices: true));
      expect(ShopProvider().isServicesOn(), isTrue);
      expectSame('Services on');
      useShop(auditShop(manageServices: false));
      expectSame('Services off again');
    });
  });
}
