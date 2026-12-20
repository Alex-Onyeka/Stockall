import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/helpers/customer_departments.dart';
import 'package:stockall/local_database/department_func/departments_func.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_details_section_widget.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/departments_dashboard_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import 'hotel_audit/hotel_audit_harness.dart';

// Customers in several departments (TempCustomersClass.departmentUuids,
// HiveField 17): the model and its JSON, the Hive adapter, which
// customers each department sees, and the Departments row of Customer
// Details.

TempCustomersClass customer(
  String uuid, {
  String? departmentUuid,
  String? departmentName,
  List<String>? departmentUuids,
}) => TempCustomersClass(
  uuid: uuid,
  name: 'Customer $uuid',
  email: '',
  phone: '',
  address: null,
  city: null,
  state: null,
  dateAdded: DateTime.utc(2026),
  shopId: auditShopId,
  departmentName: departmentName,
  departmentUuid: departmentUuid,
  departmentUuids: departmentUuids,
  balance: 0,
  cashReward: 0,
);

Map<String, dynamic> customerJson({
  String? departmentUuid,
  List<String>? departmentUuids,
}) => {
  'uuid': 'c-json',
  'date_added': '2026-01-01T00:00:00.000Z',
  'shop_id': auditShopId,
  'name': 'Json',
  'department_uuid': departmentUuid,
  'department_name': null,
  if (departmentUuids != null) 'department_uuids': departmentUuids,
};

