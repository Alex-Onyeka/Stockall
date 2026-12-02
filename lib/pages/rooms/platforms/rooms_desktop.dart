import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/components/rooms_page_state.dart';

// Laid out like All Items on desktop when opened from the navigation:
// a left gap where the side drawer sits, and the page in a white card.
class RoomsDesktop extends StatefulWidget {
  const RoomsDesktop({super.key});

  @override
  State<RoomsDesktop> createState() => _RoomsDesktopState();
}

class _RoomsDesktopState extends State<RoomsDesktop>
    with RoomsPageState<RoomsDesktop> {
  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final width = screenWidth(context);
    return backScope(
      child: Scaffold(
        body: Row(
          spacing: 15,
          children: [
            Container(
              width:
                  width < tabletScreenSmall
                      ? 50
                      : width < tabletScreen + 100
                      ? 100
                      : 230,
            ),
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 15),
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
                  appBar: appBar(
                    context: context,
                    title: 'Rooms',
                    backAction: backAction,
                    widget: appBarActions(theme),
                  ),
                  body: roomsBody(theme),
                  floatingActionButton: addRoomButton(theme),
                ),
              ),
            ),
            const SizedBox(width: 0),
          ],
        ),
      ),
    );
  }
}
