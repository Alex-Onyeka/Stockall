import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/components/hotel_tab_shell.dart';
import 'package:stockall/pages/rooms/components/rooms_page_state.dart';

// As a Home tab: laid out like Items, Storage and Sales (side drawer,
// the page in a white card, right sidebar). See HotelTabShell.
class RoomsDesktop extends StatefulWidget {
  final bool isMainTab;
  final String? attendantUuid;
  final String? attendantName;

  const RoomsDesktop({
    super.key,
    this.isMainTab = false,
    this.attendantUuid,
    this.attendantName,
  });

  @override
  State<RoomsDesktop> createState() => _RoomsDesktopState();
}

class _RoomsDesktopState extends State<RoomsDesktop>
    with RoomsPageState<RoomsDesktop> {
  @override
  bool get isMainTab => widget.isMainTab;

  @override
  String? get attendantUuid => widget.attendantUuid;

  @override
  String? get attendantName => widget.attendantName;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return backScope(
      child: HotelTabShell(
        isMainTab: isMainTab,
        child: Scaffold(
          appBar: appBar(
            context: context,
            title: pageTitle,
            // A tab has no back arrow (the drawer is beside it), except
            // to leave select mode.
            turnOff:
                isMainTab &&
                !returnRoomsProvider(context: context).isSelectRooms,
            backAction: backAction,
            widget: appBarActions(theme),
          ),
          body: roomsBody(theme),
          floatingActionButton: addRoomButton(theme),
        ),
      ),
    );
  }
}
