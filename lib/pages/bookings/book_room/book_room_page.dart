import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/bookings/book_room/platforms/book_room_desktop.dart';
import 'package:stockall/pages/bookings/book_room/platforms/book_room_mobile.dart';

// Book a room ([roomUuid]), or edit [booking] (room, dates, type, rate,
// discount, custom amount). Pops true when saved.
class BookRoomPage extends StatelessWidget {
  final String? roomUuid;
  final BookingRecord? booking;

  const BookRoomPage({super.key, this.roomUuid, this.booking})
    : assert(roomUuid != null || booking != null);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= mobileScreen) {
          return BookRoomMobile(roomUuid: roomUuid, booking: booking);
        }
        return BookRoomDesktop(roomUuid: roomUuid, booking: booking);
      },
    );
  }
}
