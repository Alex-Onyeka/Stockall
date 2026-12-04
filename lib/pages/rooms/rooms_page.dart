import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/platforms/rooms_desktop.dart';
import 'package:stockall/pages/rooms/platforms/rooms_mobile.dart';

// Navigation index of the Rooms tab (Home, drawer).
const int roomsNavIndex = 14;

// Hotel rooms (Manage Hotel on). A Home tab like Storage
// ([isMainTab]): opened from the drawer and the dashboard.
class RoomsPage extends StatefulWidget {
  final bool isMainTab;
  final String? attendantUuid;
  final String? attendantName;

  const RoomsPage({
    super.key,
    this.isMainTab = false,
    this.attendantUuid,
    this.attendantName,
  });

  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isMainTab) {
        returnNavProvider(context, listen: false).navigate(roomsNavIndex);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return RoomsMobile(
            isMainTab: widget.isMainTab,
            attendantUuid: widget.attendantUuid,
            attendantName: widget.attendantName,
          );
        }
        return RoomsDesktop(
          isMainTab: widget.isMainTab,
          attendantUuid: widget.attendantUuid,
          attendantName: widget.attendantName,
        );
      },
    );
    if (!widget.isMainTab) return content;
    return SafeArea(
      child: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: content,
      ),
    );
  }
}
