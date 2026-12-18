import 'package:flutter/material.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/major/top_banner.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/components/report_list_tile.dart';
import 'package:stockall/pages/report/services_report_/service_analysis_report_page.dart';
import 'package:stockall/pages/report/services_report_/service_table_report_page.dart';
import 'package:stockall/services/report_access.dart';

/// Services Report hub page (mirrors HotelReportPage).
class ServicesReportPage extends StatelessWidget {
  const ServicesReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.services)) {
      return const ReportAccessDenied();
    }
    final theme = returnTheme(context);
    final isDesktop = MediaQuery.of(context).size.width > mobileScreen;

    final inner = Scaffold(
      body: Column(
        children: [
          TopBanner(
            turnOnBackNavButton: true,
            subTitle:
                'View your service records, revenue, top services and performance analysis',
            title: 'Services Report',
            theme: theme,
            bottomSpace: isDesktop ? 40 : 25,
            topSpace: isDesktop ? 30 : 20,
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
                            builder: (_) => const ServiceTableReportPage(),
                          ),
                        );
                      },
                      subText:
                          'Search, filter, sort and export a detailed table of your service records',
                      title: 'Service Table Report',
                    ),
                    ReportListTile(
                      isActive: true,
                      theme: theme,
                      action: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ServiceAnalysisReportPage(),
                          ),
                        );
                      },
                      subText:
                          'Service revenue, top services, category breakdown, collection rate and performance',
                      title: 'Service Analysis Report',
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (isDesktop) {
      return DesktopCenterContainer(width: 800, mainWidget: inner);
    }
    return inner;
  }
}
