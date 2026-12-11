import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/pages/report/business_sessions_report/class/session_report_logic.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/sales_provider.dart';

import 'hotel_audit_harness.dart';

// The hotel flow under Business Open & Close: which checkbox blocks
// what, which session and department each record lands in, shop-wide
// versus per department, switching mid-stay, a closed scope with guests
// in rooms, and a second device whose session cache is stale.
//
// Tests named "H<n> current: ..." pin today's (wrong) behaviour; the
// "// expected:" comment says what it should be. Flip them when fixed.
// H1, H3 and H6 are fixed: their tests are named "H<n>: ...".

typedef Rows = List<SessionReportRow>;

// The session report's rows for [scopes], as the Business Sessions
// report builds them (manage departments on; per-department sessions
// unless [perDepartmentSessions] is false).
Rows reportRows(
  List<BusinessSession> scopes, {
  List<TempMainReceipt> receipts = const [],
  List<BookingRecord> bookings = const [],
  bool manageDepartments = true,
  bool perDepartmentSessions = true,
}) => SessionReportBuilder.buildRows(
  sessions: scopes,
  manageDepartments: manageDepartments,
  perDepartmentSessions: perDepartmentSessions,
  receipts: receipts,
  invoices: const [],
  orders: const [],
  expenses: const [],
  purchases: const [],
  bookings: bookings,
  productions: const [],
  usages: const [],
  drafts: const [],
  customerReceipts: const [],
  inventoryUpdates: const [],
  materialHistories: const [],
  productionHistories: const [],
);

List<TempMainReceipt> receiptsOf(String bookingUuid) => ReceiptsProvider()
    .receipts
    .where((r) => r.bookingUuid == bookingUuid)
    .toList();

Future<BookingRecord> bookAndPay(
  double amount, {
  DepartmentClass? department,
  String room = room101,
  Duration? startIn,
}) async {
  final res = await bookingsProvider.createBookingWithPayment(
    booking: auditBooking(
      roomUuid: room,
      department: department,
      startIn: startIn,
    ),
    entries: amount > 0 ? cash(amount) : const [],
  );
  expect(res.isOk, isTrue, reason: res.error);
  return res.booking!;
}

