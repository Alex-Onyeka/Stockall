import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';

// Booking Details' Orders: the sales, invoices and orders made from a
// booking (New Order), each linked by its bookingUuid. Pure functions,
// tested in test/hotel_booking_orders_test.dart.

enum BookingOrderKind { sale, invoice, order }

extension BookingOrderKindLabel on BookingOrderKind {
  String get label {
    switch (this) {
      case BookingOrderKind.sale:
        return 'Sale';
      case BookingOrderKind.invoice:
        return 'Invoice';
      case BookingOrderKind.order:
        return 'Order';
    }
  }
}

// One row of the Orders section.
//
// [settled]: a sale's total (paid at checkout), what was paid on an
// invoice, or what was delivered (and paid on delivery) of an order.
class BookingOrderEntry {
  final BookingOrderKind kind;
  final String uuid;
  final DateTime createdAt;
  final int itemCount;
  final double total;
  final double settled;
  final TempMainReceipt? receipt;
  final TempInvoice? invoice;
  final Orders? order;

  const BookingOrderEntry({
    required this.kind,
    required this.uuid,
    required this.createdAt,
    required this.itemCount,
    required this.total,
    required this.settled,
    this.receipt,
    this.invoice,
    this.order,
  });

  // Still owed on an invoice, or still to deliver on an order. 0 for a
  // sale.
  double get outstanding {
    final rest = roundMoney(total - settled);
    return rest > 0.01 ? rest : 0;
  }

  // Short reference, like receipts' "#ABCDE".
  String get number {
    final head = uuid.split('-').first;
    return (head.length > 5 ? head.substring(0, 5) : head).toUpperCase();
  }
}

double _revenue(Iterable<TempMainReceipt> receipts) {
  var total = 0.0;
  for (final r in receipts) {
    total += r.getTotalRevenue();
  }
  return roundMoney(total);
}

int _itemCount(List<TempProductSaleRecord>? items) =>
    (items ?? const []).where((i) => i.isVoid != true).length;

// [bookingUuid]'s sales, invoices and orders, newest first. [receipts] are
// this device's receipts: linked sales come from them, and so do invoice
// payments (by invoiceUuid) and order deliveries (by orderUuid). Booking
// payments and refunds (types 4 and 5) carry the booking's uuid too but
// aren't orders. Each record once.
List<BookingOrderEntry> bookingOrderEntries({
  required String bookingUuid,
  required Iterable<TempMainReceipt> receipts,
  required Iterable<TempInvoice> invoices,
  required Iterable<Orders> orders,
}) {
  return bookingOrderEntriesByBooking(
        receipts: receipts,
        invoices: invoices,
        orders: orders,
      )[bookingUuid] ??
      [];
}

// Every booking's sales, invoices and orders (as bookingOrderEntries), by
// booking uuid, in one pass over the records: for lists of bookings.
Map<String, List<BookingOrderEntry>> bookingOrderEntriesByBooking({
  required Iterable<TempMainReceipt> receipts,
  required Iterable<TempInvoice> invoices,
  required Iterable<Orders> orders,
}) {
  final byBooking = <String, Map<String, BookingOrderEntry>>{};
  final invoicePayments = <String, List<TempMainReceipt>>{};
  final deliveries = <String, List<TempMainReceipt>>{};
  for (final r in receipts) {
    final invoiceUuid = r.invoiceUuid;
    if (invoiceUuid != null) {
      (invoicePayments[invoiceUuid] ??= []).add(r);
    }
    final orderUuid = r.orderUuid;
    if (orderUuid != null) (deliveries[orderUuid] ??= []).add(r);
    final uuid = r.uuid;
    final bookingUuid = r.bookingUuid;
    if (uuid == null || bookingUuid == null || r.getSalesTypeIndex() != 1) {
      continue;
    }
    final total = roundMoney(r.getTotalRevenue());
    (byBooking[bookingUuid] ??= {})['sale:$uuid'] = BookingOrderEntry(
      kind: BookingOrderKind.sale,
      uuid: uuid,
      createdAt: r.createdAt,
      itemCount: _itemCount(r.items),
      total: total,
      settled: total,
      receipt: r,
    );
  }
  for (final inv in invoices) {
    final uuid = inv.uuid;
    final bookingUuid = inv.bookingUuid;
    if (uuid == null || bookingUuid == null) continue;
    (byBooking[bookingUuid] ??= {})['invoice:$uuid'] = BookingOrderEntry(
      kind: BookingOrderKind.invoice,
      uuid: uuid,
      createdAt: inv.createdAt,
      itemCount: _itemCount(inv.items),
      total: roundMoney(inv.getTotalMainRevenueInvoice()),
      settled: _revenue(invoicePayments[uuid] ?? const []),
      invoice: inv,
    );
  }
  for (final o in orders) {
    final uuid = o.uuid;
    final bookingUuid = o.bookingUuid;
    if (uuid == null || bookingUuid == null) continue;
    (byBooking[bookingUuid] ??= {})['order:$uuid'] = BookingOrderEntry(
      kind: BookingOrderKind.order,
      uuid: uuid,
      createdAt: o.createdAt,
      itemCount: o.orderItems.length,
      total: roundMoney(o.total ?? 0),
      settled: _revenue(deliveries[uuid] ?? const []),
      order: o,
    );
  }
  return {
    for (final e in byBooking.entries)
      e.key:
          e.value.values.toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt)),
  };
}

