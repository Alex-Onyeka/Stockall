import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/constants/booking_print_and_download.dart';
import 'package:stockall/local_database/booking_records/booking_records_func.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/pages/report/business_sessions_report/class/session_report_logic.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/class/bookings_report_logic.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_logic.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/document_template_rules.dart';
import 'package:stockall/services/pos_printing/pos_print_dispatcher.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';

import '../documents/document_fixtures.dart' show shopOf;
import 'hotel_audit_harness.dart';

// The overstay charge: how it is worked out, what check-out saves when
// staff add, change or skip it, and where it counts (balance, payments,
// reports, sessions, prints). Offline, sessions off unless said.

RoomPriceClass price(int unit, double value) => RoomPriceClass(
  uuid: 'p$unit',
  roomUuid: 'r',
  unit: unit,
  priceValue: value,
  createdAt: DateTime.utc(2026),
);

final due = DateTime(2026, 12, 10, 12);

// A stay due out at [due], at its own rate (none when [rate] is null).
BookingRecord stay({int? unit = RoomPriceUnit.daily, double? rate = 24000}) =>
    BookingRecord(
      uuid: 'b',
      shopId: 1,
      roomUuid: 'r',
      roomName: 'Room 1',
      start: due.subtract(const Duration(days: 2)),
      end: due,
      bookingType: BookingType.fullTime,
      billedHours: 48,
      rateUnit: unit,
      rateValue: rate,
      subtotal: 48000,
      discount: 50,
      amount: 24000,
      createdAt: DateTime(2026, 12, 8),
    );

OverstayCharge? after(
  Duration time, {
  BookingRecord? booking,
  List<RoomPriceClass> prices = const [],
  int graceMinutes = 0,
}) => overstayChargeFor(
  booking: booking ?? stay(),
  prices: prices,
  now: due.add(time),
  graceMinutes: graceMinutes,
);

var _roomNo = 0;

// A guest whose booked end was [over] ago, in a room of their own at
// 24,000 a night (two nights).
Future<BookingRecord> overstaying(
  Duration over, {
  double pay = 0,
}) async {
  final uuid = 'room-v${++_roomNo}';
  final room = auditRoom(uuid, 'Room V$_roomNo', 24000);
  await RoomsFunc().put(room);
  RoomsProvider().roomsMain.add(room);
  final res = await bookingsProvider.createBookingWithPayment(
    booking: auditBooking(
      roomUuid: uuid,
      roomName: room.name,
      startIn: -(const Duration(days: 2) + over),
      rate: 24000,
      status: BookingStatus.active,
      department: reception,
    ),
    entries: pay > 0 ? cash(pay) : const [],
  );
  expect(res.isOk, isTrue, reason: res.error);
  return storedBooking(res.booking!.uuid);
}

Future<BookingRecord> leave(BookingRecord b, {double? charge}) async {
  final res = await bookingsProvider.checkOut(
    b,
    overstay: bookingsProvider.overstayChargeOf(b),
    overstayAmount: charge ?? bookingsProvider.overstayChargeOf(b)!.amount!,
  );
  expect(res.isOk, isTrue, reason: res.error);
  return storedBooking(b.uuid);
}

