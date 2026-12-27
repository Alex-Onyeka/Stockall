import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';

// Booking money and list rules, and the receipts a booking creates.
// Pure functions, tested in test/hotel_booking_logic_test.dart.
//
// Receipt types (TempMainReceipt.salesTypeIndex):
//   4 = booking payment: positive amounts, counts in the day's revenue.
//   5 = booking refund: negative amounts and explicit negative payment
//       entries, so the day's revenue goes down on the refund day.

class BookingReceiptType {
  static const int payment = 4;
  static const int refund = 5;
}

const double bookingMoneyTolerance = 0.01;

//
// Check in
//

// A booking starting no more than this far ahead starts "now": Book Room
// asks whether the guest is checking in, and checking in then is on
// time (the start and price stay as booked).
const Duration bookingCheckInTolerance = Duration(minutes: 5);

bool startsNow(DateTime start, DateTime now) =>
    !start.isAfter(now.add(bookingCheckInTolerance));

// Book Room asks "Is the guest checking in now?" after saving a new
// booking that starts now, and only staff who may check guests in.
bool offerCheckInAfterBooking(
  BookingRecord booking,
  DateTime now, {
  required bool canCheckIn,
}) => canCheckIn && booking.isReserved && startsNow(booking.start, now);

// When the guest was checked in, or null if they weren't (reserved,
// or cancelled / no-show before check-in). Whether a booking is checked
// in comes from its status only: an active or checked-out booking with
// no recorded time (made before check-in times were synced, or by an
// older app) shows the later of created and start, the same estimate
// the server's backfill stores.
DateTime? checkInTimeOf(BookingRecord booking) {
  final at = booking.checkedInAt;
  if (at != null) return at;
  if (booking.status != BookingStatus.active &&
      booking.status != BookingStatus.checkedOut) {
    return null;
  }
  return booking.createdAt.isAfter(booking.start)
      ? booking.createdAt
      : booking.start;
}

// Reserved and its start has come (within the tolerance): the guest is
// expected but hasn't been checked in.
bool isAwaitingCheckIn(BookingRecord booking, DateTime now) =>
    booking.isReserved &&
    startsNow(booking.start, now) &&
    booking.end.isAfter(now);

//
// Money
//

// What is still owed. Negative when more was paid than the amount (after
// an edit lowered it): shown as "Overpaid by X".
double bookingBalance(BookingRecord booking) => roundMoney(
  booking.amount +
      booking.overstayCharge +
      booking.extraServicesTotal -
      booking.paid,
);

// "Overstay Charge (2h 10m)", for Booking Details and the prints.
String overstayChargeLabel(BookingRecord booking) {
  final minutes = booking.overstayMinutes ?? 0;
  return minutes > 0
      ? 'Overstay Charge (${overstayTimeText(minutes)})'
      : 'Overstay Charge';
}

// What a booking adds to a session's (and the Summary Report's) Bookings
// total: its amount and overstay charge (in the session the booking was
// made in), except a cancelled or no-show booking, whose room
// isn't charged: there it counts what was paid and kept (amount paid is
// already net of refunds), never more than its amount and never below 0.
double bookingSessionAmount(BookingRecord booking) {
  if (booking.isCancelled || booking.isNoShow) {
    final cap = booking.amount < 0 ? 0.0 : booking.amount;
    return roundMoney(booking.paid.clamp(0.0, cap).toDouble());
  }
  return roundMoney(booking.amount + booking.overstayCharge);
}

enum BookingPaymentStatus { unpaid, part, paid, overpaid }

BookingPaymentStatus bookingPaymentStatus(BookingRecord booking) {
  final balance = bookingBalance(booking);
  if (balance < -bookingMoneyTolerance) return BookingPaymentStatus.overpaid;
  if (balance <= bookingMoneyTolerance) return BookingPaymentStatus.paid;
  if (booking.paid <= bookingMoneyTolerance) {
    return BookingPaymentStatus.unpaid;
  }
  return BookingPaymentStatus.part;
}

String bookingPaymentStatusLabel(BookingPaymentStatus status) {
  switch (status) {
    case BookingPaymentStatus.unpaid:
      return 'Not Paid';
    case BookingPaymentStatus.part:
      return 'Part Payment';
    case BookingPaymentStatus.paid:
      return 'Paid';
    case BookingPaymentStatus.overpaid:
      return 'Overpaid';
  }
}

// Net paid from a booking's receipts: payments minus refunds (refund
// receipts already carry negative amounts).
double netPaidFromReceipts(Iterable<TempMainReceipt> receipts) {
  var total = 0.0;
  for (final receipt in receipts) {
    total += receipt.getTotalRevenue();
  }
  return roundMoney(total);
}

// The receipts that make up a booking's amount paid: the server's, minus
// those waiting to be deleted here, plus those created here and not
// uploaded yet (including any the server rejected, which stay queued).
// Each receipt is counted once.
List<TempMainReceipt> mergeBookingReceipts({
  required Iterable<TempMainReceipt> server,
  required Iterable<TempMainReceipt> localPending,
  required Set<String> pendingDeleteUuids,
}) {
  final byUuid = <String, TempMainReceipt>{};
  for (final receipt in [...server, ...localPending]) {
    final uuid = receipt.uuid;
    if (uuid == null || pendingDeleteUuids.contains(uuid)) continue;
    byUuid.putIfAbsent(uuid, () => receipt);
  }
  return byUuid.values.toList();
}

//
// Bookings list
//

enum BookingListTab { all, active, upcoming, past, unpaid }

