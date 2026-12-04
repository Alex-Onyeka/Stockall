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
    return PopScope(
      // Add Multiple: back asks first when rooms were entered.
      canPop: !addMultiple,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) handleBack(theme);
      },
      child: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Scaffold(
          appBar: appBar(
            context: context,
            title: pageTitle,
            backAction: () => handleBack(theme),
          ),
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!isEditing)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: addMultipleSwitch(theme),
                  ),
                Expanded(
                  child:
                      addMultiple
                          ? multiRoomList(
                            theme,
                            padding: const EdgeInsets.fromLTRB(
                              20,
                              10,
                              20,
                              30,
                            ),
                          )
                          : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 15, 20, 30),
                            child: roomForm(theme),
                          ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