enum BookingOrderStatus {
  paid,
  partPaid,
  unpaid,
  delivered,
  partDelivered,
  notDelivered,
}

BookingOrderStatus bookingOrderStatus(BookingOrderEntry entry) {
  final none = entry.settled <= 0.01;
  final done = entry.outstanding == 0;
  switch (entry.kind) {
    case BookingOrderKind.sale:
      return BookingOrderStatus.paid;
    case BookingOrderKind.invoice:
      return done
          ? BookingOrderStatus.paid
          : none
          ? BookingOrderStatus.unpaid
          : BookingOrderStatus.partPaid;
    case BookingOrderKind.order:
      return done
          ? BookingOrderStatus.delivered
          : none
          ? BookingOrderStatus.notDelivered
          : BookingOrderStatus.partDelivered;
  }
}

// The status line on a row: "Paid", "Balance ₦X", "Delivered ₦X of ₦Y".
String bookingOrderStatusText(
  BookingOrderEntry entry,
  String Function(double amount) money,
) {
  switch (bookingOrderStatus(entry)) {
    case BookingOrderStatus.paid:
      return 'Paid';
    case BookingOrderStatus.partPaid:
    case BookingOrderStatus.unpaid:
      return 'Balance ${money(entry.outstanding)}';
    case BookingOrderStatus.delivered:
      return 'Delivered';
    case BookingOrderStatus.partDelivered:
      return 'Delivered ${money(entry.settled)} of ${money(entry.total)}';
    case BookingOrderStatus.notDelivered:
      return 'Not delivered yet';
  }
}

// Why New Order can't be used on a booking, or null: only while it holds
// the room, has not ended (not cancelled, checked out, or ended), and the
// room is not restricted from making orders.
String? newOrderBlockedReason({
  required bool holdsRoom,
  required bool isCancelled,
  bool isEnded = false,
  bool isRoomRestricted = false,
  String? restrictedReason,
}) {
  if (isRoomRestricted && holdsRoom && !isEnded) {
    final why = restrictedReason?.trim();
    if (why != null && why.isNotEmpty) {
      return 'This room is restricted from making orders ($why).';
    }
    return 'This room is restricted from making orders.';
  }
  if (holdsRoom && !isEnded) return null;
  if (isCancelled) {
    return 'This booking is cancelled, so it can\'t take new orders.';
  }
  if (isEnded) {
    return 'This booking has ended, so it can\'t take new orders.';
  }
  return 'This booking is checked out, so it can\'t take new orders.';
}

// Invoices and orders need a saved customer, as in Make Sales (a typed
// walk-in name isn't enough). Null when [cartType] is allowed.
String? bookingOrderTypeBlockedReason({
  required int cartType,
  required String? customerUuid,
}) {
  if (cartType == 1 || customerUuid != null) return null;
  return '${cartType == 2 ? 'An invoice' : 'An order'} needs a saved customer, as in Make Sales. Add a saved customer on Booking Details (remove a walk-in name first), or make it a Real Sale.';
}

//
// Combined money: the room plus what was ordered.
//

