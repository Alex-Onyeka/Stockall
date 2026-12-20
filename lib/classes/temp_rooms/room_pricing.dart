import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';

// Room booking prices.
// Pure functions: no Hive, providers or Flutter, so they are unit tested
// in test/hotel_room_pricing_test.dart.
//
// Defaults for cases the rules don't cover are the constants in
// RoomPricingRules, so they can be changed in one place.

class RoomPricingRules {
  // Fixed conversions.
  static const int hoursPerDay = 24;
  static const int daysPerWeek = 7;
  static const int weeksPerMonth = 4;

  // A partial hour counts as a full hour (2h10m = 3h).
  static const bool roundPartialHourUp = true;

  // Full-time rounds any part day up to a full day (26h = 2 days).
  static const bool fullTimeRoundsPartDayUp = true;

  // Short-time with no hourly price: use the default-rate rule
  // (largest unit reached) on the exact hours.
  static const bool shortTimeFallsBackToDefaultRule = true;

  // No priced unit up to the booking's length: use the smallest larger
  // priced unit, pro-rated (monthly × 3/28 for 3 days).
  static const bool fallBackToLargerUnit = true;

  // A custom named price is a flat amount for the whole booking.
  static const bool customPriceIsFlat = true;

  // The discount (a percentage, or a fixed amount capped at the
  // subtotal so the total is never negative) comes off the calculated
  // amount. A custom amount replaces the total and gets no discount.
  static const bool discountAppliesToCustomAmount = false;

  // Amounts are rounded to 2 decimal places.
  static const int moneyDecimals = 2;
}

// Defaults for staying past the booked end.
class OverstayRules {
  // Default grace period when a hotel has not enabled one (0 = no grace period).
  static const int graceMinutes = 0;

  // After the full nights, up to this many hours are charged by the
  // hour; more than this is one more night.
  static const int fullNightAfterHours = 6;
}

int unitHours(int unit) {
  switch (unit) {
    case RoomPriceUnit.hourly:
      return 1;
    case RoomPriceUnit.daily:
      return RoomPricingRules.hoursPerDay;
    case RoomPriceUnit.weekly:
      return RoomPricingRules.hoursPerDay *
          RoomPricingRules.daysPerWeek;
    case RoomPriceUnit.monthly:
      return RoomPricingRules.hoursPerDay *
          RoomPricingRules.daysPerWeek *
          RoomPricingRules.weeksPerMonth;
    default:
      return 0;
  }
}

double roundMoney(double value) {
  final factor = _pow10(RoomPricingRules.moneyDecimals);
  return (value * factor).roundToDouble() / factor;
}

double _pow10(int n) {
  var result = 1.0;
  for (var i = 0; i < n; i++) {
    result *= 10;
  }
  return result;
}

// Hours charged for a booking: exact hours (partial hour rounded up) for
// short-time, whole days for full-time.
//
// Full-time counts local calendar days: the gap between the two wall
// clock times, so noon to noon is one day even across a clock change
// (a 23 or 25 hour day). Short-time counts the real time elapsed.
int billableHours({
  required DateTime start,
  required DateTime end,
  required int bookingType,
  int billingMode = FullTimeBillingMode.roundUp,
}) {
  final minutes =
      bookingType == BookingType.fullTime
          ? wallClockMinutes(start, end)
          : end.difference(start).inMinutes;
  if (minutes <= 0) return 0;
  final hours =
      RoomPricingRules.roundPartialHourUp
          ? (minutes + 59) ~/ 60
          : minutes ~/ 60;
  if (bookingType == BookingType.fullTime) {
    const perDay = RoomPricingRules.hoursPerDay;
    if (billingMode == FullTimeBillingMode.addExtraHours) {
      return hours;
    }
    if (billingMode == FullTimeBillingMode.waiveExtraHours ||
        billingMode == FullTimeBillingMode.halfDay ||
        billingMode == FullTimeBillingMode.quarterDay ||
        billingMode == FullTimeBillingMode.customAmount) {
      final wholeDays = hours ~/ perDay;
      final days = wholeDays < 1 ? 1 : wholeDays;
      return days * perDay;
    }
    final days =
        RoomPricingRules.fullTimeRoundsPartDayUp
            ? (hours + perDay - 1) ~/ perDay
            : hours ~/ perDay;
    return days * perDay;
  }
  return hours;
}

