import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/components/book_room_form_state.dart';

class BookRoomMobile extends StatefulWidget {
  final String? roomUuid;
  final BookingRecord? booking;

  const BookRoomMobile({super.key, this.roomUuid, this.booking});

  @override
  State<BookRoomMobile> createState() => _BookRoomMobileState();
}

class _BookRoomMobileState extends State<BookRoomMobile>
    with BookRoomFormState<BookRoomMobile> {
  @override
  String? get initialRoomUuid => widget.roomUuid;

  @override
  BookingRecord? get editingBooking => widget.booking;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) handleBack(theme);
      },
      child: GestureDetector(
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Scaffold(
          appBar: appBar(
            context: context,
            title: isEditing ? 'Edit Booking' : 'Book Room',
            backAction: () => handleBack(theme),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 30),
              child: bookingForm(theme),
            ),
          ),
        ),
      ),
    );
  }
}
