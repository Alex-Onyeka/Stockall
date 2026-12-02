import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/add_room/components/add_room_form_state.dart';

// The form in a centred card, so it stays readable on wide screens.
class AddRoomDesktop extends StatefulWidget {
  final RoomClass? room;

  const AddRoomDesktop({super.key, this.room});

  @override
  State<AddRoomDesktop> createState() => _AddRoomDesktopState();
}

class _AddRoomDesktopState extends State<AddRoomDesktop>
    with AddRoomFormState<AddRoomDesktop> {
  @override
  RoomClass? get editingRoom => widget.room;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: Scaffold(
        backgroundColor: Colors.grey.shade100,
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 700),
            margin: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromARGB(39, 4, 1, 41),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Scaffold(
              backgroundColor: Colors.white,
              appBar: appBar(
                context: context,
                title: isEditing ? 'Edit Room' : 'Add Room',
                backAction: () => Navigator.of(context).pop(),
              ),
              body: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(25, 15, 25, 30),
                child: roomForm(theme),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
