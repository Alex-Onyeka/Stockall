import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';

RoomPriceClass price(
  String uuid,
  int unit,
  double value, {
  String? name,
}) {
  return RoomPriceClass(
    uuid: uuid,
    roomUuid: 'room-1',
    unit: unit,
    name: name,
    priceValue: value,
    createdAt: DateTime(2026),
  );
}

final hourly = price('p-hour', RoomPriceUnit.hourly, 2000);
final daily = price('p-day', RoomPriceUnit.daily, 10000);
final weekly = price('p-week', RoomPriceUnit.weekly, 65000);
final monthly = price('p-month', RoomPriceUnit.monthly, 240000);
final promo = price(
  'p-promo',
  RoomPriceUnit.custom,
  50000,
  name: 'Weekend promo',
);

final start = DateTime(2026, 12, 5, 12);

BookingPrice priceFor({
  required List<RoomPriceClass> prices,
  required Duration length,
  required int type,
  String? selected,
  double? discount,
  int discountType = BookingDiscountType.percentage,
  bool allowCustom = false,
  double? customAmount,
}) {
  return priceBooking(
    prices: prices,
    start: start,
    end: start.add(length),
    bookingType: type,
    selectedPriceUuid: selected,
    discount: discount,
    discountType: discountType,
    allowCustomAmount: allowCustom,
    customAmount: customAmount,
  );
}