extension BookingListTabLabel on BookingListTab {
  String get label {
    switch (this) {
      case BookingListTab.all:
        return 'All';
      case BookingListTab.active:
        return 'Active';
      case BookingListTab.upcoming:
        return 'Reservations';
      case BookingListTab.past:
        return 'Checked-Out';
      case BookingListTab.unpaid:
        return 'Unpaid';
    }
  }
}

// Active: checked in and holding the room now. Upcoming: not started
// yet, or reserved and not checked in before its end. Past: ended,
// checked out, cancelled, no-show, or reserved and never checked in by
// its end. Unpaid: money still owed.
// [balanceOf]: what a booking owes, cancelled bookings included (the
// Bookings page passes BookingMoney.unpaidBalance: a cancelled booking
// stays unpaid while its invoices owe). Without it, the room's balance,
// and a cancelled booking is never unpaid.
bool bookingInTab(
  BookingRecord booking,
  BookingListTab tab,
  DateTime now, {
  double Function(BookingRecord booking)? balanceOf,
}) {
  switch (tab) {
    case BookingListTab.all:
      return true;
    case BookingListTab.active:
      return booking.isCheckedIn && booking.end.isAfter(now);
    case BookingListTab.upcoming:
      return booking.isReserved && booking.end.isAfter(now);
    case BookingListTab.past:
      return !booking.holdsRoom || !booking.end.isAfter(now);
    case BookingListTab.unpaid:
      if (balanceOf != null) {
        return balanceOf(booking) > bookingMoneyTolerance;
      }
      return !booking.isCancelled &&
          !booking.isNoShow &&
          bookingBalance(booking) > bookingMoneyTolerance;
  }
}

// The booking holding a room right now (active, and its stay covers
// [now], or overstaying: checked in, past its end, not checked out), from
// [roomBookings] (one room's bookings), or null. Works
// whether or not Stockall manages the room's availability.
BookingRecord? activeBookingFor(
  Iterable<BookingRecord> roomBookings,
  DateTime now,
) {
  for (final booking in roomBookings) {
    if (bookingInTab(booking, BookingListTab.active, now)) return booking;
  }
  // A guest past check-out who hasn't been checked out still holds it.
  for (final booking in roomBookings) {
    if (isOverstaying(booking, now)) return booking;
  }
  return null;
}

// Room Details' Active Booking card: the checked-in guest
// (activeBookingFor), or else a reserved booking whose stay covers [now]
// (shown as Awaiting Check-In).
BookingRecord? currentBookingFor(
  Iterable<BookingRecord> roomBookings,
  DateTime now,
) {
  final active = activeBookingFor(roomBookings, now);
  if (active != null) return active;
  for (final booking in roomBookings) {
    if (booking.isReserved && booking.covers(now)) return booking;
  }
  return null;
}

// The dashboard's Room Bookings number: bookings holding a room now or
// later (the Active and Upcoming tabs).
int activeAndUpcomingBookings(
  Iterable<BookingRecord> bookings,
  DateTime now,
) {
  return bookings
      .where(
        (b) =>
            bookingInTab(b, BookingListTab.active, now) ||
            bookingInTab(b, BookingListTab.upcoming, now),
      )
      .length;
}

// The days picked with the Bookings page's date selector: whole days,
// from the start of the first to the end of the last (one day for a
// single date). A booking is "on" these days when its stay overlaps them.
class BookingDays {
  final DateTime start; // inclusive
  final DateTime end; // exclusive

  BookingDays._(this.start, this.end);

  factory BookingDays.single(DateTime day) =>
      BookingDays.range(day, day);

  // Either order; a missing last day means just the first.
  factory BookingDays.range(DateTime first, DateTime? last) {
    var a = DateTime(first.year, first.month, first.day);
    var b = last == null ? a : DateTime(last.year, last.month, last.day);
    if (b.isBefore(a)) {
      final t = a;
      a = b;
      b = t;
    }
    return BookingDays._(a, DateTime(b.year, b.month, b.day + 1));
  }

  bool get isSingleDay =>
      DateTime(start.year, start.month, start.day + 1) == end;

  // The day as picked for a single date, else the last day of the range.
  DateTime get lastDay => DateTime(end.year, end.month, end.day - 1);

  bool isToday(DateTime now) =>
      isSingleDay &&
      start.year == now.year &&
      start.month == now.month &&
      start.day == now.day;

  bool overlaps(BookingRecord booking) => booking.overlaps(start, end);
}

// The All tab's groups, in order: holding the room now, starting later,
// money still owed, then the rest.
int _allTabGroup(
  BookingRecord booking,
  DateTime now,
  double Function(BookingRecord booking)? balanceOf,
) {
  if (bookingInTab(booking, BookingListTab.active, now)) return 0;
  if (bookingInTab(booking, BookingListTab.upcoming, now)) return 1;
  if (bookingInTab(booking, BookingListTab.unpaid, now, balanceOf: balanceOf)) {
    return 2;
  }
  return 3;
}

