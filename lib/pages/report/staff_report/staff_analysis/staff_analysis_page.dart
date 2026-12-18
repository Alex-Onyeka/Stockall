import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_analysis/platforms/staff_analysis_desktop.dart';
import 'package:stockall/pages/report/staff_report/staff_analysis/platforms/staff_analysis_mobile.dart';
import 'package:stockall/pages/report/staff_report/staff_report_table/components/staff_report_table_view.dart';
import 'package:stockall/services/report_access.dart';

class StaffAnalysisPage extends StatelessWidget {
  /// `TempUserClass.userId`, the staff id every record carries.
  final String staffKey;
  final ReceiptsReportPeriod? initialPeriod;

  /// Null in the app: [StaffReportEnv.live] is used.
  final StaffReportEnv? env;

  const StaffAnalysisPage({
    super.key,
    required this.staffKey,
    this.initialPeriod,
    this.env,
  });

  @override
  Widget build(BuildContext context) {
    if (env == null && !canOpenReport(context, ReportId.staff)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < tabletScreen) {
          return StaffAnalysisMobile(
            staffKey: staffKey,
            initialPeriod: initialPeriod,
            env: env,
          );
        } else {
          return StaffAnalysisDesktop(
            staffKey: staffKey,
            initialPeriod: initialPeriod,
            env: env,
          );
        }
      },
    );
  }
}
