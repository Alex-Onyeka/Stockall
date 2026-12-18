import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/report/events_log/platforms/events_log_desktop.dart';
import 'package:stockall/pages/report/events_log/platforms/events_log_mobile.dart';
import 'package:stockall/services/report_access.dart';

class EventsLog extends StatefulWidget {
  const EventsLog({super.key});

  @override
  State<EventsLog> createState() => _EventsLogState();
}

class _EventsLogState extends State<EventsLog> {
  @override
  Widget build(BuildContext context) {
    if (!canOpenReport(context, ReportId.eventsLog)) {
      return const ReportAccessDenied();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return EventsLogMobile();
        } else {
          return EventsLogDesktop();
        }
      },
    );
  }
}
