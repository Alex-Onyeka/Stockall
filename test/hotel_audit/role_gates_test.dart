import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import 'hotel_audit_harness.dart';

// Who can do each hotel step, with the ASSUMED role access lists in
// hotel_audit_harness.dart (accessFor). Each gate is the condition the
// page uses (file noted), evaluated for the logged-in role. Alex to
// confirm the role lists against public.permissions; if a list differs,
// only the expectations in [expected] change.

final a = Authorizations();

// step -> (where the page checks it, the check)
final gates = <String, (String, bool Function())>{
  'Rooms (side bar / drawer / dashboard)': (
    'right_side_bar.dart:366, drawer_nav_items.dart:202',
    () => authorization(authorized: a.viewRooms),
  ),
  'Room Bookings (side bar / drawer / dashboard)': (
    'right_side_bar.dart:380, drawer_nav_items.dart:214',
    () => authorization(authorized: a.viewBookings),
  ),
  'Book Room': (
    'bookings_page_state.dart:100, room_details_state.dart:525',
    () => authorization(authorized: a.createBookings),
  ),
  'Apply Booking Discount': (
    'book_room_form_state.dart:620',
    () => authorization(authorized: a.applyBookingDiscount),
  ),
  'Check In': (
    'booking_details_state.dart:1460',
    () => authorization(authorized: a.checkInBookings),
  ),
  'No-Show': (
    'booking_details_state.dart:1468 (Cancel Bookings)',
    () => authorization(authorized: a.cancelBookings),
  ),
  'Edit / Extend Stay / Change Room': (
    'booking_details_state.dart:1478',
    () => authorization(authorized: a.updateBookings),
  ),
  'Add / Remove Customer on a booking': (
    'booking_details_state.dart:1383',
    () => authorization(authorized: a.updateBookings),
  ),
  'Add Payment / Refund Overpayment': (
    'booking_details_state.dart:1517-1520',
    () => authorization(authorized: a.manageBookingPayments),
  ),
  'New Order (room order)': (
    'booking_details_state.dart:1925',
    () =>
        authorization(authorized: a.makeSale) ||
        authorization(authorized: a.manageOrders) ||
        authorization(authorized: a.addOrders),
  ),
  'Order Service (extra services)': (
    'booking_details_state.dart:391-405',
    () =>
        authorization(authorized: a.manageBookingExtraServices) &&
        authorization(authorized: a.makeSale),
  ),
  'Room Service record': (
    'booking_details_state.dart:2202',
    () => authorization(authorized: a.manageBookingRoomServices),
  ),
  'Housekeeping status': (
    'room_details_state.dart:1162',
    () => authorization(authorized: a.updateRoomHousekeeping),
  ),
  'Assign / remove Room Attendant': (
    'room_details_state.dart:1514, 1611',
    () => authorization(authorized: a.assignRoomAttendants),
  ),
  'Restrict Room Orders': (
    'functions.dart:370 canRestrictRoomOrders',
    () => canRestrictRoomOrders(),
  ),
  'Check Out': (
    'booking_details_state.dart:1487',
    () => authorization(authorized: a.checkOutBookings),
  ),
  'Cancel (with refund)': (
    'booking_details_state.dart:1497',
    () => authorization(authorized: a.cancelBookings),
  ),
  'Rebook': (
    'booking_details_state.dart:1506',
    () => authorization(authorized: a.createBookings),
  ),
  'Delete Booking (and its records)': (
    'booking_details_state.dart:2303',
    () => authorization(authorized: a.deleteBookings),
  ),
  'Print / Download booking summary': (
    'booking_details_state.dart:209',
    () => authorization(authorized: a.printBookingDetails),
  ),
  'Hotel reports (Bookings, Rooms)': (
    'report_mobile.dart:144, report_desktop.dart:282',
    () => authorization(authorized: a.viewHotelReport),
  ),
  'Open / Close business': (
    'business_session_helper.dart canUserOpenCloseBusiness',
    () => canUserOpenCloseBusiness(),
  ),
  'Service status on a service line': (
    'service_line_status.dart:59',
    () => authorization(authorized: a.updateServiceStatus),
  ),
};

