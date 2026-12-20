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

/// Polished hospitality card representing a booking in the Bookings list.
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

  Color _accentColor(BookingState state) {
    switch (state) {
      case BookingState.active:
        return Colors.green.shade600;
      case BookingState.reserved:
        return Colors.indigo.shade400;
      case BookingState.upcoming:
        return Colors.blue.shade500;
      case BookingState.ended:
        return Colors.orange.shade500;
      case BookingState.awaitingCheckIn:
        return Colors.amber.shade700;
      case BookingState.checkedOut:
      case BookingState.noShow:
      case BookingState.notCheckedIn:
        return Colors.grey.shade400;
      case BookingState.cancelled:
        return Colors.red.shade400;
    }
  }

  @override
  Widget build(BuildContext context) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final state = bookingStateOf(booking, now);
    final payment = totals.status;
    final owedText = bookingOwedText(booking, money, totals: totals);
    final room = returnRoomsProvider(
      context: context,
    ).roomByUuid(booking.roomUuid);
    final roomImages = room?.effectiveImageUrls ?? const <String>[];
    final primary = theme.lightModeColor.prColor300;
    final accentColor = _accentColor(state);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.white,
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Row(
                        children: [
                          if (roomImages.isNotEmpty)
                            ItemImageWidget(
                              itemUuid: room?.uuid,
                              imageUrl: roomImages.first,
                              allImageUrls: roomImages,
                              itemName: booking.roomName,
                              width: 56,
                              height: 56,
                              borderRadius: 10,
                              fallbackIcon: Icons.hotel_rounded,
                              iconSize: 22,
                            )
                          else
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    accentColor.withValues(alpha: 0.14),
                                    accentColor.withValues(alpha: 0.05),
                                  ],
                                ),
                                border: Border.all(
                                  color: accentColor.withValues(alpha: 0.2),
                                ),
                              ),
                              child: Icon(
                                Icons.king_bed_rounded,
                                size: 24,
                                color: accentColor,
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            booking.roomName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b2
                                                      .fontSize,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.person_outline_rounded,
                                                size: 13,
                                                color: Colors.grey.shade600,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  bookingCustomerText(booking),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme
                                                            .mobileTexts
                                                            .b4
                                                            .fontSize,
                                                    fontWeight: FontWeight.w600,
                                                    color: Colors.grey.shade700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    BookingChip.state(state, theme),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Colors.grey.shade400,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.calendar_today_outlined,
                                      size: 12,
                                      color: theme.lightModeColor.secColor200,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        bookingDatesText(booking),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b4.fontSize,
                                          fontWeight: FontWeight.w500,
                                          color:
                                              theme.lightModeColor.secColor200,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (checkInTimeOf(booking) != null) ...[
                                  const SizedBox(height: 3),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.login_rounded,
                                        size: 12,
                                        color: Colors.grey.shade600,
                                      ),
                                      const SizedBox(width: 5),
                                      Expanded(
                                        child: Text(
                                          bookingCheckInText(booking)!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize:
                                                theme.mobileTexts.b4.fontSize,
                                            color: Colors.grey.shade700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Divider(
                                  height: 1,
                                  thickness: 0.7,
                                  color: Colors.grey.shade200,
                                ),
                                const SizedBox(height: 7),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text.rich(
                                        TextSpan(
                                          children: [
                                            TextSpan(
                                              text: money(totals.total),
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b3
                                                        .fontSize,
                                                fontWeight: FontWeight.bold,
                                                color: primary,
                                              ),
                                            ),
                                            TextSpan(
                                              text: '  •  $owedText',
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b4
                                                        .fontSize,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                          ],
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (!booking.isCancelled) ...[
                                      const SizedBox(width: 8),
                                      BookingChip.payment(payment, theme),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
