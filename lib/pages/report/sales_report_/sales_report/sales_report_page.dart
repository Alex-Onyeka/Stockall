import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/sales_report_/sales_report/platforms/sales_report_desktop.dart';
import 'package:stockall/pages/report/sales_report_/sales_report/platforms/sales_report_mobile.dart';
import 'package:stockall/services/report_access.dart';

class SalesReportPage extends StatelessWidget {
  const SalesReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.sales)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return const SalesReportMobile();
        } else {
          return const SalesReportDesktop();
        }
      },
    );
  }
}
