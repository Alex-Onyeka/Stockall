import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/invoice_report/invoice_summary/platforms/invoice_summary_desktop.dart';
import 'package:stockall/pages/report/invoice_report/invoice_summary/platforms/invoice_summary_mobile.dart';
import 'package:stockall/services/report_access.dart';

class InvoiceSummaryPage extends StatelessWidget {
  const InvoiceSummaryPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.invoices)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < tabletScreen) {
          return const InvoiceSummaryMobile();
        } else {
          return const InvoiceSummaryDesktop();
        }
      },
    );
  }
}
