import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/bookings/bookings_list/components/booking_tile.dart';
import 'package:stockall/pages/products/compnents/product_filter_button.dart';
import 'package:stockall/providers/theme_provider.dart';

// State and body shared by bookings_mobile.dart and bookings_desktop.dart.
// Tabs, search, refresh and the department rule, like the Rooms page.
mixin BookingsPageState<T extends StatefulWidget> on State<T> {
  final TextEditingController searchController = TextEditingController();
  BookingListTab tab = BookingListTab.all;
  bool isBusy = false;

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> refreshBookings() async {
    await returnRoomsProvider().getRooms();
    await returnBookingRecordsProvider().getBookings();
  }

  void openBooking(String bookingUuid) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookingDetailsPage(bookingUuid: bookingUuid),
      ),
    );
  }

  Widget refreshButton() {
    return Padding(
      padding: const EdgeInsets.only(right: 10.0),
      child: IconButton(
        tooltip: 'Refresh',
        mouseCursor: SystemMouseCursors.click,
        onPressed: () async {
          setState(() => isBusy = true);
          await refreshBookings();
          if (mounted) setState(() => isBusy = false);
        },
        icon: const Icon(Icons.refresh_rounded),
      ),
    );
  }

  Widget bookingsBody(ThemeProvider theme) {
    final provider = returnBookingRecordsProvider(context: context);
    // The rooms' status timer rebuilds this when a booking starts or ends.
    returnRoomsProvider(context: context);
    final now = DateTime.now();
    // Department rule: same as rooms and items.
    final all = provider.bookings();
    final visible = filterBookings(
      bookings: all,
      tab: tab,
      search: searchController.text,
      now: now,
    );
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: GeneralTextfieldOnly(
                  hint: 'Search Customer or Room',
                  controller: searchController,
                  lines: 1,
                  theme: theme,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 5,
                      children: [
                        for (final t in BookingListTab.values)
                          ProductsFilterButton(
                            theme: theme,
                            title: t.label,
                            number: t.index,
                            currentSelected: tab.index,
                            length: visible.length,
                            action: () => setState(() => tab = t),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(child: _list(theme, all.isEmpty, visible, now)),
            ],
          ),
        ),
        Visibility(
          visible: isBusy,
          child: returnCompProvider(context).showLoader(message: 'Loading'),
        ),
      ],
    );
  }

  Widget _list(
    ThemeProvider theme,
    bool noBookings,
    List<BookingRecord> visible,
    DateTime now,
  ) {
    if (visible.isEmpty) {
      return RefreshIndicator(
        onRefresh: refreshBookings,
        color: theme.lightModeColor.prColor300,
        backgroundColor: Colors.white,
        child: ListView(
          children: [
            const SizedBox(height: 40),
            EmptyWidgetDisplayOnly(
              title: noBookings ? 'No Bookings Yet' : 'No Bookings Found',
              subText:
                  noBookings
                      ? 'Book a room from its Room Details page.'
                      : 'No booking matches this search or tab.',
              icon: Icons.event_note_rounded,
              theme: theme,
              height: 35,
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: refreshBookings,
      color: theme.lightModeColor.prColor300,
      backgroundColor: Colors.white,
      displacement: 10,
      child: ListView.builder(
        itemCount: visible.length,
        itemBuilder: (context, index) {
          final booking = visible[index];
          return BookingTile(
            booking: booking,
            theme: theme,
            now: now,
            onTap: () => openBooking(booking.uuid),
          );
        },
      ),
    );
  }
}
