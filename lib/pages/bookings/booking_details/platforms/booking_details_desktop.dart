import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_details_state.dart';

// The details in a centred card, like Room Details on desktop.
class BookingDetailsDesktop extends StatefulWidget {
  final String bookingUuid;

  const BookingDetailsDesktop({super.key, required this.bookingUuid});

  @override
  State<BookingDetailsDesktop> createState() => _BookingDetailsDesktopState();
}

class _BookingDetailsDesktopState extends State<BookingDetailsDesktop>
    with BookingDetailsState<BookingDetailsDesktop> {
  @override
  String get bookingUuid => widget.bookingUuid;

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
              title: 'Booking Details',
              backAction: () => Navigator.of(context).pop(),
              widget: Padding(
                padding: const EdgeInsets.only(right: 10.0),
                child: IconButton(
                  tooltip: 'Check Payments',
                  mouseCursor: SystemMouseCursors.click,
                  onPressed: checkPayments,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ),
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
