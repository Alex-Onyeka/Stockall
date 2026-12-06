import 'package:flutter/material.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/major/top_banner.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/report_list_tile.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_analysis/bookings_report_analysis_page.dart';
import 'package:stockall/pages/report/hotel_report_/bookings_report_main/bookings_report_main_page.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_analysis/rooms_report_analysis_page.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/rooms_report_main_page.dart';

class HotelReportDesktop extends StatelessWidget {
  const HotelReportDesktop({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return DesktopCenterContainer(
      width: 800,
      mainWidget: Scaffold(
        body: Column(
          children: [
            TopBanner(
              turnOnBackNavButton: true,
              subTitle:
                  'View your rooms, bookings, occupancy and revenue analysis',
              title: 'Hotel Report',
              theme: theme,
              bottomSpace: 40,
              topSpace: 30,
              isMain: true,
              iconSvg: reportIconSvg,
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Text(
                            'Reports List:',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b1.fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ReportListTile(
                        isActive: true,
                        theme: theme,
                        action: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RoomsReportMainPage(),
                            ),
                          );
                        },
                        subText:
                            'Search, filter, group and sort a detailed table of your rooms',
                        title: 'Rooms Report',
                      ),
                      ReportListTile(
                        isActive: true,
                        theme: theme,
                        action: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RoomsReportAnalysisPage(),
                            ),
                          );
                        },
                        subText:
                            'Room availability, top performing rooms and category breakdown',
                        title: 'Rooms Report Analysis',
                      ),
                      ReportListTile(
                        isActive: true,
                        theme: theme,
                        action: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const BookingsReportMainPage(),
                            ),
                          );
                        },
                        subText:
                            'Search, filter, group and sort a detailed table of your room bookings',
                        title: 'Bookings Report',
                      ),
                      ReportListTile(
                        isActive: true,
                        theme: theme,
                        action: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const BookingsReportAnalysisPage(),
                            ),
                          );
                        },
                        subText:
                            'Booking revenue, status breakdown, collection rate and performance',
                        title: 'Bookings Report Analysis',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
