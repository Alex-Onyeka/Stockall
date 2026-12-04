import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/booking_chips.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';

// A booking in the Bookings list: room and customer, dates, amount with
// what is owed, and its state and payment chips. The amount, what is owed
// and the payment chip are the room plus its orders ([totals]).
class BookingTile extends StatelessWidget {
  final BookingRecord booking;
  final BookingMoney totals;
  final ThemeProvider theme;
  final DateTime now;
  final VoidCallback onTap;

  const BookingTile({
    super.key,
    required this.booking,
    required this.totals,
    required this.theme,
    required this.now,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final payment = totals.status;
    final owedText = bookingOwedText(booking, money, totals: totals);
    final room = returnRoomsProvider(
      context: context,
    ).roomByUuid(booking.roomUuid);
    final roomImages = room?.effectiveImageUrls ?? const <String>[];
    final detailsColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                '${booking.roomName}  |  ${bookingCustomerText(booking)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            BookingChip.state(bookingStateOf(booking, now), theme),
          ],
        ),
        Text(
          bookingDatesText(booking),
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            fontWeight: FontWeight.w600,
            color: theme.lightModeColor.secColor200,
          ),
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: money(totals.total),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                    TextSpan(
                      text: '   $owedText',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              ),
            ),
            if (!booking.isCancelled) BookingChip.payment(payment, theme),
          ],
        ),
      ],
    );
    // Same card as RoomTile: a white box with a soft shadow.
    return Padding(
      padding: const EdgeInsets.all(5.0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          color: Colors.white,
          boxShadow: const [
            BoxShadow(color: Color.fromARGB(24, 158, 158, 158), blurRadius: 5),
          ],
        ),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(5),
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(5),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child:
                  roomImages.isEmpty
                      ? detailsColumn
                      : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          ItemImageWidget(
                            itemUuid: room?.uuid,
                            imageUrl: roomImages.first,
                            allImageUrls: roomImages,
                            itemName: booking.roomName,
                            width: 44,
                            height: 48,
                            borderRadius: 5,
                            fallbackIcon: Icons.hotel_rounded,
                            iconSize: 18,
                          ),
                          Expanded(child: detailsColumn),
                        ],
                      ),
            ),
          ),
        ),
      ),
    );
  }
}
