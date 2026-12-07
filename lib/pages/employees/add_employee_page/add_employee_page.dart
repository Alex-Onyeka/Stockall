import 'package:flutter/material.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/employees/add_employee_page/platforms/add_employee_desktop.dart';
import 'package:stockall/pages/employees/add_employee_page/platforms/add_employee_mobile.dart';
import 'package:stockall/pages/products/add_product_one/add_product.dart';

class AddEmployeePage extends StatefulWidget {
  final TempUserClass? employee;
  const AddEmployeePage({super.key, this.employee});

  @override
  State<AddEmployeePage> createState() =>
      _AddEmployeePageState();
}

class _AddEmployeePageState extends State<AddEmployeePage> {
  TextEditingController idC = TextEditingController();
  TextEditingController nameC = TextEditingController();
  TextEditingController usernameC = TextEditingController();
  TextEditingController pinC = TextEditingController();
  TextEditingController phoneC = TextEditingController();
  bool createWithPin = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      returnPermissionProvider().getPermissions();
    });
  }

  @override
  void dispose() {
    super.dispose();
    idC.dispose();
    nameC.dispose();
    usernameC.dispose();
    pinC.dispose();
    phoneC.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap:
          () =>
              FocusManager.instance.primaryFocus?.unfocus(),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          checkPop(
            context: context,
            didPop: didPop,
            conditionX:
                idC.text.isNotEmpty ||
                nameC.text.isNotEmpty ||
                usernameC.text.isNotEmpty ||
                pinC.text.isNotEmpty,
          );
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < mobileScreen) {
              return AddEmployeeMobile(
                idC: idC,
                nameC: nameC,
                usernameC: usernameC,
                pinC: pinC,
                phoneC: phoneC,
                createWithPin: createWithPin,
                onModeChanged: (v) => setState(() => createWithPin = v),
                employee: widget.employee,
              );
            } else {
              return AddEmployeeDesktop(
                idC: idC,
                nameC: nameC,
                usernameC: usernameC,
                pinC: pinC,
                phoneC: phoneC,
                createWithPin: createWithPin,
                onModeChanged: (v) => setState(() => createWithPin = v),
                employee: widget.employee,
              );
            }
          },
        ),
      ),
    );
  }
}
