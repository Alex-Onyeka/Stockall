import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/room_details/components/room_details_state.dart';

class RoomDetailsMobile extends StatefulWidget {
  final String roomUuid;

  const RoomDetailsMobile({super.key, required this.roomUuid});

  @override
  State<RoomDetailsMobile> createState() => _RoomDetailsMobileState();
}

class _RoomDetailsMobileState extends State<RoomDetailsMobile>
    with RoomDetailsState<RoomDetailsMobile> {
  @override
  String get roomUuid => widget.roomUuid;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Room Details',
        backAction: () => Navigator.of(context).pop(),
        widget: viewBookingsAction(theme),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
          child: detailsBody(theme),
        ),
      ),
    );
  }
}
