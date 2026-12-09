import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';

void main() {
  group('TempUserClass staff PIN auth serialization', () {
    late Directory tempDir;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('stockall_staff_pin_test_');
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(TempUserClassAdapter().typeId)) {
        Hive.registerAdapter(TempUserClassAdapter());
      }
    });

    tearDownAll(() async {
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('fromJson and toJson handle nullable email/password and staff fields', () {
      final user = TempUserClass.fromJson({
        'user_id': 'u-staff-1',
        'name': 'Alex',
        'last_name': 'Cashier',
        'username': 'alex_store1',
        'email': null,
        'password': null,
        'pin': '4821',
        'role': 'Cashier',
        'is_staff_account': true,
        'is_active': true,
        'access': ['Make Sales'],
        'department_uuids': <String>[],
      });

      expect(user.email, isNull);
      expect(user.password, isNull);
      expect(user.username, 'alex_store1');
      expect(user.pin, '4821');
      expect(user.isStaffAccount, isTrue);
      expect(user.isActive, isTrue);
      expect(user.displayContactOrUsername, '@alex_store1');

      final json = user.toJson();
      expect(json['email'], isNull);
      expect(json['password'], isNull);
      expect(json['username'], 'alex_store1');
      expect(json['pin'], '4821');
      expect(json['is_staff_account'], isTrue);
      expect(json['is_active'], isTrue);
    });

    test('Hive TempUserClassAdapter round-trips nullable email/password and staff flags', () async {
      final box = await Hive.openBox<TempUserClass>('test_users_box');
      final staff = TempUserClass(
        userId: 'u-staff-2',
        name: 'Sam',
        username: 'sam_pos',
        email: null,
        password: null,
        pin: '1234',
        role: 'Manager',
        departmentUuids: const [],
        access: const ['Manage Inventory'],
        isStaffAccount: true,
        isActive: false,
      );

      await box.put('u-staff-2', staff);
      final readBack = box.get('u-staff-2');

      expect(readBack, isNotNull);
      expect(readBack!.email, isNull);
      expect(readBack.password, isNull);
      expect(readBack.username, 'sam_pos');
      expect(readBack.pin, '1234');
      expect(readBack.isStaffAccount, isTrue);
      expect(readBack.isActive, isFalse);

      await box.close();
    });
  });
}
