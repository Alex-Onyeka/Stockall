import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/rooms/room_details/platforms/room_details_desktop.dart';
import 'package:stockall/pages/rooms/room_details/platforms/room_details_mobile.dart';

// One room: status, availability, unavailable periods, prices, details,
// calendar, Edit and Delete. Opened by tapping a room tile.
class RoomDetailsPage extends StatelessWidget {
  final String roomUuid;

  const RoomDetailsPage({super.key, required this.roomUuid});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return RoomDetailsMobile(roomUuid: roomUuid);
        }
        return RoomDetailsDesktop(roomUuid: roomUuid);
      },
    );
  }
}
