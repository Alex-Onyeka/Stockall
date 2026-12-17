import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/local_database/department_func/departments_func.dart';
import 'package:stockall/main.dart';

/// The department to save on an item. Every way of adding one (single
/// form, "Add Multiple", bulk upload) uses this, so they all follow
/// the same rule: the selected department, or none when no department
/// is selected.
class ItemDepartment {
  final List<DepartmentClass> _departments;

  const ItemDepartment._(this._departments);

  /// No department.
  static const none = ItemDepartment._([]);

  /// The selected department. None when departments are off, when "All
  /// departments" is selected, or for staff in no department.
  factory ItemDepartment.current() {
    final department = returnDepartmentProvider().currentDepartment();
    return department == null ? none : ItemDepartment._([department]);
  }

  /// For a new item, what its form's department picker holds. Deleted
  /// departments are dropped; if that leaves none, the selected
  /// department is used. A picker left empty stays empty.
  factory ItemDepartment.picked(List<String> uuids) {
    if (uuids.isEmpty ||
        returnShopProvider().userShop()?.manageDepartments != true) {
      return none;
    }
    final found = _find(uuids);
    return found.isEmpty ? ItemDepartment.current() : ItemDepartment._(found);
  }

  /// [ItemDepartment.picked] for a picker that holds one department.
  factory ItemDepartment.pickedOne(String? uuid) =>
      ItemDepartment.picked([if (uuid != null) uuid]);

  /// For an item being edited: its own department, or none if that was
  /// deleted. Never moves the item to the selected department.
  factory ItemDepartment.existing(String? uuid) =>
      uuid == null ? none : ItemDepartment._(_find([uuid]));

  static List<DepartmentClass> _find(List<String> uuids) {
    final found = <DepartmentClass>[];
    for (final uuid in uuids) {
      // The provider holds only the departments this user can see, so
      // look at all of the shop's before treating one as deleted.
      final department =
          returnDepartmentProvider().departments
              .where((d) => d.uuid == uuid)
              .firstOrNull ??
          DepartmentsFunc()
              .getDepartment()
              .where((d) => d.uuid == uuid)
              .firstOrNull;
      if (department != null) found.add(department);
    }
    return found;
  }

  String? get uuid => _departments.firstOrNull?.uuid;
  String? get name => _departments.firstOrNull?.name;

  /// For models that keep a list. Empty means no department.
  List<String> get uuids => [for (final d in _departments) d.uuid];
}
