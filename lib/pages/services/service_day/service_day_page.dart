import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_day.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/service_day/platforms/service_day_desktop.dart';
import 'package:stockall/pages/services/service_day/platforms/service_day_mobile.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';

void openServiceDayPage(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const ServiceDayPage()),
  );
}

/// What both layouts show, and what they can do.
class ServiceDayView {
  final DateTime day;
  final DateTime now;
  final List<ServiceDayColumn> columns;

  /// The user only sees the bookings they made ("View All Services" off).
  final bool onlyOwn;
  final bool isRefreshing;
  final bool Function(ServiceRecord record) hasClash;
  final ValueChanged<DateTime> onDay;
  final VoidCallback onRefresh;
  final ValueChanged<ServiceRecord> onOpen;

  const ServiceDayView({
    required this.day,
    required this.now,
    required this.columns,
    required this.onlyOwn,
    required this.isRefreshing,
    required this.hasClash,
    required this.onDay,
    required this.onRefresh,
    required this.onOpen,
  });

  bool get isToday => day == serviceDayStart(now);
}

// Every attendant's bookings for one day.
class ServiceDayPage extends StatefulWidget {
  const ServiceDayPage({super.key});

  @override
  State<ServiceDayPage> createState() => _ServiceDayPageState();
}

class _ServiceDayPageState extends State<ServiceDayPage> {
  DateTime day = serviceDayStart(DateTime.now());
  bool isRefreshing = false;
  // Keeps the current time and the bookings' states right while it's open.
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!mounted || isRefreshing) return;
    setState(() => isRefreshing = true);
    try {
      await RefreshFunctions(context).getServicesData();
    } finally {
      if (mounted) setState(() => isRefreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final records = returnServiceRecordsProvider(context: context);
    final attendants = returnServiceAttendantsProvider(context: context);
    final now = DateTime.now();
    final view = ServiceDayView(
      day: day,
      now: now,
      columns: serviceDayColumns(
        day: day,
        attendants: attendants.attendants(),
        records: records.records(),
        now: now,
      ),
      onlyOwn:
          !authorization(authorized: Authorizations().viewAllServices),
      isRefreshing: isRefreshing,
      hasClash: (r) => records.clashesOf(r).isNotEmpty,
      onDay: (d) => setState(() => day = serviceDayStart(d)),
      onRefresh: _refresh,
      onOpen:
          (r) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ServiceRecordDetailsPage(recordUuid: r.uuid),
            ),
          ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return ServiceDayMobile(view: view);
        }
        return ServiceDayDesktop(view: view);
      },
    );
  }
}