// Search matches the customer or room name.
//
// [days] (the date selector) limits only past bookings: the Past tab,
// and the past bookings in All, by stay overlap. Active, Upcoming and
// Unpaid are about now and ignore it. Null = not limited.
//
// Order: the All tab goes active (soonest check-out first), upcoming
// (soonest check-in first), unpaid, then past (both newest check-in
// first). Other tabs: newest check-in first.
//
// [balanceOf]: what a booking owes, for Unpaid (see bookingInTab).
bool _matchesBookingSearch(BookingRecord b, String query) {
  if (query.isEmpty) return true;
  if (b.roomName.toLowerCase().contains(query)) return true;
  if ((b.customerName ?? '').toLowerCase().contains(query)) return true;
  if ((b.staffName ?? '').toLowerCase().contains(query)) return true;

  final phone = (b.customerPhone ?? '').toLowerCase();
  if (phone.isNotEmpty) {
    if (phone.contains(query)) return true;
    final cleanPhone = phone.replaceAll(RegExp(r'[\s\-()]'), '');
    final cleanQuery = query.replaceAll(RegExp(r'[\s\-()]'), '');
    if (cleanQuery.isNotEmpty && cleanPhone.contains(cleanQuery)) return true;
  }

  // Match against the booking's actual room cost (b.amount only — no orders
  // or extra services).
  final numericQuery = query.replaceAll(RegExp(r'[,\s₦\$£€₵]'), '');
  if (numericQuery.isNotEmpty &&
      RegExp(r'^\d+(\.\d*)?$').hasMatch(numericQuery)) {
    final wholeStr =
        b.amount.truncateToDouble() == b.amount
            ? b.amount.toInt().toString()
            : b.amount.toString();
    final fixedStr = b.amount.toStringAsFixed(2);
    if (wholeStr.contains(numericQuery) || fixedStr.contains(numericQuery)) {
      return true;
    }
  }
  return false;
}

List<BookingRecord> filterBookings({
  required Iterable<BookingRecord> bookings,
  required BookingListTab tab,
  required String search,
  required DateTime now,
  BookingDays? days,
  double Function(BookingRecord booking)? balanceOf,
}) {
  final query = search.trim().toLowerCase();
  final list =
      bookings
          .where((b) => bookingInTab(b, tab, now, balanceOf: balanceOf))
          .where(
            (b) =>
                days == null ||
                tab == BookingListTab.active ||
                tab == BookingListTab.upcoming ||
                tab == BookingListTab.unpaid ||
                // Past, or All: only past bookings are limited.
                (tab == BookingListTab.all &&
                    _allTabGroup(b, now, balanceOf) < 3) ||
                days.overlaps(b),
          )
          .where((b) => _matchesBookingSearch(b, query))
          .toList();
  if (tab != BookingListTab.all) {
    return list..sort((a, b) => b.start.compareTo(a.start));
  }
  final groups = {
    for (final b in list) b.uuid: _allTabGroup(b, now, balanceOf),
  };
  return list..sort((a, b) {
    final ga = groups[a.uuid]!;
    final gb = groups[b.uuid]!;
    if (ga != gb) return ga.compareTo(gb);
    switch (ga) {
      case 0:
        return a.end.compareTo(b.end);
      case 1:
        return a.start.compareTo(b.start);
      default:
        return b.start.compareTo(a.start);
    }
  });
}

// One customer's bookings for the Customer Details page: Active first
// (soonest check-out first), then Upcoming (soonest check-in first), then
// the rest (ended, checked out and cancelled together, newest check-in
// first), as within the Bookings page's All tab.
List<BookingRecord> customerBookings(
  Iterable<BookingRecord> bookings,
  String customerUuid,
  DateTime now,
) {
  int group(BookingRecord b) {
    switch (bookingStateOf(b, now)) {
      case BookingState.active:
        return 0;
      case BookingState.upcoming:
        return 1;
      default:
        return 2;
    }
  }

  final list = bookings.where((b) => b.customerUuid == customerUuid).toList();
  final groups = {for (final b in list) b.uuid: group(b)};
  return list..sort((a, b) {
    final ga = groups[a.uuid]!;
    final gb = groups[b.uuid]!;
    if (ga != gb) return ga.compareTo(gb);
    switch (ga) {
      case 0:
        return a.end.compareTo(b.end);
      case 1:
        return a.start.compareTo(b.start);
      default:
        return b.start.compareTo(a.start);
    }
  });
}

//
// Validation (null = OK, otherwise the message to show)
//

// The end can be the same day as the start, at a later hour.
String? validateBookingDates({
  required DateTime? start,
  required DateTime? end,
}) {
  if (start == null) return 'Choose when the booking starts.';
  if (end == null) return 'Choose when the booking ends.';
  if (!end.isAfter(start)) return 'The end must be after the start.';
  return null;
}

// [accountBalance]: the customer's account balance, or null when there
// is no saved customer (Account can't be used then).
String? validateBookingPayment({
  required double amount,
  required double balance,
  required List<PaymentEntry> entries,
  double? accountBalance,
}) {
  if (amount <= 0) return 'Enter a payment amount above zero.';
  if (amount - balance > bookingMoneyTolerance) {
    return 'The payment can\'t be more than the balance on the booking.';
  }
  // Only a split can have none: nothing added, or all zero.
  if (entries.isEmpty) return 'Add a payment method to the split.';
  return PaymentBreakdown(
    entries,
  ).validate(total: amount, accountBalance: accountBalance);
}

// A refund goes back by one method. Account needs a saved customer and
// Manage Customer Account on ([accountAllowed]).
String? validateRefund({
  required double amount,
  required double netPaid,
  required String method,
  required bool accountAllowed,
  String overLimitMessage = 'The refund can\'t be more than what was paid.',
}) {
  if (amount <= 0) return 'Enter a refund amount above zero.';
  if (amount - netPaid > bookingMoneyTolerance) {
    return overLimitMessage;
  }
  if (method.trim().isEmpty || method == PaymentMethods.split) {
    return 'Choose how the refund is paid.';
  }
  if (method == PaymentMethods.account && !accountAllowed) {
    return 'A refund to the customer\'s account needs a saved customer and Manage Customer Account turned on.';
  }
  return null;
}

