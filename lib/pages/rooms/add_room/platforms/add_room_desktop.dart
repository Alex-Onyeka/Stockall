import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/add_room/components/add_room_form_state.dart';
import 'package:stockall/providers/theme_provider.dart';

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
    return PopScope(
      // Add Multiple: back asks first when rooms were entered.
      canPop: !addMultiple,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) handleBack(theme);
      },
      child: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: addMultiple ? _multiple(theme) : _single(theme),
      ),
    );
  }

  // Add Multiple: full screen, one centred column of cards.
  Widget _multiple(ThemeProvider theme) {
    const maxWidth = 900.0;
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: appBar(
        context: context,
        title: pageTitle,
        backAction: () => handleBack(theme),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 25),
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: maxWidth),
                child: addMultipleSwitch(theme),
              ),
            ),
          ),
          Expanded(
            child: multiRoomList(
              theme,
              padding: const EdgeInsets.fromLTRB(25, 10, 25, 30),
              maxWidth: maxWidth,
            ),
          ),
        ],
      ),
    );
  }

  Widget _single(ThemeProvider theme) {
    return Scaffold(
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
                title: pageTitle,
                backAction: () => handleBack(theme),
              ),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!isEditing)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 25),
                      child: addMultipleSwitch(theme),
                    ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(25, 15, 25, 30),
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
