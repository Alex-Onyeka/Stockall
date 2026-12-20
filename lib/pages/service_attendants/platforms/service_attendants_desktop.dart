import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/service_attendants/components/service_attendants_list.dart';
import 'package:stockall/pages/services/service_day/service_day_page.dart';

class ServiceAttendantsDesktop extends StatefulWidget {
  const ServiceAttendantsDesktop({super.key});

  @override
  State<ServiceAttendantsDesktop> createState() =>
      _ServiceAttendantsDesktopState();
}

class _ServiceAttendantsDesktopState extends State<ServiceAttendantsDesktop> {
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

    return DesktopCenterContainer(
      mainWidget: Scaffold(
        backgroundColor: Colors.white,
        floatingActionButton:
            canCreateServiceAttendants()
                ? FloatingActionButtonMain(
                  theme: theme,
                  action: () => addServiceAttendant(context),
                  color: theme.lightModeColor.prColor300,
                  text: 'Add Attendant',
                )
                : null,
        body: Column(
          children: [
            const SizedBox(height: 5),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Back',
                  mouseCursor: SystemMouseCursors.click,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    color: Colors.grey,
                    size: 20,
                    Icons.arrow_back_ios_new_rounded,
                  ),
                ),
                Column(
                  spacing: 6,
                  children: [
                    Text(
                      'Service Attendants',
                      style: TextStyle(
                        color: theme.lightModeColor.shadesColorBlack,
                        fontSize: theme.mobileTexts.h3.fontSize,
                        fontWeight: theme.mobileTexts.h3.fontWeightBold,
                      ),
                    ),
                    Text(
                      '${attendants.length} Attendant${attendants.length == 1 ? '' : 's'}',
                      style: theme.mobileTexts.b1.textStyleNormal,
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Day View',
                      mouseCursor: SystemMouseCursors.click,
                      onPressed: () => openServiceDayPage(context),
                      icon: const Icon(
                        color: Colors.grey,
                        size: 20,
                        Icons.calendar_view_day_outlined,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      mouseCursor: SystemMouseCursors.click,
                      onPressed: refreshServiceAttendants,
                      icon: const Icon(
                        color: Colors.grey,
                        size: 20,
                        Icons.refresh,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 15),
            Expanded(child: ServiceAttendantsList(attendants: attendants)),
          ],
        ),
      ),
    );
  }
}
