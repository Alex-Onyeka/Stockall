import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_current_department/temp_current_department.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/local_database/department_current/current_department_func.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/pages/employees/customize_role/components/grouped_permissions_list.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import 'hotel_audit/hotel_audit_harness.dart';

// "Work Outside Department": staff assigned to departments may choose
// "No Department" in the switcher and then work like staff in no
// department (see and create records in no department only).

final workOutside = Authorizations().workOutsideDepartment;
DepartmentProvider get depts => DepartmentProvider();

/// Logs in staff assigned to [assigned] (current: the first), with
/// Make Sale, plus Work Outside Department when [permitted] and View
/// All Departments when [viewAll].
Future<void> loginStaff({
  List<DepartmentClass>? assigned,
  bool permitted = true,
  bool viewAll = false,
  bool keepCurrent = false,
}) async {
  final list = assigned ?? [bar, kitchen];
  final a = Authorizations();
  await LoggedInUserFunc().insertLoggedInUser(
    LoggedInUser(
      loggedInUser: TempUserClass(
        userId: 'user-staff',
        password: '',
        name: 'Staff',
        email: '',
        role: 'Staff',
        departmentUuids: [for (final d in list) d.uuid],
        access: [
          a.makeSale,
          if (permitted) a.workOutsideDepartment,
          if (viewAll) a.viewAllDepartments,
        ],
      ),
    ),
  );
  await UserProvider().fetchCurrentUserOffline();
  depts.departments = viewAll ? [...allDepartments] : [...list];
  if (keepCurrent) return;
  await CurrentDepartmentFunc().clearCurrentDepartment();
  if (list.isNotEmpty) {
    await CurrentDepartmentFunc().createCurrentDepartment(
      TempCurrentDepartment(currentDepartmentId: list.first.uuid),
    );
  }
}

String? storedId() =>
    CurrentDepartmentFunc().getCurrentDepartment()?.currentDepartmentId;

void main() {
  setUpAll(setUpHotelAudit);
  tearDownAll(tearDownHotelAudit);
  setUp(() => useShop(auditShop()));

  group('the rule (outsideDepartmentMode)', () {
    bool mode({
      bool manageDepartments = true,
      bool canViewAll = false,
      bool hasPermission = true,
      String? stored = DepartmentProvider.noDepartmentId,
    }) => DepartmentProvider.outsideDepartmentMode(
      manageDepartments: manageDepartments,
      canViewAll: canViewAll,
      hasPermission: hasPermission,
      storedDepartmentId: stored,
    );

    test('on with the permission and No Department chosen', () {
      expect(mode(), isTrue);
    });
    test('off when departments are off', () {
      expect(mode(manageDepartments: false), isFalse);
    });
    test('off for View All Departments users', () {
      expect(mode(canViewAll: true), isFalse);
    });
    test('off without the permission (revoked: the choice is ignored)', () {
      expect(mode(hasPermission: false), isFalse);
    });
    test('off when a real department or nothing is chosen', () {
      expect(mode(stored: bar.uuid), isFalse);
      expect(mode(stored: null), isFalse);
    });
  });

  group('role editor list', () {
    final catalogue = [
      'View All Departments',
      workOutside,
      'Make Sale',
    ];

    test('listed only when Manage Departments is on', () {
      final on = groupRolePermissions(
        catalogue: catalogue,
        query: '',
        servicesOn: false,
        departmentsOn: true,
      );
      expect(on.general, contains(workOutside));
      final off = groupRolePermissions(
        catalogue: catalogue,
        query: '',
        servicesOn: false,
        departmentsOn: false,
      );
      expect(off.general, isNot(contains(workOutside)));
      expect(off.general, contains('View All Departments'));
    });

    test('found by search', () {
      final found = groupRolePermissions(
        catalogue: catalogue,
        query: 'outside',
        servicesOn: false,
        departmentsOn: true,
      );
      expect(found.general, [workOutside]);
    });
  });

  group('switcher and visibility', () {
    test('without the permission nothing changes', () async {
      await loginStaff(permitted: false);
      expect(depts.canWorkOutsideDepartment(), isFalse);
      await depts.selectDepartment(noDepartment: true);
      expect(storedId(), isNot(DepartmentProvider.noDepartmentId));
      expect(depts.isWorkingOutsideDepartment(), isFalse);
      // Restricted staff always end up in one of their departments.
      expect(depts.currentDepartment()?.uuid, bar.uuid);
    });

    test('View All Departments users are not offered it', () async {
      await loginStaff(viewAll: true);
      expect(depts.canWorkOutsideDepartment(), isFalse);
    });

    test('not offered when departments are off', () async {
      await loginStaff();
      useShop(auditShop(manageDepartments: false));
      expect(depts.canWorkOutsideDepartment(), isFalse);
      expect(depts.isWorkingOutsideDepartment(), isFalse);
    });

    test('No Department: no current department, only no-department records',
        () async {
      await loginStaff();
      expect(depts.canWorkOutsideDepartment(), isTrue);
      expect(depts.currentDepartment()?.uuid, bar.uuid);
      expect(depts.matchesCurrentDepartment(departmentUuid: bar.uuid), isTrue);

      await depts.selectDepartment(noDepartment: true);
      expect(storedId(), DepartmentProvider.noDepartmentId);
      expect(depts.isWorkingOutsideDepartment(), isTrue);
      // New records are stamped with this: no department.
      expect(depts.currentDepartment(), isNull);
      expect(depts.matchesCurrentDepartment(departmentUuid: bar.uuid), isFalse);
      expect(
        depts.matchesCurrentDepartment(departmentUuids: [kitchen.uuid]),
        isFalse,
      );
      expect(depts.matchesCurrentDepartment(), isTrue);
      expect(
        depts.matchesCurrentDepartment(
          departmentUuid: bar.uuid,
          includeUnassignedWhenDeptSelected: true,
        ),
        isFalse,
      );
      // The stored choice is kept (no fallback to the first department).
      expect(storedId(), DepartmentProvider.noDepartmentId);
    });

    test('back to a department from No Department', () async {
      await loginStaff();
      await depts.selectDepartment(noDepartment: true);
      await depts.selectDepartment(departmentClass: kitchen);
      expect(depts.isWorkingOutsideDepartment(), isFalse);
      expect(depts.currentDepartment()?.uuid, kitchen.uuid);
    });

    test('permission removed: back to the first department', () async {
      await loginStaff();
      await depts.selectDepartment(noDepartment: true);
      await loginStaff(permitted: false, keepCurrent: true);
      expect(storedId(), DepartmentProvider.noDepartmentId);
      expect(depts.isWorkingOutsideDepartment(), isFalse);
      expect(depts.currentDepartment()?.uuid, bar.uuid);
      expect(depts.matchesCurrentDepartment(departmentUuid: bar.uuid), isTrue);
    });
  });

  group('business sessions per department', () {
    setUp(() => useShop(auditShop(sessions: true, perDept: true)));

    test('the No Department scope with the permission', () async {
      await loginStaff();
      expect(canUserAccessSessionDepartment(null), isTrue);
      expect(canUserAccessSessionDepartment(bar.uuid), isTrue);
      expect(canUserAccessSessionDepartment(laundry.uuid), isFalse);
    });

    test('not without it', () async {
      await loginStaff(permitted: false);
      expect(canUserAccessSessionDepartment(null), isFalse);
      expect(canUserAccessSessionDepartment(bar.uuid), isTrue);
    });
  });
}
