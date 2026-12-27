import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/local_database/department_func/departments_func.dart';
import 'package:stockall/main.dart';

/// The department names for [uuids], in order. A uuid with no name in
/// [namesByUuid] (e.g. a deleted department) is skipped. When none is
/// found, [fallbackName] (the customer's stored single department
/// name) is used if set.
List<String> departmentNamesFor(
  List<String> uuids,
  Map<String, String> namesByUuid, {
  String? fallbackName,
}) {
  final names = <String>[];
  for (final uuid in uuids) {
    final name = namesByUuid[uuid];
    if (name != null && name.trim().isNotEmpty) names.add(name);
  }
  if (names.isEmpty &&
      uuids.isNotEmpty &&
      fallbackName != null &&
      fallbackName.trim().isNotEmpty) {
    names.add(fallbackName);
  }
  return names;
}

/// "No Department", or the names joined with commas.
String departmentsLabel(List<String> names) =>
    names.isEmpty ? 'No Department' : names.join(', ');

/// Every department of the shop by uuid, including ones the user
/// can't switch to.
Map<String, String> shopDepartmentNames() => {
  for (final d in DepartmentsFunc().getDepartment()) d.uuid: d.name,
};

/// The customer's departments for display, e.g. "Bar, Kitchen".
String customerDepartmentsLabel(TempCustomersClass customer) =>
    departmentsLabel(
      departmentNamesFor(
        customer.effectiveDepartmentUuids,
        shopDepartmentNames(),
        fallbackName: customer.departmentName,
      ),
    );

/// Who can change a customer's departments: Manage Departments is on,
/// Manage Customers Under Department is on, and the user has View All
/// Departments (as for items).
bool canEditCustomerDepartments() =>
    returnShopProvider().userShop()?.customersByDepartment == true &&
    returnDepartmentProvider().canUserViewAllDepartments();
