import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/dashboard/components/button_tab.dart';
import 'package:stockall/pages/dashboard/components/main_info_tab.dart';
import 'package:stockall/pages/rooms/rooms_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// With Manage Hotel on, the dashboard shows Rooms instead of Expenses
// and Room Bookings instead of Invoices: the desktop info cards and the
// Quick Actions (mobile and desktop).

// Both are Home tabs, like Items and Storage.
void _openRooms(BuildContext context) {
  returnNavProvider(
    context,
    listen: false,
  ).navigate(roomsNavIndex);
}

void _openBookings(BuildContext context) {
  returnNavProvider(
    context,
    listen: false,
  ).navigate(bookingsNavIndex);
}

// Info card: the number of rooms (as on the Rooms page).
class RoomsInfoTab extends StatelessWidget {
  final ThemeProvider theme;

  const RoomsInfoTab({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    final count =
        returnRoomsProvider(
          context: context,
        ).rooms().length;
    return MainInfoTab(
      theme: theme,
      icon: '',
      iconWidget: Icon(
        Icons.hotel_rounded,
        size: 15,
        color: theme.lightModeColor.prColor250,
      ),
      number: '$count',
      title: 'All Rooms',
      action: () => _openRooms(context),
    );
  }
}

// Info card: active bookings only.
class RoomBookingsInfoTab extends StatelessWidget {
  final ThemeProvider theme;

  const RoomBookingsInfoTab({
    super.key,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final count =
        returnBookingRecordsProvider(context: context)
            .bookings()
            .where((b) => bookingInTab(b, BookingListTab.active, now))
            .length;
    return MainInfoTab(
      theme: theme,
      icon: '',
      iconWidget: Icon(
        Icons.event_note_rounded,
        size: 15,
        color: theme.lightModeColor.prColor250,
      ),
      number: '$count',
      title: 'Room Bookings',
      action: () => _openBookings(context),
    );
  }
}

// Quick Action. Like every ButtonTab it is Expanded, so it must sit
// directly in a Row.
class RoomsQuickAction extends StatelessWidget {
  final ThemeProvider theme;

  const RoomsQuickAction({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return ButtonTab(
      theme: theme,
      iconWidget: Icon(
        Icons.hotel_rounded,
        size: 22,
        color: theme.lightModeColor.prColor250,
      ),
      title: 'Rooms',
      action: () => _openRooms(context),
    );
  }
}

class RoomBookingsQuickAction extends StatelessWidget {
  final ThemeProvider theme;

  const RoomBookingsQuickAction({
    super.key,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return ButtonTab(
      theme: theme,
      iconWidget: Icon(
        Icons.event_note_rounded,
        size: 22,
        color: theme.lightModeColor.secColor200,
      ),
      title: 'Room Bookings',
      action: () => _openBookings(context),
    );
  }
}
