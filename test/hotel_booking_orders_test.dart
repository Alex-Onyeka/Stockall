import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';

// Booking Details' Orders (booking_orders_logic.dart): which records are a
// booking's orders, their order, and what each row says; the room plus
// orders money (Room, Items, Total, Paid, Balance) and how Add Payment
// splits a payment across invoices and the room.

const booking = 'bk-1';

TempProductSaleRecord line({bool isVoid = false}) => TempProductSaleRecord(
  createdAt: DateTime(2026, 12, 4),
  productId: 0,
  productUuid: 'soda-1',
  productName: 'Soda',
  shopId: 1,
  staffId: 's',
  staffName: 'Ada',
  recepitId: 0,
  quantity: 1,
  revenue: 500,
  discountedAmount: 0,
  originalCost: 500,
  discount: null,
  customPriceSet: false,
  departmentName: null,
  departmentUuid: null,
  isProductManaged: false,
  useGroupQuantity: false,
  qttyPerGroup: null,
  isVoid: isVoid,
  unitsList: const [],
  unitUuid: null,
  pricesList: const [],
  priceUuid: null,
  widthDimension: null,
  heightDimension: null,
  quantityType: 1,
  manageSalesWastage: null,
  isPercentageWastage: null,
  wastageAmount: null,
);

TempMainReceipt receipt(
  String uuid, {
  int type = 1,
  double cash = 0,
  String? bookingUuid,
  String? invoiceUuid,
  String? orderUuid,
  DateTime? at,
  List<TempProductSaleRecord>? items,
}) => TempMainReceipt(
  uuid: uuid,
  createdAt: at ?? DateTime(2026, 12, 4, 10),
  shopId: 1,
  staffId: 's',
  staffName: 'Ada',
  paymentMethod: PaymentMethods.cash,
  bank: 0,
  cashAlt: cash,
  customerAccount: 0,
  isInvoice: type == 2,
  salesTypeIndex: type,
  departmentName: null,
  departmentUuidNew: null,
  cartName: null,
  subStaffName: null,
  comment: null,
  bookingUuid: bookingUuid,
  invoiceUuid: invoiceUuid,
  orderUuid: orderUuid,
  items: items,
);

TempInvoice invoice(
  String uuid, {
  double total = 30000,
  String? bookingUuid = booking,
  DateTime? at,
}) => TempInvoice(
  uuid: uuid,
  createdAt: at ?? DateTime(2026, 12, 4, 11),
  shopId: 1,
  staffId: 's',
  staffName: 'Ada',
  paymentMethod: PaymentMethods.cash,
  bank: 0,
  cashAlt: total,
  departmentName: null,
  departmentUuidNew: null,
  cartName: null,
  subStaffName: null,
  comment: null,
  items: [line(), line(), line(isVoid: true)],
  bookingUuid: bookingUuid,
);

Orders order(
  String uuid, {
  double total = 20000,
  String? bookingUuid = booking,
  DateTime? at,
}) => Orders(
  uuid: uuid,
  createdAt: at ?? DateTime(2026, 12, 4, 12),
  shopId: 1,
  customerName: 'Ada',
  orderItems: [],
  updatedAt: null,
  barcode: null,
  vat: null,
  comment: null,
  originalCost: total,
  balance: total,
  total: total,
  cartName: null,
  fixedDiscount: null,
  generalDiscount: null,
  subStaffName: null,
  subStaffUuid: null,
  bookingUuid: bookingUuid,
);

String money(double v) => '₦${v.toStringAsFixed(0)}';

List<BookingOrderEntry> entries({
  Iterable<TempMainReceipt> receipts = const [],
  Iterable<TempInvoice> invoices = const [],
  Iterable<Orders> orders = const [],
}) => bookingOrderEntries(
  bookingUuid: booking,
  receipts: receipts,
  invoices: invoices,
  orders: orders,
);