//
// Payment method and times (used by the booking pickers)
//

class BookingPaymentOption {
  static const int cash = 0;
  static const int bank = 1;
  static const int split = 2;
  static const int account = 3;
}

// The payment entry for [amount] paid by one method ([option]: Cash,
// Bank or Account). [bankName] is the custom bank's name (null or empty
// = plain "Bank"). A split's entries come from bookingSplitEntries.
List<PaymentEntry> bookingPaymentEntries({
  required int option,
  required double amount,
  String? bankName,
}) {
  final bank =
      bankName == null || bankName.trim().isEmpty
          ? PaymentMethods.bank
          : bankName.trim();
  switch (option) {
    case BookingPaymentOption.bank:
      return [PaymentEntry(method: bank, amount: amount)];
    case BookingPaymentOption.account:
      return [PaymentEntry(method: PaymentMethods.account, amount: amount)];
    default:
      return [PaymentEntry(method: PaymentMethods.cash, amount: amount)];
  }
}

//
// Split payment (BookingSplitPayment, like Make Sales' split)
//

// One method in a split and its amount. [key] is Cash, Bank or Account
// by its constant, or a custom bank's uuid (two methods at one bank
// share a name but never a key), as in Make Sales.
class BookingSplitRow {
  final String key;
  final double amount;

  const BookingSplitRow(this.key, this.amount);
}

// The payment entries a split saves, in the order added: custom banks
// by name (PaymentMethod.labelForKey), zero amounts dropped.
List<PaymentEntry> bookingSplitEntries(
  List<BookingSplitRow> rows,
  List<PaymentMethod> banks,
) {
  return [
    for (final row in rows)
      if (row.amount > 0)
        PaymentEntry(
          method: PaymentMethod.labelForKey(row.key, banks),
          amount: row.amount,
        ),
  ];
}

// The custom bank saved as the receipt's selected bank: the only custom
// bank in the split with an amount, else null (the entries keep every
// bank's name either way).
PaymentMethod? bookingSplitSelectedBank(
  List<BookingSplitRow> rows,
  List<PaymentMethod> banks,
) {
  PaymentMethod? found;
  for (final row in rows) {
    if (row.amount <= 0) continue;
    for (final bank in banks) {
      if (bank.uuid != row.key) continue;
      if (found != null) return null;
      found = bank;
    }
  }
  return found;
}

// What a method added to the split starts with: what is left of
// [total] (never below zero); for Account, no more than its balance.
double bookingSplitStartAmount({
  required String key,
  required double total,
  required double alreadySplit,
  double? accountBalance,
}) {
  var left = roundMoney(total - alreadySplit);
  if (left < 0) left = 0;
  if (key == PaymentMethods.account) {
    final balance =
        accountBalance == null || accountBalance < 0 ? 0.0 : accountBalance;
    if (left > balance) left = balance;
  }
  return left;
}

// The methods that can still be added, in order: Cash, plain Bank, each
// custom bank, then Account (a saved customer with Manage Customer
// Account on).
List<String> bookingSplitAvailableKeys({
  required List<String> active,
  required List<PaymentMethod> banks,
  required bool accountAllowed,
}) {
  return [
    for (final key in [
      PaymentMethods.cash,
      PaymentMethods.bank,
      for (final bank in banks) bank.uuid,
      if (accountAllowed) PaymentMethods.account,
    ])
      if (!active.contains(key)) key,
  ];
}

// The time a picked day starts with: 12:00 PM, unless that isn't after
// [notBefore] on the same day (an end picked on the start's day), then
// the next whole hour after it, kept on that day.
DateTime defaultBookingMoment({
  required DateTime day,
  DateTime? notBefore,
  int defaultHour = 12,
  int defaultMinute = 0,
}) {
  final preferred = DateTime(
    day.year,
    day.month,
    day.day,
    defaultHour,
    defaultMinute,
  );
  if (notBefore == null || preferred.isAfter(notBefore)) return preferred;
  final sameDay =
      notBefore.year == day.year &&
      notBefore.month == day.month &&
      notBefore.day == day.day;
  if (!sameDay) return preferred;
  final nextHour = DateTime(
    day.year,
    day.month,
    day.day,
    notBefore.hour + 1,
  );
  if (nextHour.day != day.day) {
    return DateTime(day.year, day.month, day.day, 23, 59);
  }
  return nextHour;
}

//
// Book Room form
//

// What is paid when the booking is created.
enum BookingPayNow { paid, part, unpaid }

extension BookingPayNowLabel on BookingPayNow {
  String get label {
    switch (this) {
      case BookingPayNow.paid:
        return 'Paid';
      case BookingPayNow.part:
        return 'Part Payment';
      case BookingPayNow.unpaid:
        return 'Not Paid';
    }
  }
}

// The amount paid now: the total, the typed part amount, or nothing.
double bookingPayNowAmount({
  required BookingPayNow payNow,
  required double total,
  double? partAmount,
}) {
  switch (payNow) {
    case BookingPayNow.paid:
      return roundMoney(total);
    case BookingPayNow.part:
      return roundMoney(partAmount ?? 0);
    case BookingPayNow.unpaid:
      return 0;
  }
}

