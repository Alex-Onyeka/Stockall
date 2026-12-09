import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/bookings_list/platforms/bookings_desktop.dart';
import 'package:stockall/pages/bookings/bookings_list/platforms/bookings_mobile.dart';

// Navigation index of the Room Bookings tab (Home, drawer).
const int bookingsNavIndex = 15;

// Room bookings (Manage Hotel on). A Home tab like Storage
// ([isMainTab]): opened from the drawer, the dashboard and the Rooms
// menu. Pushed with [roomUuid] (Room Details > View Bookings) it lists
// that room's bookings only; with [customerUuid] (Customer Details >
// Bookings > View All), that customer's.
class BookingsPage extends StatefulWidget {
  final bool isMainTab;
  final String? roomUuid;
  final String? customerUuid;
  // For the title, e.g. "Bookings · Ada Obi".
  final String? customerName;
  final String? attendantUuid;
  final String? attendantName;

  const BookingsPage({
    super.key,
    this.isMainTab = false,
    this.roomUuid,
    this.customerUuid,
    this.customerName,
    this.attendantUuid,
    this.attendantName,
  });

  @override
  State<BookingsPage> createState() => _BookingsPageState();
}

class _BookingsPageState extends State<BookingsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isMainTab) {
        returnNavProvider(context, listen: false).navigate(bookingsNavIndex);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final content = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return BookingsMobile(
            isMainTab: widget.isMainTab,
            roomUuid: widget.roomUuid,
            customerUuid: widget.customerUuid,
            customerName: widget.customerName,
            attendantUuid: widget.attendantUuid,
            attendantName: widget.attendantName,
          );
        }
        return BookingsDesktop(
          isMainTab: widget.isMainTab,
          roomUuid: widget.roomUuid,
          customerUuid: widget.customerUuid,
          customerName: widget.customerName,
          attendantUuid: widget.attendantUuid,
          attendantName: widget.attendantName,
        );
      },
    );
    if (!widget.isMainTab) return content;
    return SafeArea(
      child: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return;
            returnNavProvider(context, listen: false).navigate(0);
          },
          child: content,
        ),
      ),
    );
  }
}