void main() {
  setUpAll(() async {
    await setUpHotelAudit();
    for (final department in allDepartments) {
      await DepartmentsFunc().createDepartment(department);
    }
  });
  tearDownAll(tearDownHotelAudit);

  group('model', () {
    test('effective departments: the list, else the single field', () {
      expect(
        customer('a', departmentUuids: [bar.uuid, kitchen.uuid])
            .effectiveDepartmentUuids,
        [bar.uuid, kitchen.uuid],
      );
      expect(
        customer('b', departmentUuid: bar.uuid).effectiveDepartmentUuids,
        [bar.uuid],
      );
      expect(
        customer('c', departmentUuid: bar.uuid, departmentUuids: [])
            .effectiveDepartmentUuids,
        [bar.uuid],
      );
      expect(customer('d').effectiveDepartmentUuids, isEmpty);
      expect(
        customer('e', departmentUuids: ['', ' ']).effectiveDepartmentUuids,
        isEmpty,
      );
    });

    test('fromJson reads department_uuids', () {
      final c = TempCustomersClass.fromJson(
        customerJson(
          departmentUuid: bar.uuid,
          departmentUuids: [bar.uuid, kitchen.uuid],
        ),
      );
      expect(c.departmentUuids, [bar.uuid, kitchen.uuid]);
      expect(c.effectiveDepartmentUuids, [bar.uuid, kitchen.uuid]);
    });

    test('fromJson without department_uuids falls back to department_uuid',
        () {
      final c = TempCustomersClass.fromJson(
        customerJson(departmentUuid: bar.uuid),
      );
      expect(c.effectiveDepartmentUuids, [bar.uuid]);
      expect(
        TempCustomersClass.fromJson(customerJson()).effectiveDepartmentUuids,
        isEmpty,
      );
    });

    test('toJson writes both columns, with and without money fields', () {
      final c = customer(
        'f',
        departmentUuid: bar.uuid,
        departmentName: bar.name,
        departmentUuids: [bar.uuid, kitchen.uuid],
      );
      for (final money in [true, false]) {
        final json = c.toJson(isMoneyUpdate: money);
        expect(json['department_uuids'], [bar.uuid, kitchen.uuid]);
        expect(json['department_uuid'], bar.uuid);
        expect(json['department_name'], bar.name);
      }
      // A customer saved before the list sends its single department.
      expect(
        customer('g', departmentUuid: bar.uuid)
            .toJson(isMoneyUpdate: false)['department_uuids'],
        [bar.uuid],
      );
      expect(
        customer('h').toJson(isMoneyUpdate: false)['department_uuids'],
        isEmpty,
      );
    });

    test('copyWith keeps or replaces the list', () {
      final c = customer('i', departmentUuids: [bar.uuid]);
      expect(c.copyWith(name: 'New').departmentUuids, [bar.uuid]);
      expect(
        c.copyWith(departmentUuids: [kitchen.uuid]).departmentUuids,
        [kitchen.uuid],
      );
    });
  });

  group('Hive adapter (field 17)', () {
    late Directory dir;
    setUpAll(() {
      dir = Directory.systemTemp.createTempSync('stockall_customer_depts');
    });
    tearDownAll(() => dir.deleteSync(recursive: true));

    Future<TempCustomersClass?> roundTrip(TempCustomersClass value) async {
      final name = 'customer_depts_${value.uuid}';
      var box = await Hive.openBox<TempCustomersClass>(name, path: dir.path);
      await box.put('k', value);
      await box.close();
      box = await Hive.openBox<TempCustomersClass>(name, path: dir.path);
      final read = box.get('k');
      await box.close();
      return read;
    }

    test('the list survives a close and reopen', () async {
      final read = await roundTrip(
        customer(
          'hive1',
          departmentUuid: bar.uuid,
          departmentUuids: [bar.uuid, kitchen.uuid],
        ),
      );
      expect(read!.departmentUuids, [bar.uuid, kitchen.uuid]);
      expect(read.departmentUuid, bar.uuid);
      expect(read.email, '');
    });

    test('a customer with no list reads back null and falls back', () async {
      final read = await roundTrip(
        customer('hive2', departmentUuid: kitchen.uuid),
      );
      expect(read!.departmentUuids, isNull);
      expect(read.effectiveDepartmentUuids, [kitchen.uuid]);
    });
  });

  group('labels', () {
    final names = {bar.uuid: bar.name, kitchen.uuid: kitchen.name};

    test('names in order, unknown departments skipped', () {
      expect(
        departmentNamesFor([kitchen.uuid, 'gone', bar.uuid], names),
        [kitchen.name, bar.name],
      );
    });

    test('the stored name when no department is known', () {
      expect(
        departmentNamesFor(['gone'], names, fallbackName: 'Old Bar'),
        ['Old Bar'],
      );
      expect(departmentNamesFor([], names, fallbackName: 'Old'), isEmpty);
    });

    test('"No Department" or the names joined', () {
      expect(departmentsLabel([]), 'No Department');
      expect(departmentsLabel(['Bar', 'Kitchen']), 'Bar, Kitchen');
    });

    test('a customer label uses every shop department', () {
      expect(
        customerDepartmentsLabel(
          customer('l', departmentUuids: [bar.uuid, laundry.uuid]),
        ),
        '${bar.name}, ${laundry.name}',
      );
      expect(customerDepartmentsLabel(customer('m')), 'No Department');
    });
  });

  group('which customers a department sees', () {
    final both = customer('both', departmentUuids: [bar.uuid, kitchen.uuid]);
    final legacyBar = customer('legacy', departmentUuid: bar.uuid);
    final none = customer('none');

    setUp(() {
      CustomersProvider().customers = [both, legacyBar, none];
    });
    tearDown(() {
      CustomersProvider().customers = [savedCustomer()];
      DepartmentsDashboardProvider().allCustomers = [];
    });

    List<String?> visible() =>
        CustomersProvider().customersMain().map((c) => c.uuid).toList();

    test('a customer in two departments shows in both, not elsewhere',
        () async {
      await loginAs(AuditRole.waiter, department: bar);
      expect(visible(), ['both', 'legacy', 'none']);
      await loginAs(AuditRole.waiter, department: kitchen);
      expect(visible(), ['both', 'none']);
      await loginAs(AuditRole.waiter, department: laundry);
      expect(visible(), ['none']);
    });

    test('the department dashboard counts the same customers', () {
      DepartmentsDashboardProvider().allCustomers = [both, legacyBar, none];
      List<String?> of(DepartmentClass dept) => DepartmentsDashboardProvider()
          .returnCustomers(department: dept)
          .map((c) => c.uuid)
          .toList();
      expect(of(bar), ['both', 'legacy']);
      expect(of(kitchen), ['both']);
      expect(of(laundry), isEmpty);
    });

    test('the rule: a no-department user sees only no-department ones', () {
      bool sees(TempCustomersClass c) =>
          DepartmentProvider.departmentRecordVisible(
            manageDepartments: true,
            canViewAll: false,
            isUnassignedUser: true,
            currentDeptUuid: null,
            departmentUuid: c.departmentUuid,
            departmentUuids: c.effectiveDepartmentUuids,
            includeUnassignedWhenDeptSelected: true,
          );
      expect(sees(both), isFalse);
      expect(sees(legacyBar), isFalse);
      expect(sees(none), isTrue);
    });
  });

  // Last: it pumps a widget (nothing here saves or logs).
  group('Customer Details', () {
    Future<void> pump(WidgetTester tester, TempCustomersClass c) async {
      tester.view.physicalSize = const Size(400, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider<ThemeProvider>(
          create: (_) => ThemeProvider(),
          child: MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 1200,
                child: CustomerDetailsSectionWidget(customer: c),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('shows the departments when departments are on',
        (tester) async {
      useShop(auditShop());
      await pump(
        tester,
        customer('w1', departmentUuids: [bar.uuid, kitchen.uuid]),
      );
      expect(find.text('DEPARTMENTS:'), findsOneWidget);
      expect(find.text('${bar.name}, ${kitchen.name}'), findsOneWidget);
    });

    testWidgets('"No Department" for a customer in none', (tester) async {
      useShop(auditShop());
      await pump(tester, customer('w2'));
      expect(find.text('No Department'), findsOneWidget);
    });

    testWidgets('hidden when departments are off', (tester) async {
      useShop(auditShop(manageDepartments: false));
      await pump(tester, customer('w3', departmentUuids: [bar.uuid]));
      expect(find.text('DEPARTMENTS:'), findsNothing);
      useShop(auditShop());
    });
  });
}