// A booking's money with its orders. Each part counts only through its
// own receipts, so nothing is counted twice:
//   Room: the booking's amount, paid by its payments less refunds.
//   Sales: their total, paid at checkout.
//   Invoices: their total, paid by their payment receipts.
//   Orders: only what was delivered (paid on delivery).
// So Balance = what the room still owes + what the invoices still owe.
class BookingMoney {
  final double room;
  final double extraServices;
  final double roomPaid;
  final double items;
  final double itemsPaid;
  final double invoicesOwed;
  final bool isCancelled;

  const BookingMoney({
    required this.room,
    this.extraServices = 0.0,
    required this.roomPaid,
    required this.items,
    required this.itemsPaid,
    required this.invoicesOwed,
    required this.isCancelled,
  });

  double get total => roundMoney(room + extraServices + items);
  double get paid => roundMoney(roomPaid + itemsPaid);

  // Negative when the room + extra services were overpaid.
  double get roomBalance => roundMoney(room + extraServices - roomPaid);

  // Negative when overpaid ("Overpaid by X").
  double get balance => roundMoney(roomBalance + invoicesOwed);

  // What still counts as owed for the Unpaid tab: a cancelled booking's
  // room owes nothing, but invoices made from it still do.
  double get unpaidBalance => isCancelled ? invoicesOwed : balance;

  bool get owes => !isCancelled && balance > bookingMoneyTolerance;

  BookingPaymentStatus get status {
    if (balance < -bookingMoneyTolerance) return BookingPaymentStatus.overpaid;
    if (balance <= bookingMoneyTolerance) return BookingPaymentStatus.paid;
    if (paid <= bookingMoneyTolerance) return BookingPaymentStatus.unpaid;
    return BookingPaymentStatus.part;
  }
}

// [entries]: the booking's orders (bookingOrderEntries). With none, the
// values are the room's alone.
BookingMoney bookingMoneyOf(
  BookingRecord booking,
  Iterable<BookingOrderEntry> entries,
) {
  var items = 0.0;
  var itemsPaid = 0.0;
  var owed = 0.0;
  for (final e in entries) {
    switch (e.kind) {
      case BookingOrderKind.sale:
        items += e.total;
        itemsPaid += e.total;
      case BookingOrderKind.invoice:
        items += e.total;
        itemsPaid += e.total - e.outstanding;
        owed += e.outstanding;
      case BookingOrderKind.order:
        items += e.settled;
        itemsPaid += e.settled;
    }
  }
  return BookingMoney(
    room: roundMoney(booking.amount),
    extraServices: roundMoney(booking.extraServicesTotal),
    roomPaid: roundMoney(booking.paid),
    items: roundMoney(items),
    itemsPaid: roundMoney(itemsPaid),
    invoicesOwed: roundMoney(owed),
    isCancelled: booking.isCancelled,
  );
}

// One part of an Add Payment: what goes to one invoice ([invoice]) or to
// the room ([invoice] null).
class BookingPaymentPart {
  final BookingOrderEntry? invoice;
  final List<PaymentEntry> entries;

  const BookingPaymentPart({this.invoice, required this.entries});

  bool get isRoom => invoice == null;
  double get total => roundMoney(PaymentBreakdown(entries).total);
}

// The booking's invoices with money owed, oldest first: the order Add
// Payment settles them in.
List<BookingOrderEntry> unpaidBookingInvoices(
  Iterable<BookingOrderEntry> entries,
) {
  return entries
      .where((e) => e.kind == BookingOrderKind.invoice && e.outstanding > 0)
      .toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
}

