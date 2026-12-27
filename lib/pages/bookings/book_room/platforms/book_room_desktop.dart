import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/components/book_room_form_state.dart';

// The form in a centred card, like Add Room on desktop.
class BookRoomDesktop extends StatefulWidget {
  final String? roomUuid;
  final BookingRecord? booking;
  final BookingRecord? rebookFrom;

  const BookRoomDesktop({
    super.key,
    this.roomUuid,
    this.booking,
    this.rebookFrom,
  });

  @override
  State<BookRoomDesktop> createState() => _BookRoomDesktopState();
}

class _BookRoomDesktopState extends State<BookRoomDesktop>
    with BookRoomFormState<BookRoomDesktop> {
  @override
  String? get initialRoomUuid => widget.roomUuid;

  @override
  BookingRecord? get editingBooking => widget.booking;

  @override
  BookingRecord? get rebookFromBooking => widget.rebookFrom;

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
        backgroundColor: Colors.grey.shade100,
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 700),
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
                title: isEditing ? 'Edit Booking' : 'Book Room',
                backAction: () => handleBack(theme),
              ),
              body: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(25, 10, 25, 20),
                      child: bookingForm(theme),
                    ),
                  ),
                  bookingBottomButton(theme, horizontalPadding: 25),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    );
  }
}
