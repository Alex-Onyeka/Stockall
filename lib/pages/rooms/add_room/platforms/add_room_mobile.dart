import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/add_room/components/add_room_form_state.dart';

class AddRoomMobile extends StatefulWidget {
  final RoomClass? room;

  const AddRoomMobile({super.key, this.room});

  @override
  State<AddRoomMobile> createState() => _AddRoomMobileState();
}

class _AddRoomMobileState extends State<AddRoomMobile>
    with AddRoomFormState<AddRoomMobile> {
  @override
  RoomClass? get editingRoom => widget.room;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        appBar: appBar(
          context: context,
          title: isEditing ? 'Edit Room' : 'Add Room',
          backAction: () => Navigator.of(context).pop(),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 15, 20, 30),
            child: roomForm(theme),
          ),
        ),
      ),
    );
  }
}
