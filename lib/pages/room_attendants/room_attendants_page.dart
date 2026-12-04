import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/room_attendants/platforms/room_attendants_desktop.dart';
import 'package:stockall/pages/room_attendants/platforms/room_attendants_mobile.dart';

class RoomAttendantsPage extends StatelessWidget {
  const RoomAttendantsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < mobileScreen) {
          return const RoomAttendantsMobile();
        }
        return const RoomAttendantsDesktop();
      },
    );
  }
}