BookingRecord room({
  String uuid = booking,
  double amount = 90000,
  double paid = 45000,
  int status = BookingStatus.active,
}) => BookingRecord(
  uuid: uuid,
  shopId: 1,
  roomUuid: 'room-1',
  roomName: 'Suite',
  customerName: 'Ada',
  customerUuid: 'cust-ada',
  start: DateTime(2026, 12, 4, 9),
  end: DateTime(2026, 12, 6, 9),
  bookingType: BookingType.fullTime,
  billedHours: 48,
  rateUnit: RoomPriceUnit.daily,
  ratePriceUuid: 'daily',
  rateName: 'Daily',
  rateValue: amount / 2,
  subtotal: amount,
  amount: amount,
  amountPaid: paid,
  status: status,
  createdAt: DateTime(2026, 12, 4, 9),
);

// The active booking's orders in the screen harness: a 12,000 sale, a
// 30,000 invoice with 10,000 paid, and a 20,000 order with 5,000
// delivered.
List<BookingOrderEntry> harnessOrders() => entries(
  receipts: [
    receipt('sale-1', cash: 12000, bookingUuid: booking),
    receipt('inv-pay-1', type: 2, cash: 10000, invoiceUuid: 'inv-1'),
    receipt('del-1', type: 3, cash: 5000, orderUuid: 'ord-1'),
  ],
  invoices: [invoice('inv-1')],
  orders: [order('ord-1')],
);

PaymentEntry pay(String method, double amount) =>
    PaymentEntry(method: method, amount: amount);

String parts(List<BookingPaymentPart> parts) => parts
    .map(
      (p) =>
          '${p.isRoom ? 'room' : p.invoice!.uuid}: ${p.entries.map((e) => '${e.method} ${e.amount.toStringAsFixed(0)}').join(' + ')}',
    )
    .join(' | ');