// Minutes between two local times as read on the clock, ignoring
// daylight-saving shifts.
int wallClockMinutes(DateTime start, DateTime end) {
  DateTime wall(DateTime d) {
    final l = d.toLocal();
    return DateTime.utc(l.year, l.month, l.day, l.hour, l.minute, l.second);
  }

  return wall(end).difference(wall(start)).inMinutes;
}

// The unit price entry for a unit, if it has a price above zero.
RoomPriceClass? priceForUnit(List<RoomPriceClass> prices, int unit) {
  for (final price in prices) {
    if (price.unit == unit && price.priceValue > 0) return price;
  }
  return null;
}

// The unit a booking is charged in by default, or null if none is
// priced. Short-time uses the hourly rate; otherwise (and as short-time's
// fallback) the largest unit the length reaches, falling back to the next
// smaller priced unit, then to the smallest larger priced unit.
int? defaultRateUnit({
  required List<RoomPriceClass> prices,
  required int hours,
  required int bookingType,
}) {
  if (hours <= 0) return null;
  if (bookingType == BookingType.shortTime) {
    if (priceForUnit(prices, RoomPriceUnit.hourly) != null) {
      return RoomPriceUnit.hourly;
    }
    if (!RoomPricingRules.shortTimeFallsBackToDefaultRule) {
      return null;
    }
  }

  const units = RoomPriceUnit.timeUnitsDescending;
  // Largest unit the length reaches (hourly is always reached).
  final reachedIndex = units.indexWhere((u) => hours >= unitHours(u));

  // That unit, then smaller ones.
  for (var i = reachedIndex; i < units.length; i++) {
    if (priceForUnit(prices, units[i]) != null) return units[i];
  }

  // Nothing priced at or below: the smallest larger priced unit.
  if (RoomPricingRules.fallBackToLargerUnit) {
    for (var i = reachedIndex - 1; i >= 0; i--) {
      if (priceForUnit(prices, units[i]) != null) return units[i];
    }
  }
  return null;
}

class BookingPrice {
  final int billedHours;
  final int? rateUnit;
  final String? ratePriceUuid;
  final String? rateName;
  final double? rateValue;

  // How many rate units are charged (10 days on a weekly rate = 10/7).
  final double quantity;
  final bool isCustomRate;
  final double subtotal;
  // As entered: a percentage (0 to 100) or, for a fixed discount, the
  // amount (see discountType).
  final double discount;
  final int discountType;
  // The money taken off.
  final double discountAmount;
  final bool isCustomAmount;
  final double total;
  // Populated when early check-in / late check-out adds an extra charge
  // on top of whole days (e.g. half day, quarter day, extra hours, custom).
  final int extraHours;
  final double extraHoursAmount;
  final String? extraChargeLabel;

  const BookingPrice({
    required this.billedHours,
    required this.rateUnit,
    required this.ratePriceUuid,
    required this.rateName,
    required this.rateValue,
    required this.quantity,
    required this.isCustomRate,
    required this.subtotal,
    required this.discount,
    this.discountType = BookingDiscountType.percentage,
    required this.discountAmount,
    required this.isCustomAmount,
    required this.total,
    this.extraHours = 0,
    this.extraHoursAmount = 0,
    this.extraChargeLabel,
  });

  // No priced rate could be found; staff must pick one or type an amount.
  bool get hasRate => rateValue != null;

  bool get isFixedDiscount => BookingDiscountType.isFixed(discountType);
}

