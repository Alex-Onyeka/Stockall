import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/customers/add_customer/platforms/add_customer_desktop.dart';
import 'package:stockall/pages/customers/add_customer/platforms/add_customer_mobile.dart';
import 'package:stockall/pages/products/add_product_one/add_product.dart';

class AddCustomer extends StatefulWidget {
  final TempCustomersClass? customer;
  const AddCustomer({super.key, this.customer});

  @override
  State<AddCustomer> createState() => _AddCustomerState();
}

class _AddCustomerState extends State<AddCustomer> {
  TextEditingController nameController =
      TextEditingController();
  TextEditingController phoneController =
      TextEditingController();
  TextEditingController emailController =
      TextEditingController();
  TextEditingController idNumberController =
      TextEditingController();
  TextEditingController addressController =
      TextEditingController();

  @override
  void dispose() {
    super.dispose();
    addressController.dispose();
    emailController.dispose();
    idNumberController.dispose();
    nameController.dispose();
    phoneController.dispose();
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
                nameController.text.isNotEmpty ||
                emailController.text.isNotEmpty ||
                idNumberController.text.isNotEmpty ||
                phoneController.text.isNotEmpty ||
                addressController.text.isNotEmpty,
          );
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < mobileScreen) {
              return AddCustomerMobile(
                emailController: emailController,
                idNumberController: idNumberController,
                nameController: nameController,
                phoneController: phoneController,
                addressController: addressController,
                customer: widget.customer,
              );
            } else {
              return AddCustomerDesktop(
                emailController: emailController,
                idNumberController: idNumberController,
                nameController: nameController,
                phoneController: phoneController,
                addressController: addressController,
                customer: widget.customer,
              );
            }
          },
        ),
      ),
    );
  }
}
