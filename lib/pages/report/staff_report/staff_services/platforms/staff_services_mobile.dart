import 'package:flutter/material.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/staff_report/staff_services/class/staff_services_env.dart';
import 'package:stockall/pages/report/staff_report/staff_services/components/staff_services_view.dart';

class StaffServicesMobile extends StatelessWidget {
  final ReceiptsReportPeriod? initialPeriod;
  final StaffServicesEnv? env;

  const StaffServicesMobile({super.key, this.initialPeriod, this.env});

  @override
  Widget build(BuildContext context) {
    return StaffServicesView(
      isDesktop: false,
      initialPeriod: initialPeriod,
      env: env,
    );
  }
}
