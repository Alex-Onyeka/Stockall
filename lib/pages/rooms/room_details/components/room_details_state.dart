import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_history.dart';
import 'package:stockall/classes/temp_rooms/room_availability.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/book_room_page.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/bookings/booking_details/components/room_service_dialog.dart';
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/rooms/add_room/add_room_page.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/components/room_delete_dialogs.dart';
import 'package:stockall/pages/rooms/components/room_tile.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/pages/rooms/room_details/components/room_calendar_dialog.dart';
import 'package:stockall/pages/rooms/room_details/components/room_services_history_dialog.dart';
import 'package:stockall/pages/rooms/room_details/components/room_pill_switch.dart';
import 'package:stockall/pages/rooms/room_details/components/unavailable_period_dialog.dart';
import 'package:stockall/pages/rooms/room_reports/components/room_report_dialogs.dart';
import 'package:stockall/pages/rooms/room_reports/room_reports_page.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_picker.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/sub_staff_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// Body and actions shared by room_details_mobile.dart and
// room_details_desktop.dart. The room is read from RoomsProvider by uuid
// on every build, so edits, syncs and status changes show straight away.
mixin RoomDetailsState<T extends StatefulWidget>
    on State<T> {
  String get roomUuid;

  bool isBusy = false;
  String? _lastAltKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final room = returnRoomsProvider().roomByUuid(
        roomUuid,
      );
      if (room != null) _projectRoomDetails(room);
      returnRoomServiceRecordsProvider()
          .getRecentRecordsForRoom(roomUuid);
    });
  }

  @override
  void dispose() {
    returnMultiDisplayProvider().clearHotelView();
    super.dispose();
  }

  void _projectRoomDetails(RoomClass room) {
    final images = room.effectiveImageUrls;
    final categoryNames = (room.categories ?? const [])
        .map(
          (id) =>
              returnRoomCategoriesProvider()
                  .categoryByUuid(id)
                  ?.name,
        )
        .whereType<String>()
        .join(', ');
    final mainPrice = mainRoomPrice(room);
    final statusInfo = roomStatusAt(
      room: room,
      bookings: returnBookingRecordsProvider()
          .bookingsForRoom(room.uuid),
      at: DateTime.now(),
    );
    final statusLabel = switch (statusInfo.status) {
      RoomStatus.available => 'Available',
      RoomStatus.booked =>
        statusInfo.isOverdue
            ? 'Due for Check-Out'
            : 'Booked',
      RoomStatus.unavailable => 'Unavailable',
    };
    final payload = <String, dynamic>{
      'mode': 'room_details',
      'window_title': room.name,
      'room_name': room.name,
      'category':
          categoryNames.isEmpty
              ? 'Standard Room'
              : categoryNames,
      'rate_text':
          mainPrice != null
              ? '${formatMoneyMid(amount: mainPrice.priceValue, context: context)}${roomPriceSuffix(mainPrice)}'
              : 'No Price Set',
      'status_label': statusLabel,
      'images': images,
    };
    final key = payload.toString();
    if (key == _lastAltKey) return;
    _lastAltKey = key;
    returnMultiDisplayProvider().showHotelView(payload);
  }

  void _projectRoomGallery(
    RoomClass room,
    List<String> images,
    int index,
  ) {
    _lastAltKey = null;
    returnMultiDisplayProvider().showHotelView({
      'mode': 'room_gallery',
      'window_title': '${room.name} - Photos',
      'room_name': room.name,
      'images': images,
      'current_index': index,
    });
  }

  void _setBusy(bool value) {
    if (mounted) setState(() => isBusy = value);
  }

  // Null when the room was deleted (here or on another device).
  RoomClass? watchRoom() {
    returnBookingRecordsProvider(context: context);
    returnRoomCategoriesProvider(context: context);
    // Attendant names (sub-staff).
    returnSubStaffProvider(context: context);
    returnRoomServiceRecordsProvider(context: context);
    // The Active Booking's balance includes its orders.
    returnReceiptProvider(context);
    returnInvoicesProvider(context: context);
    returnOrdersProvider(context: context);
    return returnRoomsProvider(
      context: context,
    ).roomByUuid(roomUuid);
  }

  void _info(
    ThemeProvider theme,
    String title,
    String message,
  ) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: theme,
            title: title,
            message: message,
          ),
    );
  }

  void _saveFailed(ThemeProvider theme) {
    _info(
      theme,
      'An Error Occurred',
      'The room could not be updated. Please try again.',
    );
  }

  Future<void> _run(
    ThemeProvider theme,
    Future<int> Function() save,
  ) async {
    _setBusy(true);
    final res = await save();
    _setBusy(false);
    if (res != 1) _saveFailed(theme);
  }

  //
  // Actions
  //

  void _restoreAltRoomDetails() {
    if (!mounted) return;
    _lastAltKey = null;
    final room = returnRoomsProvider().roomByUuid(roomUuid);
    if (room != null) _projectRoomDetails(room);
  }

  void editRoom(RoomClass room) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => AddRoomPage(room: room),
          ),
        )
        .then((_) => _restoreAltRoomDetails());
  }

  void deleteRoom(ThemeProvider theme, RoomClass room) {
    confirmDeleteRooms(
      context: context,
      theme: theme,
      rooms: [room],
      setBusy: _setBusy,
      onDone: (res) {
        if (res.deleted.isNotEmpty && mounted)
          Navigator.of(context).pop();
      },
    );
  }

  void openCalendar() {
    showRoomCalendarDialog(
      context: context,
      roomUuid: roomUuid,
    );
  }

  Future<void> bookRoom(RoomClass room) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookRoomPage(roomUuid: room.uuid),
      ),
    );
    _restoreAltRoomDetails();
    if (saved == true && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            '${room.name} booked.',
            style: TextStyle(
              fontSize:
                  returnTheme(
                    context,
                    listen: false,
                  ).mobileTexts.b3.fontSize,
            ),
          ),
        ),
      );
    }
  }

  // Available -> Unavailable asks for an optional reason (and warns about
  // active bookings from now on); Unavailable -> Available just confirms.
  void toggleAvailability(
    ThemeProvider theme,
    RoomClass room,
  ) {
    if (!room.isAvailable) {
      showDialog(
        context: context,
        builder: (confirmContext) {
          return ConfirmationAlert(
            theme: theme,
            title: 'Make Room Available?',
            message:
                '${room.name} will be Available again and can be booked. Unavailable periods you set for specific dates still apply. Are you sure you want to proceed?',
            action: () {
              Navigator.of(confirmContext).pop();
              _run(
                theme,
                () => returnRoomsProvider()
                    .setRoomAvailability(
                      room,
                      isAvailable: true,
                    ),
              );
            },
          );
        },
      );
      return;
    }

    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return DialogTemplate(
          theme: theme,
          // Short: DialogTemplate's title row doesn't wrap (fits 360px).
          title: 'Make Unavailable?',
          message:
              '${room.name} will show as Unavailable and can\'t be booked until you make it available again.',
          actionButtonText: 'Make Unavailable',
          topRightWidget: IconButton(
            mouseCursor: SystemMouseCursors.click,
            onPressed:
                () => Navigator.of(dialogContext).pop(),
            icon: const Icon(Icons.clear, size: 20),
          ),
          action: () async {
            final covered = activeBookingsInRange(
              room: room,
              bookings: returnBookingRecordsProvider()
                  .bookingsForRoom(room.uuid),
              start: DateTime.now(),
            );
            // One prompt: the bookings warning when bookings are covered,
            // otherwise the plain confirmation.
            final ok =
                covered.isEmpty
                    ? await confirmHotelAction(
                      context: dialogContext,
                      theme: theme,
                      title: 'Make Room Unavailable?',
                      message:
                          'Are you sure you want to make this room unavailable?',
                    )
                    : await confirmCoveredBookings(
                      context: dialogContext,
                      theme: theme,
                      bookings: covered,
                    );
            if (!ok || !dialogContext.mounted) return;
            Navigator.of(dialogContext).pop();
            _run(
              theme,
              () =>
                  returnRoomsProvider().setRoomAvailability(
                    room,
                    isAvailable: false,
                    reason: reasonController.text,
                  ),
            );
          },
          widget: Padding(
            padding: const EdgeInsets.only(top: 15.0),
            child: GeneralTextField(
              title: 'Reason (Optional)',
              hint: 'e.g. Under maintenance',
              controller: reasonController,
              lines: 1,
              theme: theme,
            ),
          ),
        );
      },
    );
  }

  Future<void> toggleOrderRestriction(
    ThemeProvider theme,
    RoomClass room,
  ) async {
    final choice = await promptRoomOrderRestriction(
      context: context,
      theme: theme,
      room: room,
    );
    if (choice == null || !mounted) return;
    await _run(
      theme,
      () => returnRoomsProvider().setRoomOrderRestriction(
        room,
        ordersRestricted: choice.ordersRestricted,
        reason: choice.reason,
      ),
    );
  }

  void toggleManualBooked(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final booked = !room.manualBooked;
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title:
              booked
                  ? 'Mark Room Booked?'
                  : 'Mark Room Available?',
          message:
              booked
                  ? '${room.name} will show as Booked until you mark it Available. Are you sure you want to proceed?'
                  : '${room.name} will show as Available. Are you sure you want to proceed?',
          action: () {
            Navigator.of(confirmContext).pop();
            _run(
              theme,
              () => returnRoomsProvider()
                  .setRoomManualBooked(room, booked),
            );
          },
        );
      },
    );
  }

  Future<void> addPeriod(
    ThemeProvider theme,
    RoomClass room,
  ) async {
    final period = await showUnavailablePeriodDialog(
      context: context,
      room: room,
    );
    if (period == null || !mounted) return;
    // Re-read: the room may have changed while the dialog was open.
    final latest = returnRoomsProvider().roomByUuid(
      room.uuid,
    );
    if (latest == null) return;
    await _run(
      theme,
      () => returnRoomsProvider().addUnavailablePeriod(
        latest,
        period,
      ),
    );
  }

  void removePeriod(
    ThemeProvider theme,
    RoomClass room,
    RoomUnavailablePeriod period,
  ) {
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Remove Period?',
          message:
              'The room will no longer be unavailable for ${periodDatesText(period)}. Are you sure you want to proceed?',
          action: () {
            Navigator.of(confirmContext).pop();
            _run(
              theme,
              () => returnRoomsProvider()
                  .removeUnavailablePeriod(
                    room,
                    period.uuid,
                  ),
            );
          },
        );
      },
    );
  }

  // Room attendants: picked from sub-staff with Room Attendant enabled.
  Future<void> assignAttendants(
    ThemeProvider theme,
    RoomClass room,
  ) async {
    final picked = await showSubStaffPicker(
      context: context,
      title: 'Assign Room Attendants',
      excludeUuids: room.getAttendantUuids().toSet(),
      multiple: true,
      roomAttendantsOnly: true,
    );
    if (picked.isEmpty || !mounted) return;
    await _run(
      theme,
      () => returnRoomsProvider().assignAttendants(
        room.uuid,
        picked.map((a) => a.uuid).whereType<String>().toList(),
      ),
    );
  }

  void unassignAttendant(
    ThemeProvider theme,
    RoomClass room,
    String name,
    String subStaffUuid,
  ) {
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Remove Attendant?',
          message:
              '$name will no longer be an attendant of ${room.name}. Room service records already made keep their attendant. Are you sure you want to proceed?',
          action: () {
            Navigator.of(confirmContext).pop();
            _run(
              theme,
              () => returnRoomsProvider().unassignAttendant(
                room.uuid,
                subStaffUuid,
              ),
            );
          },
        );
      },
    );
  }

  // Room service: the dialog confirms, then the provider saves it on the
  // guest's booking, or on the room when nobody is in it.
  Future<void> saveRoomService(
    ThemeProvider theme,
    RoomClass room, {
    RoomServiceEntry? editing,
  }) async {
    final service = await showRoomServiceDialog(
      context: context,
      roomUuid: room.uuid,
      roomName: room.name,
      booking:
          editing == null
              ? returnRoomServiceRecordsProvider().guestIn(
                room.uuid,
              )
              : editing.booking,
      editing: editing?.service,
    );
    if (service == null || !mounted) return;
    _setBusy(true);
    final error = await returnRoomServiceRecordsProvider()
        .saveService(
          roomUuid: room.uuid,
          service: service,
          editing: editing,
        );
    _setBusy(false);
    if (error != null) _info(theme, 'Not Saved', error);
  }

  void removeRoomService(
    ThemeProvider theme,
    RoomServiceEntry entry,
  ) {
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Remove Room Service?',
          message:
              '"${entry.service.note ?? 'Room service'}" on ${formatDateWithTime(entry.service.time)} will be removed from this ${entry.booking == null ? 'room' : 'booking'}. Are you sure you want to proceed?',
          action: () async {
            Navigator.of(confirmContext).pop();
            _setBusy(true);
            final error =
                await returnRoomServiceRecordsProvider()
                    .removeService(entry);
            _setBusy(false);
            if (error != null)
              _info(theme, 'Not Removed', error);
          },
        );
      },
    );
  }

  //
  // Body
  //

  Widget detailsBody(ThemeProvider theme) {
    final room = watchRoom();
    if (room == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 60),
        child: EmptyWidgetDisplayOnly(
          title: 'Room Not Found',
          subText: 'This room may have been deleted.',
          icon: Icons.hotel_rounded,
          theme: theme,
          height: 35,
        ),
      );
    }
    final status = returnRoomsProvider().statusOf(room);
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(theme, room, status),
            _picturesSection(theme, room),
            const SizedBox(height: 15),
            Row(
              spacing: 10,
              children: [
                if (authorization(
                  authorized:
                      Authorizations().createBookings,
                ))
                  Expanded(
                    child: MainButtonP(
                      themeProvider: theme,
                      text: 'Book Room',
                      action: () => bookRoom(room),
                    ),
                  ),
                Expanded(
                  child: _outlinedButton(
                    theme,
                    text: 'Calendar',
                    icon: Icons.calendar_month_outlined,
                    color: theme.lightModeColor.prColor300,
                    onTap: openCalendar,
                  ),
                ),
              ],
            ),
            _activeBookingCard(theme, room),
            const SizedBox(height: 25),
            _attendantsSection(theme, room),
            const SizedBox(height: 25),
            _housekeepingSection(theme, room),
            const SizedBox(height: 25),
            _roomServicesSection(theme, room),
            const SizedBox(height: 25),
            RoomReportsSectionCard(
              theme: theme,
              room: room,
              onViewAll: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder:
                        (_) => RoomReportsPage(
                          initialRoomUuid: room.uuid,
                          initialRoomName: room.name,
                        ),
                  ),
                );
              },
            ),
            const SizedBox(height: 25),
            _availabilitySection(theme, room),
            const SizedBox(height: 25),
            _orderRestrictionSection(theme, room),
            if (!room.manageAvailability) ...[
              const SizedBox(height: 20),
              _manualSection(theme, room),
            ],
            const SizedBox(height: 25),
            _periodsSection(theme, room),
            const SizedBox(height: 25),
            _pricesSection(theme, room),
            const SizedBox(height: 25),
            _infoSection(theme, room),
            const SizedBox(height: 30),
            if (authorization(
                  authorized: Authorizations().updateRooms,
                ) ||
                authorization(
                  authorized: Authorizations().deleteRooms,
                ))
              Row(
                spacing: 10,
                children: [
                  if (authorization(
                    authorized:
                        Authorizations().updateRooms,
                  ))
                    Expanded(
                      child: _outlinedButton(
                        theme,
                        text: 'Edit Room',
                        icon: Icons.edit_outlined,
                        color:
                            theme.lightModeColor.prColor300,
                        onTap: () => editRoom(room),
                      ),
                    ),
                  if (authorization(
                    authorized:
                        Authorizations().deleteRooms,
                  ))
                    Expanded(
                      child: _outlinedButton(
                        theme,
                        text: 'Delete Room',
                        icon: Icons.delete_outline_rounded,
                        color: Colors.red.shade600,
                        onTap:
                            () => deleteRoom(theme, room),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 20),
          ],
        ),
        if (isBusy)
          Positioned.fill(
            child: Container(
              color: const Color.fromARGB(
                120,
                255,
                255,
                255,
              ),
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 80),
              child: CircularProgressIndicator(
                color: theme.lightModeColor.prColor300,
              ),
            ),
          ),
      ],
    );
  }

  // App bar popup menu: View Bookings, Edit Room, Delete Room.
  Widget roomDetailsMenu(ThemeProvider theme) {
    final room = returnRoomsProvider(
      context: context,
    ).roomByUuid(roomUuid);
    final canViewBookings = authorization(
      authorized: Authorizations().viewBookings,
    );
    final canUpdate =
        room != null &&
        authorization(
          authorized: Authorizations().updateRooms,
        );
    final canDelete =
        room != null &&
        authorization(
          authorized: Authorizations().deleteRooms,
        );

    if (!canViewBookings && !canUpdate && !canDelete) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(right: 6.0),
      child: PopupMenuButton<String>(
        key: const ValueKey('roomDetailsMoreMenu'),
        tooltip: 'More Options',
        offset: const Offset(-10, 40),
        color: Colors.white,
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (value) {
          switch (value) {
            case 'view_bookings':
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder:
                      (_) => BookingsPage(roomUuid: roomUuid),
                ),
              );
              break;
            case 'edit_room':
              if (room != null) editRoom(room);
              break;
            case 'delete_room':
              if (room != null) deleteRoom(theme, room);
              break;
          }
        },
        itemBuilder: (_) => [
          if (canViewBookings)
            PopupMenuItem<String>(
              key: const ValueKey('roomMenuViewBookings'),
              value: 'view_bookings',
              child: Row(
                spacing: 10,
                children: [
                  Icon(
                    Icons.event_note_rounded,
                    size: 18,
                    color: theme.lightModeColor.prColor300,
                  ),
                  Text(
                    'View Bookings',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          if (canUpdate)
            PopupMenuItem<String>(
              key: const ValueKey('roomMenuEditRoom'),
              value: 'edit_room',
              child: Row(
                spacing: 10,
                children: [
                  Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: theme.lightModeColor.prColor300,
                  ),
                  Text(
                    'Edit Room',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          if (canDelete)
            PopupMenuItem<String>(
              key: const ValueKey('roomMenuDeleteRoom'),
              value: 'delete_room',
              child: Row(
                spacing: 10,
                children: [
                  Icon(
                    Icons.delete_outline_rounded,
                    size: 18,
                    color: Colors.red.shade600,
                  ),
                  Text(
                    'Delete Room',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // Under Book Room / Calendar while a booking holds the room now:
  // customer, dates, amount and balance. Opens Booking Details.
  Widget _picturesSection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final images = room.effectiveImageUrls;
    if (images.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          _sectionTitle(theme, 'Pictures'),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder:
                  (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap:
                      () => showFullItemImageDialog(
                        context,
                        itemName: room.name,
                        imageUrls: images,
                        initialIndex: i,
                        onPageChanged:
                            (idx) => _projectRoomGallery(
                              room,
                              images,
                              idx,
                            ),
                        onClose: () {
                          if (mounted)
                            _projectRoomDetails(room);
                        },
                      ),
                  child: ItemImageWidget(
                    itemUuid: room.uuid,
                    imageUrl: images[i],
                    allImageUrls: images,
                    itemName: room.name,
                    width: 80,
                    height: 80,
                    borderRadius: 8,
                    fallbackIcon: Icons.hotel_rounded,
                    enableClickToEnlarge: false,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _activeBookingCard(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final now = DateTime.now();
    final roomBookings = returnBookingRecordsProvider()
        .bookingsForRoom(room.uuid);
    // The checked-in guest, or a reservation covering now whose guest
    // hasn't been checked in (amber, "Awaiting Check-In").
    final active = currentBookingFor(roomBookings, now);
    final upcomingList =
        roomBookings
            .where(
              (b) =>
                  b.uuid != active?.uuid &&
                  b.holdsRoom &&
                  b.end.isAfter(now),
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    final nextNearest =
        upcomingList.isNotEmpty ? upcomingList.first : null;

    if (active == null && nextNearest == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (active != null)
          _singleBookingCard(
            theme,
            active,
            sectionTitle: 'Active Booking',
            badgeLabel:
                active.isReserved
                    ? 'Awaiting Check-In'
                    : 'Active',
            accent:
                active.isReserved
                    ? Colors.amber
                    : Colors.green,
          ),
        if (nextNearest != null)
          _singleBookingCard(
            theme,
            nextNearest,
            sectionTitle: 'Next Booking',
            badgeLabel:
                nextNearest.isReserved
                    ? 'Reserved'
                    : 'Upcoming',
            accent: Colors.blue,
          ),
      ],
    );
  }

  Widget _singleBookingCard(
    ThemeProvider theme,
    BookingRecord booking, {
    required String sectionTitle,
    required String badgeLabel,
    required MaterialColor accent,
  }) {
    final checkInText = bookingCheckInText(booking);
    // Opens Booking Details only for staff who may view bookings.
    final canOpen = authorization(
      authorized: Authorizations().viewBookings,
    );
    String money(double v) =>
        formatMoneyMid(amount: v, context: context);
    // The room plus the booking's orders (sales, invoices, orders).
    final totals = returnBookingRecordsProvider()
        .bookingMoneyFor(booking);
    final balanceText = bookingOwedText(
      booking,
      money,
      totals: totals,
    );
    final primary = theme.lightModeColor.prColor300;
    final bool isSettled =
        totals.status == BookingPaymentStatus.paid ||
        totals.status == BookingPaymentStatus.overpaid;
    final Color statusBg =
        totals.status == BookingPaymentStatus.overpaid
            ? Colors.teal.shade50
            : isSettled
            ? Colors.green.shade50
            : Colors.orange.shade50;
    final Color statusBorder =
        totals.status == BookingPaymentStatus.overpaid
            ? Colors.teal.shade200
            : isSettled
            ? Colors.green.shade200
            : Colors.orange.shade300;
    final Color statusFg =
        totals.status == BookingPaymentStatus.overpaid
            ? Colors.teal.shade800
            : isSettled
            ? Colors.green.shade800
            : Colors.orange.shade900;

    return Padding(
      padding: const EdgeInsets.only(top: 25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          _sectionTitle(theme, sectionTitle),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.grey.shade200,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: 0.04,
                  ),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                mouseCursor:
                    canOpen
                        ? SystemMouseCursors.click
                        : SystemMouseCursors.basic,
                borderRadius: BorderRadius.circular(12),
                onTap:
                    !canOpen
                        ? null
                        : () => Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder:
                                    (_) =>
                                        BookingDetailsPage(
                                          bookingUuid:
                                              booking.uuid,
                                        ),
                              ),
                            )
                            .then(
                              (_) =>
                                  _restoreAltRoomDetails(),
                            ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 4,
                        decoration: BoxDecoration(
                          color: accent.shade600,
                          borderRadius:
                              const BorderRadius.only(
                                topLeft: Radius.circular(
                                  12,
                                ),
                                bottomLeft: Radius.circular(
                                  12,
                                ),
                              ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 38,
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: accent.shade50,
                                      shape:
                                          BoxShape.circle,
                                      border: Border.all(
                                        color:
                                            accent.shade200,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons
                                          .person_outline_rounded,
                                      size: 20,
                                      color:
                                          accent.shade700,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment
                                              .start,
                                      children: [
                                        Text(
                                          bookingCustomerText(
                                            booking,
                                          ),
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
                                                FontWeight
                                                    .bold,
                                            color:
                                                Colors
                                                    .black87,
                                          ),
                                        ),
                                        const SizedBox(
                                          height: 3,
                                        ),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons
                                                  .calendar_today_outlined,
                                              size: 12,
                                              color:
                                                  theme
                                                      .lightModeColor
                                                      .secColor200,
                                            ),
                                            const SizedBox(
                                              width: 5,
                                            ),
                                            Expanded(
                                              child: Text(
                                                bookingDatesText(
                                                  booking,
                                                ),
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
                                                  fontWeight:
                                                      FontWeight
                                                          .w500,
                                                  color:
                                                      theme
                                                          .lightModeColor
                                                          .secColor200,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (checkInText !=
                                            null) ...[
                                          const SizedBox(
                                            height: 3,
                                          ),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons
                                                    .login_rounded,
                                                size: 12,
                                                color:
                                                    Colors
                                                        .grey
                                                        .shade600,
                                              ),
                                              const SizedBox(
                                                width: 5,
                                              ),
                                              Expanded(
                                                child: Text(
                                                  checkInText,
                                                  maxLines:
                                                      1,
                                                  overflow:
                                                      TextOverflow
                                                          .ellipsis,
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b4.fontSize,
                                                    color:
                                                        Colors.grey.shade700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                    decoration: BoxDecoration(
                                      color: accent.shade50,
                                      borderRadius:
                                          BorderRadius.circular(
                                            20,
                                          ),
                                      border: Border.all(
                                        color:
                                            accent.shade200,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize:
                                          MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            color:
                                                accent
                                                    .shade600,
                                            shape:
                                                BoxShape
                                                    .circle,
                                          ),
                                        ),
                                        const SizedBox(
                                          width: 4,
                                        ),
                                        Text(
                                          badgeLabel,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b5
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .bold,
                                            color:
                                                accent ==
                                                        Colors.amber
                                                    ? Colors
                                                        .brown
                                                        .shade800
                                                    : accent
                                                        .shade800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons
                                        .chevron_right_rounded,
                                    size: 20,
                                    color:
                                        Colors
                                            .grey
                                            .shade400,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Divider(
                                height: 1,
                                thickness: 0.7,
                                color: Colors.grey.shade200,
                              ),
                              const SizedBox(height: 9),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment
                                        .spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      Text(
                                        'Total Booking',
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b5
                                                  .fontSize,
                                          color:
                                              Colors
                                                  .grey
                                                  .shade600,
                                        ),
                                      ),
                                      Text(
                                        money(totals.total),
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b2
                                                  .fontSize,
                                          fontWeight:
                                              FontWeight
                                                  .bold,
                                          color: primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                    decoration: BoxDecoration(
                                      color: statusBg,
                                      borderRadius:
                                          BorderRadius.circular(
                                            20,
                                          ),
                                      border: Border.all(
                                        color: statusBorder,
                                      ),
                                    ),
                                    child: Text(
                                      balanceText,
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b4
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.bold,
                                        color: statusFg,
                                      ),
                                    ),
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
          ),
        ],
      ),
    );
  }

  Widget _housekeepingSection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final current = room.housekeeping;
    final readyAt = room.housekeepingReadyAt;
    final (icon, color) = switch (current) {
      RoomHousekeepingStatus.dirty => (
        Icons.cleaning_services_outlined,
        Colors.orange.shade900,
      ),
      RoomHousekeepingStatus.cleaning => (
        Icons.cleaning_services_outlined,
        Colors.blue.shade800,
      ),
      _ => (
        Icons.check_circle_outline,
        Colors.green.shade700,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        _sectionTitle(theme, 'Housekeeping'),
        _box(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Icon(icon, size: 18, color: color),
                    Flexible(
                      child: Text(
                        RoomHousekeepingStatus.label(
                          current,
                        ),
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                if (current !=
                        RoomHousekeepingStatus.clean &&
                    readyAt != null)
                  _smallText(
                    theme,
                    'Ready automatically at ${_readyAtText(readyAt)}',
                  ),
                if (authorization(
                  authorized:
                      Authorizations()
                          .updateRoomHousekeeping,
                ))
                  SizedBox(
                    width: double.infinity,
                    child: _outlinedButton(
                      theme,
                      text:
                          RoomHousekeepingStatus.nextLabel(
                            current,
                          ),
                      icon: switch (current) {
                        RoomHousekeepingStatus.dirty =>
                          Icons.play_arrow,
                        RoomHousekeepingStatus.cleaning =>
                          Icons.check,
                        _ =>
                          Icons.cleaning_services_outlined,
                      },
                      color:
                          theme.lightModeColor.prColor300,
                      onTap:
                          () => _run(
                            theme,
                            () => returnRoomsProvider()
                                .setHousekeepingStatus(
                                  room,
                                  RoomHousekeepingStatus.next(
                                    current,
                                  ),
                                ),
                          ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Every service done in the room, newest first: its guests' (from their
  // bookings) and those done with nobody in it. A past guest's can't be
  // changed, as on Booking Details.
  Widget _roomServicesSection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final provider = returnRoomServiceRecordsProvider();
    final entries = provider.historyForRoom(room.uuid);
    final guest = provider.guestIn(room.uuid);
    final allowed = authorization(
      authorized:
          Authorizations().manageBookingRoomServices,
    );
    final shown = recentRoomServiceEntries(
      entries,
      minCount: 5,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          theme,
          'Room Services',
          trailing:
              allowed && !room.ordersRestricted
                  ? TextButton.icon(
                    onPressed:
                        isBusy
                            ? null
                            : () => saveRoomService(
                              theme,
                              room,
                            ),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      'Add Service',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                      ),
                    ),
                  )
                  : null,
        ),
        _smallText(
          theme,
          room.ordersRestricted
              ? restrictedRoomServiceReason(
                room.restrictedReason,
              )
              : guest == null
              ? 'Services done in this room, e.g. cleaning. No guest is in it, so a new one is kept on the room.'
              : 'Services done in this room, e.g. cleaning. A new one goes on the current guest\'s booking (${bookingCustomerText(guest)}), with no charge.',
        ),
        const SizedBox(height: 8),
        _box(
          child:
              shown.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(15),
                    child: Text(
                      'No room service yet.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (
                        var i = 0;
                        i < shown.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade300,
                          ),
                        _roomServiceRow(
                          theme,
                          room,
                          shown[i],
                          allowed,
                        ),
                      ],
                    ],
                  ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed:
                () => showRoomServicesHistoryDialog(
                  context: context,
                  room: room,
                ),
            child: Text(
              'See All',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _roomServiceRow(
    ThemeProvider theme,
    RoomClass room,
    RoomServiceEntry entry,
    bool allowed,
  ) {
    final service = entry.service;
    final canChange =
        allowed &&
        roomServiceEntryBlockedReason(
              entry,
              isRoomRestricted: room.ordersRestricted,
              restrictedReason: room.restrictedReason,
            ) ==
            null;
    return ListTile(
      dense: true,
      mouseCursor:
          canChange ? SystemMouseCursors.click : null,
      onTap:
          canChange && !isBusy
              ? () => saveRoomService(
                theme,
                room,
                editing: entry,
              )
              : null,
      title: Text(
        service.note ?? 'Room service',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: theme.mobileTexts.b3.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${formatDateWithTime(service.time)}  |  ${service.subStaffName ?? 'No attendant'}  |  ${entry.guestText}',
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
        ),
      ),
      trailing:
          canChange
              ? IconButton(
                tooltip: 'Remove Room Service',
                mouseCursor: SystemMouseCursors.click,
                onPressed:
                    isBusy
                        ? null
                        : () =>
                            removeRoomService(theme, entry),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: Colors.red.shade600,
                ),
              )
              : null,
    );
  }

  // The time, with the date when it isn't today.
  String _readyAtText(DateTime at) {
    final now = DateTime.now();
    final isToday =
        at.year == now.year &&
        at.month == now.month &&
        at.day == now.day;
    return isToday
        ? formatTime(at)
        : formatDateWithTime(at);
  }

  Widget _sectionTitle(
    ThemeProvider theme,
    String text, {
    Widget? trailing,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            text,
            style: TextStyle(
              fontSize: theme.mobileTexts.b1.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _box({required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: child,
    );
  }

  Widget _smallText(
    ThemeProvider theme,
    String text, {
    Color? color,
  }) {
    return Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b4.fontSize,
        color: color ?? Colors.grey.shade700,
      ),
    );
  }

  String _statusText(RoomStatusInfo status) {
    final booking = status.booking;
    final period = status.period;
    switch (status.status) {
      case RoomStatus.booked:
        if (booking == null)
          return 'Marked Booked by staff';
        if (status.isOverdue) {
          return 'Due for Check-Out since ${formatDateWithTime(booking.end)} (${bookingCustomerText(booking)})';
        }
        return 'Booked until ${formatDateWithTime(booking.end)} (${bookingCustomerText(booking)})';
      case RoomStatus.unavailable:
        final reason = status.reason?.trim();
        final why =
            reason == null || reason.isEmpty
                ? ''
                : ': $reason';
        if (period?.end != null) {
          return 'Unavailable until ${formatDateWithTime(period!.end!)}$why';
        }
        return 'Unavailable$why';
      case RoomStatus.available:
        return 'Available now';
    }
  }

  Widget _header(
    ThemeProvider theme,
    RoomClass room,
    RoomStatusInfo status,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.grey.shade100,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Container(
            height: 55,
            width: 45,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              color: Colors.grey.shade300,
            ),
            child: const Icon(Icons.hotel_rounded),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                Row(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        room.name,
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.h4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    RoomStatusChip(
                      status: status.status,
                      theme: theme,
                      overdue: status.isOverdue,
                      awaitingCheckIn:
                          status.awaitingCheckIn,
                    ),
                  ],
                ),
                if (room.ordersRestricted)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      border: Border.all(
                        color: Colors.red.shade300,
                      ),
                      borderRadius: BorderRadius.circular(
                        20,
                      ),
                    ),
                    child: Text(
                      'Orders Restricted',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade800,
                      ),
                    ),
                  ),
                _smallText(theme, _statusText(status)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _switchRow(
    ThemeProvider theme, {
    required String title,
    required String valueText,
    required List<String> lines,
    required bool value,
    required VoidCallback onTap,
  }) {
    return _box(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b2.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    valueText,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                      color:
                          theme.lightModeColor.prColor300,
                    ),
                  ),
                  for (final line in lines)
                    _smallText(theme, line),
                ],
              ),
            ),
            RoomPillSwitch(
              value: value,
              theme: theme,
              isLoading: isBusy,
              onTap: onTap,
            ),
          ],
        ),
      ),
    );
  }

  Widget _availabilitySection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final reason = room.unavailableReason?.trim();
    return _switchRow(
      theme,
      title: 'Room Availability',
      valueText:
          room.isAvailable ? 'Available' : 'Unavailable',
      lines: [
        if (!room.isAvailable)
          reason == null || reason.isEmpty
              ? 'No reason given'
              : 'Reason: $reason',
        room.isAvailable
            ? 'Turn off to make the room unavailable until you turn it back on.'
            : 'Turn on to make the room available for booking again.',
      ],
      value: room.isAvailable,
      onTap: () {
        if (!authorization(
          authorized:
              Authorizations().manageRoomAvailability,
        )) {
          _info(
            theme,
            'Not Allowed',
            'You do not have permission to change room availability.',
          );
          return;
        }
        toggleAvailability(theme, room);
      },
    );
  }

  Widget _orderRestrictionSection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final reason = room.restrictedReason?.trim();
    final allowed = canRestrictRoomOrders();
    return _switchRow(
      theme,
      title: 'Order Restriction',
      valueText:
          room.ordersRestricted ? 'Restricted' : 'Allowed',
      lines: [
        if (room.ordersRestricted) ...[
          reason == null || reason.isEmpty
              ? 'No reason given'
              : 'Reason: $reason',
          'No order, extra service, or room service can be entered for this room.',
        ] else
          'Turn on to restrict this room from making orders or services.',
        if (!allowed)
          'Only the Owner, General Manager, or authorized staff can change this.',
      ],
      value: room.ordersRestricted,
      onTap: () {
        if (!allowed) {
          _info(
            theme,
            'Not Allowed',
            'Only the Owner, General Manager, or authorized staff can restrict a room from making orders.',
          );
          return;
        }
        toggleOrderRestriction(theme, room);
      },
    );
  }

  Widget _manualSection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    return _switchRow(
      theme,
      title: 'Room Status',
      valueText: room.manualBooked ? 'Booked' : 'Available',
      lines: [
        'Stockall doesn\'t manage this room\'s availability, so set Booked or Available yourself.',
        if (!room.isAvailable)
          'The room is Unavailable, which shows instead of this status.',
      ],
      value: room.manualBooked,
      onTap: () {
        if (!authorization(
          authorized:
              Authorizations().manageRoomAvailability,
        )) {
          return;
        }
        toggleManualBooked(theme, room);
      },
    );
  }

  // Assigned room attendants, in the order they were assigned. An attendant
  // deleted since isn't listed.
  Widget _attendantsSection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final byUuid = {
      for (final a in returnSubStaffProvider().subStaffsMain)
        if (a.uuid != null) a.uuid!: a,
    };
    final attendants = [
      for (final uuid in room.getAttendantUuids())
        if (byUuid[uuid] != null) byUuid[uuid]!,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          theme,
          'Room Attendants',
          trailing:
              authorization(
                    authorized:
                        Authorizations()
                            .assignRoomAttendants,
                  )
                  ? TextButton.icon(
                    onPressed:
                        isBusy
                            ? null
                            : () => assignAttendants(
                              theme,
                              room,
                            ),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      'Assign',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                      ),
                    ),
                  )
                  : null,
        ),
        _smallText(
          theme,
          'Room attendants who look after this room. New room service records use the first one.',
        ),
        const SizedBox(height: 8),
        _box(
          child:
              attendants.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(15),
                    child: Text(
                      'No attendants assigned.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (
                        var i = 0;
                        i < attendants.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade300,
                          ),
                        ListTile(
                          dense: true,
                          onTap:
                              () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder:
                                      (_) => SubStaffDetailsPage(
                                        uuid: attendants[i].uuid!,
                                      ),
                                ),
                              ),
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor:
                                Colors.grey.shade200,
                            child: Icon(
                              Icons.person_outline_rounded,
                              size: 18,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          title: Text(
                            attendants[i].staffName ?? 'Sub Staff',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle:
                              attendants[i]
                                          .phone
                                          ?.isNotEmpty ==
                                      true
                                  ? Text(
                                    attendants[i].phone!,
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b4
                                              .fontSize,
                                    ),
                                  )
                                  : null,
                          trailing:
                              authorization(
                                    authorized:
                                        Authorizations()
                                            .assignRoomAttendants,
                                  )
                                  ? IconButton(
                                    tooltip:
                                        'Remove Attendant',
                                    mouseCursor:
                                        SystemMouseCursors
                                            .click,
                                    onPressed:
                                        isBusy
                                            ? null
                                            : () => unassignAttendant(
                                              theme,
                                              room,
                                              attendants[i].staffName ??
                                                  'Sub Staff',
                                              attendants[i].uuid!,
                                            ),
                                    icon: Icon(
                                      Icons.clear,
                                      size: 20,
                                      color:
                                          Colors
                                              .red
                                              .shade600,
                                    ),
                                  )
                                  : null,
                        ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _periodsSection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final now = DateTime.now();
    final periods = currentAndUpcomingPeriods(room, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          theme,
          'Unavailable Periods',
          trailing:
              authorization(
                    authorized:
                        Authorizations()
                            .manageRoomAvailability,
                  )
                  ? TextButton.icon(
                    onPressed:
                        isBusy
                            ? null
                            : () => addPeriod(theme, room),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      'Add Period',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                      ),
                    ),
                  )
                  : null,
        ),
        _smallText(
          theme,
          'Make the room unavailable for specific dates, e.g. for renovation.',
        ),
        const SizedBox(height: 8),
        _box(
          child:
              periods.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(15),
                    child: Text(
                      'No current or upcoming periods.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (
                        var i = 0;
                        i < periods.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade300,
                          ),
                        _periodRow(
                          theme,
                          room,
                          periods[i],
                          now,
                        ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _periodRow(
    ThemeProvider theme,
    RoomClass room,
    RoomUnavailablePeriod period,
    DateTime now,
  ) {
    final reason = period.reason?.trim();
    final isCurrent = period.covers(now);
    return ListTile(
      dense: true,
      title: Text(
        periodDatesText(period),
        style: TextStyle(
          fontSize: theme.mobileTexts.b3.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${isCurrent ? 'Now  |  ' : ''}${reason == null || reason.isEmpty ? 'No reason given' : reason}',
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
        ),
      ),
      trailing:
          authorization(
                authorized:
                    Authorizations().manageRoomAvailability,
              )
              ? IconButton(
                tooltip: 'Remove Period',
                mouseCursor: SystemMouseCursors.click,
                onPressed:
                    isBusy
                        ? null
                        : () => removePeriod(
                          theme,
                          room,
                          period,
                        ),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: Colors.red.shade600,
                ),
              )
              : null,
    );
  }

  Widget _pricesSection(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final prices = sortRoomPrices(room.getPrices());
    final discount = room.discount ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(theme, 'Prices'),
        if (discount > 0)
          _smallText(
            theme,
            '${formatLargeNumberDouble(discount)}% discount applies to calculated prices.',
          ),
        const SizedBox(height: 8),
        _box(
          child:
              prices.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(15),
                    child: Text(
                      'No prices set. Use Edit Room to add prices.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (
                        var i = 0;
                        i < prices.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade300,
                          ),
                        _priceRow(theme, prices[i]),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _priceRow(
    ThemeProvider theme,
    RoomPriceClass price,
  ) {
    return ListTile(
      dense: true,
      title: Text(
        price.isCustom
            ? price.displayName()
            : RoomPriceUnit.label(price.unit),
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle:
          price.isCustom
              ? Text(
                'Custom price, one amount per booking',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                ),
              )
              : null,
      trailing: Text(
        '${formatMoneyMid(amount: price.priceValue, context: context)}${price.isCustom ? '' : roomPriceSuffix(price)}',
        style: TextStyle(
          fontSize: theme.mobileTexts.b3.fontSize,
          fontWeight: FontWeight.bold,
          color: theme.lightModeColor.prColor300,
        ),
      ),
    );
  }

  Widget _infoSection(ThemeProvider theme, RoomClass room) {
    final categoriesProvider =
        returnRoomCategoriesProvider();
    final categoryNames =
        (room.categories ?? [])
            .map(
              (uuid) =>
                  categoriesProvider
                      .categoryByUuid(uuid)
                      ?.name,
            )
            .whereType<String>()
            .toList();
    final departments =
        returnDepartmentProvider().departments;
    final departmentNames =
        (room.departmentUuids ?? [])
            .map((uuid) {
              for (final d in departments) {
                if (d.uuid == uuid) return d.name;
              }
              return null;
            })
            .whereType<String>()
            .toList();
    final showDepartments =
        returnShopProvider()
                .userShop()
                ?.manageDepartments ==
            true ||
        departmentNames.isNotEmpty;
    final discount = room.discount ?? 0;

    final rows = <(String, String)>[
      (
        'Discount',
        discount > 0
            ? '${formatLargeNumberDouble(discount)}%'
            : 'None',
      ),
      (
        'Room Categories',
        categoryNames.isEmpty
            ? 'None'
            : categoryNames.join(', '),
      ),
      if (showDepartments)
        (
          'Departments',
          departmentNames.isEmpty
              ? 'None'
              : departmentNames.join(', '),
        ),
      (
        'Stockall Manages Availability',
        room.manageAvailability ? 'On' : 'Off',
      ),
      (
        'Custom Price',
        room.setCustomPrice ? 'Allowed' : 'Not allowed',
      ),
      ('Created', formatDateWithTime(room.createdAt)),
      if (room.staffName != null)
        ('Created By', room.staffName!),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(theme, 'Details and Settings'),
        const SizedBox(height: 8),
        _box(
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    color: Colors.grey.shade300,
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  child: Row(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    spacing: 15,
                    children: [
                      Expanded(
                        child: Text(
                          rows[i].$1,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          rows[i].$2,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _outlinedButton(
    ThemeProvider theme, {
    required String text,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: isBusy ? null : onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
      ),
      icon: Icon(icon, size: 18),
      label: Text(
        text,
        style: TextStyle(
          fontSize: theme.mobileTexts.b3.fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
