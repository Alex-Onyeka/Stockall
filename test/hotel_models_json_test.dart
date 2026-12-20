import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';

TempMainReceipt receipt({
  String? bookingUuid,
  DateTime? bookingStart,
  DateTime? bookingEnd,
}) {
  return TempMainReceipt(
    createdAt: DateTime.utc(2026, 12, 1, 10),
    shopId: 1,
    staffId: 'staff-1',
    staffName: 'Staff',
    paymentMethod: 'Cash',
    bank: 0,
    cashAlt: 5000,
    departmentName: null,
    isInvoice: false,
    uuid: 'receipt-1',
    departmentUuidNew: null,
    cartName: null,
    subStaffName: null,
    comment: null,
    customerAccount: 0,
    salesTypeIndex: bookingUuid == null ? 1 : 4,
    bookingUuid: bookingUuid,
    roomUuid: bookingUuid == null ? null : 'room-1',
    roomName: bookingUuid == null ? null : 'Room 101',
    bookingStart: bookingStart,
    bookingEnd: bookingEnd,
  );
}

void main() {
  group('TempMainReceipt booking fields', () {
    test('a normal receipt sends no booking keys', () {
      final json = receipt().toJson();
      for (final key in [
        'booking_uuid',
        'room_uuid',
        'room_name',
        'booking_start',
        'booking_end',
      ]) {
        expect(json.containsKey(key), isFalse, reason: key);
      }
    });

    test('a booking payment receipt round-trips its booking fields', () {
      final start = DateTime.utc(2026, 12, 5, 11);
      final end = DateTime.utc(2026, 12, 8, 11);
      final json =
          receipt(
            bookingUuid: 'booking-1',
            bookingStart: start,
            bookingEnd: end,
          ).toJson();
      expect(json['booking_uuid'], 'booking-1');
      expect(json['booking_start'], start.toIso8601String());

      final back = TempMainReceipt.fromJson({
        ...json,
        'id': 7,
      });
      expect(back.bookingUuid, 'booking-1');
      expect(back.roomUuid, 'room-1');
      expect(back.roomName, 'Room 101');
      expect(back.bookingStart!.isAtSameMomentAs(start), isTrue);
      expect(back.bookingEnd!.isAtSameMomentAs(end), isTrue);
      expect(back.getSalesTypeIndex(), 4);
    });

    test('old receipt JSON without booking keys still parses', () {
      final json = receipt().toJson()..['id'] = 3;
      final back = TempMainReceipt.fromJson(json);
      expect(back.bookingUuid, isNull);
      expect(back.bookingStart, isNull);
    });
  });

  test('RoomClass round-trips prices, periods, categories', () {
    final room = RoomClass(
      uuid: 'room-1',
      shopId: 1,
      name: 'Room 101',
      pricesList: [
        RoomPriceClass(
          uuid: 'p1',
          roomUuid: 'room-1',
          unit: RoomPriceUnit.daily,
          priceValue: 10000,
          createdAt: DateTime.utc(2026),
        ),
        RoomPriceClass(
          uuid: 'p2',
          roomUuid: 'room-1',
          unit: RoomPriceUnit.custom,
          name: 'Promo',
          priceValue: 50000,
          createdAt: DateTime.utc(2026),
        ),
      ],
      setCustomPrice: true,
      discount: 5,
      manageAvailability: false,
      manualBooked: true,
      unavailablePeriods: [
        RoomUnavailablePeriod(
          uuid: 'u1',
          start: DateTime.utc(2026, 12, 5),
          end: null,
          reason: 'Construction',
          createdAt: DateTime.utc(2026),
        ),
      ],
      categories: ['cat-1'],
      departmentUuids: ['dept-1'],
      createdAt: DateTime.utc(2026),
    );
    final back = RoomClass.fromJson(room.toJson());
    expect(back.name, 'Room 101');
    expect(back.getPrices().map((p) => p.unit), [
      RoomPriceUnit.daily,
      RoomPriceUnit.custom,
    ]);
    expect(back.getPrices()[1].displayName(), 'Promo');
    expect(back.setCustomPrice, isTrue);
    expect(back.discount, 5);
    expect(back.manageAvailability, isFalse);
    expect(back.manualBooked, isTrue);
    expect(back.getUnavailablePeriods().single.end, isNull);
    expect(back.getUnavailablePeriods().single.reason, 'Construction');
    expect(back.categories, ['cat-1']);
    expect(back.departmentUuids, ['dept-1']);
  });

  group('RoomClass attendant_uuids', () {
    RoomClass room({List<String>? attendants}) => RoomClass(
      uuid: 'room-1',
      shopId: 1,
      name: 'Room 101',
      createdAt: DateTime.utc(2026),
      attendantUuids: attendants,
    );

    test('round-trips in order', () {
      final json = room(attendants: ['sub-2', 'sub-1']).toJson();
      expect(json['attendant_uuids'], ['sub-2', 'sub-1']);
      expect(RoomClass.fromJson(json).getAttendantUuids(), ['sub-2', 'sub-1']);
    });

    test('not sent until attendants were set; an emptied list is sent', () {
      expect(room().toJson().containsKey('attendant_uuids'), isFalse);
      expect(room(attendants: []).toJson()['attendant_uuids'], isEmpty);
    });

    test('old room JSON without the key reads as none', () {
      final json = room().toJson();
      final back = RoomClass.fromJson(json);
      expect(back.attendantUuids, isNull);
      expect(back.getAttendantUuids(), isEmpty);
    });

    test('copyWith keeps them unless replaced', () {
      final r = room(attendants: ['sub-1']);
      expect(r.copyWith(name: 'Renamed').getAttendantUuids(), ['sub-1']);
      expect(r.copyWith(attendantUuids: []).getAttendantUuids(), isEmpty);
    });
  });

  test('BookingRecord round-trips type, rate and amount', () {
    final booking = BookingRecord(
      uuid: 'b1',
      shopId: 1,
      roomUuid: 'room-1',
      roomName: 'Room 101',
      customerName: 'Ada',
      start: DateTime.utc(2026, 12, 5, 11),
      end: DateTime.utc(2026, 12, 15, 11),
      bookingType: BookingType.fullTime,
      billedHours: 240,
      rateUnit: RoomPriceUnit.weekly,
      ratePriceUuid: 'p-week',
      rateName: 'Weekly',
      rateValue: 65000,
      subtotal: 92857.14,
      discount: 10,
      amount: 83571.43,
      createdAt: DateTime.utc(2026),
    );
    final json = booking.toJson();
    expect(json['booking_start'], '2026-12-05T11:00:00.000Z');
    expect(json['booking_end'], '2026-12-15T11:00:00.000Z');
    expect(json.containsKey('start'), isFalse);
    expect(json.containsKey('end'), isFalse);
    final back = BookingRecord.fromJson(json);
    expect(back.bookingType, BookingType.fullTime);
    expect(back.billedHours, 240);
    expect(back.rateUnit, RoomPriceUnit.weekly);
    expect(back.rateValue, 65000);
    expect(back.subtotal, 92857.14);
    expect(back.amount, 83571.43);
    expect(back.status, BookingStatus.active);
    expect(back.start.isAtSameMomentAs(booking.start), isTrue);
    expect(back.end.isAtSameMomentAs(booking.end), isTrue);
  });

  test('BookingRecord amount_paid: sent as 0 when unset, round-trips', () {
    BookingRecord make(double? paid) => BookingRecord(
      uuid: 'b1',
      shopId: 1,
      roomUuid: 'room-1',
      roomName: 'Room 101',
      start: DateTime.utc(2026, 12, 5, 11),
      end: DateTime.utc(2026, 12, 6, 11),
      bookingType: BookingType.fullTime,
      billedHours: 24,
      subtotal: 10000,
      amount: 10000,
      createdAt: DateTime.utc(2026),
      amountPaid: paid,
    );
    expect(make(null).toJson()['amount_paid'], 0);
    final json = make(4000).toJson();
    expect(json['amount_paid'], 4000);
    expect(BookingRecord.fromJson(json).amountPaid, 4000);
    // Rows from before the column existed.
    expect(BookingRecord.fromJson(json..remove('amount_paid')).paid, 0);
  });

  group('BookingRecord room_services', () {
    BookingRecord make(List<BookingRoomService>? services) => BookingRecord(
      uuid: 'b1',
      shopId: 1,
      roomUuid: 'room-1',
      roomName: 'Room 101',
      start: DateTime.utc(2026, 12, 5, 11),
      end: DateTime.utc(2026, 12, 6, 11),
      bookingType: BookingType.fullTime,
      billedHours: 24,
      subtotal: 10000,
      amount: 10000,
      createdAt: DateTime.utc(2026),
      roomServices: services,
    );
    final service = BookingRoomService(
      uuid: 'rs-1',
      time: DateTime.utc(2026, 12, 5, 15, 30),
      note: 'Cleaning',
      subStaffUuid: 'sub-1',
      subStaffName: 'Chiamaka',
      createdAt: DateTime.utc(2026, 12, 5, 16),
      staffId: 'staff-a',
      staffName: 'Ada',
    );

    test('round-trips every field, times in UTC', () {
      final json = make([service]).toJson();
      final sent = (json['room_services'] as List).single as Map;
      expect(sent['time'], '2026-12-05T15:30:00.000Z');
      expect(sent['sub_staff_uuid'], 'sub-1');
      final back = BookingRecord.fromJson(json).getRoomServices().single;
      expect(back.uuid, 'rs-1');
      expect(back.time.isAtSameMomentAs(service.time), isTrue);
      expect(back.note, 'Cleaning');
      expect(back.subStaffUuid, 'sub-1');
      expect(back.subStaffName, 'Chiamaka');
      expect(back.createdAt.isAtSameMomentAs(service.createdAt), isTrue);
      expect(back.staffId, 'staff-a');
      expect(back.staffName, 'Ada');
    });

    test('a record with no attendant round-trips without one', () {
      final json =
          make([
            BookingRoomService(
              uuid: 'rs-2',
              time: DateTime.utc(2026, 12, 5),
              note: 'Towels',
              createdAt: DateTime.utc(2026, 12, 5),
            ),
          ]).toJson();
      final back = BookingRecord.fromJson(json).getRoomServices().single;
      expect(back.subStaffUuid, isNull);
      expect(back.subStaffName, isNull);
    });

    test('not sent until recorded; an emptied list is sent', () {
      expect(make(null).toJson().containsKey('room_services'), isFalse);
      expect(make([]).toJson()['room_services'], isEmpty);
    });

    test('rows without the column read as none', () {
      final back = BookingRecord.fromJson(make(null).toJson());
      expect(back.roomServices, isNull);
      expect(back.getRoomServices(), isEmpty);
    });
  });

  test('BookingRecord discount_type round-trips; missing reads as null', () {
    final booking = BookingRecord(
      uuid: 'b1',
      shopId: 1,
      roomUuid: 'room-1',
      roomName: 'Room 101',
      start: DateTime.utc(2026, 12, 5, 11),
      end: DateTime.utc(2026, 12, 6, 11),
      bookingType: BookingType.fullTime,
      billedHours: 24,
      subtotal: 10000,
      discount: 2500,
      discountType: BookingDiscountType.fixed,
      amount: 7500,
      createdAt: DateTime.utc(2026),
    );
    final json = booking.toJson();
    expect(json['discount'], 2500);
    expect(json['discount_type'], BookingDiscountType.fixed);
    expect(BookingRecord.fromJson(json).discountType, BookingDiscountType.fixed);
    // Rows from before the column existed.
    final old = BookingRecord.fromJson(json..remove('discount_type'));
    expect(old.discountType, isNull);
    expect(BookingDiscountType.isFixed(old.discountType), isFalse);
    // copyWith keeps it.
    expect(booking.copyWith(amount: 1).discountType, BookingDiscountType.fixed);
  });

  group('BookingRecord checked_in_at', () {
    BookingRecord make({DateTime? checkedInAt, int? status}) => BookingRecord(
      uuid: 'b1',
      shopId: 1,
      roomUuid: 'room-1',
      roomName: 'Room 101',
      start: DateTime.utc(2026, 12, 5, 11),
      end: DateTime.utc(2026, 12, 6, 11),
      bookingType: BookingType.fullTime,
      billedHours: 24,
      subtotal: 10000,
      amount: 10000,
      status: status ?? BookingStatus.active,
      createdAt: DateTime.utc(2026, 12, 5, 9),
      checkedInAt: checkedInAt,
    );

    test('round-trips in UTC', () {
      final json = make(checkedInAt: DateTime.utc(2026, 12, 5, 11, 20)).toJson();
      expect(json['checked_in_at'], '2026-12-05T11:20:00.000Z');
      final back = BookingRecord.fromJson(json);
      expect(
        back.checkedInAt!.isAtSameMomentAs(DateTime.utc(2026, 12, 5, 11, 20)),
        isTrue,
      );
      expect(back.checkedInAt!.isUtc, isFalse); // read as local time
    });

    test('not sent until the guest is checked in; old rows read as none',
        () {
      final json = make(status: BookingStatus.reserved).toJson();
      expect(json.containsKey('checked_in_at'), isFalse);
      expect(BookingRecord.fromJson(json).checkedInAt, isNull);
    });

    test('copyWith keeps it', () {
      final at = DateTime.utc(2026, 12, 5, 11, 20);
      expect(make(checkedInAt: at).copyWith(amount: 1).checkedInAt, at);
    });
  });

  group('TempShopClass manage_bookings_under_department', () {
    TempShopClass shop(bool? value) => TempShopClass(
      shopId: 1,
      createdAt: DateTime.utc(2026),
      userId: 'owner-1',
      name: 'Shop',
      currency: 'NGN',
      isVerified: true,
      applyVAT: false,
      manageInventoryStorage: false,
      wholeSale: false,
      manageDepartments: true,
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
      manageBookingsUnderDepartment: value,
    );

    test('round-trips; not sent while unset (null = on)', () {
      for (final value in [true, false]) {
        final json = shop(value).toJson();
        expect(json['manage_bookings_under_department'], value);
        final back = TempShopClass.fromJson(json);
        expect(back.manageBookingsUnderDepartment, value);
        expect(back.bookingsByDepartment, value);
      }
      final json = shop(null).toJson();
      expect(json.containsKey('manage_bookings_under_department'), isFalse);
      final back = TempShopClass.fromJson(json);
      expect(back.manageBookingsUnderDepartment, isNull);
      expect(back.bookingsByDepartment, isTrue);
    });

    test('has no effect with Manage Departments off; copyWith keeps it', () {
      final off = shop(true)..manageDepartments = false;
      expect(off.bookingsByDepartment, isFalse);
      expect(
        shop(false).copyWith(name: 'X').manageBookingsUnderDepartment,
        isFalse,
      );
    });
  });

  // Sales, invoices and orders made from a booking.
  group('booking_uuid on invoices and orders', () {
    TempInvoice invoice({String? bookingUuid}) => TempInvoice(
      uuid: 'inv-1',
      createdAt: DateTime.utc(2026, 12, 4),
      shopId: 1,
      staffId: 'staff-a',
      staffName: 'Ada',
      paymentMethod: 'Cash',
      bank: 0,
      cashAlt: 0,
      departmentName: null,
      departmentUuidNew: null,
      cartName: null,
      subStaffName: null,
      comment: null,
      bookingUuid: bookingUuid,
    );
    Orders order({String? bookingUuid}) => Orders(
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
      subStaffName: null,
      subStaffUuid: null,
      bookingUuid: bookingUuid,
    );

    test('round-trips when set', () {
      expect(invoice(bookingUuid: 'bk-1').toJson()['booking_uuid'], 'bk-1');
      expect(
        TempInvoice.fromJson({
          ...invoice(bookingUuid: 'bk-1').toJson(),
        }).bookingUuid,
        'bk-1',
      );
      expect(order(bookingUuid: 'bk-1').toJson()['booking_uuid'], 'bk-1');
      expect(
        Orders.fromJson(order(bookingUuid: 'bk-1').toJson()).bookingUuid,
        'bk-1',
      );
    });

    test('not sent on other invoices and orders; old rows read as none', () {
      expect(invoice().toJson().containsKey('booking_uuid'), isFalse);
      expect(order().toJson().containsKey('booking_uuid'), isFalse);
      expect(TempInvoice.fromJson(invoice().toJson()).bookingUuid, isNull);
      expect(Orders.fromJson(order().toJson()).bookingUuid, isNull);
    });

    test('Orders.copyWith keeps it', () {
      expect(
        order(bookingUuid: 'bk-1').copyWith(comment: 'x').bookingUuid,
        'bk-1',
      );
    });
  });
}