void main() {
  group('which records are the booking\'s orders', () {
    test('its sales, invoices and orders, newest first', () {
      final list = entries(
        receipts: [
          receipt(
            'sale-1',
            cash: 12000,
            bookingUuid: booking,
            at: DateTime(2026, 12, 4, 9),
            items: [line(), line(isVoid: true)],
          ),
        ],
        invoices: [invoice('inv-1', at: DateTime(2026, 12, 4, 13))],
        orders: [order('ord-1', at: DateTime(2026, 12, 4, 11))],
      );
      expect(list.map((e) => e.kind), [
        BookingOrderKind.invoice,
        BookingOrderKind.order,
        BookingOrderKind.sale,
      ]);
      final sale = list.last;
      expect(sale.total, 12000);
      expect(sale.settled, 12000);
      expect(sale.itemCount, 1);
      expect(sale.receipt?.uuid, 'sale-1');
      expect(list.first.itemCount, 2);
      expect(list.first.invoice?.uuid, 'inv-1');
    });

    test('booking payments, refunds and other bookings\' records are left '
        'out', () {
      final list = entries(
        receipts: [
          receipt('pay', type: 4, cash: 5000, bookingUuid: booking),
          receipt('refund', type: 5, cash: -1000, bookingUuid: booking),
          receipt('other-sale', cash: 100, bookingUuid: 'bk-2'),
          receipt('plain-sale', cash: 100),
        ],
        invoices: [invoice('other-inv', bookingUuid: 'bk-2')],
        orders: [order('plain-order', bookingUuid: null)],
      );
      expect(list, isEmpty);
    });

    test('invoice paid from its payments; order settled by deliveries', () {
      final list = entries(
        receipts: [
          receipt('ip-1', type: 2, cash: 10000, invoiceUuid: 'inv-1'),
          receipt('ip-2', type: 2, cash: 5000, invoiceUuid: 'inv-1'),
          receipt('ip-other', type: 2, cash: 999, invoiceUuid: 'inv-x'),
          receipt('del-1', type: 3, cash: 5000, orderUuid: 'ord-1'),
        ],
        invoices: [invoice('inv-1')],
        orders: [order('ord-1')],
      );
      final inv = list.firstWhere((e) => e.kind == BookingOrderKind.invoice);
      expect(inv.total, 30000);
      expect(inv.settled, 15000);
      expect(inv.outstanding, 15000);
      final ord = list.firstWhere((e) => e.kind == BookingOrderKind.order);
      expect(ord.settled, 5000);
      expect(ord.outstanding, 15000);
    });
  });

  group('row text', () {
    BookingOrderEntry one({
      required BookingOrderKind kind,
      required double total,
      required double settled,
    }) => BookingOrderEntry(
      kind: kind,
      uuid: 'abcdef12-0000',
      createdAt: DateTime(2026, 12, 4),
      itemCount: 1,
      total: total,
      settled: settled,
    );

    test('a sale is paid', () {
      final e = one(kind: BookingOrderKind.sale, total: 500, settled: 500);
      expect(bookingOrderStatus(e), BookingOrderStatus.paid);
      expect(bookingOrderStatusText(e, money), 'Paid');
      expect(e.number, 'ABCDE');
    });

    test('an invoice: balance until paid', () {
      expect(
        bookingOrderStatusText(
          one(kind: BookingOrderKind.invoice, total: 300, settled: 0),
          money,
        ),
        'Balance ₦300',
      );
      final part = one(
        kind: BookingOrderKind.invoice,
        total: 300,
        settled: 100,
      );
      expect(bookingOrderStatus(part), BookingOrderStatus.partPaid);
      expect(bookingOrderStatusText(part, money), 'Balance ₦200');
      expect(
        bookingOrderStatus(
          one(kind: BookingOrderKind.invoice, total: 300, settled: 300),
        ),
        BookingOrderStatus.paid,
      );
    });

    test('an order: delivered so far', () {
      expect(
        bookingOrderStatusText(
          one(kind: BookingOrderKind.order, total: 200, settled: 0),
          money,
        ),
        'Not delivered yet',
      );
      expect(
        bookingOrderStatusText(
          one(kind: BookingOrderKind.order, total: 200, settled: 50),
          money,
        ),
        'Delivered ₦50 of ₦200',
      );
      expect(
        bookingOrderStatusText(
          one(kind: BookingOrderKind.order, total: 200, settled: 200),
          money,
        ),
        'Delivered',
      );
    });
  });

  group('when New Order and its types are allowed', () {
    test('only while the booking holds the room', () {
      expect(
        newOrderBlockedReason(holdsRoom: true, isCancelled: false),
        isNull,
      );
      expect(
        newOrderBlockedReason(holdsRoom: false, isCancelled: true),
        contains('cancelled'),
      );
      expect(
        newOrderBlockedReason(holdsRoom: false, isCancelled: false),
        contains('checked out'),
      );
    });

    test('invoices and orders need a saved customer; a sale doesn\'t', () {
      expect(
        bookingOrderTypeBlockedReason(cartType: 1, customerUuid: null),
        isNull,
      );
      expect(
        bookingOrderTypeBlockedReason(cartType: 2, customerUuid: null),
        startsWith('An invoice needs a saved customer'),
      );
      expect(
        bookingOrderTypeBlockedReason(cartType: 3, customerUuid: null),
        startsWith('An order needs a saved customer'),
      );
      expect(
        bookingOrderTypeBlockedReason(cartType: 2, customerUuid: 'cust-1'),
        isNull,
      );
    });
  });

  group('room plus orders money', () {
    test('Room, Items, Total, Paid and Balance, nothing counted twice', () {
      final m = bookingMoneyOf(room(), harnessOrders());
      expect(m.room, 90000);
      // Sale 12,000 + invoice 30,000 + the delivered 5,000 of the order.
      expect(m.items, 47000);
      expect(m.total, 137000);
      // Room 45,000 + sale 12,000 + invoice 10,000 + delivery 5,000.
      expect(m.paid, 72000);
      // Room 45,000 + invoice 20,000; sales and deliveries owe nothing.
      expect(m.balance, 65000);
      expect(m.balance, m.total - m.paid);
      expect(m.invoicesOwed, 20000);
      expect(m.roomBalance, 45000);
      expect(m.status, BookingPaymentStatus.part);
      expect(m.owes, isTrue);
    });

    test('with no orders it is the room alone', () {
      final m = bookingMoneyOf(room(), const []);
      expect(m.total, 90000);
      expect(m.paid, 45000);
      expect(m.balance, bookingBalance(room()));
      expect(m.status, bookingPaymentStatus(room()));
    });

    test('a room paid in full still owes what an invoice owes', () {
      final m = bookingMoneyOf(room(paid: 90000), harnessOrders());
      expect(m.roomBalance, 0);
      expect(m.balance, 20000);
      expect(m.status, BookingPaymentStatus.part);
      // Room alone it reads as paid.
      expect(
        bookingPaymentStatus(room(paid: 90000)),
        BookingPaymentStatus.paid,
      );
    });

    test('an invoice paid beyond its total doesn\'t lower the balance', () {
      final m = bookingMoneyOf(
        room(paid: 90000),
        entries(
          receipts: [receipt('p1', type: 2, cash: 35000, invoiceUuid: 'inv-1')],
          invoices: [invoice('inv-1')],
        ),
      );
      expect(m.items, 30000);
      expect(m.paid, 120000);
      expect(m.balance, 0);
      expect(m.status, BookingPaymentStatus.paid);
    });

    test('an undelivered order adds nothing', () {
      final m = bookingMoneyOf(room(), entries(orders: [order('ord-1')]));
      expect(m.items, 0);
      expect(m.balance, 45000);
    });

    test('a cancelled booking never owes', () {
      final m = bookingMoneyOf(
        room(status: BookingStatus.cancelled),
        harnessOrders(),
      );
      expect(m.owes, isFalse);
    });

    test('the owed text uses the combined values when given', () {
      final b = room(paid: 90000);
      expect(bookingOwedText(b, money), 'Fully paid');
      expect(
        bookingOwedText(b, money, totals: bookingMoneyOf(b, harnessOrders())),
        'Balance ₦20000',
      );
      final cancelled = room(status: BookingStatus.cancelled);
      expect(
        bookingOwedText(
          cancelled,
          money,
          totals: bookingMoneyOf(cancelled, harnessOrders()),
        ),
        // Its invoice still owes 20,000 (why it stays in Unpaid).
        'Invoices owe ₦20000',
      );
      final settled = room(status: BookingStatus.cancelled);
      expect(
        bookingOwedText(
          settled,
          money,
          totals: bookingMoneyOf(settled, const []),
        ),
        'Paid ₦45000',
      );
    });

    test('every booking\'s orders in one pass match each booking\'s own', () {
      final receipts = [
        receipt('sale-1', cash: 12000, bookingUuid: booking),
        receipt('sale-2', cash: 3000, bookingUuid: 'bk-2'),
        receipt('inv-pay-1', type: 2, cash: 10000, invoiceUuid: 'inv-1'),
      ];
      final invoices = [
        invoice('inv-1'),
        invoice('inv-2', bookingUuid: 'bk-2'),
      ];
      final orders = [order('ord-1')];
      final all = bookingOrderEntriesByBooking(
        receipts: receipts,
        invoices: invoices,
        orders: orders,
      );
      expect(all.keys.toSet(), {booking, 'bk-2'});
      for (final uuid in [booking, 'bk-2']) {
        final one = bookingOrderEntries(
          bookingUuid: uuid,
          receipts: receipts,
          invoices: invoices,
          orders: orders,
        );
        expect(
          all[uuid]!.map((e) => '${e.uuid} ${e.settled}').toList(),
          one.map((e) => '${e.uuid} ${e.settled}').toList(),
        );
      }
    });
  });

  group('Refund Overpayment after the invoices', () {
    test('the room\'s overpayment less what the invoices owe', () {
      final overpaid = room(amount: 80000, paid: 100000);
      expect(overpaidAmount(overpaid), 20000);
      expect(overpaidAmount(overpaid, invoicesOwed: 5000), 15000);
      expect(canRefundOverpayment(overpaid, invoicesOwed: 5000), isTrue);
      // Hidden when the invoices owe as much or more.
      for (final owed in [20000.0, 25000.0]) {
        expect(overpaidAmount(overpaid, invoicesOwed: owed), 0);
        expect(canRefundOverpayment(overpaid, invoicesOwed: owed), isFalse);
      }
      // The same as the combined overpayment.
      final m = bookingMoneyOf(
        overpaid,
        entries(invoices: [invoice('inv-1', total: 5000)]),
      );
      expect(m.balance, -15000);
      expect(overpaidAmount(overpaid, invoicesOwed: m.invoicesOwed), 15000);
    });
  });

  group('the Bookings page\'s Unpaid tab', () {
    test('uses the combined balance when given', () {
      final paidRoom = room(paid: 90000);
      final now = DateTime(2026, 12, 5);
      final orders = {booking: harnessOrders()};
      double combined(BookingRecord b) =>
          bookingMoneyOf(b, orders[b.uuid] ?? const []).balance;
      expect(
        filterBookings(
          bookings: [paidRoom],
          tab: BookingListTab.unpaid,
          search: '',
          now: now,
        ),
        isEmpty,
      );
      expect(
        filterBookings(
          bookings: [paidRoom],
          tab: BookingListTab.unpaid,
          search: '',
          now: now,
          balanceOf: combined,
        ).map((b) => b.uuid),
        [booking],
      );
    });

    test('a cancelled booking stays while its invoices owe, never for '
        'its room', () {
      final now = DateTime(2026, 12, 5);
      // Both cancelled with 45,000 of the room unpaid; the first also has
      // the harness orders (its invoice still owes 20,000).
      final withInvoice = room(status: BookingStatus.cancelled);
      final roomOnly = room(uuid: 'bk-2', status: BookingStatus.cancelled);
      final orders = {booking: harnessOrders()};
      BookingMoney totals(BookingRecord b) =>
          bookingMoneyOf(b, orders[b.uuid] ?? const []);
      expect(totals(withInvoice).unpaidBalance, 20000);
      expect(totals(roomOnly).unpaidBalance, 0);
      // Add Payment stays off on a cancelled booking.
      expect(totals(withInvoice).owes, isFalse);
      List<String> tab(BookingListTab t) => filterBookings(
        bookings: [roomOnly, withInvoice],
        tab: t,
        search: '',
        now: now,
        balanceOf: (b) => totals(b).unpaidBalance,
      ).map((b) => b.uuid).toList();
      expect(tab(BookingListTab.unpaid), [booking]);
      // All: with the unpaid ones, ahead of the past ones.
      expect(tab(BookingListTab.all), [booking, 'bk-2']);
      // Without balanceOf (the room alone) a cancelled booking never is.
      expect(
        filterBookings(
          bookings: [withInvoice],
          tab: BookingListTab.unpaid,
          search: '',
          now: now,
        ),
        isEmpty,
      );
    });
  });

  group('Add Payment: invoices first, oldest first, then the room', () {
    // Two invoices: the older owes 5,000 and the newer 8,000.
    List<BookingOrderEntry> twoInvoices() => entries(
      receipts: [
        receipt('p-old', type: 2, cash: 25000, invoiceUuid: 'inv-old'),
        receipt('p-new', type: 2, cash: 22000, invoiceUuid: 'inv-new'),
      ],
      invoices: [
        invoice('inv-new', at: DateTime(2026, 12, 4, 15)),
        invoice('inv-old', at: DateTime(2026, 12, 4, 11)),
      ],
    );

    test('a split runs through the invoices, then the room', () {
      final result = allocateBookingPayment(
        entries: [pay('Cash', 7000), pay('Opay POS', 10000)],
        orders: twoInvoices(),
        roomBalance: 10000,
      );
      expect(
        parts(result),
        'inv-old: Cash 5000 | inv-new: Cash 2000 + Opay POS 6000 | room: Opay POS 4000',
      );
      expect(result.map((p) => p.total), [5000, 8000, 4000]);
    });

    test('a part payment stops where the money runs out', () {
      final result = allocateBookingPayment(
        entries: [pay('Cash', 9000)],
        orders: twoInvoices(),
        roomBalance: 10000,
      );
      expect(parts(result), 'inv-old: Cash 5000 | inv-new: Cash 4000');
    });

    test('with no invoices owing, all of it goes to the room', () {
      final result = allocateBookingPayment(
        entries: [pay('Cash', 3000), pay('Bank', 2000), pay('Cash', 1000)],
        orders: entries(
          receipts: [receipt('p', type: 2, cash: 30000, invoiceUuid: 'inv-1')],
          invoices: [invoice('inv-1')],
        ),
        roomBalance: 10000,
      );
      expect(parts(result), 'room: Cash 4000 + Bank 2000');
    });

    test('an overpaid room takes nothing while invoices owe', () {
      final result = allocateBookingPayment(
        entries: [pay('Cash', 5000)],
        orders: twoInvoices(),
        roomBalance: -2000,
      );
      expect(parts(result), 'inv-old: Cash 5000');
    });

    test('Account can\'t pay an invoice made for another customer', () {
      final theirs = invoice('inv-1')..customerUuid = 'cust-bola';
      final orders = entries(invoices: [theirs]);
      List<BookingPaymentPart> split(List<PaymentEntry> e) =>
          allocateBookingPayment(entries: e, orders: orders, roomBalance: 0);
      expect(
        bookingPaymentAccountError(
          parts: split([pay(PaymentMethods.account, 5000)]),
          customerUuid: 'cust-ada',
        ),
        contains('was made for another customer'),
      );
      expect(
        bookingPaymentAccountError(
          parts: split([pay(PaymentMethods.cash, 5000)]),
          customerUuid: 'cust-ada',
        ),
        isNull,
      );
      theirs.customerUuid = 'cust-ada';
      expect(
        bookingPaymentAccountError(
          parts: split([pay(PaymentMethods.account, 5000)]),
          customerUuid: 'cust-ada',
        ),
        isNull,
      );
    });
  });

  group('Delete Booking', () {
    test('only once cancelled or checked out', () {
      expect(
        deleteBookingBlockedReason(room()),
        'Cancel or check out the booking first, so its payments are settled.',
      );
      for (final status in [
        BookingStatus.cancelled,
        BookingStatus.checkedOut,
      ]) {
        expect(deleteBookingBlockedReason(room(status: status)), isNull);
      }
    });

    test('what "Also delete" lists', () {
      BookingDeleteRecords records(int receipts, List<BookingOrderEntry> o) =>
          BookingDeleteRecords(
            bookingReceipts: [
              for (var i = 0; i < receipts; i++)
                receipt('p$i', type: 4, cash: 100, bookingUuid: booking),
            ],
            orders: o,
          );
      expect(records(0, const []).text, isNull);
      expect(records(0, const []).isEmpty, isTrue);
      expect(records(1, const []).text, '1 payment or refund');
      expect(
        records(3, harnessOrders()).text,
        '3 payments and refunds, 1 sale, 1 invoice and 1 order',
      );
      final two = entries(
        receipts: [
          receipt('s1', cash: 1, bookingUuid: booking),
          receipt('s2', cash: 1, bookingUuid: booking),
        ],
        invoices: [invoice('i1'), invoice('i2')],
      );
      expect(records(0, two).text, '2 sales and 2 invoices');
    });
  });
}
