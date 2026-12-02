import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/rooms/add_room/platforms/add_room_desktop.dart';
import 'package:stockall/pages/rooms/add_room/platforms/add_room_mobile.dart';

// Add a room, or edit [room]. Pops true when saved.
class AddRoomPage extends StatelessWidget {
  final RoomClass? room;

  const AddRoomPage({super.key, this.room});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return AddRoomMobile(room: room);
        }
        return AddRoomDesktop(room: room);
      },
    );
  }
}
