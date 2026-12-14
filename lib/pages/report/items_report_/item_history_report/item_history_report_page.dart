import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/items_report_/item_history_report/platforms/item_history_report_desktop.dart';
import 'package:stockall/pages/report/items_report_/item_history_report/platforms/item_history_report_mobile.dart';
import 'package:stockall/services/report_access.dart';

class ItemHistoryReportPage extends StatelessWidget {
  const ItemHistoryReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.items)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < tabletScreen) {
          return const ItemHistoryReportMobile();
        } else {
          return const ItemHistoryReportDesktop();
        }
      },
    );
  }
}