void main() {
  setUpAll(setUpHotelAudit);
  tearDownAll(tearDownHotelAudit);

  group('the price', () {
    test('with no grace period, anything past the booked end is charged; '
        'with a configured grace period, up to those minutes is free', () {
      expect(after(const Duration(hours: -3)), isNull);
      expect(after(Duration.zero), isNull);
      expect(after(const Duration(minutes: 1)), isNotNull);
      expect(after(const Duration(minutes: 15), graceMinutes: 15), isNull);
      expect(after(const Duration(minutes: 16), graceMinutes: 15), isNotNull);
      expect(after(const Duration(minutes: 30), graceMinutes: 30), isNull);
      expect(after(const Duration(minutes: 31), graceMinutes: 30), isNotNull);
    });

    test('past the grace period the time counts from the booked end, and a '
        'started hour is a full one', () {
      expect(after(const Duration(minutes: 31))!.amount, 1000);
      expect(after(const Duration(hours: 1))!.amount, 1000);
      expect(after(const Duration(hours: 1, minutes: 1))!.amount, 2000);
      expect(after(const Duration(hours: 2, minutes: 10))!.minutes, 130);
      expect(after(const Duration(hours: 2, minutes: 10))!.amount, 3000);
    });

    test('nightly 24,000: 2h, 6h, 7h, 24h, 26h and 31h', () {
      expect(after(const Duration(hours: 2))!.amount, 2000);
      expect(after(const Duration(hours: 6))!.amount, 6000);
      expect(after(const Duration(hours: 7))!.amount, 24000);
      expect(after(const Duration(hours: 24))!.amount, 24000);
      expect(after(const Duration(hours: 26))!.amount, 26000);
      expect(after(const Duration(hours: 31))!.amount, 48000);
      final c = after(const Duration(hours: 26))!;
      expect((c.nights, c.hours, c.nightPrice, c.hourPrice), (
        1,
        2,
        24000,
        1000,
      ));
    });

    test('the room\'s hourly price is used for the hours, never above a '
        'night', () {
      final prices = [price(RoomPriceUnit.hourly, 5000)];
      expect(after(const Duration(hours: 2), prices: prices)!.amount, 10000);
      final capped = after(const Duration(hours: 5), prices: prices)!;
      expect(capped.amount, 24000);
      expect((capped.nights, capped.hours), (1, 0));
    });

    test('weekly and monthly rates give a night by their days', () {
      expect(
        after(
          const Duration(hours: 8),
          booking: stay(unit: RoomPriceUnit.weekly, rate: 70000),
        )!.amount,
        10000,
      );
      expect(
        after(
          const Duration(hours: 8),
          booking: stay(unit: RoomPriceUnit.monthly, rate: 280000),
        )!.amount,
        10000,
      );
    });

    test('the booking\'s own rate comes before the room\'s', () {
      final prices = [price(RoomPriceUnit.daily, 48000)];
      expect(after(const Duration(hours: 8), prices: prices)!.amount, 24000);
    });

    test('a custom named rate uses the room\'s prices: daily, then weekly, '
        'then monthly', () {
      final custom = stay(unit: RoomPriceUnit.custom, rate: 99999);
      OverstayCharge of(List<RoomPriceClass> prices) =>
          after(const Duration(hours: 8), booking: custom, prices: prices)!;
      final weekly = price(RoomPriceUnit.weekly, 140000);
      final monthly = price(RoomPriceUnit.monthly, 280000);
      expect(
        of([monthly, weekly, price(RoomPriceUnit.daily, 30000)]).amount,
        30000,
      );
      expect(of([monthly, weekly]).amount, 20000);
      expect(of([monthly]).amount, 10000);
    });

    test('only an hourly price: every hour at it', () {
      final hourly = stay(unit: RoomPriceUnit.hourly, rate: 3000);
      expect(
        after(const Duration(hours: 8), booking: hourly)!.amount,
        24000,
      );
      expect(
        after(const Duration(hours: 25), booking: hourly)!.amount,
        75000,
      );
    });

    test('no usable price: still asked, with no suggestion', () {
      final c = after(
        const Duration(hours: 2),
        booking: stay(unit: null, rate: null),
      )!;
      expect(c.amount, isNull);
      expect(c.minutes, 120);
    });

    test('the time as text', () {
      expect(overstayTimeText(45), '45m');
      expect(overstayTimeText(130), '2h 10m');
      expect(overstayTimeText(120), '2h');
      expect(overstayTimeText(26 * 60), '1d 2h');
    });
  });

  group('check-out', () {
    test('adding the charge: the booked end and amount stay, the charge is '
        'its own', () async {
      final b = await overstaying(
        const Duration(hours: 1, minutes: 50),
        pay: 48000,
      );
      expect(bookingsProvider.bookingMoneyFor(b).owes, isFalse);
      final s = await leave(b);
      expect(s.status, BookingStatus.checkedOut);
      expect(s.end, b.end);
      expect(s.amount, 48000);
      expect(s.overstayAmount, 2000);
      expect(s.overstayMinutes, 110);
      expect(
        s.checkedOutAt!.difference(DateTime.now()).inSeconds.abs(),
        lessThan(30),
      );
      // A fully paid booking now owes the charge.
      expect(bookingBalance(s), 2000);
      expect(bookingsProvider.bookingMoneyFor(s).owes, isTrue);
    });

    test('staff can change the amount', () async {
      final b = await overstaying(const Duration(hours: 1, minutes: 50));
      final s = await leave(b, charge: 1500);
      expect(s.overstayAmount, 1500);
      expect(bookingBalance(s), 49500);
    });

    test('skipping it saves 0 and the time', () async {
      final b = await overstaying(const Duration(hours: 3), pay: 48000);
      final s = await leave(b, charge: 0);
      expect(s.overstayAmount, 0);
      expect(s.overstayMinutes, 180);
      expect(bookingBalance(s), 0);
    });

    test('within the configured grace period: nothing to ask; with grace '
        'period off, it asks immediately', () async {
      final b = await overstaying(const Duration(minutes: 20));
      ShopProvider().userShop()!.overstayGraceMinutes = null;
      expect(bookingsProvider.overstayChargeOf(b), isNotNull);

      ShopProvider().userShop()!.overstayGraceMinutes = 30;
      addTearDown(() => ShopProvider().userShop()!.overstayGraceMinutes = null);
      expect(bookingsProvider.overstayChargeOf(b), isNull);
      final res = await bookingsProvider.checkOut(b);
      expect(res.isOk, isTrue, reason: res.error);
      final s = storedBooking(b.uuid);
      expect(s.overstayMinutes, 20);
      expect(s.overstayAmount, isNull);
      expect(s.checkedOutAt, isNotNull);
    });

    test('a charge decided before the stay was extended isn\'t added', () async {
      final b = await overstaying(const Duration(hours: 2));
      final charge = bookingsProvider.overstayChargeOf(b);
      final extended = await bookingsProvider.editBooking(
        b.copyWith(end: DateTime.now().add(const Duration(days: 1))),
      );
      expect(extended.isOk, isTrue, reason: extended.error);
      final res = await bookingsProvider.checkOut(
        b,
        overstay: charge,
        overstayAmount: 2000,
      );
      expect(res.isOk, isTrue, reason: res.error);
      expect(storedBooking(b.uuid).overstayAmount, isNull);
      expect(storedBooking(b.uuid).overstayMinutes, isNull);
    });

    test('a charge below 0 is refused and the guest stays checked in', () async {
      final b = await overstaying(const Duration(hours: 2));
      final res = await bookingsProvider.checkOut(
        b,
        overstay: bookingsProvider.overstayChargeOf(b),
        overstayAmount: -1,
      );
      expect(res.isOk, isFalse);
      expect(storedBooking(b.uuid).isCheckedIn, isTrue);
    });

    test('the charge can be paid, and the receipt\'s balance counts '
        'it', () async {
      final b = await overstaying(const Duration(hours: 2), pay: 48000);
      final s = await leave(b, charge: 2000);
      var res = await bookingsProvider.addPayment(
        booking: s,
        entries: cash(2001),
      );
      expect(res.isOk, isFalse);
      res = await bookingsProvider.addPayment(booking: s, entries: cash(500));
      expect(res.isOk, isTrue, reason: res.error);
      expect(res.receipt!.balance, 1500);
      res = await bookingsProvider.addPayment(
        booking: storedBooking(b.uuid),
        entries: cash(1500),
      );
      expect(res.isOk, isTrue, reason: res.error);
      expect(res.receipt!.balance, 0);
      expect(bookingBalance(storedBooking(b.uuid)), 0);
      expect(bookingPaymentStatus(storedBooking(b.uuid)),
          BookingPaymentStatus.paid);
    });
  });

  group('kept', () {
    test('on the device after a restart, in uploads, and through '
        'edits', () async {
      final b = await overstaying(const Duration(hours: 2));
      await leave(b, charge: 2000);
      await BookingRecordsFunc().box.close();
      await BookingRecordsFunc().init();
      await bookingsProvider.getBookingsOffline();
      final s = storedBooking(b.uuid);
      expect(s.overstayAmount, 2000);
      expect(s.overstayMinutes, 120);

      final json = s.toJson();
      expect(json['overstay_amount'], 2000);
      expect(json['overstay_minutes'], 120);
      expect(json['checked_out_at'], isNotNull);
      final back = BookingRecord.fromJson(json);
      expect(back.overstayAmount, 2000);
      expect(back.overstayMinutes, 120);
      expect(back.checkedOutAt!.isAtSameMomentAs(s.checkedOutAt!), isTrue);

      final priced = applyBookingPrice(
        base: s.copyWith(comment: 'x'),
        roomUuid: s.roomUuid,
        roomName: s.roomName,
        start: s.start,
        end: s.end,
        bookingType: s.bookingType,
        price: bookingPriceOf(s),
      );
      expect(priced.overstayAmount, 2000);
      expect(priced.overstayMinutes, 120);
      expect(priced.checkedOutAt, s.checkedOutAt);
    });

    test('a booking not checked out sends none of the new columns', () {
      final json = stay().toJson();
      for (final key in [
        'checked_out_at',
        'overstay_minutes',
        'overstay_amount',
      ]) {
        expect(json.containsKey(key), isFalse, reason: key);
      }
    });
  });

  group('reports', () {
    test('the Bookings and Rooms reports count it; Room Amount stays the '
        'room\'s', () async {
      final b = await overstaying(const Duration(hours: 2), pay: 48000);
      final s = await leave(b, charge: 2000);
      final rows = BookingsReportBuilder.buildRows(
        bookings: [s],
        roomsByUuid: const {},
        moneyOf: bookingsProvider.bookingMoneyFor,
        ordersCountOf: (_) => 0,
        attendantNames: const {},
        departmentNames: const {},
        now: DateTime.now(),
      );
      final totals = BookingsReportBuilder.computeTotals(rows);
      expect(totals.roomAmount, 48000);
      expect(totals.overstayAmount, 2000);
      expect(totals.totalAmount, 50000);
      expect(totals.unpaidBalance, 2000);

      final room = RoomsReportBuilder.buildRows(
        rooms: [RoomsProvider().roomByUuid(s.roomUuid)!],
        bookings: [s],
        statusOf: RoomsProvider().statusOf,
        moneyOf: bookingsProvider.bookingMoneyFor,
        categoryNames: const {},
        departmentNames: const {},
        attendantNames: const {},
      ).single;
      expect(room.roomRevenue, 50000);
      expect(room.totalRevenue, 50000);
      expect(room.unpaidBalance, 2000);
    });

    test('it counts in the session the booking was made in; its payment in '
        'the session it is taken in', () async {
      final before = auditShop();
      useShop(auditShop(sessions: true));
      addTearDown(() {
        useShop(before);
        resetSessions();
      });
      final first = await openScope(reception);
      final b = await overstaying(const Duration(hours: 2), pay: 48000);
      expect(b.sessionUuid, first.uuid);
      final closed = await closeScope(first);
      final second = await openScope(reception);
      final s = await leave(b, charge: 2000);
      expect(s.sessionUuid, first.uuid);
      final paid = await bookingsProvider.addPayment(
        booking: s,
        entries: cash(2000),
      );
      expect(paid.isOk, isTrue, reason: paid.error);

      final rows = SessionReportBuilder.buildRows(
        sessions: [closed, second],
        manageDepartments: true,
        perDepartmentSessions: true,
        receipts:
            ReceiptsProvider().receipts
                .where((r) => r.bookingUuid == b.uuid)
                .toList(),
        invoices: const [],
        orders: const [],
        expenses: const [],
        purchases: const [],
        bookings: [storedBooking(b.uuid)],
        productions: const [],
        usages: const [],
        drafts: const [],
        customerReceipts: const [],
        inventoryUpdates: const [],
        materialHistories: const [],
        productionHistories: const [],
      );
      SessionReportRow of(String uuid) =>
          rows.singleWhere((r) => r.session.uuid == uuid);
      expect(of(first.uuid).bookingsTotal, 50000);
      expect(of(first.uuid).salesRevenue, 48000);
      expect(of(second.uuid).bookingsTotal, 0);
      expect(of(second.uuid).salesRevenue, 2000);
    });
  });

  group('the booking summary', () {
    final shop = shopOf(showPhone: true, showAddress: true);
    DocumentTemplate template(TemplateFormat format) => legacyDocumentTemplate(
      shopId: 7,
      shop: shop,
      type: TemplateDocType.booking,
      format: format,
    );
    BookingRecord left(double? charge) =>
        stay()
          ..status = BookingStatus.checkedOut
          ..overstayMinutes = 130
          ..overstayAmount = charge;

    List<String> roll(BookingRecord b, PosPaper paper) => rollLinesEscPos(
      (p) => bookingDetailsRollLines(
        booking: b,
        money: bookingMoneyOf(b, const []),
        payments: const [],
        orders: const [],
        services: const [],
        shop: shop,
        assets: const DocShopAssets(reference: '00007'),
        template: template(TemplateFormat.roll),
        paper: p,
      ),
      paper: paper,
      cut: false,
    ).preview.split('\n');

    for (final (paper, width) in [(PosPaper.mm58, 32), (PosPaper.mm80, 48)]) {
      test('roll ${paper.name}: its own line, in the grand total', () {
        final lines = roll(left(3000), paper);
        final text = lines.join('\n');
        expect(text, contains('Overstay Charge (2h 10m)'));
        expect(text, contains('3,000'));
        expect(
          lines.where((l) => l.startsWith('Grand Total')).single,
          contains('27,000'),
        );
        for (final l in lines) {
          expect(l.length, lessThanOrEqualTo(width), reason: l);
        }
        expect(roll(left(0), paper).join('\n'), isNot(contains('Overstay')));
        expect(roll(left(null), paper).join('\n'), isNot(contains('Overstay')));
      });
    }

    test('A4: its own line, in the grand total', () {
      List<DocTotalRow> totals(BookingRecord b) =>
          bookingDetailsLayout(
            booking: b,
            money: bookingMoneyOf(b, const []),
            payments: const [],
            orders: const [],
            services: const [],
            shop: shop,
            assets: const DocShopAssets(reference: '00007'),
            template: template(TemplateFormat.a4),
          ).sections.whereType<DocTotalsSection>().single.rows;
      final rows = totals(left(3000));
      String valueOf(String label) =>
          rows.singleWhere((r) => r.label == label).value;
      expect(valueOf('Overstay Charge (2h 10m)'), contains('3,000'));
      expect(valueOf('Room Total'), contains('24,000'));
      expect(valueOf('Grand Total'), contains('27,000'));
      expect(
        totals(left(0)).where((r) => r.label.startsWith('Overstay')),
        isEmpty,
      );
    });
  });
}
