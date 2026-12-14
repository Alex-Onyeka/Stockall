import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/production_report/platforms/production_report_desktop.dart';
import 'package:stockall/pages/report/production_report/platforms/production_report_mobile.dart';
import 'package:stockall/services/report_access.dart';

class ProductionReportPage extends StatelessWidget {
  const ProductionReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.production)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return const ProductionReportMobile();
        } else {
          return const ProductionReportDesktop();
        }
      },
    );
  }
}
