import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/components/rooms_page_state.dart';

class RoomsMobile extends StatefulWidget {
  final bool isMainTab;
  final String? attendantUuid;
  final String? attendantName;

  const RoomsMobile({
    super.key,
    this.isMainTab = false,
    this.attendantUuid,
    this.attendantName,
  });

  @override
  State<RoomsMobile> createState() => _RoomsMobileState();
}

class _RoomsMobileState extends State<RoomsMobile>
    with RoomsPageState<RoomsMobile> {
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
      child: Scaffold(
        appBar: appBar(
          context: context,
          title: pageTitle,
          backAction: backAction,
          widget: appBarActions(theme),
        ),
        body: roomsBody(theme),
        floatingActionButton: addRoomButton(theme),
      ),
    );
  }
}
