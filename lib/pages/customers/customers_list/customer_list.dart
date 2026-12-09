import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/customers/customers_list/platforms/customer_list_desktop.dart';
import 'package:stockall/pages/customers/customers_list/platforms/customer_list_mobile.dart';

class CustomerList extends StatefulWidget {
  final bool? isSales;
  final bool? isWaybill;
  // With isSales: hands the picked customer to the caller (e.g. a room
  // booking) instead of putting it on the current cart.
  final void Function(TempCustomersClass customer)? onSelected;
  const CustomerList({
    super.key,
    this.isSales,
    this.isWaybill,
    this.onSelected,
  });

  @override
  State<CustomerList> createState() => _CustomerListState();
}

class _CustomerListState extends State<CustomerList> {
  TextEditingController searchContoller =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnNavProvider(context, listen: false).navigate(3);
      getCustomerList(context);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = returnNavProviderSingle();
      if (nav.currentPage == 3) {
        nav.navigate(0);
      }
    });
    super.dispose();
  }

  Future<void> getCustomerList(BuildContext context) async {
    await RefreshFunctions(
      context,
    ).refreshCustomers(context);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap:
          () =>
              FocusManager.instance.primaryFocus?.unfocus(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < mobileScreen) {
            return CustomerListMobile(
              searchController: searchContoller,
              isSales: widget.isSales,
              isWaybill: widget.isWaybill,
              onSelected: widget.onSelected,
            );
          } else {
            return CustomerListDesktop(
              searchController: searchContoller,
              isSales: widget.isSales,
              isWaybill: widget.isWaybill,
              onSelected: widget.onSelected,
            );
          }
        },
      ),
    );
  }
}