// Checks the form's own fields (dates, rate and payment amounts are
// checked separately). Null = OK.
// [subtotal]: the calculated amount before discount, which a fixed
// discount can't be more than (not checked when a custom amount is
// typed, since it takes no discount).
String? validateBookingForm({
  required String discountText,
  int discountType = BookingDiscountType.percentage,
  double? subtotal,
  required String customAmountText,
  required bool allowCustomAmount,
  required bool hasRate,
}) {
  final hasCustom =
      allowCustomAmount && customAmountText.trim().isNotEmpty;
  if (discountText.trim().isNotEmpty) {
    final discount = parseRoomAmount(discountText);
    if (BookingDiscountType.isFixed(discountType)) {
      if (discount == null || discount < 0) {
        return 'Enter a valid discount amount.';
      }
      if (!hasCustom &&
          subtotal != null &&
          discount - subtotal > bookingMoneyTolerance) {
        return 'The discount can\'t be more than the total.';
      }
    } else if (discount == null || discount < 0 || discount > 100) {
      return 'The discount must be a percentage between 0 and 100.';
    }
  }
  if (hasCustom) {
    final custom = parseRoomAmount(customAmountText);
    if (custom == null || custom < 0) {
      return 'Enter a valid custom amount.';
    }
  }
  if (!hasRate && !hasCustom) {
    return 'This room has no price for this booking. Choose a price, add prices in Edit Room${allowCustomAmount ? ', or type a custom amount' : ''}.';
  }
  return null;
}

// Part payment: above zero and not more than the total.
String? validatePartPayment({
  required double? amount,
  required double total,
}) {
  if (amount == null || amount <= 0) {
    return 'Enter the part payment amount.';
  }
  if (amount - total > bookingMoneyTolerance) {
    return 'The part payment can\'t be more than the booking amount.';
  }
  return null;
}

// [base] with a new room, dates, type and price. Identity, staff,
// status, customer, amount paid and room service are kept (payments stay
// with the booking when it's edited). Built new so rate fields can
// become null.
BookingRecord applyBookingPrice({
  required BookingRecord base,
  required String roomUuid,
  required String roomName,
  required DateTime start,
  required DateTime end,
  required int bookingType,
  required BookingPrice price,
  int? billingMode,
  double? extraHoursCustomAmount,
  int? lateCheckOutBillingMode,
  double? lateCheckOutCustomAmount,
}) {
  final effectiveBillingMode = billingMode ?? base.billingMode;
  final effectiveLateMode =
      lateCheckOutBillingMode ?? base.lateCheckOutBillingMode;
  return BookingRecord(
    uuid: base.uuid,
    shopId: base.shopId,
    roomUuid: roomUuid,
    roomName: roomName,
    customerUuid: base.customerUuid,
    customerName: base.customerName,
    customerPhone: base.customerPhone,
    customerIdNumber: base.customerIdNumber,
    customerAdditionalInfo: base.customerAdditionalInfo,
    start: start,
    end: end,
    bookingType: bookingType,
    billedHours: price.billedHours,
    rateUnit: price.rateUnit,
    ratePriceUuid: price.ratePriceUuid,
    rateName: price.rateName,
    rateValue: price.rateValue,
    isCustomRate: price.isCustomRate,
    subtotal: price.subtotal,
    discount: price.discount > 0 ? price.discount : null,
    isCustomAmount: price.isCustomAmount,
    amount: price.total,
    status: base.status,
    checkedInAt: base.checkedInAt,
    sessionUuid: base.sessionUuid,
    cancelledAt: base.cancelledAt,
    cancelReason: base.cancelReason,
    comment: base.comment,
    staffId: base.staffId,
    staffName: base.staffName,
    departmentUuid: base.departmentUuid,
    departmentName: base.departmentName,
    createdAt: base.createdAt,
    updatedAt: base.updatedAt,
    amountPaid: base.amountPaid,
    // Saved only with a discount; null reads as a percentage.
    discountType: price.discount > 0 ? price.discountType : null,
    billingMode:
        bookingType == BookingType.fullTime
            ? (effectiveBillingMode == FullTimeBillingMode.roundUp
                ? null
                : effectiveBillingMode)
            : null,
    extraHoursCustomAmount:
        bookingType == BookingType.fullTime &&
                effectiveBillingMode == FullTimeBillingMode.customAmount
            ? (extraHoursCustomAmount ?? base.extraHoursCustomAmount)
            : null,
    lateCheckOutBillingMode:
        bookingType == BookingType.fullTime
            ? (effectiveLateMode == FullTimeBillingMode.roundUp
                ? null
                : effectiveLateMode)
            : null,
    lateCheckOutCustomAmount:
        bookingType == BookingType.fullTime &&
                effectiveLateMode == FullTimeBillingMode.customAmount
            ? (lateCheckOutCustomAmount ?? base.lateCheckOutCustomAmount)
            : null,
    roomServices: base.roomServices,
    checkedOutAt: base.checkedOutAt,
    overstayMinutes: base.overstayMinutes,
    overstayAmount: base.overstayAmount,
  );
}

//
// Bookings list and Booking Details
//

// The chip on a booking: where it is in its life.
enum BookingState {
  reserved,
  upcoming,
  active,
  ended,
  checkedOut,
  cancelled,
  noShow,
  // Reserved, its start has come, not checked in yet.
  awaitingCheckIn,
  // Reserved, its end has passed, never checked in.
  notCheckedIn,
}

extension BookingStateLabel on BookingState {
  String get label {
    switch (this) {
      case BookingState.reserved:
        return 'Reserved';
      case BookingState.awaitingCheckIn:
        return 'Awaiting Check-In';
      case BookingState.notCheckedIn:
        return 'Not Checked In';
      case BookingState.upcoming:
        return 'Upcoming';
      case BookingState.active:
        return 'Active';
      case BookingState.ended:
        return 'Due for Check-Out';
      case BookingState.checkedOut:
        return 'Checked Out';
      case BookingState.cancelled:
        return 'Cancelled';
      case BookingState.noShow:
        return 'No-Show';
    }
  }
}