// What the assumed roles should be able to do (O, M, R, W).
const expected = <String, String>{
  'Rooms (side bar / drawer / dashboard)': 'OMR-',
  'Room Bookings (side bar / drawer / dashboard)': 'OMRW',
  'Book Room': 'OMR-',
  'Apply Booking Discount': 'OM--',
  'Check In': 'OMR-',
  'No-Show': 'OMR-',
  'Edit / Extend Stay / Change Room': 'OMR-',
  'Add / Remove Customer on a booking': 'OMR-',
  'Add Payment / Refund Overpayment': 'OMR-',
  'New Order (room order)': 'OM-W',
  'Order Service (extra services)': 'OM--',
  'Room Service record': 'OM--',
  'Housekeeping status': 'OM--',
  'Assign / remove Room Attendant': 'OM--',
  'Restrict Room Orders': 'OM--',
  'Check Out': 'OMR-',
  'Cancel (with refund)': 'OMR-',
  'Rebook': 'OMR-',
  'Delete Booking (and its records)': 'OM--',
  'Print / Download booking summary': 'OM--',
  'Hotel reports (Bookings, Rooms)': 'OM--',
  'Open / Close business': 'OM--',
  'Service status on a service line': 'OM-W',
};

const roleLetters = {
  AuditRole.owner: 'O',
  AuditRole.manager: 'M',
  AuditRole.receptionist: 'R',
  AuditRole.waiter: 'W',
};

void main() {
  setUpAll(() async {
    await setUpHotelAudit();
  });
  tearDownAll(tearDownHotelAudit);

  group('permission matrix (assumed roles)', () {
    for (final step in gates.keys) {
      test(step, () async {
        final got = StringBuffer();
        for (final role in AuditRole.values) {
          await loginAs(role, department: reception);
          got.write(gates[step]!.$2() ? roleLetters[role] : '-');
        }
        expect(got.toString(), expected[step], reason: gates[step]!.$1);
      });
    }
  });

  group('waiter mode', () {
    test('Waiter is waiter mode by role name; the others are not', () async {
      for (final role in AuditRole.values) {
        await loginAs(role, department: bar);
        expect(isWaitressRole(), role == AuditRole.waiter, reason: role.name);
      }
    });

    test('Room attendants are sub-staff records: assigning one needs no '
        'attendant login, only Assign Room Attendants', () async {
      await loginAs(AuditRole.manager);
      final res = await RoomsProvider().assignAttendants(room101, [
        'attendant-1',
      ]);
      expect(res, 1);
    });
  });

  group('departments: who sees which booking', () {
    setUp(() {
      useShop(auditShop());
    });

    test('H7 current: a Bar waiter can\'t see a Reception booking in Room '
        'Bookings, so can\'t open it to make its room order', () async {
      await loginAs(AuditRole.receptionist, department: reception);
      final res = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(department: reception),
      );
      expect(res.isOk, isTrue, reason: res.error);
      await loginAs(AuditRole.waiter, department: bar);
      final visible = bookingsProvider.bookings().map((b) => b.uuid);
      // expected: in-house guests' bookings are visible to staff who take
      // their room orders (or the waiter is also in Reception).
      expect(visible, isNot(contains(res.booking!.uuid)));
      // Booking Details itself opens by uuid (bookingByUuid isn't
      // filtered), e.g. from Rooms -> room -> current booking.
      expect(bookingsProvider.bookingByUuid(res.booking!.uuid), isNotNull);
    });

    test('Owner and Manager (View All Departments) see every department\'s '
        'bookings with no department selected', () async {
      await loginAs(AuditRole.manager);
      expect(DepartmentProvider().canUserViewAllDepartments(), isTrue);
      expect(DepartmentProvider().currentDepartment(), isNull);
      expect(bookingsProvider.bookings(), isNotEmpty);
    });

    test('per-department sessions: a Bar waiter sees only the Bar scope',
        () async {
      useShop(auditShop(sessions: true));
      await loginAs(AuditRole.waiter, department: bar);
      expect(canUserAccessSessionDepartment(bar.uuid), isTrue);
      expect(canUserAccessSessionDepartment(reception.uuid), isFalse);
      expect(canUserAccessSessionDepartment(null), isFalse);
      expect(ShopProvider().userShop()!.isPerDepartmentSessions, isTrue);
    });
  });
}
