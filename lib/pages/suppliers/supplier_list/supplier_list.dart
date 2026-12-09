import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_suppliers/suppliers_class.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/suppliers/supplier_list/platforms/supplier_list_desktop.dart';
import 'package:stockall/pages/suppliers/supplier_list/platforms/supplier_list_mobile.dart';

class SupplierList extends StatefulWidget {
  final bool? isPurchase;
  final Function(SuppliersClass supplier)? onSelectSupplier;
  const SupplierList({
    super.key,
    this.isPurchase,
    this.onSelectSupplier,
  });

  @override
  State<SupplierList> createState() => _SupplierListState();
}

class _SupplierListState extends State<SupplierList> {
  TextEditingController searchContoller =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnNavProvider(context, listen: false).navigate(4);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = returnNavProviderSingle();
      if (nav.currentPage == 4) {
        nav.navigate(0);
      }
    });
    super.dispose();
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
            return SupplierListMobile(
              searchController: searchContoller,
              isPurchase: widget.isPurchase,
              onSelectSupplier: widget.onSelectSupplier,
            );
          } else {
            return SupplierListDesktop(
              searchController: searchContoller,
              isPurchase: widget.isPurchase,
              onSelectSupplier: widget.onSelectSupplier,
            );
          }
        },
      ),
    );
  }
}
