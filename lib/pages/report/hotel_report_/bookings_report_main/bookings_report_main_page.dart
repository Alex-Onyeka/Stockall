import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/components/bookings_report_view.dart';

class BookingsReportMainPage extends StatelessWidget {
  final String? initialRoomUuid;
  final String? initialStatusName;

  const BookingsReportMainPage({
    super.key,
    this.initialRoomUuid,
    this.initialStatusName,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return BookingsReportView(
          isDesktop: constraints.maxWidth > mobileScreen,
          initialRoomUuid: initialRoomUuid,
          initialStatusName: initialStatusName,
        );
      },
    );
  }
}
