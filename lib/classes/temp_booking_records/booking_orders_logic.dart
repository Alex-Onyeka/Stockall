import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/constants/functions.dart';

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
//
// [isServiceOrder]: a sale or invoice made by Order Service (every line a
// service, see isServiceOrderLines). It shows under Extra Services, not
// Orders, and counts in BookingMoney.services, not items.
class BookingOrderEntry {
  final BookingOrderKind kind;
  final String uuid;
  final DateTime createdAt;
  final int itemCount;
  final double total;
  final double settled;
  final bool isServiceOrder;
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
    this.isServiceOrder = false,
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

  // "Sale", "Invoice", "Order"; "Service Sale" or "Service Invoice" for a
  // service order.
  String get label => isServiceOrder ? 'Service ${kind.label}' : kind.label;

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

// A booking sale's or invoice's lines are a service order when every line
// still on it (voided lines left out) is a service. Inside a booking, New
// Order takes items only and Order Service takes services only, so each
// record is one or the other; no flag is stored.
bool isServiceOrderLines(List<TempProductSaleRecord>? items) {
  final live = (items ?? const <TempProductSaleRecord>[]).where(
    (i) => i.isVoid != true,
  );
  return live.isNotEmpty && live.every((i) => i.isServiceLine);
}

// One row of Extra Services: a line of a service order (Order Service),
// or an extra service recorded before Services (a note kept on the
// booking, [legacy]).
class BookingExtraServiceLine {
  final DateTime time;
  final String name;
  final double quantity;
  final String? unit;
  final double total;
  // Who did it: the order's sub-staff, or the legacy record's attendant.
  final String? doneBy;
  final String? staffName;
  final BookingOrderEntry? order;
  final TempProductSaleRecord? line;
  final BookingRoomService? legacy;

  const BookingExtraServiceLine({
    required this.time,
    required this.name,
    required this.quantity,
    this.unit,
    required this.total,
    this.doneBy,
    this.staffName,
    this.order,
    this.line,
    this.legacy,
  });

  bool get isRecordedBeforeServices => legacy != null;

  // The service status key of an ordered line; null for a legacy one.
  String? get status => line?.serviceStatus;
}

// Every extra service of [booking], newest first: the live lines of its
// service orders (from [entries], bookingOrderEntries) and the extra
// services recorded before Services.
List<BookingExtraServiceLine> bookingExtraServiceLines(
  BookingRecord booking,
  Iterable<BookingOrderEntry> entries,
) {
  final rows = <BookingExtraServiceLine>[];
  for (final e in entries) {
    if (!e.isServiceOrder) continue;
    final liveLines = (e.receipt?.items ?? e.invoice?.items ?? const [])
        .where((line) => line.isVoid != true)
        .toList();
    final rawSum = liveLines.fold<double>(0.0, (s, l) => s + l.revenue);
    for (final line in liveLines) {
      final lineTotal =
          liveLines.length == 1
              ? e.total
              : (rawSum > 0
                  ? roundMoney(e.total * (line.revenue / rawSum))
                  : roundMoney(line.revenue));
      rows.add(
        BookingExtraServiceLine(
          time: e.createdAt,
          name: line.productName,
          quantity: line.quantity,
          unit: line.unit,
          total: lineTotal,
          doneBy: e.receipt?.subStaffName ?? e.invoice?.subStaffName,
          staffName: e.receipt?.staffName ?? e.invoice?.staffName,
          order: e,
          line: line,
        ),
      );
    }
  }
  for (final es in booking.getExtraServices()) {
    rows.add(
      BookingExtraServiceLine(
        time: es.time,
        name:
            es.note?.trim().isNotEmpty == true
                ? es.note!.trim()
                : 'Extra Service',
        quantity: 1,
        total: roundMoney(es.amount ?? 0),
        doneBy: es.subStaffName,
        staffName: es.staffName,
        legacy: es,
      ),
    );
  }
  rows.sort((a, b) => b.time.compareTo(a.time));
  return rows;
}

// The Orders section's rows: what New Order made (items).
List<BookingOrderEntry> bookingItemOrders(
  Iterable<BookingOrderEntry> entries,
) => entries.where((e) => !e.isServiceOrder).toList();

// The Extra Services section's rows: what Order Service made.
List<BookingOrderEntry> bookingServiceOrders(
  Iterable<BookingOrderEntry> entries,
) => entries.where((e) => e.isServiceOrder).toList();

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
      isServiceOrder: isServiceOrderLines(r.items),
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
      isServiceOrder: isServiceOrderLines(inv.items),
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
  if (isRoomRestricted && holdsRoom) {
    final why = restrictedReason?.trim();
    if (why != null && why.isNotEmpty) {
      return 'This room is restricted from making orders ($why).';
    }
    return 'This room is restricted from making orders.';
  }
  if (holdsRoom) return null;
  if (isCancelled) {
    return 'This booking is cancelled, so it can\'t take new orders.';
  }
  return 'This booking is checked out, so it can\'t take new orders.';
}