BookingState bookingStateOf(BookingRecord booking, DateTime now) {
  if (booking.status == BookingStatus.cancelled) {
    return BookingState.cancelled;
  }
  if (booking.status == BookingStatus.checkedOut) {
    return BookingState.checkedOut;
  }
  if (booking.status == BookingStatus.noShow) {
    return BookingState.noShow;
  }
  if (booking.status == BookingStatus.reserved) {
    if (!booking.end.isAfter(now)) return BookingState.notCheckedIn;
    if (startsNow(booking.start, now)) return BookingState.awaitingCheckIn;
    return BookingState.reserved;
  }
  // Every checked-in booking is Active until its booked end passes.
  if (booking.end.isAfter(now)) return BookingState.active;
  return BookingState.ended;
}

// The saved booking's price, for the same breakdown as Book Room.
BookingPrice bookingPriceOf(BookingRecord booking) {
  final unit = booking.rateUnit;
  final hasUnitRate =
      booking.rateValue != null &&
      unit != null &&
      unit != RoomPriceUnit.custom;
  final rawDiscount = booking.discount ?? 0;
  final isFixed = BookingDiscountType.isFixed(booking.discountType);
  final clampedDiscount =
      rawDiscount <= 0
          ? 0.0
          : (isFixed ? rawDiscount : rawDiscount.clamp(0.0, 100.0));
  return BookingPrice(
    billedHours: booking.billedHours,
    rateUnit: unit,
    ratePriceUuid: booking.ratePriceUuid,
    rateName: booking.rateName,
    rateValue: booking.rateValue,
    quantity:
        hasUnitRate
            ? booking.billedHours / unitHours(unit)
            : (booking.rateValue != null ? 1 : 0),
    isCustomRate: booking.isCustomRate,
    subtotal: booking.subtotal,
    discount: clampedDiscount,
    discountType:
        isFixed ? BookingDiscountType.fixed : BookingDiscountType.percentage,
    discountAmount:
        booking.isCustomAmount
            ? 0
            : roundMoney(
              booking.subtotal <= 0
                  ? 0
                  : (isFixed
                      ? clampedDiscount.clamp(0.0, booking.subtotal)
                      : booking.subtotal * clampedDiscount / 100),
            ),
    isCustomAmount: booking.isCustomAmount,
    total: booking.amount,
  );
}

// Cancelling a booking that has payments.
enum RefundChoice { none, full, partial }

extension RefundChoiceLabel on RefundChoice {
  String get label {
    switch (this) {
      case RefundChoice.none:
        return 'No Refund';
      case RefundChoice.full:
        return 'Full Refund';
      case RefundChoice.partial:
        return 'Partial Refund';
    }
  }
}

double refundAmountFor({
  required RefundChoice choice,
  required double netPaid,
  double? partialAmount,
}) {
  switch (choice) {
    case RefundChoice.none:
      return 0;
    case RefundChoice.full:
      return roundMoney(netPaid < 0 ? 0 : netPaid);
    case RefundChoice.partial:
      return roundMoney(partialAmount ?? 0);
  }
}

//
// Deleting a booking receipt (receipt page)
//

// The booking's amount paid once [receipt] is deleted: a payment comes
// off, a refund (negative) is added back.
double paidAfterDeletingReceipt(
  BookingRecord booking,
  TempMainReceipt receipt,
) => roundMoney(booking.paid - receipt.getTotalRevenue());

// Deleting a booking payment must not leave refunds above payments: the
// refund has to be deleted first. Checked against the booking's receipts
// and its stored amount paid (receipts are read by date window, so this
// device may not hold them all). Null when the delete may go ahead.
String? bookingReceiptDeleteError({
  required TempMainReceipt receipt,
  required Iterable<TempMainReceipt> receipts,
  BookingRecord? booking,
}) {
  if (receipt.salesTypeIndex != BookingReceiptType.payment) return null;
  final fromReceipts = netPaidFromReceipts(
    receipts.where((r) => r.uuid != receipt.uuid),
  );
  final fromBooking =
      booking == null ? 0.0 : paidAfterDeletingReceipt(booking, receipt);
  if (fromReceipts < -bookingMoneyTolerance ||
      fromBooking < -bookingMoneyTolerance) {
    return 'Refunds on this booking would then be more than its payments. Delete the refund receipt first, then this payment.';
  }
  return null;
}

//
// Refund Overpayment
//

// What was paid above the booking amount, less what the booking's
// invoices still owe ([invoicesOwed]: the overpayment covers them first),
// so the combined overpayment. 0 when nothing is left over.
double overpaidAmount(BookingRecord booking, {double invoicesOwed = 0}) {
  final balance = roundMoney(bookingBalance(booking) + invoicesOwed);
  return balance < 0 ? -balance : 0;
}

// Any booking that isn't cancelled (checked-out ones too) can give back
// an overpayment, while there is one after its invoices ([invoicesOwed]).
bool canRefundOverpayment(BookingRecord booking, {double invoicesOwed = 0}) =>
    !booking.isCancelled &&
    overpaidAmount(booking, invoicesOwed: invoicesOwed) > bookingMoneyTolerance;

