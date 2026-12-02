import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/bookings/booking_details/platforms/booking_details_desktop.dart';
import 'package:stockall/pages/bookings/booking_details/platforms/booking_details_mobile.dart';

// One booking: dates, price, payments and refunds, and Add Payment,
// Edit, Check out and Cancel. Opened from the Bookings list.
class BookingDetailsPage extends StatelessWidget {
  final String bookingUuid;

  const BookingDetailsPage({super.key, required this.bookingUuid});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return BookingDetailsMobile(bookingUuid: bookingUuid);
        }
        return BookingDetailsDesktop(bookingUuid: bookingUuid);
      },
    );
  }
}
