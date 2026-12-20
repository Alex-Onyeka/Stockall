import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';

import 'hotel_audit_harness.dart';

// Rooms > Manage Room Settings > Manage Bookings Under Department.
// On (default, null): a booking belongs to the department it was made
// in and follows the department rules. Off: bookings belong to no
// department and every staff member sees them all. Nothing is rewritten
// when it is switched.

void main() {
  late BookingRecord inReception;
  late BookingRecord inBar;
  late BookingRecord inNone;

  void setting(bool? value, {bool sessions = false}) {
    useShop(
      auditShop(sessions: sessions)..manageBookingsUnderDepartment = value,
    );
  }

  Set<String> visible() =>
      bookingsProvider.bookings().map((b) => b.uuid).toSet();

  Future<BookingRecord> add(DepartmentClass? department) async {
    final b = auditBooking(department: department);
    expect(await bookingsProvider.createBooking(b), 1);
    return b;
  }

  setUpAll(() async {
    await setUpHotelAudit();
    inReception = await add(reception);
    inBar = await add(bar);
    inNone = await add(null);
  });
  tearDownAll(tearDownHotelAudit);

  setUp(() => resetSessions());

  group('On (the default)', () {
    for (final value in [null, true]) {
      test('stored as $value: staff see their department and none', () async {
        setting(value);
        await loginAs(AuditRole.receptionist, department: reception);
        expect(bookingsProvider.bookingsByDepartment(), isTrue);
        expect(visible(), containsAll([inReception.uuid, inNone.uuid]));
        expect(visible(), isNot(contains(inBar.uuid)));
        expect(bookingsProvider.departmentForNewBooking()?.uuid, reception.uuid);

        await loginAs(AuditRole.receptionist, department: bar);
        expect(visible(), containsAll([inBar.uuid, inNone.uuid]));
        expect(visible(), isNot(contains(inReception.uuid)));

        // Staff in no department see only bookings in no department.
        await loginAs(AuditRole.receptionist);
        expect(visible(), contains(inNone.uuid));
        expect(visible(), isNot(contains(inReception.uuid)));
        expect(visible(), isNot(contains(inBar.uuid)));
      });
    }
  });

  group('Off', () {
    test('every staff member sees every booking, whatever their department',
        () async {
      setting(false);
      for (final dept in [reception, bar, null]) {
        await loginAs(AuditRole.receptionist, department: dept);
        expect(bookingsProvider.bookingsByDepartment(), isFalse);
        expect(
          visible(),
          containsAll([inReception.uuid, inBar.uuid, inNone.uuid]),
          reason: dept?.name ?? 'no department',
        );
      }
    });

    test('new bookings belong to no department; existing ones keep theirs',
        () async {
      setting(false);
      await loginAs(AuditRole.receptionist, department: reception);
      expect(bookingsProvider.departmentForNewBooking(), isNull);
      expect(storedBooking(inReception.uuid).departmentUuid, reception.uuid);
      expect(storedBooking(inBar.uuid).departmentUuid, bar.uuid);
    });

    test('a booking in no department still goes into the staff\'s open '
        'department session', () async {
      setting(false, sessions: true);
      await loginAs(AuditRole.receptionist, department: reception);
      final rec = await openScope(reception);
      final b = await add(bookingsProvider.departmentForNewBooking());
      expect(storedBooking(b.uuid).departmentUuid, isNull);
      expect(storedBooking(b.uuid).sessionUuid, rec.uuid);
    });

    test('has no effect with Manage Departments off', () async {
      useShop(
        auditShop(manageDepartments: false)
          ..manageBookingsUnderDepartment = true,
      );
      await loginAs(AuditRole.receptionist, department: reception);
      expect(bookingsProvider.bookingsByDepartment(), isFalse);
      expect(bookingsProvider.departmentForNewBooking(), isNull);
      expect(
        visible(),
        containsAll([inReception.uuid, inBar.uuid, inNone.uuid]),
      );
    });
  });

  test('switched back On: department bookings are scoped again; those made '
      'while Off (no department) stay visible to every department', () async {
    setting(false);
    await loginAs(AuditRole.receptionist, department: reception);
    final madeWhileOff = await add(bookingsProvider.departmentForNewBooking());

    setting(true);
    await loginAs(AuditRole.receptionist, department: bar);
    expect(visible(), containsAll([inBar.uuid, madeWhileOff.uuid]));
    expect(visible(), isNot(contains(inReception.uuid)));
    await loginAs(AuditRole.receptionist, department: reception);
    expect(visible(), containsAll([inReception.uuid, madeWhileOff.uuid]));
    expect(visible(), isNot(contains(inBar.uuid)));
  });

  test('with it On, sessions still follow the booking\'s department', () async {
    setting(null, sessions: true);
    await loginAs(AuditRole.receptionist, department: reception);
    final rec = await openScope(reception);
    final b = await add(bookingsProvider.departmentForNewBooking());
    expect(storedBooking(b.uuid).departmentUuid, reception.uuid);
    expect(storedBooking(b.uuid).sessionUuid, rec.uuid);
  });
}