void main() {
  setUpAll(() async {
    await setUpHotelAudit(shop: auditShop(sessions: true));
  });
  tearDownAll(tearDownHotelAudit);

  setUp(() async {
    resetSessions();
    useShop(auditShop(sessions: true));
    await loginAs(AuditRole.receptionist, department: reception);
  });

  group('per department: what each checkbox blocks', () {
    test('every hotel record type is controlled when all boxes are ticked',
        () {
      for (final type in [
        BusinessSessionRecordTypes.bookings,
        BusinessSessionRecordTypes.bookingOrders,
        BusinessSessionRecordTypes.extraServiceOrders,
        BusinessSessionRecordTypes.receipts,
        BusinessSessionRecordTypes.invoices,
        BusinessSessionRecordTypes.customerAccountReceipts,
      ]) {
        expect(sessions.isRecordTypeControlled(type), isTrue, reason: type);
        expect(sessions.canCreateRecord(type, reception.uuid), isFalse);
      }
    });

    test('only Room Booking Orders ticked: bookings and payments are free, '
        'room orders are blocked', () {
      useShop(
        auditShop(
          sessions: true,
          controlled: [BusinessSessionRecordTypes.bookingOrders],
        ),
      );
      expect(
        sessions.canCreateRecord(BusinessSessionRecordTypes.bookings, null),
        isTrue,
      );
      expect(
        sessions.canCreateRecord(BusinessSessionRecordTypes.receipts, null),
        isTrue,
      );
      expect(
        sessions.canCreateRecord(
          BusinessSessionRecordTypes.bookingOrders,
          bar.uuid,
        ),
        isFalse,
      );
      expect(
        sessions.canCreateRecord(
          BusinessSessionRecordTypes.extraServiceOrders,
          bar.uuid,
        ),
        isTrue,
      );
    });

    test('a booking, its first payment and its later payments land in the '
        "booking's department session", () async {
      final rec = await openScope(reception);
      final booking = await bookAndPay(20000, department: reception);
      expect(storedBooking(booking.uuid).sessionUuid, rec.uuid);
      final res = await bookingsProvider.addPayment(
        booking: storedBooking(booking.uuid),
        entries: cash(10000),
      );
      expect(res.isOk, isTrue, reason: res.error);
      final receipts = receiptsOf(booking.uuid);
      expect(receipts, hasLength(2));
      expect(receipts.every((r) => r.sessionUuid == rec.uuid), isTrue);
      expect(
        receipts.every((r) => r.departmentUuidNew == reception.uuid),
        isTrue,
      );
    });

    test('a room order from the Bar for a Reception booking needs the Bar '
        'open (the cart takes the waiter\'s department)', () async {
      final rec = await openScope(reception);
      final booking = await bookAndPay(0, department: reception);
      await loginAs(AuditRole.waiter, department: bar);
      final sales = SalesProvider();
      await sales.startBookingCart(bookingUuid: booking.uuid);
      try {
        expect(sales.departmentUuid(), bar.uuid);
        final type = sales.bookingCheckoutRecordType();
        expect(type, BusinessSessionRecordTypes.bookingOrders);
        // Reception is open, Bar is closed: blocked.
        expect(sessions.canCreateRecord(type!, sales.departmentUuid()), isFalse);
        final barSession = await openScope(bar);
        expect(sessions.canCreateRecord(type, sales.departmentUuid()), isTrue);
        // The order's receipt would be stamped with the Bar session, the
        // booking stays in Reception's.
        expect(
          sessions.activeSessionUuidForNewRecord(type, bar.uuid),
          barSession.uuid,
        );
        expect(storedBooking(booking.uuid).sessionUuid, rec.uuid);
      } finally {
        await sales.discardBookingCart(booking.uuid);
      }
    });

    test('H1: a booking\'s New Order cart with a line counts as an open '
        'cart for the department its checkout would use', () async {
      final rec = await openScope(reception);
      final barSession = await openScope(bar);
      final booking = await bookAndPay(0, department: reception);
      final sales = SalesProvider();
      await sales.startBookingCart(bookingUuid: booking.uuid);
      sales.endBookingCart();
      try {
        final mainCart = sales.bookingMainCarts.firstWhere(
          (m) => m.bookingUuid == booking.uuid,
        );
        expect(sales.mainCartQueue.contains(mainCart), isFalse);
        List<LocalOpenCart> blocking(
          BusinessSession target, {
          required DepartmentClass current,
        }) => localOpenCartsBlockingClose(
          targets: [target],
          mainCarts: sales.mainCartQueue,
          bookingCarts: sales.bookingMainCarts,
          perDepartmentSessions: true,
          currentDepartmentUuid: current.uuid,
          currentDepartmentName: current.name,
        ).where((c) => c.bookingUuid == booking.uuid).toList();

        // Empty: nothing to block.
        expect(blocking(barSession, current: bar), isEmpty);

        mainCart.cartQueue.first.cartItems.add(auditCartLine());
        // The waiter is in the Bar: it blocks the Bar's close, not
        // Reception's.
        final inBar = blocking(barSession, current: bar);
        expect(inBar, hasLength(1));
        expect(inBar.single.departmentUuid, bar.uuid);
        expect(blocking(rec, current: bar), isEmpty);
        // Shop-wide sessions: it blocks the one session.
        expect(
          localOpenCartsBlockingClose(
            targets: [rec],
            mainCarts: const [],
            bookingCarts: sales.bookingMainCarts,
            perDepartmentSessions: false,
            currentDepartmentUuid: bar.uuid,
          ).where((c) => c.bookingUuid == booking.uuid),
          hasLength(1),
        );
      } finally {
        await sales.discardBookingCart(booking.uuid);
      }
    });

    test('a Make Sales cart with lines and no department blocks the close '
        'of the department its checkout would use, not another\'s', () async {
      final rec = await openScope(reception);
      final barSession = await openScope(bar);
      final makeSales = auditMainCart('ms-1', lines: 1);
      final empty = auditMainCart('ms-2', lines: 0);
      List<LocalOpenCart> blocking(BusinessSession target) =>
          localOpenCartsBlockingClose(
            targets: [target],
            mainCarts: [makeSales, empty],
            bookingCarts: const [],
            perDepartmentSessions: true,
            currentDepartmentUuid: bar.uuid,
            currentDepartmentName: bar.name,
          );
      expect(blocking(barSession).map((c) => c.mainCart.mainCartId), ['ms-1']);
      expect(blocking(rec), isEmpty);
      // A cart that has its own department counts under it.
      final held = auditMainCart('ms-3', lines: 2, department: reception);
      expect(
        localOpenCartsBlockingClose(
          targets: [rec],
          mainCarts: [held],
          bookingCarts: const [],
          perDepartmentSessions: true,
          currentDepartmentUuid: bar.uuid,
        ).map((c) => c.departmentUuid),
        [reception.uuid],
      );
    });
  });

  group('closed at night with guests in rooms', () {
    test('H2 current: cancel with refund while Reception is closed saves a '
        'refund that lands in no session', () async {
      final rec = await openScope(reception);
      final booking = await bookAndPay(30000, department: reception);
      final closed = await closeScope(rec);
      expect(
        sessions.canCreateRecord(BusinessSessionRecordTypes.receipts, reception.uuid),
        isFalse,
      );
      final res = await bookingsProvider.cancelWithRefund(
        booking: storedBooking(booking.uuid),
        refundAmount: 30000,
      );
      // expected: refused while closed (or the guard offers Open Business),
      // like Add Payment and Refund Overpayment.
      expect(res.isOk, isTrue, reason: res.error);
      final refund = receiptsOf(booking.uuid).firstWhere(
        (r) => r.salesTypeIndex == BookingReceiptType.refund,
      );
      expect(refund.sessionUuid, isNull);
      final next = await openScope(reception);
      final rows = reportRows([closed, next], receipts: [refund]);
      // expected: the refund is in one of the two sessions.
      expect(rows.every((r) => r.receipts.isEmpty), isTrue);
    });

    test('check-in, check-out and no-show need no open session (no money '
        'record is written)', () async {
      final rec = await openScope(reception);
      final reserved = await bookAndPay(
        0,
        department: reception,
        startIn: const Duration(minutes: -5),
      );
      final other = await bookAndPay(
        0,
        department: reception,
        room: room102,
      );
      await closeScope(rec);
      final inRes = await bookingsProvider.checkIn(storedBooking(reserved.uuid));
      expect(inRes.isOk, isTrue, reason: inRes.error);
      final outRes = await bookingsProvider.checkOut(
        storedBooking(reserved.uuid),
      );
      expect(outRes.isOk, isTrue, reason: outRes.error);
      final ns = await bookingsProvider.markNoShow(storedBooking(other.uuid));
      expect(ns.isOk, isTrue, reason: ns.error);
      // They keep the session they were created in.
      expect(storedBooking(reserved.uuid).sessionUuid, rec.uuid);
    });
  });

  group('shop-wide sessions with departments on', () {
    setUp(() {
      useShop(auditShop(sessions: true, perDept: false));
    });

    test('every department uses the one shop-wide session', () async {
      final shopWide = await openScope(null);
      for (final d in allDepartments) {
        expect(
          sessions.activeSessionUuidForNewRecord(
            BusinessSessionRecordTypes.receipts,
            d.uuid,
          ),
          shopWide.uuid,
        );
      }
    });

    test('H3: the shop-wide session\'s report takes every department\'s '
        'records', () async {
      final shopWide = await openScope(null);
      final booking = await bookAndPay(20000, department: reception);
      final stored = storedBooking(booking.uuid);
      final payment = receiptsOf(booking.uuid).single;
      expect(stored.sessionUuid, shopWide.uuid);
      expect(payment.sessionUuid, shopWide.uuid);
      final row = reportRows(
        [shopWide],
        receipts: [payment],
        bookings: [stored],
        perDepartmentSessions: false,
      ).single;
      expect(row.bookings, hasLength(1));
      expect(row.receipts, hasLength(1));
      expect(row.salesRevenue, 20000);
      // Unstamped records (time window): a shop-wide session takes every
      // department's; with per-department sessions, a session without a
      // department takes only records without one.
      final unstamped = sessionScopeMatchesRecord(
        session: shopWide,
        recordSessionUuid: null,
        recordCreatedAt: DateTime.now(),
        recordDepartmentUuid: bar.uuid,
        perDepartmentSessions: false,
      );
      expect(unstamped, isTrue);
      expect(
        sessionScopeMatchesRecord(
          session: shopWide,
          recordSessionUuid: null,
          recordCreatedAt: DateTime.now(),
          recordDepartmentUuid: bar.uuid,
          perDepartmentSessions: true,
        ),
        isFalse,
      );
    });

    test('switching to per department mid-stay: the stay\'s earlier records '
        'stay in the old session, later ones go to the department\'s', () async {
      final shopWide = await openScope(null);
      final booking = await bookAndPay(20000, department: reception);
      // Settings closes every open session when the mode changes.
      final closedShopWide = await closeScope(shopWide);
      useShop(auditShop(sessions: true, perDept: true));
      final rec = await openScope(reception);
      final res = await bookingsProvider.addPayment(
        booking: storedBooking(booking.uuid),
        entries: cash(5000),
      );
      expect(res.isOk, isTrue, reason: res.error);
      final receipts = receiptsOf(booking.uuid);
      expect(receipts.map((r) => r.sessionUuid).toSet(), {
        closedShopWide.uuid,
        rec.uuid,
      });
      final rows = reportRows(
        [closedShopWide, rec],
        receipts: receipts,
        bookings: [storedBooking(booking.uuid)],
      );
      // The Reception session shows its own payment.
      expect(rows.last.receipts, hasLength(1));
      // The old shop-wide session keeps the booking and its first payment
      // (stamped with it), now that sessions are per department (H3).
      expect(rows.first.receipts, hasLength(1));
      expect(rows.first.bookings, hasLength(1));
    });
  });

  group('two devices', () {
    test('H4 current: a payment on a device that missed the close is '
        'counted in the closed session', () async {
      // Device B (this cache) still has Reception open.
      final rec = await openScope(reception);
      final booking = await bookAndPay(15000, department: reception);
      final payment = receiptsOf(booking.uuid).single;
      // Device A closed it 1 minute before B's payment.
      final closedOnA = rec.copyWith(
        status: BusinessSessionStatus.closed,
        closedAt: payment.createdAt.subtract(const Duration(minutes: 1)),
      );
      final row = reportRows([closedOnA], receipts: [payment]).single;
      // expected: flagged, or moved to the next session (Alex to decide;
      // see the earlier F8).
      expect(row.receipts, hasLength(1));
      expect(
        payment.createdAt.isAfter(closedOnA.closedAt!),
        isTrue,
      );
    });

    test('H5 current: two offline devices can book the same room for the '
        'same nights', () async {
      useShop(auditShop());
      final a = auditBooking(roomUuid: room201, startIn: const Duration(days: 400));
      final resA = await bookingsProvider.createBookingWithPayment(booking: a);
      expect(resA.isOk, isTrue);
      // Device B hasn't pulled A's booking.
      final aStored = storedBooking(a.uuid);
      bookingsProvider.bookingsMain.removeWhere((x) => x.uuid == a.uuid);
      final b = auditBooking(roomUuid: room201, startIn: const Duration(days: 401));
      final resB = await bookingsProvider.createBookingWithPayment(booking: b);
      // expected: the second one is refused once both reach the server
      // (no constraint in the repo; createBookingsSync upserts without a
      // conflict check).
      expect(resB.isOk, isTrue);
      expect(storedBooking(b.uuid).overlaps(aStored.start, aStored.end), isTrue);
    });

    test('sessionMatchesRecord: a stamped record matches only its session',
        () {
      final s1 = BusinessSession(
        uuid: 's1',
        shopId: auditShopId,
        openedAt: DateTime(2026, 12, 1, 8),
        closedAt: DateTime(2026, 12, 1, 23),
        status: BusinessSessionStatus.closed,
      );
      expect(
        sessionMatchesRecord(
          session: s1,
          recordSessionUuid: 's2',
          recordCreatedAt: DateTime(2026, 12, 1, 12),
        ),
        isFalse,
      );
      expect(
        sessionMatchesRecord(
          session: s1,
          recordSessionUuid: null,
          recordCreatedAt: DateTime(2026, 12, 1, 12),
        ),
        isTrue,
      );
    });
  });

  group('session report totals for bookings', () {
    test('H6: cancelled and no-show bookings count what they kept, not '
        'their full amount, in the session\'s Bookings total', () async {
      final rec = await openScope(reception);
      final kept = await bookAndPay(0, department: reception);
      // Paid 30,000, refunded 10,000 on cancel: kept 20,000.
      final cancelled = await bookAndPay(
        30000,
        department: reception,
        room: room102,
      );
      final cRes = await bookingsProvider.cancelWithRefund(
        booking: storedBooking(cancelled.uuid),
        refundAmount: 10000,
      );
      expect(cRes.isOk, isTrue, reason: cRes.error);
      // A deposit of 15,000, then no-show: kept 15,000.
      final noShow = await bookAndPay(
        15000,
        department: reception,
        room: room201,
      );
      final nRes = await bookingsProvider.markNoShow(storedBooking(noShow.uuid));
      expect(nRes.isOk, isTrue, reason: nRes.error);
      final stored =
          [kept, cancelled, noShow].map((b) => storedBooking(b.uuid)).toList();
      expect(stored[1].status, BookingStatus.cancelled);
      expect(stored[2].status, BookingStatus.noShow);
      expect(bookingSessionAmount(stored[0]), stored[0].amount);
      expect(bookingSessionAmount(stored[1]), 20000);
      expect(bookingSessionAmount(stored[2]), 15000);
      final row = reportRows([rec], bookings: stored).single;
      expect(row.bookingsTotal, stored[0].amount + 20000 + 15000);
    });

    test('H6: a cancelled booking never counts more than its amount, nor '
        'below zero', () {
      final over = auditBooking(status: BookingStatus.cancelled)
        ..amountPaid = 1e9;
      expect(bookingSessionAmount(over), over.amount);
      final refundedMore = auditBooking(status: BookingStatus.noShow)
        ..amountPaid = -500;
      expect(bookingSessionAmount(refundedMore), 0);
    });

    test('receipt types: payments and refunds are Sales & Receipts, room '
        'orders and service orders their own types', () {
      final booking = auditBooking(department: reception);
      final payment = buildBookingPaymentReceipt(
        booking: booking,
        entries: cash(1000),
        uuid: 'p',
        createdAt: DateTime.now(),
        staffId: null,
        staffName: null,
      );
      expect(
        receiptSessionRecordType(payment),
        BusinessSessionRecordTypes.receipts,
      );
      final refund = buildBookingRefundReceipt(
        booking: booking,
        amount: 500,
        method: 'Cash',
        uuid: 'r',
        createdAt: DateTime.now(),
        staffId: null,
        staffName: null,
      );
      expect(
        receiptSessionRecordType(refund),
        BusinessSessionRecordTypes.receipts,
      );
      expect(payment.getTotalRevenue() + refund.getTotalRevenue(), 500);
    });
  });
}
