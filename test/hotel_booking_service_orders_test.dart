import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';

import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_logic.dart';

import 'hotel_booking_orders_test.dart'
    show booking, entries, invoice, line, parts, pay, receipt, room;

// Extra services ordered from a booking (Order Service): which booking
// sales and invoices are service orders, how BookingMoney splits them from
// New Order's items, and that extra services recorded before Services stay
// with the room.

TempProductSaleRecord service({String name = 'Laundry', bool isVoid = false}) =>
    line(isVoid: isVoid).copy(
      productName: name,
      serviceUuid: 'svc-$name',
      serviceStatus: 'pending',
    );

BookingRoomService legacyExtra(double amount) => BookingRoomService(
  uuid: 'extra-$amount',
  time: DateTime(2026, 12, 4, 14),
  note: 'Ironing',
  createdAt: DateTime(2026, 12, 4, 14),
  amount: amount,
  isExtra: true,
);

// An item sale (12,000), a service sale (4,000), an item invoice (30,000,
// 25,000 paid) and a service invoice (6,000, 2,000 paid).
List<BookingOrderEntry> mixed() => entries(
  receipts: [
    receipt('sale-items', cash: 12000, bookingUuid: booking, items: [line()]),
    receipt(
      'sale-services',
      cash: 4000,
      bookingUuid: booking,
      items: [service(), service(name: 'Dry cleaning')],
      at: DateTime(2026, 12, 4, 13),
    ),
    receipt('p-items', type: 2, cash: 25000, invoiceUuid: 'inv-items'),
    receipt('p-services', type: 2, cash: 2000, invoiceUuid: 'inv-services'),
  ],
  invoices: [
    invoice('inv-items', at: DateTime(2026, 12, 4, 11)),
    invoice('inv-services', total: 6000, at: DateTime(2026, 12, 4, 15))
      ..items = [service(name: 'Haircut')],
  ],
);

