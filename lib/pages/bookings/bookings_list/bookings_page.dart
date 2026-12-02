import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/bookings/bookings_list/platforms/bookings_desktop.dart';
import 'package:stockall/pages/bookings/bookings_list/platforms/bookings_mobile.dart';

// Room bookings (Manage Hotel on), opened from the Rooms page menu.
class BookingsPage extends StatelessWidget {
  const BookingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return const BookingsMobile();
        }
        return const BookingsDesktop();
      },
    );
  }
}
