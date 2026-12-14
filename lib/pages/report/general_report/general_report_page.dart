import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/general_report/components/general_report_view.dart';
import 'package:stockall/pages/report/general_report/platforms/general_report_desktop.dart';
import 'package:stockall/pages/report/general_report/platforms/general_report_mobile.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/services/report_access.dart';

class GeneralReportPage extends StatelessWidget {
  final ReceiptsReportPeriod? initialPeriod;
  final List<BusinessSession>? closedSessions;

  /// Null in the app: [GeneralReportEnv.live] is used.
  final GeneralReportEnv? env;

  const GeneralReportPage({
    super.key,
    this.initialPeriod,
    this.closedSessions,
    this.env,
  });

  @override
  Widget build(BuildContext context) {
    if (env == null && !canOpenReport(context, ReportId.general)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < tabletScreen) {
          return GeneralReportMobile(
            initialPeriod: initialPeriod,
            closedSessions: closedSessions,
            env: env,
          );
        } else {
          return GeneralReportDesktop(
            initialPeriod: initialPeriod,
            closedSessions: closedSessions,
            env: env,
          );
        }
      },
    );
  }
}
