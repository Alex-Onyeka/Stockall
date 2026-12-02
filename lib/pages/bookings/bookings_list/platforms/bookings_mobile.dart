import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/bookings_list/components/bookings_page_state.dart';

class BookingsMobile extends StatefulWidget {
  const BookingsMobile({super.key});

  @override
  State<BookingsMobile> createState() => _BookingsMobileState();
}

class _BookingsMobileState extends State<BookingsMobile>
    with BookingsPageState<BookingsMobile> {
  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Bookings',
        backAction: () => Navigator.of(context).pop(),
        widget: refreshButton(),
      ),
      body: bookingsBody(theme),
    );
  }
}