void main() {
  group('conversions', () {
    test('24 hours = 1 day, 7 days = 1 week, 4 weeks = 1 month', () {
      expect(unitHours(RoomPriceUnit.hourly), 1);
      expect(unitHours(RoomPriceUnit.daily), 24);
      expect(unitHours(RoomPriceUnit.weekly), 24 * 7);
      expect(unitHours(RoomPriceUnit.monthly), 24 * 7 * 4);
      expect(unitHours(RoomPriceUnit.custom), 0);
    });
  });

  group('billableHours', () {
    test('short-time: a partial hour counts as a full hour', () {
      expect(
        billableHours(
          start: start,
          end: start.add(const Duration(hours: 2, minutes: 10)),
          bookingType: BookingType.shortTime,
        ),
        3,
      );
    });

    test('short-time: exact hours stay as they are (26 h = 26 h)', () {
      expect(
        billableHours(
          start: start,
          end: start.add(const Duration(hours: 26)),
          bookingType: BookingType.shortTime,
        ),
        26,
      );
    });

    test('full-time: part days round up (26 h = 2 days)', () {
      expect(
        billableHours(
          start: start,
          end: start.add(const Duration(hours: 26)),
          bookingType: BookingType.fullTime,
        ),
        48,
      );
    });

    test('full-time: an exact day is one day', () {
      expect(
        billableHours(
          start: start,
          end: start.add(const Duration(hours: 24)),
          bookingType: BookingType.fullTime,
        ),
        24,
      );
    });

    test('full-time: 10 minutes over a day is two days', () {
      expect(
        billableHours(
          start: start,
          end: start.add(const Duration(hours: 24, minutes: 10)),
          bookingType: BookingType.fullTime,
        ),
        48,
      );
    });

    test('end at or before start bills nothing', () {
      expect(
        billableHours(
          start: start,
          end: start,
          bookingType: BookingType.fullTime,
        ),
        0,
      );
      expect(
        billableHours(
          start: start,
          end: start.subtract(const Duration(hours: 1)),
          bookingType: BookingType.shortTime,
        ),
        0,
      );
    });

    // Noon to noon is one day even when the clocks change in between
    // (a 23 or 25 hour day where the time zone has daylight saving, e.g.
    // run with TZ=Europe/London: 29 Mar and 25 Oct 2026).
    test('full-time counts calendar days across a clock change', () {
      for (final (from, to) in [
        (DateTime(2026, 3, 28, 12), DateTime(2026, 3, 29, 12)),
        (DateTime(2026, 10, 24, 12), DateTime(2026, 10, 25, 12)),
      ]) {
        expect(
          billableHours(
            start: from,
            end: to,
            bookingType: BookingType.fullTime,
          ),
          24,
          reason: '$from to $to',
        );
        expect(wallClockMinutes(from, to), 24 * 60);
      }
      // Short-time still charges the time that really passed.
      final from = DateTime(2026, 10, 24, 12);
      final to = DateTime(2026, 10, 25, 12);
      expect(
        billableHours(
          start: from,
          end: to,
          bookingType: BookingType.shortTime,
        ),
        (to.difference(from).inMinutes + 59) ~/ 60,
      );
    });
  });

  group('default rate', () {
    test('10 days: weekly rate plus 3 days at weekly ÷ 7', () {
      final result = priceFor(
        prices: [hourly, daily, weekly, monthly],
        length: const Duration(days: 10),
        type: BookingType.fullTime,
      );
      expect(result.rateUnit, RoomPriceUnit.weekly);
      expect(result.quantity, closeTo(10 / 7, 1e-9));
      // 65,000 + 3 × 65,000 / 7 = 92,857.142857… → 92,857.14
      expect(result.subtotal, 92857.14);
      expect(result.total, 92857.14);
      expect(result.isCustomRate, isFalse);
    });

    test('amounts are rounded to 2 decimal places', () {
      expect(roundMoney(92857.142857), 92857.14);
      expect(roundMoney(2.346), 2.35);
      expect(roundMoney(3), 3);
    });

    test('a length reaching a month uses the monthly rate', () {
      final result = priceFor(
        prices: [daily, weekly, monthly],
        length: const Duration(days: 28),
        type: BookingType.fullTime,
      );
      expect(result.rateUnit, RoomPriceUnit.monthly);
      expect(result.total, 240000);
    });

    test('unit with no price falls back to the next smaller priced unit',
        () {
      final result = priceFor(
        prices: [hourly, daily],
        length: const Duration(days: 10),
        type: BookingType.fullTime,
      );
      expect(result.rateUnit, RoomPriceUnit.daily);
      expect(result.total, 100000);
    });

    test('a zero price counts as no price', () {
      final result = priceFor(
        prices: [daily, price('p-week-0', RoomPriceUnit.weekly, 0)],
        length: const Duration(days: 10),
        type: BookingType.fullTime,
      );
      expect(result.rateUnit, RoomPriceUnit.daily);
    });

    test(
      'nothing priced up to the length: smallest larger priced unit, '
      'pro-rated',
      () {
        final result = priceFor(
          prices: [monthly],
          length: const Duration(days: 3),
          type: BookingType.fullTime,
        );
        expect(result.rateUnit, RoomPriceUnit.monthly);
        // 240,000 × 3 / 28 = 25,714.2857… → 25,714.29
        expect(result.total, 25714.29);
      },
    );

    test('no prices at all: no rate and a zero amount', () {
      final result = priceFor(
        prices: [],
        length: const Duration(days: 2),
        type: BookingType.fullTime,
      );
      expect(result.hasRate, isFalse);
      expect(result.rateUnit, isNull);
      expect(result.total, 0);
    });

    test('custom prices are never picked by default', () {
      final result = priceFor(
        prices: [promo],
        length: const Duration(days: 2),
        type: BookingType.fullTime,
      );
      expect(result.hasRate, isFalse);
    });
  });

  group('short-time', () {
    test('26 hours = 26 × hourly', () {
      final result = priceFor(
        prices: [hourly, daily, weekly],
        length: const Duration(hours: 26),
        type: BookingType.shortTime,
      );
      expect(result.rateUnit, RoomPriceUnit.hourly);
      expect(result.billedHours, 26);
      expect(result.total, 26 * 2000);
    });

    test('3 hours = 3 × hourly', () {
      final result = priceFor(
        prices: [hourly, daily],
        length: const Duration(hours: 3),
        type: BookingType.shortTime,
      );
      expect(result.total, 6000);
    });

    test('no hourly price: default rule on the exact hours', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(hours: 26),
        type: BookingType.shortTime,
      );
      expect(result.rateUnit, RoomPriceUnit.daily);
      expect(result.billedHours, 26);
      // 10,000 × 26 / 24 = 10,833.33
      expect(result.total, 10833.33);
    });

    test('full-time for the same 26 hours charges 2 days', () {
      final result = priceFor(
        prices: [hourly, daily],
        length: const Duration(hours: 26),
        type: BookingType.fullTime,
      );
      expect(result.rateUnit, RoomPriceUnit.daily);
      expect(result.total, 20000);
    });
  });

  group('staff-selected rate', () {
    test('switching to a smaller unit', () {
      final result = priceFor(
        prices: [daily, weekly],
        length: const Duration(days: 10),
        type: BookingType.fullTime,
        selected: daily.uuid,
      );
      expect(result.rateUnit, RoomPriceUnit.daily);
      expect(result.isCustomRate, isTrue);
      expect(result.total, 100000);
    });

    test('a custom named price is a flat amount for the whole booking', () {
      for (final days in [1, 3, 10]) {
        final result = priceFor(
          prices: [daily, promo],
          length: Duration(days: days),
          type: BookingType.fullTime,
          selected: promo.uuid,
        );
        expect(result.rateUnit, RoomPriceUnit.custom);
        expect(result.rateName, 'Weekend promo');
        expect(result.quantity, 1);
        expect(result.total, 50000);
      }
    });

    test('an unknown selected price falls back to the default rate', () {
      final result = priceFor(
        prices: [daily, weekly],
        length: const Duration(days: 10),
        type: BookingType.fullTime,
        selected: 'missing',
      );
      expect(result.rateUnit, RoomPriceUnit.weekly);
      expect(result.isCustomRate, isFalse);
    });
  });

  group('discount and custom amount', () {
    test('discount is a percentage off the calculated amount', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        discount: 10,
      );
      expect(result.subtotal, 30000);
      expect(result.discountAmount, 3000);
      expect(result.total, 27000);
    });

    test('a fixed discount comes off the calculated amount', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        discount: 5000,
        discountType: BookingDiscountType.fixed,
      );
      expect(result.subtotal, 30000);
      expect(result.discount, 5000);
      expect(result.isFixedDiscount, isTrue);
      expect(result.discountAmount, 5000);
      expect(result.total, 25000);
    });

    test('a fixed discount is capped at the subtotal', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        discount: 45000,
        discountType: BookingDiscountType.fixed,
      );
      expect(result.discountAmount, 30000);
      expect(result.total, 0);
    });

    test('a fixed discount above 100 is not read as a percentage', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        discount: 150,
        discountType: BookingDiscountType.fixed,
      );
      expect(result.discountAmount, 150);
      expect(result.total, 29850);
    });

    test('a percentage stays between 0 and 100; negatives count as 0', () {
      final over = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        discount: 150,
      );
      expect(over.discount, 100);
      expect(over.total, 0);
      final negative = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        discount: -5000,
        discountType: BookingDiscountType.fixed,
      );
      expect(negative.discountAmount, 0);
      expect(negative.total, 30000);
    });

    test('a custom amount gets no fixed discount either', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        discount: 5000,
        discountType: BookingDiscountType.fixed,
        allowCustom: true,
        customAmount: 25000,
      );
      expect(result.discountAmount, 0);
      expect(result.total, 25000);
    });

    test('discount also applies to a custom named price', () {
      final result = priceFor(
        prices: [promo],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        selected: promo.uuid,
        discount: 10,
      );
      expect(result.total, 45000);
    });

    test('a custom amount replaces the total and gets no discount', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        discount: 10,
        allowCustom: true,
        customAmount: 25000,
      );
      expect(result.subtotal, 30000);
      expect(result.isCustomAmount, isTrue);
      expect(result.discountAmount, 0);
      expect(result.total, 25000);
    });

    test('a custom amount is ignored when the room disallows it', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(days: 3),
        type: BookingType.fullTime,
        allowCustom: false,
        customAmount: 25000,
      );
      expect(result.isCustomAmount, isFalse);
      expect(result.total, 30000);
    });

    test('a negative custom amount becomes zero', () {
      final result = priceFor(
        prices: [daily],
        length: const Duration(days: 1),
        type: BookingType.fullTime,
        allowCustom: true,
        customAmount: -5,
      );
      expect(result.total, 0);
    });
  });

  group('early check-in / late check-out billing modes', () {
    final start = DateTime(2026, 6, 1, 10, 0); // 2h early (26h stay)
    final end = DateTime(2026, 6, 2, 12, 0);

    test('Charge Half Day adds 50% of daily rate for partial extra hours', () {
      final result = priceBooking(
        prices: [hourly, daily],
        start: start,
        end: end,
        bookingType: BookingType.fullTime,
        billingMode: FullTimeBillingMode.halfDay,
      );
      expect(result.billedHours, 24);
      expect(result.extraHours, 2);
      expect(result.extraHoursAmount, 5000);
      expect(result.subtotal, 15000);
      expect(result.total, 15000);
    });

    test('Charge Quarterly adds 25% of daily rate for partial extra hours', () {
      final result = priceBooking(
        prices: [hourly, daily],
        start: start,
        end: end,
        bookingType: BookingType.fullTime,
        billingMode: FullTimeBillingMode.quarterDay,
      );
      expect(result.billedHours, 24);
      expect(result.extraHours, 2);
      expect(result.extraHoursAmount, 2500);
      expect(result.subtotal, 12500);
      expect(result.total, 12500);
    });

    test('Custom Amount adds entered extra amount on top of whole days', () {
      final result = priceBooking(
        prices: [hourly, daily],
        start: start,
        end: end,
        bookingType: BookingType.fullTime,
        billingMode: FullTimeBillingMode.customAmount,
        extraHoursCustomAmount: 3500,
      );
      expect(result.billedHours, 24);
      expect(result.extraHoursAmount, 3500);
      expect(result.subtotal, 13500);
      expect(result.total, 13500);
    });

    test('exact whole day stay adds 0 for halfDay and quarterDay', () {
      final exactEnd = DateTime(2026, 6, 2, 10, 0);
      final half = priceBooking(
        prices: [hourly, daily],
        start: start,
        end: exactEnd,
        bookingType: BookingType.fullTime,
        billingMode: FullTimeBillingMode.halfDay,
      );
      final quarter = priceBooking(
        prices: [hourly, daily],
        start: start,
        end: exactEnd,
        bookingType: BookingType.fullTime,
        billingMode: FullTimeBillingMode.quarterDay,
      );
      expect(half.total, 10000);
      expect(quarter.total, 10000);
    });

    test('earlyCheckInOptionCosts returns expected costs in menu order', () {
      final costs = earlyCheckInOptionCosts(
        prices: [hourly, daily],
        start: start,
        end: end,
        extraHoursCustomAmount: 3500,
      );
      expect(costs[FullTimeBillingMode.roundUp], 10000);
      expect(costs[FullTimeBillingMode.halfDay], 5000);
      expect(costs[FullTimeBillingMode.quarterDay], 2500);
      expect(costs[FullTimeBillingMode.addExtraHours], 4000);
      expect(costs[FullTimeBillingMode.waiveExtraHours], 0);
      expect(costs[FullTimeBillingMode.customAmount], 3500);
    });

    test('lateCheckOutOptionCosts computes all 6 check-out options', () {
      const overstay = OverstayCharge(
        minutes: 150, // 2h 30m -> 0 nights, 3 hours
        nights: 0,
        hours: 3,
        nightPrice: 20000,
        hourPrice: 2500,
        amount: 7500,
      );
      final costs = lateCheckOutOptionCosts(
        charge: overstay,
        customAmount: 4000,
      );
      expect(costs[FullTimeBillingMode.roundUp], 20000);
      expect(costs[FullTimeBillingMode.halfDay], 10000);
      expect(costs[FullTimeBillingMode.quarterDay], 5000);
      expect(costs[FullTimeBillingMode.addExtraHours], 7500);
      expect(costs[FullTimeBillingMode.waiveExtraHours], 0);
      expect(costs[FullTimeBillingMode.customAmount], 4000);
    });
  });
}
