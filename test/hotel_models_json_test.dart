import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';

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
}
