import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/rooms/platforms/rooms_desktop.dart';
import 'package:stockall/pages/rooms/platforms/rooms_mobile.dart';

// Hotel rooms (Manage Hotel on). Its own page, like All Items.
class RoomsPage extends StatelessWidget {
  const RoomsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return const RoomsMobile();
        }
        return const RoomsDesktop();
      },
    );
  }
}
