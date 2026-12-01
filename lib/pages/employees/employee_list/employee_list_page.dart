import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/employees/employee_list/platforms/employee_list_desktop.dart';
import 'package:stockall/pages/employees/employee_list/platforms/employee_list_mobile.dart';
import 'package:stockall/pages/employees/employee_page/employee_page.dart';

class EmployeeListPage extends StatefulWidget {
  final String empId;
  const EmployeeListPage({super.key, required this.empId});

  @override
  State<EmployeeListPage> createState() =>
      _EmployeeListPageState();
}

class _EmployeeListPageState
    extends State<EmployeeListPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnNavProvider(context, listen: false).navigate(9);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = returnNavProviderSingle();
      if (nav.currentPage == 9) {
        nav.navigate(0);
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Without Employee Page, Staffs is the staff's own page only.
    if (!authorization(authorized: Authorizations().employeePage)) {
      return EmployeePage(employeeId: currentUser().userId ?? '');
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return EmployeeListMobile();
        } else {
          return EmployeeListDesktop();
        }
      },
    );
  }
}
