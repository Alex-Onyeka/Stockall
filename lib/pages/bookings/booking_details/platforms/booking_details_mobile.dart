import 'package:flutter/material.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_details_state.dart';

class BookingDetailsMobile extends StatefulWidget {
  final String bookingUuid;

  const BookingDetailsMobile({super.key, required this.bookingUuid});

  @override
  State<BookingDetailsMobile> createState() => _BookingDetailsMobileState();
}

class _BookingDetailsMobileState extends State<BookingDetailsMobile>
    with BookingDetailsState<BookingDetailsMobile> {
  @override
  String get bookingUuid => widget.bookingUuid;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Booking Details',
        backAction: () => Navigator.of(context).pop(),
        widget: Padding(
          padding: const EdgeInsets.only(right: 6.0),
          child: appBarActions(theme),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: checkPayments,
          color: theme.lightModeColor.prColor300,
          backgroundColor: Colors.white,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
            child: detailsBody(theme),
          ),
        ),
      ),
    );
  }
}
