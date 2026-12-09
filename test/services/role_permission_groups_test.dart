import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/pages/employees/customize_role/components/role_permission_groups.dart';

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

  test('The four Services permissions have the expected names', () {
    expect(servicesPermissions(), [
      'Add Services',
      'Update Services',
      'Delete Services',
      'Update Service Status',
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
    expect(groups.services, ['Update Services', 'Update Service Status']);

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
    expect(groups.services.length, 4);
  });
}