// Prices a booking.
// selectedPriceUuid: a price entry staff switched to (unit or custom).
// customAmount: used only when the room allows custom prices.
// discount: a percentage, or a fixed amount when discountType is
// BookingDiscountType.fixed.
BookingPrice priceBooking({
  required List<RoomPriceClass> prices,
  required DateTime start,
  required DateTime end,
  required int bookingType,
  int billingMode = FullTimeBillingMode.roundUp,
  String? selectedPriceUuid,
  double? discount,
  int discountType = BookingDiscountType.percentage,
  bool allowCustomAmount = false,
  double? customAmount,
  double? extraHoursCustomAmount,
}) {
  final hours = billableHours(
    start: start,
    end: end,
    bookingType: bookingType,
    billingMode: billingMode,
  );

  RoomPriceClass? rate;
  var isCustomRate = false;
  if (selectedPriceUuid != null) {
    for (final price in prices) {
      if (price.uuid == selectedPriceUuid) {
        rate = price;
        isCustomRate = true;
        break;
      }
    }
  }
  if (rate == null) {
    final unit = defaultRateUnit(
      prices: prices,
      hours: hours,
      bookingType: bookingType,
    );
    rate = unit == null ? null : priceForUnit(prices, unit);
  }

  final rawMinutes =
      bookingType == BookingType.fullTime
          ? wallClockMinutes(start, end)
          : end.difference(start).inMinutes;
  final rawHours =
      rawMinutes <= 0
          ? 0
          : (RoomPricingRules.roundPartialHourUp
              ? (rawMinutes + 59) ~/ 60
              : rawMinutes ~/ 60);

  double quantity = 0;
  double subtotal = 0;
  int extraHours = 0;
  double extraHoursAmount = 0;
  String? extraChargeLabel;
  if (rate != null) {
    if (rate.isCustom) {
      quantity =
          RoomPricingRules.customPriceIsFlat ? 1 : hours.toDouble();
      subtotal = roundMoney(rate.priceValue * quantity);
    } else if (bookingType == BookingType.fullTime &&
        rate.unit != RoomPriceUnit.hourly) {
      const perDay = RoomPricingRules.hoursPerDay;
      final hasPartialExtra =
          rawHours > perDay && rawHours % perDay != 0;
      final dailyCost =
          priceForUnit(prices, RoomPriceUnit.daily)?.priceValue ??
          (rate.priceValue * (perDay / unitHours(rate.unit)));

      if (billingMode == FullTimeBillingMode.addExtraHours &&
          hasPartialExtra) {
        final wholeDays = rawHours ~/ perDay;
        extraHours = rawHours % perDay;
        final baseHours = wholeDays * perDay;
        final baseQty = baseHours / unitHours(rate.unit);
        final baseSubtotal = roundMoney(rate.priceValue * baseQty);
        final hourlyRate =
            priceForUnit(prices, RoomPriceUnit.hourly)?.priceValue ??
            (rate.priceValue / unitHours(rate.unit));
        extraHoursAmount = roundMoney(extraHours * hourlyRate);
        extraChargeLabel =
            'Extra hours ($extraHours hr${extraHours == 1 ? '' : 's'})';
        quantity = baseQty;
        subtotal = roundMoney(baseSubtotal + extraHoursAmount);
      } else if (billingMode == FullTimeBillingMode.halfDay &&
          hasPartialExtra) {
        extraHours = rawHours % perDay;
        quantity = hours / unitHours(rate.unit);
        final baseSubtotal = roundMoney(rate.priceValue * quantity);
        extraHoursAmount = roundMoney(dailyCost * 0.5);
        extraChargeLabel = 'Half day (50%)';
        subtotal = roundMoney(baseSubtotal + extraHoursAmount);
      } else if (billingMode == FullTimeBillingMode.quarterDay &&
          hasPartialExtra) {
        extraHours = rawHours % perDay;
        quantity = hours / unitHours(rate.unit);
        final baseSubtotal = roundMoney(rate.priceValue * quantity);
        extraHoursAmount = roundMoney(dailyCost * 0.25);
        extraChargeLabel = 'Quarter day (25%)';
        subtotal = roundMoney(baseSubtotal + extraHoursAmount);
      } else if (billingMode == FullTimeBillingMode.customAmount) {
        extraHours = hasPartialExtra ? rawHours % perDay : 0;
        quantity = hours / unitHours(rate.unit);
        final baseSubtotal = roundMoney(rate.priceValue * quantity);
        final customExtra =
            (extraHoursCustomAmount != null && extraHoursCustomAmount > 0)
                ? roundMoney(extraHoursCustomAmount)
                : 0.0;
        extraHoursAmount = customExtra;
        if (customExtra > 0) {
          extraChargeLabel = 'Custom extra hours';
        }
        subtotal = roundMoney(baseSubtotal + extraHoursAmount);
      } else {
        quantity = hours / unitHours(rate.unit);
        subtotal = roundMoney(rate.priceValue * quantity);
      }
    } else {
      quantity = hours / unitHours(rate.unit);
      subtotal = roundMoney(rate.priceValue * quantity);
    }
  }

  final isFixed = BookingDiscountType.isFixed(discountType);
  final entered = discount == null || discount < 0 ? 0.0 : discount;
  final discountValue =
      isFixed ? entered : entered.clamp(0, 100).toDouble();
  // The money off [base]: a fixed amount is capped at it.
  double discountOff(double base) => roundMoney(
    isFixed
        ? (discountValue > base ? base : discountValue)
        : base * discountValue / 100,
  );
  final custom = allowCustomAmount ? customAmount : null;
  final useCustomAmount = custom != null;

  double discountAmount = 0;
  double total;
  if (custom != null) {
    total = custom < 0 ? 0 : custom;
    if (RoomPricingRules.discountAppliesToCustomAmount) {
      discountAmount = discountOff(total);
      total -= discountAmount;
    }
  } else {
    discountAmount = discountOff(subtotal);
    total = subtotal - discountAmount;
  }

  return BookingPrice(
    billedHours: hours,
    rateUnit: rate?.unit,
    ratePriceUuid: rate?.uuid,
    rateName: rate?.displayName(),
    rateValue: rate?.priceValue,
    quantity: quantity,
    isCustomRate: isCustomRate,
    subtotal: subtotal,
    discount: discountValue,
    discountType:
        isFixed
            ? BookingDiscountType.fixed
            : BookingDiscountType.percentage,
    discountAmount: discountAmount,
    isCustomAmount: useCustomAmount,
    total: roundMoney(total),
    extraHours: extraHours,
    extraHoursAmount: extraHoursAmount,
    extraChargeLabel: extraChargeLabel,
  );
}

