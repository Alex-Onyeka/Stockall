import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/local_database/hive_adapters_registry.dart';

// Hive round trips for the hotel fields: each object is written to a
// box on disk, the box is closed and reopened, and the object read back
// through the generated adapter.

late Directory tempDir;

Future<T?> roundTrip<T>(String boxName, T value) async {
  var box = await Hive.openBox<T>(boxName);
  await box.put('k', value);
  await box.close();
  box = await Hive.openBox<T>(boxName);
  final read = box.get('k');
  await box.close();
  return read;
}

TempShopClass shop({bool? manageHotel}) => TempShopClass(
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
  manageCustomerReward: true,
  manageCustomerAccount: true,
  manageHotel: manageHotel,
)..customPaymentMethods = [PaymentMethod(bankName: 'GTBank')];

void main() {
  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('stockall_hotel_hive');
    Hive.init(tempDir.path);
    registerAllHiveAdapters();
  });

  tearDownAll(() async {
    await Hive.close();
    tempDir.deleteSync(recursive: true);
  });

  group('TempShopClass', () {
    test('manageHotel (field 63) survives, with the fields around it', () async {
      final read = await roundTrip('shopOn', shop(manageHotel: true));
      expect(read!.manageHotel, isTrue);
      expect(read.manageCustomerAccount, isTrue);
      expect(read.customPaymentMethods!.single.bankName, 'GTBank');
      expect(read.name, 'Shop');
      expect((await roundTrip('shopOff', shop(manageHotel: false)))!
          .manageHotel, isFalse);
    });

    test('a shop saved without it reads as null (off)', () async {
      final read = await roundTrip('shopNull', shop());
      expect(read!.manageHotel, isNull);
    });

    test('manageBookingsUnderDepartment (field 83) survives, with the '
        'fields before it', () async {
      for (final value in [true, false, null]) {
        final read = await roundTrip(
          'shopBookingsDept$value',
          shop(manageHotel: true)
            ..overstayGraceMinutes = 10
            ..cartPinRules = {'void': 'admin'}
            ..manageBookingsUnderDepartment = value,
        );
        expect(read!.manageBookingsUnderDepartment, value);
        expect(read.overstayGraceMinutes, 10);
        expect(read.cartPinRules, {'void': 'admin'});
        expect(read.manageHotel, isTrue);
        // Null and true both mean on.
        expect(read.bookingsByDepartment, isFalse); // departments off
      }
    });

    test('the adapter writes as many fields as its count byte says',
        () async {
      // A count above the pairs written leaves the box unreadable on
      // reopen ("Not enough bytes available"); reading it back twice
      // through a fresh box proves the record is whole.
      final box = await Hive.openBox<TempShopClass>('shopCount');
      await box.put('a', shop()..manageBookingsUnderDepartment = false);
      await box.put('b', shop(manageHotel: true));
      await box.close();
      final reopened = await Hive.openBox<TempShopClass>('shopCount');
      expect(reopened.get('a')!.manageBookingsUnderDepartment, isFalse);
      expect(reopened.get('b')!.manageHotel, isTrue);
      await reopened.close();
    });
  });

  group('TempMainReceipt', () {
    TempMainReceipt receipt({bool booking = true}) => TempMainReceipt(
      uuid: 'r-1',
      createdAt: DateTime.utc(2026, 12, 2, 10),
      shopId: 1,
      staffId: 's',
      staffName: 'Ada',
      customerName: 'Bola',
      customerUuid: 'cust-1',
      paymentMethod: 'GTBank',
      cashAlt: 0,
      bank: 40000,
      customerAccount: 0,
      isInvoice: false,
      departmentName: null,
      departmentUuidNew: null,
      cartName: null,
      subStaffName: null,
      comment: 'Deposit',
      salesTypeIndex: booking ? 4 : 1,
      balance: 60000,
      paymentEntries: [PaymentEntry(method: 'GTBank', amount: 40000)],
      bookingUuid: booking ? 'b-1' : null,
      roomUuid: booking ? 'room-1' : null,
      roomName: booking ? 'Room 101' : null,
      bookingStart: booking ? DateTime.utc(2026, 12, 3, 11) : null,
      bookingEnd: booking ? DateTime.utc(2026, 12, 5, 11) : null,
    );

    test('booking fields 34-38 survive', () async {
      final read = await roundTrip('receipt', receipt());
      expect(read!.bookingUuid, 'b-1');
      expect(read.roomUuid, 'room-1');
      expect(read.roomName, 'Room 101');
      expect(read.bookingStart, DateTime.utc(2026, 12, 3, 11));
      expect(read.bookingEnd, DateTime.utc(2026, 12, 5, 11));
      // Older fields around them are unaffected.
      expect(read.salesTypeIndex, 4);
      expect(read.balance, 60000);
      expect(read.comment, 'Deposit');
      expect(read.paymentEntries!.single.method, 'GTBank');
      expect(read.isBookingReceipt, isTrue);
    });

    test('a sale without them reads them as null', () async {
      final read = await roundTrip('sale', receipt(booking: false));
      expect(
        [
          read!.bookingUuid,
          read.roomUuid,
          read.roomName,
          read.bookingStart,
          read.bookingEnd,
        ],
        everyElement(isNull),
      );
      expect(read.isBookingReceipt, isFalse);
    });
  });

  group('BookingRecord', () {
    test('every field survives, amountPaid (29) and discountType (30) included', () async {
      final booking = BookingRecord(
        uuid: 'b-1',
        shopId: 1,
        roomUuid: 'room-1',
        roomName: 'Room 101',
        customerUuid: 'cust-1',
        customerName: 'Bola',
        start: DateTime.utc(2026, 12, 3, 11),
        end: DateTime.utc(2026, 12, 5, 11),
        bookingType: BookingType.fullTime,
        billedHours: 48,
        rateUnit: 2,
        ratePriceUuid: 'price-1',
        rateName: 'Daily',
        rateValue: 50000,
        isCustomRate: true,
        subtotal: 100000,
        discount: 10,
        isCustomAmount: true,
        amount: 90000,
        status: BookingStatus.cancelled,
        cancelledAt: DateTime.utc(2026, 12, 2, 9),
        cancelReason: 'Changed plans',
        comment: 'Late arrival',
        staffId: 's',
        staffName: 'Ada',
        departmentUuid: 'dept-1',
        departmentName: 'Front Desk',
        createdAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 2),
        amountPaid: 25000,
        discountType: BookingDiscountType.fixed,
      );
      final read = (await roundTrip('booking', booking))!;
      expect(read.amountPaid, 25000);
      expect(read.discountType, BookingDiscountType.fixed);
      expect(read.paid, 25000);
      expect(read.toJson(), booking.toJson());
    });

    test('a booking saved before amountPaid reads as nothing paid', () async {
      final read = (await roundTrip(
        'bookingOld',
        BookingRecord(
          uuid: 'b-2',
          shopId: 1,
          roomUuid: 'room-1',
          roomName: 'Room 101',
          start: DateTime.utc(2026, 12, 3, 11),
          end: DateTime.utc(2026, 12, 4, 11),
          bookingType: BookingType.fullTime,
          billedHours: 24,
          subtotal: 50000,
          amount: 50000,
          createdAt: DateTime.utc(2026, 12, 1),
        ),
      ))!;
      expect(read.amountPaid, isNull);
      expect(read.paid, 0);
      // No discountType: the discount reads as a percentage.
      expect(read.discountType, isNull);
      expect(read.roomServices, isNull);
    });

    test('roomServices (31) survive, each record (type 184) whole', () async {
      BookingRecord make() => BookingRecord(
        uuid: 'b-3',
        shopId: 1,
        roomUuid: 'room-1',
        roomName: 'Room 101',
        start: DateTime.utc(2026, 12, 3, 11),
        end: DateTime.utc(2026, 12, 4, 11),
        bookingType: BookingType.fullTime,
        billedHours: 24,
        subtotal: 50000,
        amount: 50000,
        createdAt: DateTime.utc(2026, 12, 1),
        amountPaid: 1000,
        discountType: BookingDiscountType.fixed,
        roomServices: [
          BookingRoomService(
            uuid: 'rs-1',
            time: DateTime.utc(2026, 12, 3, 15),
            note: 'Cleaning',
            subStaffUuid: 'sub-1',
            subStaffName: 'Chiamaka',
            createdAt: DateTime.utc(2026, 12, 3, 16),
            staffId: 's',
            staffName: 'Ada',
          ),
          BookingRoomService(
            uuid: 'rs-2',
            time: DateTime.utc(2026, 12, 3, 20),
            note: 'Towels',
            createdAt: DateTime.utc(2026, 12, 3, 20),
          ),
        ],
      );
      final read = (await roundTrip('bookingRoomService', make()))!;
      expect(read.getRoomServices().map((r) => r.uuid), ['rs-1', 'rs-2']);
      expect(read.getRoomServices().last.subStaffUuid, isNull);
      // The fields before it are unchanged.
      expect(read.discountType, BookingDiscountType.fixed);
      expect(read.amountPaid, 1000);
      expect(read.toJson(), make().toJson());
    });
  });

  // Booking Details' New Order: carts, invoices and orders linked to a
  // booking.
  group('booking links', () {
    TempCart cart({String? bookingUuid}) => TempCart(
      tempCartItems: null,
      comment: 'Room 101',
      timeOfDay: null,
      hasPrintedDocket: false,
      subStaffName: null,
      customDate: null,
      departmentName: null,
      departmentUuid: null,
      staffId: 's',
      staffName: 'Ada',
      cartItems: [],
      cartItemTypeIndex: 2,
      id: 'cart-1',
      orderUuidEdit: null,
      selectedBankName: 'GTBank',
      bookingUuid: bookingUuid,
    );

    test('TempMainCart.bookingUuid (3) and TempCart.bookingUuid (33) '
        'survive', () async {
      final read =
          (await roundTrip(
            'mainCartBooking',
            TempMainCart(
              mainCartId: 'main-1',
              bookingUuid: 'bk-1',
              cartQueue: [cart(bookingUuid: 'bk-1')],
            ),
          ))!;
      expect(read.bookingUuid, 'bk-1');
      expect(read.isBookingCart, isTrue);
      expect(read.mainCartId, 'main-1');
      final c = read.cartQueue.single;
      expect(c.bookingUuid, 'bk-1');
      // The fields before it are unchanged.
      expect(c.selectedBankName, 'GTBank');
      expect(c.cartItemTypeIndex, 2);
      expect(c.comment, 'Room 101');
    });

    test('TempMainCart.bookingCartKind (4) survives, with the fields '
        'before it', () async {
      final read =
          (await roundTrip(
            'mainCartServices',
            TempMainCart(
              mainCartId: 'main-3',
              bookingUuid: 'bk-1',
              bookingCartKind: BookingCartKind.services,
              cartQueue: [cart(bookingUuid: 'bk-1')],
            ),
          ))!;
      expect(read.bookingCartKind, BookingCartKind.services);
      expect(read.isServiceBookingCart, isTrue);
      expect(read.bookingUuid, 'bk-1');
      expect(read.mainCartId, 'main-3');
      expect(read.cartQueue.single.selectedBankName, 'GTBank');
    });

    test(
      'a booking cart saved without bookingCartKind is an items cart',
      () async {
        final read =
            (await roundTrip(
              'mainCartNoKind',
              TempMainCart(
                mainCartId: 'main-4',
                bookingUuid: 'bk-1',
                cartQueue: [cart(bookingUuid: 'bk-1')],
              ),
            ))!;
        expect(read.bookingCartKind, isNull);
        expect(BookingCartKind.of(read.bookingCartKind), BookingCartKind.items);
        expect(read.isServiceBookingCart, isFalse);
      },
    );

    test('Make Sales carts read as not linked', () async {
      final read =
          (await roundTrip(
            'mainCartPlain',
            TempMainCart(mainCartId: 'main-2', cartQueue: [cart()]),
          ))!;
      expect(read.bookingUuid, isNull);
      expect(read.isBookingCart, isFalse);
      expect(read.cartQueue.single.bookingUuid, isNull);
    });

    test('TempInvoice.bookingUuid (31) survives', () async {
      TempInvoice make() => TempInvoice(
        uuid: 'inv-1',
        createdAt: DateTime.utc(2026, 12, 4),
        shopId: 1,
        staffId: 's',
        staffName: 'Ada',
        paymentMethod: 'Cash',
        bank: 0,
        cashAlt: 0,
        departmentName: null,
        departmentUuidNew: null,
        cartName: 'Cart 1',
        subStaffName: null,
        comment: null,
        selectedBank: PaymentMethod(uuid: 'bank-1', bankName: 'GTBank'),
        bookingUuid: 'bk-1',
      );
      final read = (await roundTrip('invoiceBooking', make()))!;
      expect(read.bookingUuid, 'bk-1');
      expect(read.selectedBank?.bankName, 'GTBank');
      expect(read.toJson(), make().toJson());
    });

    test('Orders.bookingUuid (22) survives', () async {
      Orders make() => Orders(
        uuid: 'ord-1',
        createdAt: DateTime.utc(2026, 12, 4),
        shopId: 1,
        customerName: 'Ada',
        orderItems: [],
        updatedAt: null,
        barcode: null,
        vat: null,
        comment: null,
        originalCost: 0,
        balance: 0,
        cartName: null,
        fixedDiscount: null,
        generalDiscount: null,
        subStaffName: 'Chiamaka',
        subStaffUuid: 'sub-1',
        bookingUuid: 'bk-1',
      );
      final read = (await roundTrip('orderBooking', make()))!;
      expect(read.bookingUuid, 'bk-1');
      expect(read.subStaffUuid, 'sub-1');
      expect(read.toJson(), make().toJson());
    });
  });

  group('RoomClass', () {
    RoomClass room({List<String>? attendants}) => RoomClass(
      uuid: 'room-1',
      shopId: 1,
      name: 'Room 101',
      discount: 5,
      categories: const ['cat-1'],
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 2),
      attendantUuids: attendants,
    );

    test('attendantUuids (17) survives, with the fields before it', () async {
      final read = (await roundTrip(
        'roomAttendants',
        room(attendants: ['sub-2', 'sub-1']),
      ))!;
      expect(read.attendantUuids, ['sub-2', 'sub-1']);
      expect(read.updatedAt, DateTime.utc(2026, 12, 2));
      expect(read.categories, ['cat-1']);
      expect(read.toJson(), room(attendants: ['sub-2', 'sub-1']).toJson());
    });

    test('a room saved without attendants reads as none', () async {
      final read = (await roundTrip('roomNoAttendants', room()))!;
      expect(read.attendantUuids, isNull);
      expect(read.getAttendantUuids(), isEmpty);
    });
  });
}