// Why a booking cart can't be checked out as it is, or null. Inside a
// booking New Order takes items only and Order Service services only
// (Pay Now = Real Sale, Add to Bill = Invoice), so every booking sale or
// invoice is one kind or the other (isServiceOrderLines). [lineIsService]:
// for each line in the cart, whether it is a service.
String? bookingCartCheckoutError({
  required bool isServiceCart,
  required int cartType,
  required Iterable<bool> lineIsService,
}) {
  if (cartType != 1 && cartType != 2) {
    return isServiceCart
        ? 'A service order is paid now or added to the bill.'
        : 'An item order is paid now or added to the bill.';
  }
  if (isServiceCart) {
    if (lineIsService.any((s) => !s)) {
      return 'Order Service takes services only. Remove the items, and order them with Order Items.';
    }
    return null;
  }
  if (lineIsService.any((s) => s)) {
    return 'Order Items takes items only. Remove the services, and order them with Order Service under Extra Services.';
  }
  return null;
}

// Check Out, Cancel and Delete wait while a booking's New Order ([items]
// lines) or Order Service ([services] lines) has lines not checked out.
// The prompt's title and text, or null when both are empty.
({String title, String message})? pendingBookingCartText({
  required int items,
  required int services,
}) {
  String count(int n, String one) => '$n $one${n == 1 ? '' : 's'}';
  if (items > 0 && services > 0) {
    return (
      title: 'Finish or clear the Order Items and Service Order first',
      message:
          'This booking\'s Order Items has ${count(items, 'item')} and its Service Order has ${count(services, 'service')} not checked out. Check them out, or discard both to continue.',
    );
  }
  if (items > 0) {
    return (
      title: 'Finish or clear the Order Items first',
      message:
          'This booking\'s Order Items has ${count(items, 'item')} not checked out. Check it out from Order Items, or discard it to continue.',
    );
  }
  if (services > 0) {
    return (
      title: 'Finish or clear the Service Order first',
      message:
          'This booking\'s Service Order has ${count(services, 'service')} not checked out. Check it out from Order Service, or discard it to continue.',
    );
  }
  return null;
}

// The Open & Close record type a new receipt is stamped with: a sale made
// from a booking is Extra Service Orders (Order Service) or Room Booking
// Orders (New Order); every other receipt, booking payments and invoice
// payments included, Sales & Receipts.
String receiptSessionRecordType(TempMainReceipt receipt) {
  if (receipt.bookingUuid != null && receipt.getSalesTypeIndex() == 1) {
    return isServiceOrderLines(receipt.items)
        ? BusinessSessionRecordTypes.extraServiceOrders
        : BusinessSessionRecordTypes.bookingOrders;
  }
  if (receipt.bookingUuid == null && isServiceOrderLines(receipt.items)) {
    return BusinessSessionRecordTypes.services;
  }
  return BusinessSessionRecordTypes.receipts;
}

// As receiptSessionRecordType, for a new invoice.
String invoiceSessionRecordType(TempInvoice invoice) {
  if (invoice.bookingUuid != null) {
    return isServiceOrderLines(invoice.items)
        ? BusinessSessionRecordTypes.extraServiceOrders
        : BusinessSessionRecordTypes.bookingOrders;
  }
  if (isServiceOrderLines(invoice.items)) {
    return BusinessSessionRecordTypes.services;
  }
  return BusinessSessionRecordTypes.invoices;
}

// Add to Bill (2) and Pay Now (1) work for any booking, with or without
// a saved customer; only standalone Orders (3) require a saved customer.
String? bookingOrderTypeBlockedReason({
  required int cartType,
  required String? customerUuid,
}) {
  if (cartType == 1 || cartType == 2 || customerUuid != null) return null;
  return 'An order needs a saved customer, as in Make Sales. Add a saved customer on Booking Details (remove a walk-in name first), or use Pay Now.';
}

//
// Combined money: the room plus what was ordered.
//

// A booking's money with its orders. Each part counts only through its
// own receipts, so nothing is counted twice:
//   Room: the booking's amount, paid by its payments less refunds.
//   Overstay: the charge for leaving late, billed with the room and paid
//   by its payments, but shown on its own line.
//   Sales: their total, paid at checkout.
//   Invoices: their total, paid by their payment receipts.
//   Orders: only what was delivered (paid on delivery).
// So Balance = what the room still owes + what the invoices still owe.
//
// Sales and invoices made by Order Service count in [services] and
// [servicesPaid]; the rest (New Order) in [items] and [itemsPaid].
// [extraServices] are the extra services recorded before Services (notes
// kept on the booking): they are billed with the room and paid by its
// payments, so they stay in [roomBalance]. Service orders never do: a
// service sale is paid at checkout, and a service invoice's owed part is
// in [invoicesOwed].
class BookingMoney {
  final double room;
  final double overstay;
  final double extraServices;
  final double roomPaid;
  final double items;
  final double itemsPaid;
  final double services;
  final double servicesPaid;
  final double invoicesOwed;
  final bool isCancelled;

