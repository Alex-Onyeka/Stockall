import 'package:flutter/material.dart';
import 'package:stockall/pages/report/business_sessions_report/components/session_reports_view.dart';

export 'package:stockall/pages/report/business_sessions_report/components/session_detail_page.dart'
    show SessionDetailReportPage;

class SessionReportsPage extends StatelessWidget {
  const SessionReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SessionReportsView();
  }
}
