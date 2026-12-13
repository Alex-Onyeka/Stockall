import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_env.dart';
import 'package:stockall/pages/report/staff_report/staff_services/platforms/staff_services_desktop.dart';
import 'package:stockall/pages/report/staff_report/staff_services/platforms/staff_services_mobile.dart';

/// What each staff member did, per service. Reached only from the
/// Staff Report ("Services by Staff"), on its period.
class StaffServicesPage extends StatelessWidget {
  final ReceiptsReportPeriod? initialPeriod;

  /// Null in the app: [StaffServicesEnv.live] is used.
  final StaffServicesEnv? env;

  const StaffServicesPage({super.key, this.initialPeriod, this.env});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < tabletScreen) {
          return StaffServicesMobile(initialPeriod: initialPeriod, env: env);
        } else {
          return StaffServicesDesktop(initialPeriod: initialPeriod, env: env);
        }
      },
    );
  }
}