  const BookingMoney({
    required this.room,
    this.overstay = 0.0,
    this.extraServices = 0.0,
    required this.roomPaid,
    required this.items,
    required this.itemsPaid,
    this.services = 0.0,
    this.servicesPaid = 0.0,
    required this.invoicesOwed,
    required this.isCancelled,
  });

  // Every extra service: those recorded before Services and the service
  // orders. What Extra Services totals show.
  double get extraServicesTotal => roundMoney(extraServices + services);

  double get total =>
      roundMoney(room + overstay + extraServices + services + items);
  double get paid => roundMoney(roomPaid + itemsPaid + servicesPaid);

  // Negative when the room, its overstay charge and the extra services
  // recorded before Services were overpaid.
  double get roomBalance =>
      roundMoney(room + overstay + extraServices - roomPaid);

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
  var services = 0.0;
  var servicesPaid = 0.0;
  var owed = 0.0;
  for (final e in entries) {
    var value = 0.0;
    var valuePaid = 0.0;
    switch (e.kind) {
      case BookingOrderKind.sale:
        value = e.total;
        valuePaid = e.total;
      case BookingOrderKind.invoice:
        value = e.total;
        valuePaid = e.total - e.outstanding;
        owed += e.outstanding;
      case BookingOrderKind.order:
        value = e.settled;
        valuePaid = e.settled;
    }
    if (e.isServiceOrder) {
      services += value;
      servicesPaid += valuePaid;
    } else {
      items += value;
      itemsPaid += valuePaid;
    }
  }
  return BookingMoney(
    room: roundMoney(booking.amount),
    overstay: roundMoney(booking.overstayCharge),
    extraServices: roundMoney(booking.extraServicesTotal),
    roomPaid: roundMoney(booking.paid),
    items: roundMoney(items),
    itemsPaid: roundMoney(itemsPaid),
    services: roundMoney(services),
    servicesPaid: roundMoney(servicesPaid),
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
// orders (with their deliveries) made from it, service orders included.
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

  // e.g. "2 payments and refunds, 1 sale, 1 invoice, 1 order and 2
  // service orders". Sales and invoices made by Order Service are counted
  // as service orders only. Null when there is nothing.
  String? get text {
    String count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    final itemSales = sales.where((e) => !e.isServiceOrder).length;
    final itemInvoices = invoices.where((e) => !e.isServiceOrder).length;
    final serviceOrders = orders.where((e) => e.isServiceOrder).length;
    final parts = [
      if (bookingReceipts.isNotEmpty)
        count(
          bookingReceipts.length,
          'payment or refund',
          'payments and refunds',
        ),
      if (itemSales > 0) count(itemSales, 'sale', 'sales'),
      if (itemInvoices > 0) count(itemInvoices, 'invoice', 'invoices'),
      if (orderEntries.isNotEmpty)
        count(orderEntries.length, 'order', 'orders'),
      if (serviceOrders > 0)
        count(serviceOrders, 'service order', 'service orders'),
    ];
    if (parts.isEmpty) return null;
    if (parts.length == 1) return parts.first;
    return '${parts.sublist(0, parts.length - 1).join(', ')} and ${parts.last}';
  }
  // The permissions deleting these records needs that [allowed] refuses:
  // for each kind present, what its own Delete needs. Payments, refunds
  // and sales (service sales too): Delete Sales (the receipt page deletes
  // a booking payment under it). Invoices: Delete Invoice. Orders: Delete
  // Orders.
  List<String> missingDeletePermissions(
    bool Function(String permission) allowed,
  ) {
    final auth = Authorizations();
    final needed = <String>[
      if (bookingReceipts.isNotEmpty || sales.isNotEmpty) auth.deleteSale,
      if (invoices.isNotEmpty) auth.deleteInvoice,
      if (orderEntries.isNotEmpty) auth.deleteOrders,
    ];
    return [
      for (final permission in needed)
        if (!allowed(permission)) permission,
    ];
  }
}

// e.g. "Delete Sales and Delete Orders".
String permissionsText(List<String> permissions) {
  if (permissions.isEmpty) return '';
  if (permissions.length == 1) return permissions.first;
  return '${permissions.sublist(0, permissions.length - 1).join(', ')} and ${permissions.last}';
}
