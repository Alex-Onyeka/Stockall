import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/order_report/platforms/order_report_desktop.dart';
import 'package:stockall/pages/report/order_report/platforms/order_report_mobile.dart';
import 'package:stockall/services/report_access.dart';

class OrderReportPage extends StatelessWidget {
  const OrderReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.orders)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return const OrderReportMobile();
        } else {
          return const OrderReportDesktop();
        }
      },
    );
  }
}
