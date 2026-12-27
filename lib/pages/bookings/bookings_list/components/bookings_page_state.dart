import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/book_room_page.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/bookings/bookings_list/components/booking_tile.dart';
import 'package:stockall/pages/products/compnents/product_filter_button.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// State and body shared by bookings_mobile.dart and bookings_desktop.dart.
// Tabs, search, refresh and the department rule, like the Rooms page.
mixin BookingsPageState<T extends StatefulWidget> on State<T> {
  // True when the page is the Room Bookings Home tab: back goes to the
  // dashboard instead of popping.
  bool get isMainTab;

  // Set when opened from a room's details: only that room's bookings.
  String? get roomUuid;

  // Set when opened from a customer's details: only their bookings.
  String? get customerUuid;
  String? get customerName;

  String? get attendantUuid => null;
  String? get attendantName => null;

  final TextEditingController searchController = TextEditingController();
  BookingListTab tab = BookingListTab.all;
  bool isBusy = false;
  // The date selector, as on the Sales page. Null = today.
  BookingDays? pickedDays;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refreshBookings();
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // "Bookings", "Bookings · Room 101" for one room, or "Bookings · Ada
  // Obi" for one customer.
  String get pageTitle {
    final uuid = roomUuid;
    if (uuid != null) {
      final room = returnRoomsProvider().roomByUuid(uuid);
      if (room != null) return 'Bookings · ${room.name}';
    }
    final name = customerName?.trim();
    if (customerUuid != null && name != null && name.isNotEmpty) {
      return 'Bookings · $name';
    }
    final attName = attendantName?.trim();
    if (attendantUuid != null && attName != null && attName.isNotEmpty) {
      return 'Bookings · $attName';
    }
    return 'Bookings';
  }

  void backAction() {
    if (isMainTab) {
      returnNavProvider(context, listen: false).navigate(0);
      return;
    }
    Navigator.of(context).maybePop();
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

  Widget createBookingButton(ThemeProvider theme) {
    return Visibility(
      visible: authorization(authorized: Authorizations().createBookings),
      child: FloatingActionButtonMain(
        theme: theme,
        action: () => _pickRoomForBooking(theme),
        color: theme.lightModeColor.secColor100,
        text: 'Create Booking',
      ),
    );
  }

  Future<void> _pickRoomForBooking(ThemeProvider theme) async {
    final roomSearchController = TextEditingController();
    final pickedRoom = await showDialog<RoomClass>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final query = roomSearchController.text.trim().toLowerCase();
            final roomsProv = returnRoomsProvider(context: context);
            final catProv = returnRoomCategoriesProvider(context: context);
            final deptProv = returnDepartmentProvider();

            String categoriesOf(RoomClass r) {
              final names =
                  (r.categories ?? const [])
                      .map((u) => catProv.categoryByUuid(u)?.name)
                      .whereType<String>()
                      .toList();
              return names.isEmpty ? 'Uncategorized' : names.join(' · ');
            }

            String departmentsOf(RoomClass r) {
              final uuids = r.departmentUuids ?? const [];
              if (uuids.isEmpty) return 'All Departments';
              final names =
                  uuids
                      .map(
                        (u) =>
                            deptProv.departments
                                .where((d) => d.uuid == u)
                                .firstOrNull
                                ?.name,
                      )
                      .whereType<String>()
                      .toList();
              return names.isEmpty ? 'All Departments' : names.join(' · ');
            }

            final rooms =
                roomsProv.rooms().where((r) {
                  if (query.isEmpty) return true;
                  return r.name.toLowerCase().contains(query) ||
                      categoriesOf(r).toLowerCase().contains(query) ||
                      departmentsOf(r).toLowerCase().contains(query);
                }).toList();

            return DialogTemplate(
              theme: theme,
              title: 'Select a Room',
              message: 'Choose a room to start creating a booking',
              showBottomActionButtons: false,
              topRightWidget: IconButton(
                tooltip: 'Close',
                mouseCursor: SystemMouseCursors.click,
                onPressed: () => Navigator.of(dialogContext).pop(),
                icon: const Icon(Icons.clear, size: 20),
              ),
              action: () {},
              widget: Padding(
                padding: const EdgeInsets.only(top: 12.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GeneralTextfieldOnly(
                      hint: 'Search room, category, or department',
                      controller: roomSearchController,
                      lines: 1,
                      theme: theme,
                      onChanged: (_) => setDialogState(() {}),
                    ),
                    const SizedBox(height: 10),
                    if (rooms.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 25),
                        child: Text(
                          query.isEmpty
                              ? 'No rooms available.'
                              : 'No rooms match "$query".',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        width: 500,
                        height: 360,
                        child: ListView.separated(
                          itemCount: rooms.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (_, i) {
                            final r = rooms[i];
                            final statusInfo = roomsProv.statusOf(r);
                            final price = mainRoomPrice(r);
                            final extraPrices =
                                r.getPrices().length > 1
                                    ? ' (+${r.getPrices().length - 1})'
                                    : '';
                            final hasDiscount = (r.discount ?? 0) > 0;
                            final (statusLabel, accentColor) = switch (statusInfo.status) {
                              RoomStatus.booked => (
                                'Booked',
                                Colors.green.shade600,
                              ),
                              RoomStatus.available => (
                                'Available',
                                theme.lightModeColor.prColor300,
                              ),
                              RoomStatus.unavailable => (
                                'Unavailable',
                                Colors.grey.shade500,
                              ),
                            };
                            final unitSuffix =
                                price == null
                                    ? ''
                                    : switch (price.unit) {
                                      RoomPriceUnit.hourly => ' / hr',
                                      RoomPriceUnit.daily => ' / day',
                                      RoomPriceUnit.weekly => ' / wk',
                                      RoomPriceUnit.monthly => ' / mo',
                                      _ =>
                                        price.name?.isNotEmpty == true
                                            ? ' (${price.name})'
                                            : '',
                                    };
                            final priceText =
                                price != null
                                    ? '${formatMoneyMid(amount: price.priceValue, context: context)}$unitSuffix$extraPrices'
                                    : 'No rate set';

                            return Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              child: InkWell(
                                mouseCursor: SystemMouseCursors.click,
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => Navigator.of(dialogContext).pop(r),
                                child: Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: IntrinsicHeight(
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Container(
                                          width: 4,
                                          decoration: BoxDecoration(
                                            color: accentColor,
                                            borderRadius:
                                                const BorderRadius.only(
                                                  topLeft: Radius.circular(10),
                                                  bottomLeft: Radius.circular(
                                                    10,
                                                  ),
                                                ),
                                          ),
                                        ),
                                        Expanded(
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              10,
                                              9,
                                              10,
                                              9,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              spacing: 4,
                                              children: [
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        r.name,
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow
                                                                .ellipsis,
                                                        style: TextStyle(
                                                          fontSize:
                                                              theme
                                                                  .mobileTexts
                                                                  .b2
                                                                  .fontSize,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 7,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: accentColor
                                                            .withValues(
                                                              alpha: 0.12,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              12,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        statusLabel,
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: accentColor,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons
                                                          .label_outline_rounded,
                                                      size: 12,
                                                      color:
                                                          Colors.grey.shade600,
                                                    ),
                                                    const SizedBox(width: 4),
                                                    Expanded(
                                                      child: Text(
                                                        categoriesOf(r),
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow
                                                                .ellipsis,
                                                        style: TextStyle(
                                                          fontSize:
                                                              theme
                                                                  .mobileTexts
                                                                  .b4
                                                                  .fontSize,
                                                          color:
                                                              Colors
                                                                  .grey
                                                                  .shade700,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Icon(
                                                      Icons
                                                          .apartment_rounded,
                                                      size: 12,
                                                      color:
                                                          Colors.grey.shade600,
                                                    ),
                                                    const SizedBox(width: 3),
                                                    Flexible(
                                                      child: Text(
                                                        departmentsOf(r),
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow
                                                                .ellipsis,
                                                        style: TextStyle(
                                                          fontSize:
                                                              theme
                                                                  .mobileTexts
                                                                  .b4
                                                                  .fontSize,
                                                          color:
                                                              Colors
                                                                  .grey
                                                                  .shade700,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 2),
                                                Row(
                                                  children: [
                                                    Text(
                                                      priceText,
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme
                                                                .mobileTexts
                                                                .b3
                                                                .fontSize,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            theme
                                                                .lightModeColor
                                                                .prColor300,
                                                      ),
                                                    ),
                                                    if (hasDiscount) ...[
                                                      const SizedBox(width: 8),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 6,
                                                              vertical: 1.5,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              Colors
                                                                  .orange
                                                                  .shade50,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                8,
                                                              ),
                                                          border: Border.all(
                                                            color:
                                                                Colors
                                                                    .orange
                                                                    .shade200,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          '${formatLargeNumberDouble(r.discount!)}% off',
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                            color:
                                                                Colors
                                                                    .orange
                                                                    .shade800,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                    const Spacer(),
                                                    Icon(
                                                      Icons
                                                          .arrow_forward_ios_rounded,
                                                      size: 13,
                                                      color:
                                                          Colors.grey.shade400,
                                                    ),
                                                  ],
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
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    roomSearchController.dispose();
    if (pickedRoom == null || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoomDetailsPage(roomUuid: pickedRoom.uuid),
      ),
    );
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookRoomPage(roomUuid: pickedRoom.uuid),
      ),
    );
  }

  // Set Date opens the Sales page's picker (a day or a range); Clear Date
  // goes back to today.
  void dateAction(ThemeProvider theme) {
    if (pickedDays != null) {
      setState(() => pickedDays = null);
      return;
    }
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date == null || !mounted) return;
        setState(() => pickedDays = BookingDays.single(date));
      },
      rangeDate: (first, last) {
        if (first == null || !mounted) return;
        setState(
          () => pickedDays = BookingDays.range(first, last ?? DateTime.now()),
        );
      },
    );
  }

  String _daysText(BookingDays days, DateTime now) {
    if (days.isToday(now)) return 'Today';
    if (days.isSingleDay) return formatDateTime(days.start);
    return '${formatDateTime(days.start)} - ${formatDateTime(days.lastDay)}';
  }

  // Shown on All and Past, the tabs the date limits.
  Widget _dateRow(ThemeProvider theme, BookingDays days, DateTime now) {
    final isSet = pickedDays != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 8, 10, 0),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              'Checked-out bookings: ${_daysText(days, now)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          if (authorization(authorized: Authorizations().viewDate))
            Material(
              color: Colors.transparent,
              child: InkWell(
                mouseCursor: SystemMouseCursors.click,
                borderRadius: BorderRadius.circular(5),
                onTap: () => dateAction(theme),
                child: Padding(
                  padding: const EdgeInsets.all(6.5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 3,
                    children: [
                      Text(
                        isSet ? 'Clear Date' : 'Set Date',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      Icon(
                        isSet ? Icons.clear : Icons.date_range_outlined,
                        size: 17,
                        color: theme.lightModeColor.secColor100,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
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
    // Balances include the bookings' orders (sales, invoices, orders).
    returnReceiptProvider(context);
    returnInvoicesProvider(context: context);
    returnOrdersProvider(context: context);
    final ordersIndex = provider.bookingOrdersIndex();
    BookingMoney totalsOf(BookingRecord b) =>
        provider.bookingMoneyFor(b, index: ordersIndex);
    final now = DateTime.now();
    // Department rule: same as rooms and items.
    final room = roomUuid;
    final customer = customerUuid;
    final att = attendantUuid;
    final roomsProvider = returnRoomsProvider();
    final customersByDept =
        returnShopProvider(context: context).userShop()?.customersByDepartment ==
        true;
    final sourceBookings =
        customer != null && !customersByDept
            ? provider.bookingsMain
            : provider.bookings();
    final all =
        sourceBookings
            .where((b) {
              if (room != null && b.roomUuid != room) return false;
              if (customer != null && b.customerUuid != customer) return false;
              if (att != null) {
                final bRoom = roomsProvider.roomByUuid(b.roomUuid);
                final onRoom = bRoom?.getAttendantUuids().contains(att) ?? false;
                final onService = b.getRoomServices().any(
                  (s) => s.subStaffUuid == att,
                );
                if (!onRoom && !onService) return false;
              }
              return true;
            })
            .toList();
    final days = pickedDays ?? BookingDays.single(now);
    final datedTab = tab == BookingListTab.all || tab == BookingListTab.past;
    final visible = filterBookings(
      bookings: all,
      tab: tab,
      search: searchController.text,
      now: now,
      days: days,
      balanceOf: (b) => totalsOf(b).unpaidBalance,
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
                  hint: 'Search room, customer, phone, amount, or staff',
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
              if (datedTab) _dateRow(theme, days, now),
              const SizedBox(height: 10),
              Expanded(
                child: _list(
                  theme,
                  all.isEmpty,
                  visible,
                  now,
                  datedTab,
                  totalsOf,
                ),
              ),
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
    bool datedTab,
    BookingMoney Function(BookingRecord booking) totalsOf,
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
                      : datedTab
                      ? 'No booking matches this search, tab or date.'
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
            totals: totalsOf(booking),
            theme: theme,
            now: now,
            onTap: () => openBooking(booking.uuid),
          );
        },
      ),
    );
  }
}
