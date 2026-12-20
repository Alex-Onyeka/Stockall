import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/number_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/helpers/item_department.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/add_room/components/multi_room_form.dart';
import 'package:stockall/pages/rooms/add_room/components/room_draft.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/components/room_multi_select_sheet.dart';
import 'package:stockall/pages/rooms/components/room_price_list_editor.dart';
import 'package:stockall/pages/rooms/room_categories/room_categories_page.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/item_image_service.dart';

// Add / Edit Room form shared by add_room_mobile.dart and
// add_room_desktop.dart. Kept simple like Add Services: no cost price,
// units, expiry date or low-quantity limit.
mixin AddRoomFormState<T extends StatefulWidget> on State<T> {
  // The room being edited, or null when adding.
  RoomClass? get editingRoom;

  late final String roomUuid = editingRoom?.uuid ?? uuidGen();
  late final TextEditingController nameController = TextEditingController(
    text: editingRoom?.name ?? '',
  );
  late final TextEditingController discountController =
      TextEditingController(
        text:
            editingRoom?.discount == null
                ? ''
                : formatLargeNumberDouble(editingRoom!.discount!),
      );
  late List<RoomPriceClass> prices = sortRoomPrices([
    ...?editingRoom?.getPrices(),
  ]);
  late bool manageAvailability = editingRoom?.manageAvailability ?? true;
  late bool setCustomPrice = editingRoom?.setCustomPrice ?? false;
  late bool isAvailable = editingRoom?.isAvailable ?? true;
  late List<String> categories = [...?editingRoom?.categories];
  late List<String> departments = editingRoom?.departmentUuids != null
      ? [...editingRoom!.departmentUuids!]
      : ItemDepartment.current().uuids;
  late TimeOfDay? customCheckInTime = editingRoom?.customCheckInTime;
  late TimeOfDay? customCheckOutTime = editingRoom?.customCheckOutTime;
  late List<ItemImageDraft> imageDrafts = _initialImageDrafts();

  String? _toDbTime(TimeOfDay? t) =>
      t == null
          ? null
          : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  List<ItemImageDraft> _initialImageDrafts() {
    final urls = editingRoom?.effectiveImageUrls ?? const <String>[];
    return [
      for (var i = 0; i < urls.length; i++)
        ItemImageDraft(
          id: uuidGen(),
          existingUrl: urls[i],
          isPrimary: i == 0,
        ),
    ];
  }
  bool isSaving = false;

  // "Add Multiple" (adding only): one card per room. The single form's
  // fields are kept meanwhile, so switching back restores them.
  bool addMultiple = false;
  List<RoomDraft> drafts = [];
  final ScrollController draftsScroll = ScrollController();

  bool get isEditing => editingRoom != null;

  String get pageTitle =>
      isEditing
          ? 'Edit Room'
          : addMultiple
          ? 'Add Rooms'
          : 'Add Room';

  bool get _manageDepartments =>
      returnShopProvider().userShop()?.manageDepartments == true;

  @override
  void dispose() {
    nameController.dispose();
    discountController.dispose();
    draftsScroll.dispose();
    for (final draft in drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  void _info(ThemeProvider theme, String title, String message) {
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(theme: theme, title: title, message: message),
    );
  }

  //
  // Save
  //

  Future<void> saveRoom(ThemeProvider theme) async {
    if (isSaving) return;
    final error = validateRoomForm(
      name: nameController.text,
      discountText: discountController.text,
    );
    if (error != null) {
      _info(theme, 'Check the Room', error);
      return;
    }
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: editingRoom == null ? 'Add Room?' : 'Save Changes?',
      message:
          editingRoom == null
              ? 'Are you sure you want to add this room?'
              : 'Are you sure you want to save the changes to this room?',
    );
    if (!ok || !mounted || isSaving) return;
    final discount = parseRoomAmount(discountController.text);
    setState(() => isSaving = true);
    final originalUrls = editingRoom?.effectiveImageUrls ?? const <String>[];
    final imageResult = await ItemImageService().syncItemImagesForSave(
      itemUuid: roomUuid,
      shopId: shopId(),
      isStorage: false,
      isRoom: true,
      drafts: imageDrafts,
      originalUrls: originalUrls,
    );
    final provider = returnRoomsProvider();
    final int res;
    if (editingRoom == null) {
      final staff = currentUser();
      res = await provider.createRoom(
        RoomClass(
          uuid: roomUuid,
          shopId: shopId(),
          name: nameController.text.trim(),
          pricesList: prices,
          setCustomPrice: setCustomPrice,
          discount: discount == 0 ? null : discount,
          manageAvailability: manageAvailability,
          isAvailable: isAvailable,
          categories: categories,
          departmentUuids: ItemDepartment.picked(departments).uuids,
          staffUuid: staff.userId,
          staffName: staff.name,
          createdAt: DateTime.now(),
          imageUrl: imageResult.primaryImageUrl,
          imageUrls: imageResult.imageUrls,
          bookingStartTimeString: _toDbTime(customCheckInTime),
          bookingEndTimeString: _toDbTime(customCheckOutTime),
        ),
      );
    } else {
      final room = editingRoom!.copyWith(
        name: nameController.text.trim(),
        pricesList: prices,
        setCustomPrice: setCustomPrice,
        manageAvailability: manageAvailability,
        isAvailable: isAvailable,
        categories: categories,
        departmentUuids: departments,
      );
      // Nullable fields copyWith can't clear.
      room.discount = discount == 0 ? null : discount;
      room.imageUrl = imageResult.primaryImageUrl;
      room.imageUrls = imageResult.imageUrls;
      room.bookingStartTimeString = _toDbTime(customCheckInTime);
      room.bookingEndTimeString = _toDbTime(customCheckOutTime);
      if (isAvailable) room.unavailableReason = null;
      res = await provider.updateRoom(room);
    }
    if (!mounted) return;
    setState(() => isSaving = false);
    if (res == 1) {
      Navigator.of(context).pop(true);
    } else {
      _info(
        theme,
        'An Error Occurred',
        'The room could not be saved. Please try again.',
      );
    }
  }

  //
  // Back (app bar arrow and system back)
  //

  Future<void> handleBack(ThemeProvider theme) async {
    if (addMultiple) {
      final filled = _filledDraftCount;
      if (filled > 0) {
        final ok = await confirmHotelAction(
          context: context,
          theme: theme,
          title: 'Leave Without Creating?',
          message:
              'The ${_roomsCount(filled)} you\'ve entered will be lost. Are you sure you want to leave?',
        );
        if (!ok || !mounted) return;
      }
    } else {
      final ok = await confirmHotelAction(
        context: context,
        theme: theme,
        title: isEditing ? 'Discard Changes?' : 'Leave Without Creating?',
        message:
            isEditing
                ? 'Your changes will not be saved if you exit. Are you sure you want to leave?'
                : 'Any room details you entered will not be saved if you exit. Are you sure you want to leave?',
      );
      if (!ok || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  //
  // Add Multiple
  //

  int get _filledDraftCount => drafts.where((d) => d.hasContent).length;

  String _roomsCount(int n) => '$n ${n == 1 ? 'room' : 'rooms'}';

  // Cards leave the tree this frame; their controllers go after it.
  void _disposeDraftsLater(Iterable<RoomDraft> removed) {
    final list = removed.toList();
    if (list.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final draft in list) {
        draft.dispose();
      }
    });
  }

  Future<void> toggleAddMultiple(ThemeProvider theme) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (isSaving) return;
    if (!addMultiple) {
      setState(() {
        addMultiple = true;
        if (drafts.isEmpty) drafts = [RoomDraft()];
      });
      return;
    }
    final filled = _filledDraftCount;
    if (filled > 0) {
      final ok = await confirmHotelAction(
        context: context,
        theme: theme,
        title: 'Add a Single Room?',
        message:
            'The ${_roomsCount(filled)} you\'ve entered will be cleared. Are you sure you want to switch to adding a single room?',
      );
      if (!ok || !mounted || !addMultiple) return;
    }
    final removed = drafts;
    setState(() {
      addMultiple = false;
      drafts = [];
    });
    _disposeDraftsLater(removed);
  }

  // The "+" under the last card: collapses previous cards, adds an empty
  // expanded card, scrolls to it and puts the cursor in its name.
  void addDraft() {
    for (final d in drafts) {
      d.isExpanded = false;
    }
    final draft = RoomDraft();
    setState(() => drafts = [...drafts, draft]);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !draftsScroll.hasClients) return;
      await draftsScroll.animateTo(
        draftsScroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      if (mounted && drafts.contains(draft)) draft.nameFocus.requestFocus();
    });
  }

  Future<void> removeDraft(ThemeProvider theme, RoomDraft draft) async {
    if (drafts.length <= 1 || isSaving) return;
    if (draft.hasContent) {
      final number = drafts.indexOf(draft) + 1;
      final ok = await confirmHotelAction(
        context: context,
        theme: theme,
        title: 'Remove Entry $number?',
        message:
            'Are you sure you want to remove Entry $number? What you entered for it will be lost.',
      );
      if (!ok || !mounted || !drafts.contains(draft)) return;
    }
    if (draft.nameFocus.hasFocus) draft.nameFocus.unfocus();
    setState(() => drafts = drafts.where((d) => d != draft).toList());
    _disposeDraftsLater([draft]);
  }

  // Validates every card, confirms, then creates the filled ones (blank
  // cards are skipped). New rooms start available, in the current
  // department, with no categories or discount.
  Future<void> createRooms(ThemeProvider theme) async {
    if (isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final provider = returnRoomsProvider();
    final error = validateRoomBatch(
      entries: drafts.map((d) => d.toEntry()).toList(),
      existingNames: provider.roomsMain.map((r) => r.name),
    );
    if (error != null) {
      _info(theme, 'Check the Rooms', error);
      return;
    }
    final filled = drafts.where((d) => d.hasContent).toList();
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Create Rooms?',
      message:
          'Are you sure you want to create ${_roomsCount(filled.length)}?',
    );
    if (!ok || !mounted || isSaving) return;
    setState(() => isSaving = true);
    final staff = currentUser();
    final now = DateTime.now();
    final rooms = [
      for (final draft in filled)
        RoomClass(
          uuid: draft.uuid,
          shopId: shopId(),
          name: draft.nameController.text.trim(),
          pricesList: draft.prices,
          setCustomPrice: draft.setCustomPrice,
          manageAvailability: draft.manageAvailability,
          isAvailable: true,
          categories: [],
          departmentUuids: ItemDepartment.current().uuids,
          staffUuid: staff.userId,
          staffName: staff.name,
          createdAt: now,
        ),
    ];
    final failed = await provider.createRooms(rooms);
    if (!mounted) return;
    if (failed.isEmpty) {
      setState(() => isSaving = false);
      Navigator.of(context).pop(true);
      return;
    }
    // Keep only the rooms that failed, so trying again doesn't create
    // the others twice.
    final removed = drafts.where((d) => !failed.contains(d.uuid)).toList();
    setState(() {
      isSaving = false;
      drafts = drafts.where((d) => failed.contains(d.uuid)).toList();
    });
    _disposeDraftsLater(removed);
    _info(
      theme,
      'An Error Occurred',
      '${_roomsCount(failed.length)} of ${rooms.length} could not be created. They are still on this page so you can try again.',
    );
  }

  Widget addMultipleSwitch(ThemeProvider theme) {
    return AddMultipleRoomsSwitch(
      theme: theme,
      value: addMultiple,
      onToggle: () => toggleAddMultiple(theme),
    );
  }

  Widget multiRoomList(
    ThemeProvider theme, {
    required EdgeInsets padding,
    double maxWidth = double.infinity,
  }) {
    return MultiRoomList(
      theme: theme,
      drafts: drafts,
      controller: draftsScroll,
      padding: padding,
      maxWidth: maxWidth,
      isSaving: isSaving,
      onAdd: addDraft,
      onRemove: (draft) => removeDraft(theme, draft),
      onCreate: () => createRooms(theme),
    );
  }

  //
  // Fields
  //

  Widget roomForm(ThemeProvider theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GeneralTextField(
          title: 'Room Name',
          hint: 'e.g. Room 101',
          controller: nameController,
          lines: 1,
          theme: theme,
        ),
        const SizedBox(height: 15),
        ItemImagePickerSection(
          itemUuid: roomUuid,
          itemName: nameController.text.trim(),
          drafts: imageDrafts,
          onDraftsChanged: (next) => setState(() => imageDrafts = next),
          ignoreItemImagesSetting: true,
        ),
        const SizedBox(height: 25),
        RoomPriceListEditor(
          theme: theme,
          roomUuid: roomUuid,
          prices: prices,
          onChanged: (p) => setState(() => prices = p),
        ),
        const SizedBox(height: 10),
        RoomCheckboxRow(
          theme: theme,
          title: 'Allow Stockall to Manage Room Availability?',
          lines: const [
            'When on, the room shows as Booked during a booking, can\'t be booked again for that time, and is Available again when the booking ends.',
            'When off, staff set Booked or Available themselves.',
          ],
          value: manageAvailability,
          onChanged: (v) => setState(() => manageAvailability = v),
        ),
        RoomCheckboxRow(
          theme: theme,
          title: 'Allow Custom Price?',
          lines: const [
            'When on, staff can type the amount for a booking instead of the calculated price.',
          ],
          value: setCustomPrice,
          onChanged: (v) => setState(() => setCustomPrice = v),
        ),
        const SizedBox(height: 20),
        _label(theme, 'Availability'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            _availabilityChip(theme, 'Available', true),
            _availabilityChip(theme, 'Unavailable', false),
          ],
        ),
        const SizedBox(height: 20),
        _roomTimesSection(theme),
        const SizedBox(height: 20),
        NumberTextField(
          title: 'Discount (%) (Optional)',
          hint: 'e.g. 10',
          controller: discountController,
          theme: theme,
        ),
        const SizedBox(height: 20),
        _pickerTile(
          theme,
          title: 'Room Categories (Optional)',
          text:
              categories.isEmpty
                  ? 'Select Room Categories'
                  : '(${categories.length}) ${categories.length == 1 ? 'Category' : 'Categories'} Selected',
          isSet: categories.isNotEmpty,
          onTap: () => _pickCategories(theme),
        ),
        if (_manageDepartments) ...[
          const SizedBox(height: 20),
          _pickerTile(
            theme,
            title: 'Department(s)',
            text:
                departments.isEmpty
                    ? 'Select Department(s)'
                    : '(${departments.length}) ${departments.length == 1 ? 'Department' : 'Departments'} Selected',
            isSet: departments.isNotEmpty,
            onTap: () => _pickDepartments(theme),
          ),
        ],
        const SizedBox(height: 35),
        MainButtonP(
          themeProvider: theme,
          text:
              isSaving
                  ? 'Saving...'
                  : isEditing
                  ? 'Update Room'
                  : 'Create Room',
          action: () => saveRoom(theme),
        ),
        const SizedBox(height: 20),
      ],
    );
  }

  Widget _label(ThemeProvider theme, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b2.fontSize,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _roomTimesSection(ThemeProvider theme) {
    final shop = returnShopProvider().userShop();
    final generalStart =
        shop?.effectiveBookingStartTime ?? const TimeOfDay(hour: 12, minute: 0);
    final generalEnd =
        shop?.effectiveBookingEndTime ?? const TimeOfDay(hour: 12, minute: 0);

    Widget timeRow({
      required String title,
      required TimeOfDay? custom,
      required TimeOfDay fallback,
      required VoidCallback onPick,
      required VoidCallback onClear,
    }) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
          color: Colors.white,
        ),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    custom != null
                        ? 'Room override (${formatTimeOfDay(custom)})'
                        : 'Using General Setting (${formatTimeOfDay(fallback)})',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            if (custom != null)
              TextButton(
                onPressed: onClear,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  'Clear',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
            InkWell(
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(6),
              onTap: onPick,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: theme.lightModeColor.prColor300),
                  color: theme.lightModeColor.prColor300.withValues(
                    alpha: 0.08,
                  ),
                ),
                child: Text(
                  custom != null ? formatTimeOfDay(custom) : 'Set Time',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                    color: theme.lightModeColor.prColor300,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        _label(theme, 'Check-In & Check-Out Time (Optional)'),
        Text(
          'Override the General Room Settings check-in or check-out time for this room.',
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            color: Colors.grey.shade600,
          ),
        ),
        timeRow(
          title: 'Check-In Time',
          custom: customCheckInTime,
          fallback: generalStart,
          onPick: () async {
            final picked = await myTimePickerAction(
              theme,
              context,
              initialTime: customCheckInTime ?? generalStart,
            );
            if (picked != null && mounted) {
              setState(() => customCheckInTime = picked);
            }
          },
          onClear: () => setState(() => customCheckInTime = null),
        ),
        timeRow(
          title: 'Check-Out Time',
          custom: customCheckOutTime,
          fallback: generalEnd,
          onPick: () async {
            final picked = await myTimePickerAction(
              theme,
              context,
              initialTime: customCheckOutTime ?? generalEnd,
            );
            if (picked != null && mounted) {
              setState(() => customCheckOutTime = picked);
            }
          },
          onClear: () => setState(() => customCheckOutTime = null),
        ),
      ],
    );
  }

  Widget _availabilityChip(ThemeProvider theme, String text, bool value) {
    final selected = isAvailable == value;
    return ChoiceChip(
      label: Text(text),
      selected: selected,
      showCheckmark: false,
      selectedColor:
          value ? theme.lightModeColor.prColor250 : Colors.grey.shade600,
      labelStyle: TextStyle(
        fontSize: theme.mobileTexts.b3.fontSize,
        color: selected ? Colors.white : null,
      ),
      onSelected: (_) => setState(() => isAvailable = value),
    );
  }

  Widget _pickerTile(
    ThemeProvider theme, {
    required String title,
    required String text,
    required bool isSet,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        Text(title, style: theme.mobileTexts.b3.textStyleBold),
        InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(
                color:
                    isSet ? theme.lightModeColor.prColor300 : Colors.grey,
                width: isSet ? 1.3 : 1,
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b2.fontSize,
                      fontWeight: isSet ? FontWeight.bold : null,
                      color: isSet ? null : Colors.grey.shade500,
                    ),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickCategories(ThemeProvider theme) async {
    final result = await showRoomMultiSelectSheet(
      context: context,
      title: 'Room Categories',
      subtitle: 'Select Room Category(s)',
      options:
          () =>
              returnRoomCategoriesProvider()
                  .categories()
                  .map((c) => RoomSelectOption(uuid: c.uuid, name: c.name))
                  .toList(),
      selected: categories,
      emptyTitle: 'No Room Categories',
      emptyText: 'Tap "Manage Categories" to add one, e.g. Top Floor.',
      manageText: 'Manage Categories',
      onManage:
          (sheetContext) => Navigator.of(sheetContext).push(
            MaterialPageRoute(builder: (_) => const RoomCategoriesPage()),
          ),
    );
    if (result != null && mounted) setState(() => categories = result);
  }

  Future<void> _pickDepartments(ThemeProvider theme) async {
    final result = await showRoomMultiSelectSheet(
      context: context,
      title: 'Departments',
      subtitle: 'Select Room Department(s)',
      options:
          () =>
              returnDepartmentProvider().departments
                  .map((d) => RoomSelectOption(uuid: d.uuid, name: d.name))
                  .toList(),
      selected: departments,
      emptyTitle: 'No Departments',
      emptyText: 'You currently do not have any departments available.',
    );
    if (result != null && mounted) setState(() => departments = result);
  }
}
