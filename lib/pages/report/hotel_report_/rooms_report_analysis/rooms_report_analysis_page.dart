import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_analysis/components/rooms_report_analysis_view.dart';
import 'package:stockall/services/report_access.dart';

class RoomsReportAnalysisPage extends StatelessWidget {
  const RoomsReportAnalysisPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.hotel)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        return RoomsReportAnalysisView(
          isDesktop: constraints.maxWidth > mobileScreen,
        );
      },
    );
  }
}
