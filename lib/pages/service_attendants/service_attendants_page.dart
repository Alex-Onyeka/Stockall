import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/service_attendants/platforms/service_attendants_desktop.dart';
import 'package:stockall/pages/service_attendants/platforms/service_attendants_mobile.dart';

class ServiceAttendantsPage extends StatelessWidget {
  const ServiceAttendantsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return const ServiceAttendantsMobile();
        }
        return const ServiceAttendantsDesktop();
      },
    );
  }
}