// Same rules as a cancel refund, limited to the overpaid amount.
String? validateOverpaymentRefund({
  required double amount,
  required double overpaid,
  required String method,
  required bool accountAllowed,
}) => validateRefund(
  amount: amount,
  netPaid: overpaid,
  method: method,
  accountAllowed: accountAllowed,
  overLimitMessage: 'The refund can\'t be more than the overpaid amount.',
);

//
// Check out
//

// Only a checked-in booking that has started can be checked out (including
// overstaying guests whose stay end time has passed).
bool canCheckOut(BookingRecord booking, DateTime now) =>
    booking.isCheckedIn && !now.isBefore(booking.start);

// Check out ends the booking now, but never later than the booked end.
DateTime checkOutEnd(BookingRecord booking, DateTime now) =>
    now.isBefore(booking.end) ? now : booking.end;

// What check out saves: the new end, and the amount for the time stayed.
class BookingCheckOut {
  final DateTime end;
  final double amount;
  final int billedHours;
  final double subtotal;
  // True when the amount was worked out again for the time stayed.
  final bool recalculated;
  // That price before it is kept at what was paid (when recalculated).
  final double? stayedAmount;

  const BookingCheckOut({
    required this.end,
    required this.amount,
    required this.billedHours,
    required this.subtotal,
    this.recalculated = false,
    this.stayedAmount,
  });

  // The time-stayed price was below what was paid, so the amount is
  // what was paid.
  bool get keptAtPaid =>
      recalculated &&
      stayedAmount != null &&
      amount - stayedAmount! > bookingMoneyTolerance;
}

// Check out before the booked end, with money still owed: the amount is
// worked out again for the time stayed (start to check out) at the
// booking's own rate (same unit and price, the same rounding to hours
// or whole days, and its discount; a fixed discount is kept whole,
// capped at the new subtotal). Never below what was paid, never above
// the booked amount.
//
// Unchanged when the booking is fully paid, ends at or after its booked
// end, or isn't priced by time: a custom amount or a custom named price.
BookingCheckOut checkOutFor(BookingRecord booking, DateTime now) {
  final end = checkOutEnd(booking, now);
  final unchanged = BookingCheckOut(
    end: end,
    amount: booking.amount,
    billedHours: booking.billedHours,
    subtotal: booking.subtotal,
  );
  if (!end.isBefore(booking.end)) return unchanged;
  if (bookingBalance(booking) <= bookingMoneyTolerance) return unchanged;
  final unit = booking.rateUnit;
  final value = booking.rateValue;
  if (booking.isCustomAmount ||
      unit == null ||
      value == null ||
      unit == RoomPriceUnit.custom) {
    return unchanged;
  }
  // The booking's rate as a one-price list, picked so the same unit is
  // used (not the default rule for the shorter stay).
  final rate = RoomPriceClass(
    uuid: booking.ratePriceUuid ?? 'booking-rate',
    roomUuid: booking.roomUuid,
    unit: unit,
    priceValue: value,
    createdAt: booking.createdAt,
  );
  final price = priceBooking(
    prices: [rate],
    start: booking.start,
    end: end,
    bookingType: booking.bookingType,
    selectedPriceUuid: rate.uuid,
    discount: booking.discount,
    discountType: booking.discountType ?? BookingDiscountType.percentage,
  );
  if (price.total - booking.amount >= -bookingMoneyTolerance) {
    return unchanged;
  }
  final amount = roundMoney(
    price.total < booking.paid ? booking.paid : price.total,
  );
  return BookingCheckOut(
    end: end,
    amount: amount,
    billedHours: price.billedHours,
    subtotal: price.subtotal,
    recalculated: true,
    stayedAmount: price.total,
  );
}

//
// Changing the customer
//

// What [booking]'s customer paid from their account on it, net: Account
// on its payments minus Account on its refunds (refund amounts are
// negative). Only this customer's booking payments and refunds count,
// and never more than the booking's amount paid. 0 without a saved
// customer.
double accountRefundOnRemove(
  BookingRecord booking,
  Iterable<TempMainReceipt> receipts,
) {
  final customerUuid = booking.customerUuid;
  if (customerUuid == null) return 0;
  var net = 0.0;
  for (final receipt in receipts) {
    if (!receipt.isBookingReceipt ||
        receipt.bookingUuid != booking.uuid ||
        receipt.customerUuid != customerUuid) {
      continue;
    }
    net += receipt.customerAccount ?? 0;
  }
  net = roundMoney(net);
  if (net <= bookingMoneyTolerance) return 0;
  return net > booking.paid ? roundMoney(booking.paid) : net;
}

// Why the customer can't be removed or added now, or null. Only while
// the booking is active or upcoming (not cancelled, checked out, or ended).
String? customerChangeBlockedReason(BookingRecord booking, {DateTime? now}) {
  final current = now ?? DateTime.now();
  return booking.holdsRoom && booking.end.isAfter(current)
      ? null
      : 'Only an active booking\'s customer can be changed.';
}

//
// Room service
//

// Why room service (and extra services) can't be added, changed or removed,
// or null. Allowed for a guest past check-out until they are checked out.
String? roomServiceBlockedReason(
  BookingRecord booking, {
  DateTime? now,
  bool isRoomRestricted = false,
  String? restrictedReason,
}) {
  if (booking.isCancelled) {
    return 'This booking is cancelled, so its room service can\'t be changed.';
  }
  if (!booking.holdsRoom) {
    return 'This booking is checked out, so its room service can\'t be changed.';
  }
  final at = now ?? DateTime.now();
  if (!booking.end.isAfter(at) && !isOverstaying(booking, at)) {
    return 'This booking has ended, so its room service can\'t be changed.';
  }
  if (isRoomRestricted) return restrictedRoomServiceReason(restrictedReason);
  return null;
}

