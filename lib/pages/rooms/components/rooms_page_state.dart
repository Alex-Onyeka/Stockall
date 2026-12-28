import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/alert_dialogues/select_range_dialog.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/product_filter_button.dart';
import 'package:stockall/pages/products/compnents/product_filter_button_category.dart';
import 'package:stockall/pages/products/total_products/platforms/total_products_desktop.dart'
    show ProductSelectionActionButton;
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/rooms/add_room/add_room_page.dart';
import 'package:stockall/pages/rooms/components/room_delete_dialogs.dart';
import 'package:stockall/pages/rooms/components/room_tile.dart';
import 'package:stockall/pages/rooms/room_categories/room_categories_page.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/pages/rooms/room_reports/room_reports_page.dart';
import 'package:stockall/pages/rooms/room_settings/room_settings_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// State, app bar actions and body shared by rooms_mobile.dart and
// rooms_desktop.dart (the platform files only add their own frame).
// Follows the All Items page: tabs, search, popup menu with Categories
// and Select, and a select bar with Delete / Duplicate / Cancel.
mixin RoomsPageState<T extends StatefulWidget> on State<T> {
  // True when the page is the Rooms Home tab: back goes to the
  // dashboard instead of popping.
  bool get isMainTab;

  String? get attendantUuid => null;
  String? get attendantName => null;

  String get pageTitle {
    final name = attendantName?.trim();
    if (attendantUuid != null && name != null && name.isNotEmpty) {
      return 'Rooms · $name';
    }
    return 'Rooms';
  }

  final TextEditingController searchController = TextEditingController();
  RoomsTab tab = RoomsTab.all;

  // Popup menu: false = status tabs, true = room category chips.
  bool showCategories = false;
  String? categoryUuid;
  bool isBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnRoomCategoriesProvider().getCategories();
      returnSubStaffProvider().getSubStaffs();
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      returnRoomsProvider().toggleIsSelectRooms(false);
    });
    super.dispose();
  }

  void openAddRoom({RoomClass? room}) {
    cancelSelection();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AddRoomPage(room: room)),
    );
  }

  void openRoomDetails(RoomClass room) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RoomDetailsPage(roomUuid: room.uuid),
      ),
    );
  }

  Widget addRoomButton(ThemeProvider theme) {
    return Visibility(
      visible:
          !returnRoomsProvider(context: context).isSelectRooms &&
          authorization(authorized: Authorizations().createRooms),
      child: FloatingActionButtonMain(
        theme: theme,
        action: openAddRoom,
        color: theme.lightModeColor.secColor100,
        text: 'Add Room',
      ),
    );
  }

  Future<void> refreshRooms() async {
    await returnRoomCategoriesProvider().getCategories();
    await returnRoomsProvider().getRooms();
    await returnBookingRecordsProvider().getBookings();
    await returnRoomServiceRecordsProvider().getRecords();
  }

  void cancelSelection() {
    returnRoomsProvider().toggleIsSelectRooms(false);
  }

  void _setBusy(bool value) {
    if (mounted) setState(() => isBusy = value);
  }

  void _showCategories(bool value) {
    cancelSelection();
    setState(() {
      showCategories = value;
      final categories = returnRoomCategoriesProvider().categories();
      if (value &&
          (categoryUuid == null ||
              !categories.any((c) => c.uuid == categoryUuid))) {
        categoryUuid = categories.isEmpty ? null : categories.first.uuid;
      }
    });
  }

  // While selecting, Back clears the selection instead of leaving.
  Widget backScope({required Widget child}) {
    final isSelecting =
        returnRoomsProvider(context: context).isSelectRooms;
    return PopScope(
      canPop: !isSelecting && !isMainTab,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        backAction();
      },
      child: child,
    );
  }

  void backAction() {
    if (returnRoomsProvider().isSelectRooms) {
      cancelSelection();
      return;
    }
    if (isMainTab) {
      returnNavProvider(context, listen: false).navigate(0);
      return;
    }
    Navigator.of(context).maybePop();
  }

  //
  // App bar: refresh button and popup menu (top right)
  //

  Widget appBarActions(ThemeProvider theme) {
    final isSelecting =
        returnRoomsProvider(context: context).isSelectRooms;
    TextStyle menuStyle(bool bold) => TextStyle(
      fontSize: theme.mobileTexts.b3.fontSize,
      fontWeight: bold ? FontWeight.bold : null,
    );
    Widget menuRow(String text, {bool checked = false, IconData? icon}) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 10,
          children: [
            Text(text, style: menuStyle(checked)),
            if (checked || icon != null)
              Icon(
                icon ?? Icons.check,
                size: 17,
                color: Colors.grey.shade700,
              ),
          ],
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Refresh',
          mouseCursor: SystemMouseCursors.click,
          onPressed: () async {
            _setBusy(true);
            await refreshRooms();
            _setBusy(false);
          },
          icon: const Icon(Icons.refresh_rounded),
        ),
        PopupMenuButton(
          offset: const Offset(-20, 30),
          color: Colors.white,
          itemBuilder: (context) {
            return [
              PopupMenuItem(
                onTap: () => _showCategories(false),
                child: menuRow(
                  'All Rooms',
                  checked: !showCategories && !isSelecting,
                ),
              ),
              PopupMenuItem(
                onTap: () => _showCategories(true),
                child: menuRow('Categories', checked: showCategories),
              ),
              if (authorization(
                    authorized: Authorizations().createRoomCategories,
                  ) ||
                  authorization(
                    authorized: Authorizations().updateRoomCategories,
                  ) ||
                  authorization(
                    authorized: Authorizations().deleteRoomCategories,
                  ))
                PopupMenuItem(
                  onTap: () {
                    cancelSelection();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const RoomCategoriesPage(),
                      ),
                    );
                  },
                  child: menuRow('Manage Categories'),
                ),
              if (authorization(authorized: Authorizations().viewBookings))
                PopupMenuItem(
                  onTap: () {
                    cancelSelection();
                    if (isWaitressRole() || Navigator.of(context).canPop()) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const BookingsPage(),
                        ),
                      );
                    } else {
                      // The Room Bookings tab.
                      returnNavProvider(
                        context,
                        listen: false,
                      ).navigate(bookingsNavIndex);
                    }
                  },
                  child: menuRow('Bookings'),
                ),
              if (authorization(authorized: Authorizations().deleteRooms) ||
                  authorization(authorized: Authorizations().createRooms) ||
                  authorization(authorized: Authorizations().updateRooms) ||
                  authorization(
                    authorized: Authorizations().updateRoomHousekeeping,
                  ))
                PopupMenuItem(
                  onTap: () {
                    returnRoomsProvider().toggleIsSelectRooms(
                      !returnRoomsProvider().isSelectRooms,
                    );
                    setState(() => showCategories = false);
                  },
                  child: menuRow(
                    isSelecting ? 'Cancel' : 'Select Rooms',
                    icon: isSelecting ? Icons.clear : null,
                  ),
                ),
              if (authorization(authorized: Authorizations().viewRoomReports))
                PopupMenuItem(
                  onTap: () {
                    cancelSelection();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const RoomReportsPage(),
                      ),
                    );
                  },
                  child: menuRow(
                    'Room Reports',
                    icon: Icons.report_problem_outlined,
                  ),
                ),
              if (authorization(authorized: Authorizations().manageRoomSettings))
                PopupMenuItem(
                  onTap: () {
                    cancelSelection();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const RoomSettingsPage(),
                      ),
                    );
                  },
                  child: menuRow(
                    'Room Settings',
                    icon: Icons.settings_outlined,
                  ),
                ),
            ];
          },
          child: Padding(
            padding: const EdgeInsets.only(right: 10.0),
            child: Container(
              padding: const EdgeInsets.all(5),
              child: Row(
                spacing: 4,
                children: [
                  Text(
                    showCategories ? 'Categories' : 'Rooms',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Icon(Icons.more_vert_rounded),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  //
  // Body: search, tabs / categories / select bar, list
  //

  Widget roomsBody(ThemeProvider theme) {
    final roomsProvider = returnRoomsProvider(context: context);
    // Rebuild when bookings or room categories change.
    returnBookingRecordsProvider(context: context);
    returnRoomCategoriesProvider(context: context);

    final attUuid = attendantUuid;
    final rooms =
        roomsProvider
            .rooms()
            .where(
              (r) =>
                  attUuid == null || r.getAttendantUuids().contains(attUuid),
            )
            .toList();
    RoomStatus statusOf(RoomClass room) =>
        roomsProvider.statusOf(room).status;
    final visible = filterRooms(
      rooms: rooms,
      statusOf: statusOf,
      tab: showCategories ? RoomsTab.all : tab,
      search: searchController.text,
      categoryUuid: showCategories ? categoryUuid : null,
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
                  hint: 'Search Room Name',
                  controller: searchController,
                  lines: 1,
                  theme: theme,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(height: 15),
              SizedBox(
                width: double.infinity,
                child: _filterRow(theme, roomsProvider.isSelectRooms, visible),
              ),
              const SizedBox(height: 10),
              Expanded(child: _list(theme, rooms, visible)),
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

  Widget _filterRow(
    ThemeProvider theme,
    bool isSelecting,
    List<RoomClass> visible,
  ) {
    if (isSelecting) {
      final roomsProv = returnRoomsProvider(context: context);
      final visibleUuids = visible.map((r) => r.uuid).toList();
      final allSelected =
          visibleUuids.isNotEmpty &&
          visibleUuids.every(roomsProv.selectedRoomUuids.contains);
      return Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ProductSelectionActionButton(
                title: allSelected ? 'Deselect All' : 'Select All',
                icon:
                    allSelected
                        ? Icons.deselect_outlined
                        : Icons.select_all_rounded,
                color: theme.lightModeColor.prColor300,
                action: () {
                  if (allSelected) {
                    returnRoomsProvider().deselectRoomsBulk(visibleUuids);
                  } else {
                    returnRoomsProvider().selectRoomsBulk(visibleUuids);
                  }
                },
              ),
              ProductSelectionActionButton(
                title: 'Select Range',
                icon: Icons.linear_scale_rounded,
                color: theme.lightModeColor.prColor300,
                action: () async {
                  final range = await showSelectRangeDialog(
                    context: context,
                    theme: theme,
                    itemNames: visible.map((r) => r.name).toList(),
                    itemLabel: 'rooms',
                  );
                  if (range == null) return;
                  returnRoomsProvider().selectRoomsBulk(
                    visible
                        .sublist(range.start, range.end + 1)
                        .map((r) => r.uuid),
                  );
                },
              ),
              if (authorization(authorized: Authorizations().createRooms))
                ProductSelectionActionButton(
                  title: 'Duplicate',
                  icon: Icons.control_point_duplicate_rounded,
                  color: Colors.grey,
                  action: () => _confirmDuplicate(theme),
                ),
              if (authorization(authorized: Authorizations().updateRooms))
                ProductSelectionActionButton(
                  title: 'Edit Availability',
                  icon: Icons.event_available_outlined,
                  color: theme.lightModeColor.prColor300,
                  action: () => _confirmEditAvailability(theme),
                ),
              if (authorization(
                authorized: Authorizations().updateRoomHousekeeping,
              ))
                ProductSelectionActionButton(
                  title: 'Edit Housekeeping',
                  icon: Icons.cleaning_services_outlined,
                  color: theme.lightModeColor.prColor300,
                  action: () => _confirmEditHousekeeping(theme),
                ),
              if (authorization(authorized: Authorizations().deleteRooms))
                ProductSelectionActionButton(
                  title: 'Delete',
                  icon: Icons.delete_outline_rounded,
                  color: Colors.red.shade600,
                  action: () => _confirmDelete(theme),
                ),
              ProductSelectionActionButton(
                title: 'Cancel',
                icon: Icons.clear,
                color: Colors.grey,
                action: cancelSelection,
              ),
            ],
          ),
        ),
      );
    }
    if (showCategories) {
      final categories =
          returnRoomCategoriesProvider(context: context).categories();
      if (categories.isEmpty || categoryUuid == null) {
        return Center(
          child: Text(
            'No Room Categories Yet',
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              color: Colors.grey,
            ),
          ),
        );
      }
      return Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            spacing: 6,
            children:
                categories
                    .map(
                      (cat) => ProductFilterButtonCategory(
                        theme: theme,
                        title: cat.name,
                        uuid: cat.uuid,
                        currentSelected: categoryUuid!,
                        action: () => setState(() => categoryUuid = cat.uuid),
                      ),
                    )
                    .toList(),
          ),
        ),
      );
    }
    return Center(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 5,
          children:
              RoomsTab.values
                  .map(
                    (t) => ProductsFilterButton(
                      theme: theme,
                      title: t.label,
                      number: t.index,
                      currentSelected: tab.index,
                      length: visible.length,
                      action: () => setState(() => tab = t),
                    ),
                  )
                  .toList(),
        ),
      ),
    );
  }

  Widget _list(
    ThemeProvider theme,
    List<RoomClass> rooms,
    List<RoomClass> visible,
  ) {
    final roomsProvider = returnRoomsProvider(context: context);
    if (visible.isEmpty) {
      return RefreshIndicator(
        onRefresh: refreshRooms,
        color: theme.lightModeColor.prColor300,
        backgroundColor: Colors.white,
        child: ListView(
          children: [
            const SizedBox(height: 40),
            EmptyWidgetDisplayOnly(
              title: rooms.isEmpty ? 'No Rooms Yet' : 'No Rooms Found',
              subText:
                  rooms.isEmpty
                      ? 'Tap "Add Room" to add your first room.'
                      : 'No room matches this search or filter.',
              icon: Icons.hotel_rounded,
              theme: theme,
              height: 35,
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: refreshRooms,
      color: theme.lightModeColor.prColor300,
      backgroundColor: Colors.white,
      displacement: 10,
      child: ListView.builder(
        itemCount: visible.length,
        itemBuilder: (context, index) {
          final room = visible[index];
          final statusInfo = roomsProvider.statusOf(room);
          return RoomTile(
            room: room,
            status: statusInfo.status,
            overdue: statusInfo.isOverdue,
            awaitingCheckIn: statusInfo.awaitingCheckIn,
            theme: theme,
            isSelectMode: roomsProvider.isSelectRooms,
            isSelected: roomsProvider.selectedRoomUuids.contains(room.uuid),
            action: () {
              if (roomsProvider.isSelectRooms) {
                roomsProvider.selectRoom(room);
              } else {
                openRoomDetails(room);
              }
            },
            longPress: () {
              if (!authorization(authorized: Authorizations().deleteRooms) &&
                  !authorization(authorized: Authorizations().createRooms) &&
                  !authorization(authorized: Authorizations().updateRooms) &&
                  !authorization(
                    authorized: Authorizations().updateRoomHousekeeping,
                  )) {
                return;
              }
              if (!roomsProvider.isSelectRooms) {
                roomsProvider.toggleIsSelectRooms(true);
                setState(() => showCategories = false);
              }
              roomsProvider.selectRoom(room);
            },
          );
        },
      ),
    );
  }

  void _showNoneSelected(ThemeProvider theme) {
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: theme,
            title: 'No Rooms Selected',
            message: 'Select at least one room first.',
          ),
    );
  }

  void _confirmDelete(ThemeProvider theme) {
    final selected = returnRoomsProvider().selectedRooms();
    if (selected.isEmpty) {
      _showNoneSelected(theme);
      return;
    }
    confirmDeleteRooms(
      context: context,
      theme: theme,
      rooms: selected,
      fromSelection: true,
      setBusy: _setBusy,
    );
  }

  void _confirmDuplicate(ThemeProvider theme) {
    if (returnRoomsProvider().selectedRoomUuids.isEmpty) {
      _showNoneSelected(theme);
      return;
    }
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Duplicate Selected Rooms',
          message:
              'Copies of the selected rooms will be added to this shop with the same prices, settings, categories and departments. Are you sure you want to proceed?',
          action: () async {
            Navigator.of(confirmContext).pop();
            _setBusy(true);
            final res =
                await returnRoomsProvider().duplicateSelectedRooms();
            _setBusy(false);
            if (res == 0) _showError(theme, 'duplicating');
          },
        );
      },
    );
  }

  Future<void> _confirmEditAvailability(ThemeProvider theme) async {
    final rooms = returnRoomsProvider().selectedRooms();
    if (rooms.isEmpty) {
      _showNoneSelected(theme);
      return;
    }
    final noteController = TextEditingController();
    bool pickedAvailable = true;
    String? pickedNote;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final primary = theme.lightModeColor.prColor300;
            const options = [
              (true, 'Available', Icons.check_circle_outline_rounded),
              (false, 'Unavailable', Icons.block_outlined),
            ];
            return DialogTemplate(
              theme: theme,
              title: 'Edit Availability',
              message:
                  'Set availability for ${rooms.length} selected ${rooms.length == 1 ? 'room' : 'rooms'}.',
              actionButtonText: 'Save',
              cancelText: 'Cancel',
              cancelAction: () => Navigator.of(dialogCtx).pop(false),
              action: () {
                pickedNote = noteController.text.trim();
                Navigator.of(dialogCtx).pop(true);
              },
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  for (final opt in options)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap:
                          () => setDialogState(
                            () => pickedAvailable = opt.$1,
                          ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              pickedAvailable == opt.$1
                                  ? primary.withValues(alpha: 0.08)
                                  : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                pickedAvailable == opt.$1
                                    ? primary
                                    : Colors.grey.shade300,
                            width: pickedAvailable == opt.$1 ? 1.4 : 1,
                          ),
                        ),
                        child: Row(
                          spacing: 10,
                          children: [
                            Icon(
                              pickedAvailable == opt.$1
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 18,
                              color:
                                  pickedAvailable == opt.$1
                                      ? primary
                                      : Colors.grey.shade500,
                            ),
                            Icon(
                              opt.$3,
                              size: 18,
                              color:
                                  pickedAvailable == opt.$1
                                      ? primary
                                      : Colors.grey.shade700,
                            ),
                            Text(
                              opt.$2,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight:
                                    pickedAvailable == opt.$1
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  GeneralTextField(
                    title: 'Note (Optional)',
                    hint: 'Reason (applies when Unavailable)',
                    controller: noteController,
                    lines: 2,
                    theme: theme,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    Future.delayed(
      const Duration(milliseconds: 300),
      noteController.dispose,
    );
    if (ok != true || !mounted) return;
    _setBusy(true);
    final res = await returnRoomsProvider().setAvailabilityBulk(
      rooms,
      isAvailable: pickedAvailable,
      reason: pickedAvailable ? null : pickedNote,
    );
    _setBusy(false);
    if (res == 0) _showError(theme, 'updating');
  }

  Future<void> _confirmEditHousekeeping(ThemeProvider theme) async {
    final rooms = returnRoomsProvider().selectedRooms();
    if (rooms.isEmpty) {
      _showNoneSelected(theme);
      return;
    }
    int pickedStatus = RoomHousekeepingStatus.clean;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final primary = theme.lightModeColor.prColor300;
            const options = [
              (
                RoomHousekeepingStatus.clean,
                'Ready',
                Icons.check_circle_outline_rounded,
              ),
              (
                RoomHousekeepingStatus.dirty,
                'Needs Cleaning',
                Icons.cleaning_services_outlined,
              ),
              (
                RoomHousekeepingStatus.cleaning,
                'Cleaning',
                Icons.autorenew_rounded,
              ),
            ];
            return DialogTemplate(
              theme: theme,
              title: 'Edit Housekeeping',
              message:
                  'Set housekeeping status for ${rooms.length} selected ${rooms.length == 1 ? 'room' : 'rooms'}.',
              actionButtonText: 'Save',
              cancelText: 'Cancel',
              cancelAction: () => Navigator.of(dialogCtx).pop(false),
              action: () => Navigator.of(dialogCtx).pop(true),
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  for (final opt in options)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap:
                          () => setDialogState(
                            () => pickedStatus = opt.$1,
                          ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              pickedStatus == opt.$1
                                  ? primary.withValues(alpha: 0.08)
                                  : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                pickedStatus == opt.$1
                                    ? primary
                                    : Colors.grey.shade300,
                            width: pickedStatus == opt.$1 ? 1.4 : 1,
                          ),
                        ),
                        child: Row(
                          spacing: 10,
                          children: [
                            Icon(
                              pickedStatus == opt.$1
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 18,
                              color:
                                  pickedStatus == opt.$1
                                      ? primary
                                      : Colors.grey.shade500,
                            ),
                            Icon(
                              opt.$3,
                              size: 18,
                              color:
                                  pickedStatus == opt.$1
                                      ? primary
                                      : Colors.grey.shade700,
                            ),
                            Text(
                              opt.$2,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight:
                                    pickedStatus == opt.$1
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
    if (ok != true || !mounted) return;
    _setBusy(true);
    final res = await returnRoomsProvider().setHousekeepingStatusBulk(
      rooms,
      pickedStatus,
    );
    _setBusy(false);
    if (res == 0) _showError(theme, 'updating housekeeping for');
  }

  void _showError(ThemeProvider theme, String action) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) {
        return InfoAlert(
          theme: theme,
          title: 'An Error Occurred',
          message:
              'An error occurred while $action the selected rooms. Please try again.',
        );
      },
    );
  }
}
