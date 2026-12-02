import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/room_details/components/room_details_state.dart';

// The details in a centred card, like Add Room on desktop.
class RoomDetailsDesktop extends StatefulWidget {
  final String roomUuid;

  const RoomDetailsDesktop({super.key, required this.roomUuid});

  @override
  State<RoomDetailsDesktop> createState() => _RoomDetailsDesktopState();
}

class _RoomDetailsDesktopState extends State<RoomDetailsDesktop>
    with RoomDetailsState<RoomDetailsDesktop> {
  @override
  String get roomUuid => widget.roomUuid;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 760),
          margin: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            boxShadow: const [
              BoxShadow(color: Color.fromARGB(39, 4, 1, 41), blurRadius: 10),
            ],
          ),
          child: Scaffold(
            backgroundColor: Colors.white,
            appBar: appBar(
              context: context,
              title: 'Room Details',
              backAction: () => Navigator.of(context).pop(),
              widget: viewBookingsAction(theme),
            ),
            body: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(25, 10, 25, 30),
              child: detailsBody(theme),
            ),
          ),
        ),
      ),
    );
  }
}
