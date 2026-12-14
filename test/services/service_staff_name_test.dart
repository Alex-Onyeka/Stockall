import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/pages/services/components/service_line_info.dart';
import 'package:stockall/pages/services/components/service_staff_picker.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Staff with no last name: the picker used to save "Ada null". New
// names are built from the parts that exist, and names already saved
// that way are shown and printed without the " null".

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  TempUserClass user(String id, String name, String? lastName) =>
      TempUserClass(
        userId: id,
        password: '',
        name: name,
        lastName: lastName,
        email: '',
        role: 'Staff',
        departmentUuids: const [],
        access: const [],
      );

  TempCartItem line({String? savedName, bool booked = true}) =>
      serviceCartLine(
          service: consultation(),
          quantity: 1,
          scheduledStart: booked ? DateTime(2026, 12, 14, 10) : null,
        )
        ..assignedStaffType = ServiceStaffType.realUser.value
        ..assignedStaffId = 'user-ada'
        ..assignedStaffName = savedName;

  test('a full name is built from the parts that exist', () {
    expect(serviceStaffFullName('Ada', 'Obi'), 'Ada Obi');
    expect(serviceStaffFullName('Ada', null), 'Ada');
    expect(serviceStaffFullName('Ada', ''), 'Ada');
    expect(serviceStaffFullName(' Ada ', '  '), 'Ada');
    expect(serviceStaffFullName(null, 'Obi'), 'Obi');
    expect(serviceStaffFullName(null, null), '');
  });

  test('a saved name loses a " null" at its end, and nothing else', () {
    expect(cleanServiceStaffName('Ada null'), 'Ada');
    expect(cleanServiceStaffName('Ada null '), 'Ada');
    expect(cleanServiceStaffName('Ada Obi'), 'Ada Obi');
    expect(cleanServiceStaffName('Ada Nullman'), 'Ada Nullman');
    expect(cleanServiceStaffName('Adanull'), 'Adanull');
    expect(cleanServiceStaffName('null'), isNull);
    expect(cleanServiceStaffName('  '), isNull);
    expect(cleanServiceStaffName(null), isNull);
  });

  testWidgets('the picker offers and saves the name without "null"', (
    tester,
  ) async {
    UserProvider().usersMain
      ..clear()
      ..addAll([
        user('user-ada', 'Ada', null),
        user('user-bisi', 'Bisi', ''),
        user('user-chi', 'Chi', 'Eze'),
      ]);
    addTearDown(UserProvider().usersMain.clear);
    expect(serviceStaffChoices().users.map((s) => s.staffName), [
      'Ada',
      'Bisi',
      'Chi Eze',
    ]);

    late BuildContext context;
    await pumpSales(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    ({ServiceStaffAssignment? staff})? picked;
    showServiceStaffPicker(
      context: context,
      current: null,
    ).then((value) => picked = value);
    await settle(tester);
    expect(find.textContaining('null'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('serviceStaff-user-ada')));
    await settle(tester);

    final saved = line()..assignedStaff = picked!.staff;
    expect(saved.assignedStaffName, 'Ada');
    expect(saved.serviceDetailsToJson()['assigned_staff_name'], 'Ada');
  });

  testWidgets('a line already saved as "Ada null" shows and prints Ada', (
    tester,
  ) async {
    final saved = line(savedName: 'Ada null');
    expect(serviceLineDetailsText(saved), endsWith(' · Ada'));
    expect(serviceLineNotes(saved).last, 'Staff: Ada');
    expect(serviceNotes(staffName: 'Ada null'), ['Staff: Ada']);
    // Read for an edit or the picker, it is saved clean from then on.
    expect(saved.assignedStaff!.staffName, 'Ada');
    saved.assignedStaff = ServiceStaffAssignment.realUser(
      userId: 'user-ada',
      staffName: 'Ada null',
    );
    expect(saved.assignedStaffName, 'Ada');

    // Nothing left of the name: the same words as with no name saved.
    expect(serviceLineDetailsText(line(savedName: 'null')), endsWith('Staff'));
    expect(serviceLineNotes(line(savedName: 'null', booked: false)), isEmpty);

    await pumpSales(
      tester,
      Scaffold(
        body: Column(
          children: [
            for (final staffOnly in [true, false])
              ServiceLineInfo(
                theme: ThemeProvider(),
                line: line(savedName: 'Ada null'),
                staffOnly: staffOnly,
              ),
          ],
        ),
      ),
    );
    expect(find.textContaining('Ada'), findsNWidgets(2));
    expect(find.textContaining('null'), findsNothing);
  });
}
