import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/pages/employees/customize_role/components/grouped_permissions_list.dart';
import 'package:stockall/providers/theme_provider.dart';

// The Customize Staff Role page's permission list: Services permissions
// in their own group, only when Services is on.
void main() {
  const catalogue = [
    'Update Items',
    'Add Items',
    'Make Sale',
    'Add Services', // already on the server's Owner list
    'Delete Items',
  ];

  test('The Services permissions have the expected names', () {
    expect(servicesPermissions(), [
      'Add Services',
      'Update Services',
      'Delete Services',
      'Update Service Status',
      'Create Service Record',
      'Update Service Record',
      'Delete Service Record',
      'Refund Service Record',
      'View All Services',
      'View Service Attendants',
      'Create Service Attendants',
      'Update Service Attendants',
      'Delete Service Attendants',
    ]);
  });

  test('With Services on they are grouped apart, in a fixed order', () {
    final groups = groupRolePermissions(
      catalogue: catalogue,
      query: '',
      servicesOn: true,
    );
    expect(groups.general, [
      'Add Items',
      'Delete Items',
      'Make Sale',
      'Update Items',
    ]);
    expect(groups.services, servicesPermissions());
  });

  test('With Services off they are not listed anywhere', () {
    final groups = groupRolePermissions(
      catalogue: catalogue,
      query: '',
      servicesOn: false,
    );
    expect(groups.services, isEmpty);
    expect(groups.general, isNot(contains('Add Services')));
    expect(groups.general.length, 4);
  });

  test('Search filters both groups, ignoring case', () {
    final groups = groupRolePermissions(
      catalogue: catalogue,
      query: 'upDATE',
      servicesOn: true,
    );
    expect(groups.general, ['Update Items']);
    expect(groups.services, [
      'Update Services',
      'Update Service Status',
      'Update Service Record',
      'Update Service Attendants',
    ]);

    final none = groupRolePermissions(
      catalogue: catalogue,
      query: 'sale',
      servicesOn: true,
    );
    expect(none.general, ['Make Sale']);
    expect(none.services, isEmpty);
  });

  test('After the migration (Owner list has all four) each shows once, '
      'only under Services, and none when Services is off', () {
    const migratedOwner = [
      'Update Service Status',
      'Add Items',
      'Delete Services',
      'Make Sale',
      'Update Services',
      'Update Items',
      'Add Services',
      'Delete Items',
    ];

    final on = groupRolePermissions(
      catalogue: migratedOwner,
      query: '',
      servicesOn: true,
    );
    expect(on.general, [
      'Add Items',
      'Delete Items',
      'Make Sale',
      'Update Items',
    ]);
    expect(on.services, servicesPermissions());
    final listed = [...on.general, ...on.services];
    for (final p in servicesPermissions()) {
      expect(listed.where((x) => x == p).length, 1, reason: p);
      expect(on.general, isNot(contains(p)));
    }

    final off = groupRolePermissions(
      catalogue: migratedOwner,
      query: '',
      servicesOn: false,
    );
    expect(off.services, isEmpty);
    expect(off.general, on.general);
    for (final p in servicesPermissions()) {
      expect(off.general, isNot(contains(p)));
    }

    // Search: a match on a Services permission still lands only in Services.
    final searched = groupRolePermissions(
      catalogue: migratedOwner,
      query: 'services',
      servicesOn: true,
    );
    expect(searched.general, isEmpty);
    expect(searched.services, [
      'Add Services',
      'Update Services',
      'Delete Services',
      'View All Services',
    ]);
    final searchedOff = groupRolePermissions(
      catalogue: migratedOwner,
      query: 'services',
      servicesOn: false,
    );
    expect(searchedOff.general, isEmpty);
    expect(searchedOff.services, isEmpty);
  });

  test('An empty server list still offers the Services group', () {
    final groups = groupRolePermissions(
      catalogue: const [],
      query: '',
      servicesOn: true,
    );
    expect(groups.general, isEmpty);
    expect(groups.services, servicesPermissions());
  });

  // The page passes general + services to GroupedPermissionsList.
  List<String> listed({required bool servicesOn}) {
    final groups = groupRolePermissions(
      catalogue: catalogue,
      query: '',
      servicesOn: servicesOn,
    );
    return [...groups.general, ...groups.services];
  }

  Future<void> pumpList(WidgetTester tester, List<String> permissions) {
    return tester.pumpWidget(
      ChangeNotifierProvider<ThemeProvider>(
        create: (_) => ThemeProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: GroupedPermissionsList(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                permissions: permissions,
                selectedPermissions: const [],
                onToggle: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('With Services on, the grouped list shows them all in a '
      'Services group and nothing else in it', (tester) async {
    await pumpList(tester, listed(servicesOn: true));

    expect(find.text('SERVICES'), findsOneWidget);
    // The group's card: the nearest Column around its heading.
    final servicesGroup =
        find
            .ancestor(
              of: find.text('SERVICES'),
              matching: find.byType(Column),
            )
            .first;
    for (final p in servicesPermissions()) {
      expect(find.text(p), findsOneWidget, reason: p);
      expect(
        find.descendant(of: servicesGroup, matching: find.text(p)),
        findsOneWidget,
        reason: p,
      );
    }
    for (final p in ['Add Items', 'Delete Items', 'Make Sale', 'Update Items']) {
      expect(find.text(p), findsOneWidget, reason: p);
      expect(
        find.descendant(of: servicesGroup, matching: find.text(p)),
        findsNothing,
        reason: p,
      );
    }
  });

  testWidgets('With Services off, the grouped list has no Services group '
      'and no Services permission', (tester) async {
    await pumpList(tester, listed(servicesOn: false));

    expect(find.text('SERVICES'), findsNothing);
    for (final p in servicesPermissions()) {
      expect(find.text(p), findsNothing, reason: p);
    }
    expect(find.text('Make Sale'), findsOneWidget);
  });
}
