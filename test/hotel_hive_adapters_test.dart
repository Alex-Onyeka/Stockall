import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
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
    });
  });
}
