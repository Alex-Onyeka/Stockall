import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/hotel_report_/hotel_report/platforms/hotel_report_desktop.dart';
import 'package:stockall/pages/report/hotel_report_/hotel_report/platforms/hotel_report_mobile.dart';

class HotelReportPage extends StatelessWidget {
  const HotelReportPage({super.key});

  @override
  Widget build(BuildContext context) {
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
