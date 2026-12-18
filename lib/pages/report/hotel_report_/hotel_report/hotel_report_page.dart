import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/hotel_report_/hotel_report/platforms/hotel_report_desktop.dart';
import 'package:stockall/pages/report/hotel_report_/hotel_report/platforms/hotel_report_mobile.dart';
import 'package:stockall/services/report_access.dart';

class HotelReportPage extends StatelessWidget {
  const HotelReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.hotel)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return const HotelReportMobile();
        }
        return const HotelReportDesktop();
      },
    );
  }
}
