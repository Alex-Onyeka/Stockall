import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_analysis/components/bookings_report_analysis_view.dart';
import 'package:stockall/services/report_access.dart';

class BookingsReportAnalysisPage extends StatelessWidget {
  const BookingsReportAnalysisPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.hotel)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        return BookingsReportAnalysisView(
          isDesktop: constraints.maxWidth > mobileScreen,
        );
      },
    );
  }
}
