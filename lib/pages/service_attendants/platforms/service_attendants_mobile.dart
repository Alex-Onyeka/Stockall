import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/service_attendants/components/service_attendants_list.dart';
import 'package:stockall/pages/services/service_day/service_day_page.dart';

class ServiceAttendantsMobile extends StatefulWidget {
  const ServiceAttendantsMobile({super.key});

  @override
  State<ServiceAttendantsMobile> createState() =>
      _ServiceAttendantsMobileState();
}

class _ServiceAttendantsMobileState extends State<ServiceAttendantsMobile> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refreshServiceAttendants();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final attendants =
        returnServiceAttendantsProvider(context: context).attendants();

    return Scaffold(
      floatingActionButton:
          canCreateServiceAttendants()
              ? FloatingActionButtonMain(
                theme: theme,
                action: () => addServiceAttendant(context),
                color: theme.lightModeColor.prColor300,
                text: 'Add Attendant',
              )
              : null,
      appBar: AppBar(
        toolbarHeight: 60,
        leading: IconButton(
          tooltip: 'Back',
          mouseCursor: SystemMouseCursors.click,
          onPressed: () => Navigator.of(context).pop(),
          icon: const Padding(
            padding: EdgeInsets.only(left: 10.0, right: 5),
            child: Icon(Icons.arrow_back_ios_new_rounded),
          ),
        ),
        centerTitle: true,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Service Attendants',
              style: TextStyle(
                fontSize: theme.mobileTexts.h4.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              '${attendants.length} Attendant${attendants.length == 1 ? '' : 's'}',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Day View',
            mouseCursor: SystemMouseCursors.click,
            onPressed: () => openServiceDayPage(context),
            icon: const Icon(Icons.calendar_view_day_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            mouseCursor: SystemMouseCursors.click,
            onPressed: refreshServiceAttendants,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ServiceAttendantsList(attendants: attendants),
    );
  }
}
