import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/components/rooms_report_view.dart';
import 'package:stockall/services/report_access.dart';

class RoomsReportMainPage extends StatelessWidget {
  final String? initialCategoryKey;
  final String? initialStatusName;

  const RoomsReportMainPage({
    super.key,
    this.initialCategoryKey,
    this.initialStatusName,
  });

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.hotel)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        return RoomsReportView(
          isDesktop: constraints.maxWidth > mobileScreen,
          initialCategoryKey: initialCategoryKey,
          initialStatusName: initialStatusName,
        );
      },
    );
  }
}