// Calculates the extra cost each FullTimeBillingMode adds for a room/stay,
// so the Early Check-In / Late Check-Out PopupMenu can display costs inline.
Map<int, double> earlyCheckInOptionCosts({
  required List<RoomPriceClass> prices,
  DateTime? start,
  DateTime? end,
  String? selectedPriceUuid,
  double? extraHoursCustomAmount,
}) {
  const perDay = RoomPricingRules.hoursPerDay;
  RoomPriceClass? rate;
  if (selectedPriceUuid != null) {
    for (final p in prices) {
      if (p.uuid == selectedPriceUuid) {
        rate = p;
        break;
      }
    }
  }
  rate ??=
      priceForUnit(prices, RoomPriceUnit.daily) ??
      priceForUnit(prices, RoomPriceUnit.weekly) ??
      priceForUnit(prices, RoomPriceUnit.monthly) ??
      priceForUnit(prices, RoomPriceUnit.hourly);

  final dailyCost =
      priceForUnit(prices, RoomPriceUnit.daily)?.priceValue ??
      (rate != null && !rate.isCustom
          ? rate.priceValue * (perDay / unitHours(rate.unit))
          : 0.0);

  final hourlyRate =
      priceForUnit(prices, RoomPriceUnit.hourly)?.priceValue ??
      (dailyCost / perDay);

  int extraHours = 1;
  if (start != null && end != null && end.isAfter(start)) {
    final rawMinutes = wallClockMinutes(start, end);
    final rawHours =
        RoomPricingRules.roundPartialHourUp
            ? (rawMinutes + 59) ~/ 60
            : rawMinutes ~/ 60;
    final rem = rawHours % perDay;
    extraHours = (rawHours > perDay && rem > 0) ? rem : 0;
  }

  return {
    FullTimeBillingMode.roundUp: roundMoney(dailyCost),
    FullTimeBillingMode.halfDay: roundMoney(dailyCost * 0.5),
    FullTimeBillingMode.quarterDay: roundMoney(dailyCost * 0.25),
    FullTimeBillingMode.addExtraHours: roundMoney(extraHours * hourlyRate),
    FullTimeBillingMode.waiveExtraHours: 0.0,
    FullTimeBillingMode.customAmount:
        (extraHoursCustomAmount != null && extraHoursCustomAmount > 0)
            ? roundMoney(extraHoursCustomAmount)
            : 0.0,
  };
}