void main() {
  group('which lines make a service order', () {
    test('every live line a service', () {
      expect(isServiceOrderLines([service()]), isTrue);
      expect(isServiceOrderLines([service(), service(name: 'Iron')]), isTrue);
    });

    test('any item on it makes it an item order', () {
      expect(isServiceOrderLines([service(), line()]), isFalse);
      expect(isServiceOrderLines([line()]), isFalse);
    });

    test('voided lines are left out', () {
      expect(isServiceOrderLines([service(), line(isVoid: true)]), isTrue);
      expect(isServiceOrderLines([line(), service(isVoid: true)]), isFalse);
    });

    test('no lines, or only voided ones, is not a service order', () {
      expect(isServiceOrderLines(null), isFalse);
      expect(isServiceOrderLines(const []), isFalse);
      expect(isServiceOrderLines([service(isVoid: true)]), isFalse);
    });
  });

  group('booking entries', () {
    test('service sales and invoices are marked; item ones are not', () {
      final byUuid = {for (final e in mixed()) e.uuid: e};
      expect(byUuid['sale-services']!.isServiceOrder, isTrue);
      expect(byUuid['inv-services']!.isServiceOrder, isTrue);
      expect(byUuid['sale-items']!.isServiceOrder, isFalse);
      expect(byUuid['inv-items']!.isServiceOrder, isFalse);
      expect(byUuid['sale-services']!.itemCount, 2);
    });

    test('Orders gets the item orders and Extra Services the service '
        'orders, each newest first', () {
      final all = mixed();
      expect(bookingItemOrders(all).map((e) => e.uuid), [
        'inv-items',
        'sale-items',
      ]);
      expect(bookingServiceOrders(all).map((e) => e.uuid), [
        'inv-services',
        'sale-services',
      ]);
    });
  });

  group('Extra Services rows', () {
    test('service orders\' live lines and the older ones, newest first', () {
      final b = room()..roomServices = [legacyExtra(3000)];
      final rows = bookingExtraServiceLines(b, mixed());
      // Haircut 15:00, Ironing 14:00, the Laundry sale 13:00.
      expect(rows.map((r) => r.name), [
        'Haircut',
        'Ironing',
        'Laundry',
        'Dry cleaning',
      ]);
      final haircut = rows.first;
      expect(haircut.order!.uuid, 'inv-services');
      expect(haircut.order!.label, 'Service Invoice');
      expect(haircut.status, 'pending');
      expect(haircut.isRecordedBeforeServices, isFalse);
      final ironing = rows[1];
      expect(ironing.isRecordedBeforeServices, isTrue);
      expect(ironing.total, 3000);
      expect(ironing.status, isNull);
      expect(ironing.order, isNull);
    });

    test('item orders and voided service lines are left out', () {
      final rows = bookingExtraServiceLines(
        room(),
        entries(
          receipts: [
            receipt('items', cash: 500, bookingUuid: booking, items: [line()]),
            receipt(
              'svc',
              cash: 500,
              bookingUuid: booking,
              items: [service(), service(name: 'Gone', isVoid: true)],
            ),
          ],
        ),
      );
      expect(rows.map((r) => r.name), ['Laundry']);
    });

    test('labels: item orders keep theirs; service orders say so', () {
      final byUuid = {for (final e in mixed()) e.uuid: e.label};
      expect(byUuid, {
        'sale-items': 'Sale',
        'inv-items': 'Invoice',
        'sale-services': 'Service Sale',
        'inv-services': 'Service Invoice',
      });
    });
  });

  group('money', () {
    test('service orders count as services, not items, and never in the '
        'room balance', () {
      final m = bookingMoneyOf(room(), mixed());
      expect(m.items, 42000); // 12,000 sale + 30,000 invoice
      expect(m.itemsPaid, 37000);
      expect(m.services, 10000); // 4,000 sale + 6,000 invoice
      expect(m.servicesPaid, 6000);
      expect(m.extraServices, 0);
      expect(m.extraServicesTotal, 10000);
      expect(m.roomBalance, 45000);
      expect(m.invoicesOwed, 9000); // 5,000 items + 4,000 services
      expect(m.total, 90000 + 42000 + 10000);
      expect(m.paid, 45000 + 37000 + 6000);
      expect(m.balance, 54000);
      expect(m.balance, m.total - m.paid);
    });

    test('extra services recorded before Services stay with the room', () {
      final b = room()..roomServices = [legacyExtra(3000)];
      final m = bookingMoneyOf(b, mixed());
      expect(m.extraServices, 3000);
      expect(m.extraServicesTotal, 13000);
      // The room's 90,000 + 3,000, less the 45,000 paid on the room.
      expect(m.roomBalance, 48000);
      expect(m.balance, 48000 + 9000);
      expect(m.balance, m.total - m.paid);
    });

    test('with only service orders, items are 0', () {
      final m = bookingMoneyOf(
        room(),
        entries(
          receipts: [
            receipt('s', cash: 4000, bookingUuid: booking, items: [service()]),
          ],
        ),
      );
      expect(m.items, 0);
      expect(m.itemsPaid, 0);
      expect(m.services, 4000);
      expect(m.servicesPaid, 4000);
      expect(m.balance, 45000);
    });

    test('Add Payment settles a service invoice like any invoice, oldest '
        'first, before the room', () {
      final orders = mixed();
      final m = bookingMoneyOf(room(), orders);
      final result = allocateBookingPayment(
        entries: [pay('Cash', 12000)],
        orders: orders,
        roomBalance: m.roomBalance,
      );
      expect(
        parts(result),
        'inv-items: Cash 5000 | inv-services: Cash 4000 | room: Cash 3000',
      );
    });
  });

  group('Rooms report', () {
    test('service orders count in revenue like orders, even on a '
        'cancelled booking; older extra services only with the room', () {
      final active = room()..roomServices = [legacyExtra(3000)];
      final cancelled = room(uuid: 'bk-2', status: BookingStatus.cancelled)
        ..roomServices = [legacyExtra(1000)];
      final cancelledOrders = bookingOrderEntries(
        bookingUuid: 'bk-2',
        receipts: [
          receipt('s2', cash: 4000, bookingUuid: 'bk-2', items: [service()]),
        ],
        invoices: const [],
        orders: const [],
      );
      final row =
          RoomsReportBuilder.buildRows(
            rooms: [
              RoomClass(
                uuid: 'room-1',
                shopId: 1,
                name: 'Suite',
                createdAt: DateTime(2026),
              ),
            ],
            bookings: [active, cancelled],
            statusOf: (_) => const RoomStatusInfo(status: RoomStatus.available),
            moneyOf:
                (b) => bookingMoneyOf(
                  b,
                  b.uuid == booking ? mixed() : cancelledOrders,
                ),
            categoryNames: const {},
            departmentNames: const {},
            attendantNames: const {},
          ).single;
      // Active: room 90,000 + older 3,000 + services 10,000 + items
      // 42,000. Cancelled: the 4,000 service sale only.
      expect(row.totalRevenue, 90000 + 3000 + 10000 + 42000 + 4000);
      expect(row.ordersRevenue, 42000);
    });
  });

  group('Delete Booking', () {
    test('"Also delete" names service orders apart from item sales and '
        'invoices, and still removes every sale and invoice', () {
      final records = BookingDeleteRecords(
        bookingReceipts: [
          receipt('p1', type: 4, cash: 100, bookingUuid: booking),
          receipt('p2', type: 4, cash: 100, bookingUuid: booking),
        ],
        orders: mixed(),
      );
      expect(
        records.text,
        '2 payments and refunds, 1 sale, 1 invoice and 2 service orders',
      );
      expect(records.sales.length, 2);
      expect(records.invoices.length, 2);
      final onlyServices = BookingDeleteRecords(
        bookingReceipts: const [],
        orders: bookingServiceOrders(mixed()),
      );
      expect(onlyServices.text, '2 service orders');
    });
  });
}
