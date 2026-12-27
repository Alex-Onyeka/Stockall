import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_current_department/temp_current_department.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/department_current/current_department_func.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import 'hotel_audit_harness.dart';

void main() {
  Future<void> loginStaff({
    required String userId,
    required String name,
    DepartmentClass? department,
    bool viewAllTransactions = false,
    bool viewAllDepartments = false,
  }) async {
    final perms = <String>[
      ...accessFor(AuditRole.receptionist),
      if (viewAllTransactions) Authorizations().viewAllTransactionRecords,
      if (viewAllDepartments) Authorizations().viewAllDepartments,
    ];
    await LoggedInUserFunc().insertLoggedInUser(
      LoggedInUser(
        loggedInUser: TempUserClass(
          userId: userId,
          password: '',
          name: name,
          email: '',
          role: 'Receptionist',
          departmentUuids:
              viewAllDepartments || department == null
                  ? const []
                  : [department.uuid],
          access: perms,
        ),
      ),
    );
    await UserProvider().fetchCurrentUserOffline();
    DepartmentProvider().departments =
        viewAllDepartments || department == null
            ? [...allDepartments]
            : [department];
    await CurrentDepartmentFunc().clearCurrentDepartment();
    if (department != null) {
      await CurrentDepartmentFunc().createCurrentDepartment(
        TempCurrentDepartment(currentDepartmentId: department.uuid),
      );
    }
  }

  void setBookingsByDepartment(bool value) {
    useShop(auditShop()..manageBookingsUnderDepartment = value);
  }

  setUpAll(setUpHotelAudit);
  tearDownAll(tearDownHotelAudit);

  setUp(() => resetSessions());

  test(
    'Manage Bookings Under Department ON: same-department staff see all '
    'bookings, but only their own payment receipts inside each booking',
    () async {
      setBookingsByDepartment(true);

      // Staff A (Reception) creates Booking 1 with a 30,000 payment.
      await loginStaff(
        userId: 'staff-a',
        name: 'Staff A',
        department: reception,
      );
      final bookingARes = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(
          roomUuid: room101,
          nights: 1,
          rate: 50000,
          department: bookingsProvider.departmentForNewBooking(),
        ),
        entries: cash(30000),
      );
      expect(bookingARes.isOk, isTrue);
      final bookingA = bookingARes.booking!;
      final receiptAOnBookingA = bookingARes.receipt!;

      // Staff B (Reception) creates Booking 2 with a 20,000 payment, and also
      // records a 10,000 payment on Booking 1.
      await loginStaff(
        userId: 'staff-b',
        name: 'Staff B',
        department: reception,
      );
      final bookingBRes = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(
          roomUuid: room102,
          nights: 1,
          rate: 40000,
          department: bookingsProvider.departmentForNewBooking(),
        ),
        entries: cash(20000),
      );
      expect(bookingBRes.isOk, isTrue);
      final bookingB = bookingBRes.booking!;
      final receiptBOnBookingB = bookingBRes.receipt!;

      final extraPayRes = await bookingsProvider.addPayment(
        booking: bookingsProvider.bookingByUuid(bookingA.uuid)!,
        entries: [PaymentEntry(method: PaymentMethods.bank, amount: 10000)],
      );
      expect(extraPayRes.isOk, isTrue);
      final receiptBOnBookingA = extraPayRes.receipt!;

      // Staff B sees both bookings in Reception, and only Staff B's receipts.
      final staffBBookings =
          bookingsProvider.bookings().map((b) => b.uuid).toSet();
      expect(staffBBookings, containsAll([bookingA.uuid, bookingB.uuid]));
      expect(
        bookingsProvider
            .visiblePaymentsForBooking(bookingA.uuid)
            .map((r) => r.uuid),
        equals([receiptBOnBookingA.uuid]),
      );
      expect(
        bookingsProvider
            .visiblePaymentsForBooking(bookingB.uuid)
            .map((r) => r.uuid),
        equals([receiptBOnBookingB.uuid]),
      );
      // Unfiltered total paid still reflects both Staff A and Staff B payments.
      expect(
        bookingsProvider
            .bookingMoneyFor(bookingsProvider.bookingByUuid(bookingA.uuid)!)
            .paid,
        40000,
      );

      // Staff A sees both bookings in Reception, and only Staff A's receipts.
      await loginStaff(
        userId: 'staff-a',
        name: 'Staff A',
        department: reception,
      );
      final staffABookings =
          bookingsProvider.bookings().map((b) => b.uuid).toSet();
      expect(staffABookings, containsAll([bookingA.uuid, bookingB.uuid]));
      expect(
        bookingsProvider
            .visiblePaymentsForBooking(bookingA.uuid)
            .map((r) => r.uuid),
        equals([receiptAOnBookingA.uuid]),
      );
      expect(
        bookingsProvider.visiblePaymentsForBooking(bookingB.uuid),
        isEmpty,
      );
      expect(
        bookingsProvider
            .bookingMoneyFor(bookingsProvider.bookingByUuid(bookingB.uuid)!)
            .paid,
        20000,
      );

      // Staff C in another department (Bar) does NOT see Reception bookings.
      await loginStaff(
        userId: 'staff-c',
        name: 'Staff C',
        department: bar,
      );
      final staffCBookings =
          bookingsProvider.bookings().map((b) => b.uuid).toSet();
      expect(staffCBookings, isNot(contains(bookingA.uuid)));
      expect(staffCBookings, isNot(contains(bookingB.uuid)));

      // Manager with View All Transaction Records sees all payments on both.
      await loginStaff(
        userId: 'manager-1',
        name: 'Manager',
        department: reception,
        viewAllTransactions: true,
        viewAllDepartments: true,
      );
      expect(
        bookingsProvider
            .visiblePaymentsForBooking(bookingA.uuid)
            .map((r) => r.uuid),
        unorderedEquals([receiptAOnBookingA.uuid, receiptBOnBookingA.uuid]),
      );
      expect(
        bookingsProvider
            .visiblePaymentsForBooking(bookingB.uuid)
            .map((r) => r.uuid),
        equals([receiptBOnBookingB.uuid]),
      );
    },
  );

  test(
    'Manage Bookings Under Department OFF: all staff see all bookings, '
    'and each staff still only sees their own payment receipts',
    () async {
      setBookingsByDepartment(false);

      await loginStaff(
        userId: 'staff-a',
        name: 'Staff A',
        department: reception,
      );
      final res = await bookingsProvider.createBookingWithPayment(
        booking: auditBooking(
          roomUuid: room201,
          nights: 1,
          rate: 25000,
          department: bookingsProvider.departmentForNewBooking(),
        ),
        entries: cash(15000),
      );
      expect(res.isOk, isTrue);
      final BookingRecord booking = res.booking!;
      expect(booking.departmentUuid, isNull);

      // Staff C in Bar sees the booking, but NOT Staff A's payment receipt.
      await loginStaff(
        userId: 'staff-c',
        name: 'Staff C',
        department: bar,
      );
      expect(
        bookingsProvider.bookings().map((b) => b.uuid),
        contains(booking.uuid),
      );
      expect(
        bookingsProvider.visiblePaymentsForBooking(booking.uuid),
        isEmpty,
      );
    },
  );
}