// Calculates the late check-out / overstay charge for each FullTimeBillingMode
// during check-out when a guest stays past their booked end time.
Map<int, double> lateCheckOutOptionCosts({
  required OverstayCharge charge,
  double? customAmount,
}) {
  const perDay = RoomPricingRules.hoursPerDay;
  final dailyCost =
      charge.nightPrice ??
      (charge.hourPrice != null ? roundMoney(charge.hourPrice! * perDay) : 0.0);
  final hourlyRate = charge.hourPrice ?? (dailyCost / perDay);
  final wholeNightsCost =
      charge.nights > 0 ? roundMoney(charge.nights * dailyCost) : 0.0;
  final extraHours =
      charge.hours > 0
          ? charge.hours
          : (charge.nights == 0 && charge.minutes > 0 ? 1 : 0);

  return {
    FullTimeBillingMode.roundUp: roundMoney(wholeNightsCost + dailyCost),
    FullTimeBillingMode.halfDay: roundMoney(wholeNightsCost + dailyCost * 0.5),
    FullTimeBillingMode.quarterDay: roundMoney(
      wholeNightsCost + dailyCost * 0.25,
    ),
    FullTimeBillingMode.addExtraHours: roundMoney(
      wholeNightsCost + extraHours * hourlyRate,
    ),
    FullTimeBillingMode.waiveExtraHours: roundMoney(wholeNightsCost),
    FullTimeBillingMode.customAmount:
        (customAmount != null && customAmount > 0)
            ? roundMoney(customAmount)
            : 0.0,
  };
}

// What staying past the booked end costs, and how it is made up.
class OverstayCharge {
  // Time past the booked end.
  final int minutes;
  // Charged: whole nights, then hours.
  final int nights;
  final int hours;
  // Null when neither the booking nor the room has such a price.
  final double? nightPrice;
  final double? hourPrice;
  // Null when there is no price to work from: staff type the amount.
  final double? amount;

  const OverstayCharge({
    required this.minutes,
    required this.nights,
    required this.hours,
    this.nightPrice,
    this.hourPrice,
    this.amount,
  });
}

// The overstay charge of [booking] if the guest leaves at [now]: null by
// the booked end and within the grace period after it.
//
// A started hour counts as a full one, and each 24 hours is a night. The
// hours left over cost the hourly price, or a 24th of a night without
// one, and never more than a night; past fullNightAfterHours they are a
// night. With only an hourly price, every hour is charged at it.
//
// The booking's own rate comes first, then the room's [prices] (weekly
// and monthly divided by their days). The booking's discount isn't
// applied.
OverstayCharge? overstayChargeFor({
  required BookingRecord booking,
  required List<RoomPriceClass> prices,
  required DateTime now,
  int graceMinutes = OverstayRules.graceMinutes,
}) {
  final effectiveGrace = graceMinutes > 0 ? graceMinutes : 0;
  final minutes = now.difference(booking.end).inMinutes;
  if (minutes <= effectiveGrace) return null;
  final total = (minutes + 59) ~/ 60;

  double? ofUnit(int unit) {
    final own = booking.rateValue;
    if (booking.rateUnit == unit && own != null && own > 0) return own;
    return null;
  }

  double? nightOf(double? Function(int unit) price) {
    for (final unit in RoomPriceUnit.timeUnitsDescending.reversed) {
      if (unit == RoomPriceUnit.hourly) continue;
      final value = price(unit);
      if (value != null) {
        return value * RoomPricingRules.hoursPerDay / unitHours(unit);
      }
    }
    return null;
  }

  double? roomPrice(int unit) => priceForUnit(prices, unit)?.priceValue;

  final night = nightOf(ofUnit) ?? nightOf(roomPrice);
  final hour =
      ofUnit(RoomPriceUnit.hourly) ??
      roomPrice(RoomPriceUnit.hourly) ??
      (night == null ? null : night / RoomPricingRules.hoursPerDay);

  var nights = total ~/ RoomPricingRules.hoursPerDay;
  var hours = total % RoomPricingRules.hoursPerDay;
  if (night == null && hour != null) {
    nights = 0;
    hours = total;
  } else if (hours > OverstayRules.fullNightAfterHours ||
      (night != null && hour != null && hours * hour > night)) {
    nights++;
    hours = 0;
  }
  return OverstayCharge(
    minutes: minutes,
    nights: nights,
    hours: hours,
    nightPrice: night,
    hourPrice: hour,
    amount:
        hour == null
            ? null
            : roundMoney(nights * (night ?? 0) + hours * hour),
  );
}

// "2h 10m", "45m", "1d 2h".
String overstayTimeText(int minutes) {
  final days = minutes ~/ (60 * RoomPricingRules.hoursPerDay);
  final hours = minutes ~/ 60 % RoomPricingRules.hoursPerDay;
  final rest = minutes % 60;
  final parts = [
    if (days > 0) '${days}d',
    if (hours > 0) '${hours}h',
    if (rest > 0) '${rest}m',
  ];
  return parts.isEmpty ? '0m' : parts.join(' ');
}