// Splits a payment ([entries], in the order the methods were added)
// across [orders]' unpaid invoices, oldest first, each getting what it
// owes, then the room (up to [roomBalance]). The methods are used up in
// order, so a split can end up partly on an invoice and partly on the
// room. Anything left after the room (the payment is checked against the
// balance first, so normally nothing) also goes to the room. Parts with
// nothing are left out.
List<BookingPaymentPart> allocateBookingPayment({
  required List<PaymentEntry> entries,
  required Iterable<BookingOrderEntry> orders,
  required double roomBalance,
}) {
  final left = [
    for (final e in entries)
      if (e.amount > 0) PaymentEntry(method: e.method, amount: e.amount),
  ];
  var next = 0;

  List<PaymentEntry> take(double need) {
    final taken = <PaymentEntry>[];
    while (need > bookingMoneyTolerance && next < left.length) {
      final source = left[next];
      final amount = roundMoney(source.amount < need ? source.amount : need);
      final same = taken.where((t) => t.method == source.method);
      if (same.isEmpty) {
        taken.add(PaymentEntry(method: source.method, amount: amount));
      } else {
        same.first.amount = roundMoney(same.first.amount + amount);
      }
      source.amount = roundMoney(source.amount - amount);
      need = roundMoney(need - amount);
      if (source.amount <= bookingMoneyTolerance) next++;
    }
    return taken;
  }

  final parts = <BookingPaymentPart>[];
  for (final invoice in unpaidBookingInvoices(orders)) {
    final taken = take(invoice.outstanding);
    if (taken.isEmpty) break;
    parts.add(BookingPaymentPart(invoice: invoice, entries: taken));
  }
  final room = take(roomBalance > 0 ? roomBalance : 0);
  var rest = 0.0;
  for (var i = next; i < left.length; i++) {
    rest += left[i].amount;
  }
  if (rest > bookingMoneyTolerance) room.addAll(take(roundMoney(rest)));
  if (room.isNotEmpty) {
    parts.add(BookingPaymentPart(entries: PaymentBreakdown(room).compact));
  }
  return parts;
}

// The bank details saved with one part's receipt: the one custom bank
// among [entries], else null (plain Bank, or more than one custom bank).
// [banks]: the custom banks the whole payment used, in the order added,
// so each part gets its own bank rather than the payment's.
PaymentMethod? bookingPartSelectedBank(
  List<PaymentEntry> entries,
  List<PaymentMethod> banks,
) {
  final keys = PaymentMethod.keysForEntries(entries, banks).toSet();
  final used = banks.where((bank) => keys.contains(bank.uuid)).toList();
  return used.length == 1 ? used.single : null;
}

// Account money is the booking customer's. An invoice made for another
// customer (before the booking's customer was changed) can't be paid
// from it here: its payment would come off that other customer's
// account. Null when the parts are fine.
String? bookingPaymentAccountError({
  required List<BookingPaymentPart> parts,
  required String? customerUuid,
}) {
  for (final part in parts) {
    final invoice = part.invoice;
    if (invoice == null) continue;
    if (PaymentBreakdown(part.entries).account <= 0) continue;
    if (invoice.invoice?.customerUuid == customerUuid) continue;
    return 'Invoice #${invoice.number} was made for another customer, so it can\'t be paid from this customer\'s account. Pay by cash or bank, or pay that invoice on its own page.';
  }
  return null;
}

//
// Delete Booking
//

// Only a cancelled or checked-out booking can be deleted, so its money is
// already settled. Null when it may be deleted.
String? deleteBookingBlockedReason(BookingRecord booking) =>
    booking.holdsRoom
        ? 'Cancel or check out the booking first, so its payments are settled.'
        : null;

// What "Also delete payments and orders" removes from a booking: its own
// payments and refunds, and the sales, invoices (with their payments) and
// orders (with their deliveries) made from it.
class BookingDeleteRecords {
  final List<TempMainReceipt> bookingReceipts;
  final List<BookingOrderEntry> orders;

  const BookingDeleteRecords({
    required this.bookingReceipts,
    required this.orders,
  });

  Iterable<BookingOrderEntry> _of(BookingOrderKind kind) =>
      orders.where((e) => e.kind == kind);

  Iterable<BookingOrderEntry> get sales => _of(BookingOrderKind.sale);
  Iterable<BookingOrderEntry> get invoices => _of(BookingOrderKind.invoice);
  Iterable<BookingOrderEntry> get orderEntries => _of(BookingOrderKind.order);

  bool get isEmpty => bookingReceipts.isEmpty && orders.isEmpty;

  // e.g. "2 payments and refunds, 1 sale, 1 invoice and 1 order". Null
  // when there is nothing.
  String? get text {
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    final parts = [
      if (bookingReceipts.isNotEmpty)
        count(
          bookingReceipts.length,
          'payment or refund',
          'payments and refunds',
        ),
      if (sales.isNotEmpty) count(sales.length, 'sale', 'sales'),
      if (invoices.isNotEmpty) count(invoices.length, 'invoice', 'invoices'),
      if (orderEntries.isNotEmpty)
        count(orderEntries.length, 'order', 'orders'),
    ];
    if (parts.isEmpty) return null;
    if (parts.length == 1) return parts.first;
    return '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
  }
}
