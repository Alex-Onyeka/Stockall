import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';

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
// Money
//

// What is still owed. Negative when more was paid than the amount (after
// an edit lowered it): shown as "Overpaid by X".
double bookingBalance(BookingRecord booking) =>
    roundMoney(booking.amount - booking.paid);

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
        return 'Upcoming';
      case BookingListTab.past:
        return 'Past';
      case BookingListTab.unpaid:
        return 'Unpaid';
    }
  }
}

// Active: holding the room now. Upcoming: not started yet. Past: ended,
// checked out or cancelled. Unpaid: money still owed (not cancelled).
bool bookingInTab(BookingRecord booking, BookingListTab tab, DateTime now) {
  switch (tab) {
    case BookingListTab.all:
      return true;
    case BookingListTab.active:
      return booking.holdsRoom && booking.covers(now);
    case BookingListTab.upcoming:
      return booking.holdsRoom && booking.start.isAfter(now);
    case BookingListTab.past:
      return !booking.holdsRoom || !booking.end.isAfter(now);
    case BookingListTab.unpaid:
      return !booking.isCancelled &&
          bookingBalance(booking) > bookingMoneyTolerance;
  }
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

// Search matches the customer or room name. Newest start first.
List<BookingRecord> filterBookings({
  required Iterable<BookingRecord> bookings,
  required BookingListTab tab,
  required String search,
  required DateTime now,
}) {
  final query = search.trim().toLowerCase();
  return bookings
      .where((b) => bookingInTab(b, tab, now))
      .where(
        (b) =>
            query.isEmpty ||
            b.roomName.toLowerCase().contains(query) ||
            (b.customerName ?? '').toLowerCase().contains(query),
      )
      .toList()
    ..sort((a, b) => b.start.compareTo(a.start));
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

// The payment entries for [amount] paid by [option]. [bankName] is the
// custom bank's name (null or empty = plain "Bank"). Split uses the
// three amounts as typed (zeros dropped); validateBookingPayment checks
// they add up to the amount.
List<PaymentEntry> bookingPaymentEntries({
  required int option,
  required double amount,
  String? bankName,
  double splitCash = 0,
  double splitBank = 0,
  double splitAccount = 0,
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
    case BookingPaymentOption.split:
      return [
        if (splitCash > 0)
          PaymentEntry(method: PaymentMethods.cash, amount: splitCash),
        if (splitBank > 0) PaymentEntry(method: bank, amount: splitBank),
        if (splitAccount > 0)
          PaymentEntry(method: PaymentMethods.account, amount: splitAccount),
      ];
    default:
      return [PaymentEntry(method: PaymentMethods.cash, amount: amount)];
  }
}

// The time a picked day starts with: 12:00 PM, unless that isn't after
// [notBefore] on the same day (an end picked on the start's day), then
// the next whole hour after it, kept on that day.
DateTime defaultBookingMoment({
  required DateTime day,
  DateTime? notBefore,
}) {
  final noon = DateTime(day.year, day.month, day.day, 12);
  if (notBefore == null || noon.isAfter(notBefore)) return noon;
  final sameDay =
      notBefore.year == day.year &&
      notBefore.month == day.month &&
      notBefore.day == day.day;
  if (!sameDay) return noon;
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
String? validateBookingForm({
  required String discountText,
  required String customAmountText,
  required bool allowCustomAmount,
  required bool hasRate,
}) {
  if (discountText.trim().isNotEmpty) {
    final discount = parseRoomAmount(discountText);
    if (discount == null || discount < 0 || discount > 100) {
      return 'The discount must be a percentage between 0 and 100.';
    }
  }
  final hasCustom =
      allowCustomAmount && customAmountText.trim().isNotEmpty;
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
// status, customer and amount paid are kept (payments stay with the
// booking when it's edited). Built new so rate fields can become null.
BookingRecord applyBookingPrice({
  required BookingRecord base,
  required String roomUuid,
  required String roomName,
  required DateTime start,
  required DateTime end,
  required int bookingType,
  required BookingPrice price,
}) {
  return BookingRecord(
    uuid: base.uuid,
    shopId: base.shopId,
    roomUuid: roomUuid,
    roomName: roomName,
    customerUuid: base.customerUuid,
    customerName: base.customerName,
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
    discount: price.discountPercent > 0 ? price.discountPercent : null,
    isCustomAmount: price.isCustomAmount,
    amount: price.total,
    status: base.status,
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
  );
}

//
// Bookings list and Booking Details
//

// The chip on a booking: where it is in its life.
enum BookingState { upcoming, active, ended, checkedOut, cancelled }

extension BookingStateLabel on BookingState {
  String get label {
    switch (this) {
      case BookingState.upcoming:
        return 'Upcoming';
      case BookingState.active:
        return 'Active';
      case BookingState.ended:
        return 'Ended';
      case BookingState.checkedOut:
        return 'Checked Out';
      case BookingState.cancelled:
        return 'Cancelled';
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
  if (booking.start.isAfter(now)) return BookingState.upcoming;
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
  final percent = booking.discount ?? 0;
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
    discountPercent: percent,
    discountAmount:
        booking.isCustomAmount ? 0 : roundMoney(booking.subtotal * percent / 100),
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

// What was paid above the booking amount (0 when not overpaid).
double overpaidAmount(BookingRecord booking) {
  final balance = bookingBalance(booking);
  return balance < 0 ? -balance : 0;
}

// Any booking that isn't cancelled (checked-out ones too) can give back
// an overpayment.
bool canRefundOverpayment(BookingRecord booking) =>
    !booking.isCancelled && overpaidAmount(booking) > bookingMoneyTolerance;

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

// Only an active booking that has started can be checked out.
bool canCheckOut(BookingRecord booking, DateTime now) =>
    booking.holdsRoom && !now.isBefore(booking.start);

// Check out ends the booking now, but never later than the booked end.
DateTime checkOutEnd(BookingRecord booking, DateTime now) =>
    now.isBefore(booking.end) ? now : booking.end;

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
    balance: roundMoney(booking.amount - booking.paid - total),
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