// Why no room service can be entered in a restricted room, with or
// without a booking.
String restrictedRoomServiceReason(String? restrictedReason) {
  final why = restrictedReason?.trim();
  if (why != null && why.isNotEmpty) {
    return 'This room is restricted, so no service can be entered ($why).';
  }
  return 'This room is restricted, so no service can be entered.';
}

// [records] with [record] added, or in place of the one with its uuid.
List<BookingRoomService> withRoomService(
  List<BookingRoomService> records,
  BookingRoomService record,
) {
  final index = records.indexWhere((r) => r.uuid == record.uuid);
  if (index < 0) return [...records, record];
  return [...records]..[index] = record;
}

// Booking Details' list: latest time first (then the latest added).
List<BookingRoomService> roomServicesNewestFirst(BookingRecord booking) =>
    [...booking.getRegularRoomServices()]..sort((a, b) {
      final byTime = b.time.compareTo(a.time);
      return byTime != 0 ? byTime : b.createdAt.compareTo(a.createdAt);
    });

List<BookingRoomService> extraServicesNewestFirst(BookingRecord booking) =>
    [...booking.getExtraServices()]..sort((a, b) {
      final byTime = b.time.compareTo(a.time);
      return byTime != 0 ? byTime : b.createdAt.compareTo(a.createdAt);
    });

// Who a new record is assigned to: the room's first attendant who is
// still a sub-staff ([subStaffUuids]), else nobody.
String? defaultRoomServiceAttendant(
  List<String> roomAttendantUuids,
  Iterable<String> subStaffUuids,
) {
  final existing = subStaffUuids.toSet();
  for (final uuid in roomAttendantUuids) {
    if (existing.contains(uuid)) return uuid;
  }
  return null;
}

//
// Receipts
//

TempMainReceipt _bookingReceipt({
  required BookingRecord booking,
  required int type,
  required String uuid,
  required DateTime createdAt,
  required String? staffId,
  required String? staffName,
  required String paymentMethod,
  required double cash,
  required double bank,
  required double account,
  required List<PaymentEntry> entries,
  required double? balance,
  PaymentMethod? selectedBank,
  String? comment,
}) {
  return TempMainReceipt(
    uuid: uuid,
    createdAt: createdAt,
    shopId: booking.shopId,
    staffId: staffId,
    staffName: staffName,
    customerName: booking.customerName,
    customerUuid: booking.customerUuid,
    paymentMethod: paymentMethod,
    cashAlt: cash,
    bank: bank,
    customerAccount: account,
    paymentEntries: entries,
    selectedBank: selectedBank,
    balance: balance,
    isInvoice: false,
    salesTypeIndex: type,
    departmentName: booking.departmentName,
    departmentUuidNew: booking.departmentUuid,
    cartName: null,
    subStaffName: null,
    comment: comment,
    bookingUuid: booking.uuid,
    roomUuid: booking.roomUuid,
    roomName: booking.roomName,
    bookingStart: booking.start,
    bookingEnd: booking.end,
  );
}

// A payment on [booking]: one receipt per payment, like invoice
// payments. [entries] hold the amounts per method (custom bank names
// kept); zero entries are dropped. The receipt's balance is what is
// still owed after this payment.
TempMainReceipt buildBookingPaymentReceipt({
  required BookingRecord booking,
  required List<PaymentEntry> entries,
  required String uuid,
  required DateTime createdAt,
  required String? staffId,
  required String? staffName,
  PaymentMethod? selectedBank,
  String? comment,
}) {
  final breakdown = PaymentBreakdown(entries);
  final total = roundMoney(breakdown.total);
  return _bookingReceipt(
    booking: booking,
    type: BookingReceiptType.payment,
    uuid: uuid,
    createdAt: createdAt,
    staffId: staffId,
    staffName: staffName,
    paymentMethod: breakdown.label,
    cash: breakdown.cash,
    bank: breakdown.bank,
    account: breakdown.account,
    entries: entries.where((e) => e.amount > 0).toList(),
    balance: roundMoney(
      booking.amount + booking.overstayCharge - booking.paid - total,
    ),
    selectedBank: selectedBank,
    comment: comment,
  );
}

// A refund on [booking] of [amount] (positive), paid back by one
// [method] (Cash, Account, Bank or a custom bank name). Amounts and the
// payment entry are negative; the saved method is the label, since
// PaymentBreakdown.label skips amounts at or below zero.
TempMainReceipt buildBookingRefundReceipt({
  required BookingRecord booking,
  required double amount,
  required String method,
  required String uuid,
  required DateTime createdAt,
  required String? staffId,
  required String? staffName,
  PaymentMethod? selectedBank,
  String? comment,
}) {
  final refund = roundMoney(amount);
  final isCash = method == PaymentMethods.cash;
  final isAccount = method == PaymentMethods.account;
  return _bookingReceipt(
    booking: booking,
    type: BookingReceiptType.refund,
    uuid: uuid,
    createdAt: createdAt,
    staffId: staffId,
    staffName: staffName,
    paymentMethod: method,
    cash: isCash ? -refund : 0,
    bank: !isCash && !isAccount ? -refund : 0,
    account: isAccount ? -refund : 0,
    entries: [PaymentEntry(method: method, amount: -refund)],
    balance: null,
    selectedBank: isCash || isAccount ? null : selectedBank,
    comment: comment,
  );
}
