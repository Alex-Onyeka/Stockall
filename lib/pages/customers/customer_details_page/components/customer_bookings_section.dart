import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/bookings/components/booking_chips.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';

// The customer's room bookings on Customer Details (Manage Hotel on),
// built like the Orders and Invoices sections: a card with a header and
// "View All" (the Bookings list for this customer), then up to five
// bookings, Active first (customerBookings). A row opens Booking Details.
class CustomerBookingsSection extends StatelessWidget {
  final TempCustomersClass customer;

  const CustomerBookingsSection({super.key, required this.customer});

  static const int shown = 5;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final now = DateTime.now();
    final uuid = customer.uuid;
    final provider = returnBookingRecordsProvider(context: context);
    // Amounts include the bookings' orders (sales, invoices, orders).
    returnReceiptProvider(context);
    returnInvoicesProvider(context: context);
    returnOrdersProvider(context: context);
    final customersByDept =
        returnShopProvider(context: context).userShop()?.customersByDepartment ==
        true;
    final bookings =
        uuid == null
            ? const <BookingRecord>[]
            : customerBookings(
              customersByDept ? provider.bookings() : provider.bookingsMain,
              uuid,
              now,
            ).take(shown).toList();
    final ordersIndex = bookings.isEmpty ? null : provider.bookingOrdersIndex();

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(color: Color.fromARGB(26, 0, 0, 0), blurRadius: 10),
        ],
        color: Colors.white,
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  spacing: 5,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.grey.shade100,
                      ),
                      child: const Icon(size: 16, Icons.event_note_rounded),
                    ),
                    Flexible(
                      child: Text(
                        'All Bookings'.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder:
                            (_) => BookingsPage(
                              customerUuid: uuid ?? '',
                              customerName: customer.name,
                            ),
                      ),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    child: Row(
                      spacing: 5,
                      children: [
                        Text(
                          'View All',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                          ),
                        ),
                        const Icon(size: 14, Icons.arrow_forward_ios_rounded),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Divider(color: Colors.grey.shade300, height: 25),
          if (bookings.isEmpty)
            Center(
              child: EmptyWidgetDisplayOnly(
                title: 'No Bookings Yet',
                subText: 'This customer has no room bookings.',
                theme: theme,
                height: 15,
                icon: Icons.event_note_rounded,
              ),
            )
          else
            Column(
              spacing: 5,
              children: [
                for (final booking in bookings)
                  CustomerBookingRow(
                    booking: booking,
                    totals: provider.bookingMoneyFor(
                      booking,
                      index: ordersIndex,
                    ),
                    theme: theme,
                    now: now,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

// One booking: room and state chip, dates, amount and what is owed (the
// room plus its orders, [totals]).
class CustomerBookingRow extends StatelessWidget {
  final BookingRecord booking;
  final BookingMoney totals;
  final ThemeProvider theme;
  final DateTime now;

  const CustomerBookingRow({
    super.key,
    required this.booking,
    required this.totals,
    required this.theme,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final owed = bookingOwedText(booking, money, totals: totals);
    final owes = totals.owes;
    final paid =
        !booking.isCancelled && totals.status == BookingPaymentStatus.paid;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => BookingDetailsPage(bookingUuid: booking.uuid),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        Flexible(
                          child: Text(
                            booking.roomName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        BookingChip.state(bookingStateOf(booking, now), theme),
                      ],
                    ),
                    Text(
                      bookingDatesText(booking),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b5.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: 4,
                  children: [
                    Text(
                      formatMoneyBig(amount: totals.total, context: context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      owed,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b5.fontSize,
                        fontWeight: FontWeight.w600,
                        color:
                            owes
                                ? Colors.red.shade700
                                : paid
                                ? Colors.green.shade700
                                : Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(size: 12, Icons.arrow_forward_ios_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
