import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/number_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/components/room_multi_select_sheet.dart';
import 'package:stockall/pages/rooms/components/room_price_dialog.dart';
import 'package:stockall/pages/rooms/room_categories/room_categories_page.dart';
import 'package:stockall/providers/theme_provider.dart';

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
      : _defaultDepartments();
  bool isSaving = false;

  bool get isEditing => editingRoom != null;

  // A new room starts in the current department, if one is selected.
  List<String> _defaultDepartments() {
    final dept = returnDepartmentProvider().currentDepartment();
    return dept == null ? [] : [dept.uuid];
  }

  bool get _manageDepartments =>
      returnShopProvider().userShop()?.manageDepartments == true;

  @override
  void dispose() {
    nameController.dispose();
    discountController.dispose();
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
          departmentUuids: departments,
          staffUuid: staff.userId,
          staffName: staff.name,
          createdAt: DateTime.now(),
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
        const SizedBox(height: 25),
        _pricesSection(theme),
        const SizedBox(height: 10),
        _toggleRow(
          theme,
          title: 'Allow Stockall to Manage Room Availability?',
          lines: const [
            'When on, the room shows as Booked during a booking, can\'t be booked again for that time, and is Available again when the booking ends.',
            'When off, staff set Booked or Available themselves.',
          ],
          value: manageAvailability,
          onChanged: (v) => setState(() => manageAvailability = v),
        ),
        _toggleRow(
          theme,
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

  Widget _pricesSection(ThemeProvider theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _label(theme, 'Prices'),
            TextButton.icon(
              onPressed: () => _editPrice(),
              icon: const Icon(Icons.add, size: 18),
              label: Text(
                'Add Price',
                style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              ),
            ),
          ],
        ),
        Text(
          'Hourly, daily, weekly and monthly prices, each optional, plus custom named prices (e.g. a promo).',
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        if (prices.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Text(
              'No prices yet. Add at least one so bookings can be priced automatically.',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              children: [
                for (var i = 0; i < prices.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, color: Colors.grey.shade300),
                  _priceRow(theme, prices[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _priceRow(ThemeProvider theme, RoomPriceClass price) {
    final subtitle =
        price.isCustom
            ? 'Custom price, one amount per booking'
            : (price.name ?? RoomPriceUnit.label(price.unit));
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
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: theme.mobileTexts.b4.fontSize),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${formatMoneyMid(amount: price.priceValue, context: context)}${price.isCustom ? '' : roomPriceSuffix(price)}',
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
              color: theme.lightModeColor.prColor300,
            ),
          ),
          IconButton(
            tooltip: 'Edit Price',
            mouseCursor: SystemMouseCursors.click,
            onPressed: () => _editPrice(price: price),
            icon: const Icon(Icons.edit_outlined, size: 18),
          ),
          IconButton(
            tooltip: 'Remove Price',
            mouseCursor: SystemMouseCursors.click,
            onPressed:
                () => setState(
                  () => prices = removeRoomPrice(prices, price.uuid),
                ),
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: Colors.red.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editPrice({RoomPriceClass? price}) async {
    final result = await showRoomPriceDialog(
      context: context,
      roomUuid: roomUuid,
      currentPrices: prices,
      price: price,
    );
    if (result != null && mounted) {
      setState(() => prices = upsertRoomPrice(prices, result));
    }
  }

  Widget _toggleRow(
    ThemeProvider theme, {
    required String title,
    required List<String> lines,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 20.0),
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () {
          onChanged(!value);
          FocusManager.instance.primaryFocus?.unfocus();
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b1.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (final line in lines)
                    Text(
                      line,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                      ),
                    ),
                ],
              ),
            ),
            Checkbox(
              activeColor: theme.lightModeColor.secColor100,
              value: value,
              onChanged: (v) {
                onChanged(v ?? false);
                FocusManager.instance.primaryFocus?.unfocus();
              },
            ),
          ],
        ),
      ),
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
