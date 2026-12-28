import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_room_reports/room_report.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/pages/sales/make_sales/page2/components/set_custom_receipt_created_date_widget.dart';
import 'package:stockall/providers/theme_provider.dart';

void _disposeLater(TextEditingController controller) {
  Future<void>.delayed(
    const Duration(milliseconds: 500),
    controller.dispose,
  );
}

/// Opens a dialog to create (or edit) a Room Report.
/// - When [booking] is provided, the report is automatically linked to that
///   booking, room, and customer.
/// - When only [room] is provided, the room is pre-selected; if that room has
///   an active booking, staff can optionally link it or leave it standalone.
/// - When neither is provided (e.g. from the All Room Reports page), staff can
///   pick any room in the business.
Future<RoomReport?> showCreateOrEditRoomReportDialog({
  required BuildContext context,
  required ThemeProvider theme,
  RoomClass? room,
  BookingRecord? booking,
  RoomReport? existing,
}) async {
  final isEdit = existing != null;
  final titleController = TextEditingController(
    text: existing?.title ?? '',
  );
  final messageController = TextEditingController(
    text: existing?.message ?? '',
  );

  String? selectedRoomUuid =
      existing?.roomUuid ?? booking?.roomUuid ?? room?.uuid;
  String? selectedRoomName =
      existing?.roomName ?? booking?.roomName ?? room?.name;

  // Check if the pre-selected room currently has an active booking when
  // opened from Room Details (without an explicit booking).
  BookingRecord? activeRoomBooking;
  if (booking == null &&
      !isEdit &&
      selectedRoomUuid != null) {
    final now = DateTime.now();
    activeRoomBooking =
        returnBookingRecordsProvider()
            .bookingsForRoom(selectedRoomUuid)
            .where(
              (b) =>
                  b.holdsRoom &&
                  b.checkedInAt != null &&
                  !b.end.isBefore(now),
            )
            .firstOrNull;
  }

  bool linkActiveBooking = booking != null;
  String? selectedCustomerUuid = existing?.customerUuid;
  String? selectedCustomerName = existing?.customerName;
  String? selectedCustomerPhone = existing?.customerPhone;

  final initialReportTime =
      existing?.reportTime ?? DateTime.now();
  DateTime reportDate = DateTime(
    initialReportTime.year,
    initialReportTime.month,
    initialReportTime.day,
  );
  TimeOfDay reportTimeOfDay = TimeOfDay.fromDateTime(
    initialReportTime,
  );
  bool isSaving = false;

  final bool roomLocked =
      isEdit || booking != null || room != null;

  double maxBodyHeight(BuildContext ctx) {
    final mq = MediaQuery.of(ctx);
    final isMobile = screenWidth(ctx) < mobileScreen;
    final safe =
        mq.size.height -
        mq.padding.top -
        mq.padding.bottom -
        mq.viewInsets.bottom;
    return isMobile
        ? (safe - 260).clamp(160.0, 520.0)
        : (safe - 250).clamp(220.0, 620.0);
  }

  Future<RoomClass?> pickRoom(BuildContext hostCtx) async {
    final searchCtrl = TextEditingController();
    final allRooms = List<RoomClass>.from(
      returnRoomsProvider().roomsMain,
    )..sort(
      (a, b) => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    );

    final picked = await showDialog<RoomClass>(
      context: hostCtx,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered =
                allRooms.where((r) {
                  if (q.isEmpty) return true;
                  return r.name.toLowerCase().contains(q);
                }).toList();

            return DialogTemplate(
              theme: theme,
              title: 'Select Room',
              message:
                  'Choose the room this report is about.',
              showBottomActionButtons: false,
              topLeftWidget: IconButton(
                tooltip: 'Close',
                onPressed:
                    () => Navigator.of(pickerCtx).pop(),
                icon: const Icon(Icons.clear, size: 20),
              ),
              action: () {},
              widget: SizedBox(
                width: 440,
                height: (maxBodyHeight(pickerCtx) - 10)
                    .clamp(180.0, 600.0),
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      GeneralTextfieldOnly(
                        hint: 'Search room...',
                        controller: searchCtrl,
                        lines: 1,
                        theme: theme,
                        autoFocus: false,
                        onChanged:
                            (_) => setPickerState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child:
                            filtered.isEmpty
                                ? Center(
                                  child: Text(
                                    'No rooms found.',
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                      color:
                                          Colors
                                              .grey
                                              .shade600,
                                    ),
                                  ),
                                )
                                : ListView.separated(
                                  itemCount:
                                      filtered.length,
                                  separatorBuilder:
                                      (_, _) => Divider(
                                        height: 1,
                                        color:
                                            Colors
                                                .grey
                                                .shade200,
                                      ),
                                  itemBuilder: (_, i) {
                                    final r = filtered[i];
                                    final isSel =
                                        r.uuid ==
                                        selectedRoomUuid;
                                    return Material(
                                      type:
                                          MaterialType
                                              .transparency,
                                      child: ListTile(
                                        dense: true,
                                        onTap:
                                            () =>
                                                Navigator.of(
                                                  pickerCtx,
                                                ).pop(r),
                                        title: Text(
                                          r.name,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b3
                                                    .fontSize,
                                            fontWeight:
                                                isSel
                                                    ? FontWeight
                                                        .bold
                                                    : FontWeight
                                                        .w500,
                                          ),
                                        ),
                                        trailing:
                                            isSel
                                                ? const Icon(
                                                  Icons
                                                      .check,
                                                  size: 18,
                                                )
                                                : null,
                                      ),
                                    );
                                  },
                                ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    _disposeLater(searchCtrl);
    return picked;
  }

  Future<({bool chosen, TempCustomersClass? customer})?>
  pickCustomer(BuildContext hostCtx) async {
    final customerProvider = returnCustomers(
      hostCtx,
      listen: false,
    );
    if (customerProvider.customers.isEmpty) {
      await customerProvider.fetchCustomersOffline();
    }
    if (!hostCtx.mounted) return null;

    final searchCtrl = TextEditingController();
    final allCustomers = List<TempCustomersClass>.from(
      customerProvider.customers,
    )..sort(
      (a, b) => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    );

    final picked = await showDialog<
      ({bool chosen, TempCustomersClass? customer})
    >(
      context: hostCtx,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered =
                allCustomers.where((c) {
                  if (q.isEmpty) return true;
                  return c.name.toLowerCase().contains(q) ||
                      c.phone.toLowerCase().contains(q);
                }).toList();

            return DialogTemplate(
              theme: theme,
              title: 'Select Customer',
              message:
                  'Optional: link a customer to this room report.',
              showBottomActionButtons: false,
              topLeftWidget: IconButton(
                tooltip: 'Close',
                onPressed:
                    () => Navigator.of(pickerCtx).pop(),
                icon: const Icon(Icons.clear, size: 20),
              ),
              action: () {},
              widget: SizedBox(
                width: 440,
                height: (maxBodyHeight(pickerCtx) - 10)
                    .clamp(180.0, 600.0),
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      GeneralTextfieldOnly(
                        hint:
                            'Search customer by name or phone...',
                        controller: searchCtrl,
                        lines: 1,
                        theme: theme,
                        autoFocus: false,
                        onChanged:
                            (_) => setPickerState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView.separated(
                          itemCount: filtered.length + 1,
                          separatorBuilder:
                              (_, _) => Divider(
                                height: 1,
                                color: Colors.grey.shade200,
                              ),
                          itemBuilder: (_, i) {
                            if (i == 0) {
                              final isSel =
                                  selectedCustomerUuid ==
                                  null;
                              return Material(
                                type:
                                    MaterialType
                                        .transparency,
                                child: ListTile(
                                  dense: true,
                                  onTap:
                                      () => Navigator.of(
                                        pickerCtx,
                                      ).pop((
                                        chosen: true,
                                        customer: null,
                                      )),
                                  title: Text(
                                    'None (Optional)',
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                      fontWeight:
                                          isSel
                                              ? FontWeight
                                                  .bold
                                              : FontWeight
                                                  .w500,
                                    ),
                                  ),
                                  trailing:
                                      isSel
                                          ? const Icon(
                                            Icons.check,
                                            size: 18,
                                          )
                                          : null,
                                ),
                              );
                            }
                            final c = filtered[i - 1];
                            final isSel =
                                c.uuid ==
                                selectedCustomerUuid;
                            return Material(
                              type:
                                  MaterialType.transparency,
                              child: ListTile(
                                dense: true,
                                onTap:
                                    () => Navigator.of(
                                      pickerCtx,
                                    ).pop((
                                      chosen: true,
                                      customer: c,
                                    )),
                                title: Text(
                                  c.name,
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        isSel
                                            ? FontWeight
                                                .bold
                                            : FontWeight
                                                .w500,
                                  ),
                                ),
                                subtitle:
                                    c.phone
                                            .trim()
                                            .isNotEmpty
                                        ? Text(
                                          c.phone.trim(),
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b4
                                                    .fontSize,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade600,
                                          ),
                                        )
                                        : null,
                                trailing:
                                    isSel
                                        ? const Icon(
                                          Icons.check,
                                          size: 18,
                                        )
                                        : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    _disposeLater(searchCtrl);
    return picked;
  }

  final saved = await showDialog<RoomReport>(
    context: context,
    barrierDismissible: false,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final BookingRecord? linkedBooking =
              booking ??
              (linkActiveBooking
                  ? activeRoomBooking
                  : null);
          final bool hasExistingBooking =
              isEdit && existing.hasBooking;
          final bool showCustomerPicker =
              linkedBooking == null && !hasExistingBooking;

          DateTime resolvedReportDateTime() => DateTime(
            reportDate.year,
            reportDate.month,
            reportDate.day,
            reportTimeOfDay.hour,
            reportTimeOfDay.minute,
          );

          return DialogTemplate(
            theme: theme,
            title:
                isEdit
                    ? 'Edit Room Report'
                    : 'Create Room Report',
            message:
                selectedRoomName != null
                    ? 'Record a room report for $selectedRoomName.'
                    : 'Record a report or issue for a room.',
            actionButtonText:
                isSaving
                    ? 'Saving...'
                    : (isEdit
                        ? 'Save Changes'
                        : 'Save Report'),
            cancelText: 'Cancel',
            cancelAction:
                isSaving
                    ? () {}
                    : () => Navigator.of(dialogCtx).pop(),
            action: () async {
              if (isSaving) return;
              if (selectedRoomUuid == null ||
                  selectedRoomUuid!.isEmpty) {
                showDialog(
                  context: dialogCtx,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Select Room',
                        message:
                            'Please select a room for this report.',
                      ),
                );
                return;
              }
              if (titleController.text.trim().isEmpty) {
                showDialog(
                  context: dialogCtx,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Title Required',
                        message:
                            'Enter a short title for this report.',
                      ),
                );
                return;
              }
              if (messageController.text.trim().isEmpty) {
                showDialog(
                  context: dialogCtx,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Message Required',
                        message:
                            'Enter the report details/message.',
                      ),
                );
                return;
              }

              setDialogState(() => isSaving = true);
              final resolvedTime = resolvedReportDateTime();
              if (isEdit) {
                final updated = existing.copyWith(
                  title: titleController.text.trim(),
                  message: messageController.text.trim(),
                  reportTime: resolvedTime,
                  clearCustomer:
                      showCustomerPicker &&
                      selectedCustomerUuid == null,
                  customerUuid:
                      showCustomerPicker
                          ? selectedCustomerUuid
                          : existing.customerUuid,
                  customerName:
                      showCustomerPicker
                          ? selectedCustomerName
                          : existing.customerName,
                  customerPhone:
                      showCustomerPicker
                          ? selectedCustomerPhone
                          : existing.customerPhone,
                );
                final res =
                    await returnRoomReportsProvider()
                        .updateReport(updated);
                if (!dialogCtx.mounted) return;
                setDialogState(() => isSaving = false);
                if (res != 1) {
                  showDialog(
                    context: dialogCtx,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'Failed',
                          message:
                              'Could not update room report.',
                        ),
                  );
                  return;
                }
                Navigator.of(dialogCtx).pop(updated);
              } else {
                final created =
                    await returnRoomReportsProvider()
                        .createReport(
                          roomUuid: selectedRoomUuid!,
                          roomName:
                              selectedRoomName ?? 'Room',
                          title:
                              titleController.text.trim(),
                          message:
                              messageController.text.trim(),
                          reportTime: resolvedTime,
                          bookingUuid: linkedBooking?.uuid,
                          customerUuid:
                              linkedBooking != null
                                  ? linkedBooking
                                      .customerUuid
                                  : selectedCustomerUuid,
                          customerName:
                              linkedBooking != null
                                  ? bookingCustomerText(
                                    linkedBooking,
                                  )
                                  : selectedCustomerName,
                          customerPhone:
                              linkedBooking != null
                                  ? linkedBooking
                                      .customerPhone
                                  : selectedCustomerPhone,
                          departmentUuid:
                              linkedBooking?.departmentUuid,
                          departmentName:
                              linkedBooking?.departmentName,
                        );
                if (!dialogCtx.mounted) return;
                setDialogState(() => isSaving = false);
                if (created == null) {
                  showDialog(
                    context: dialogCtx,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'Failed',
                          message:
                              'Could not save room report.',
                        ),
                  );
                  return;
                }
                Navigator.of(dialogCtx).pop(created);
              }
            },
            widget: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 480,
                maxHeight: maxBodyHeight(dialogCtx),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    // Room selector (clickable when not locked)
                    Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          'Room',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius:
                                BorderRadius.circular(6),
                            onTap:
                                roomLocked
                                    ? null
                                    : () async {
                                      final r =
                                          await pickRoom(
                                            dialogCtx,
                                          );
                                      if (r == null ||
                                          !dialogCtx
                                              .mounted) {
                                        return;
                                      }
                                      setDialogState(() {
                                        selectedRoomUuid =
                                            r.uuid;
                                        selectedRoomName =
                                            r.name;
                                      });
                                    },
                            child: Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                              decoration: BoxDecoration(
                                color:
                                    roomLocked
                                        ? Colors
                                            .grey
                                            .shade100
                                        : Colors.white,
                                borderRadius:
                                    BorderRadius.circular(
                                      6,
                                    ),
                                border: Border.all(
                                  color:
                                      Colors.grey.shade300,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons
                                        .meeting_room_outlined,
                                    size: 18,
                                    color:
                                        theme
                                            .lightModeColor
                                            .prColor300,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      selectedRoomName ??
                                          'Select a room',
                                      maxLines: 1,
                                      overflow:
                                          TextOverflow
                                              .ellipsis,
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b3
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.w600,
                                        color:
                                            selectedRoomName !=
                                                    null
                                                ? Colors
                                                    .black87
                                                : Colors
                                                    .grey
                                                    .shade500,
                                      ),
                                    ),
                                  ),
                                  if (!roomLocked)
                                    const Icon(
                                      Icons
                                          .keyboard_arrow_down_rounded,
                                      size: 20,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Linked booking badge or optional active booking toggle
                    if (booking != null)
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: theme
                              .lightModeColor
                              .prColor300
                              .withValues(alpha: 0.06),
                          borderRadius:
                              BorderRadius.circular(8),
                          border: Border.all(
                            color: theme
                                .lightModeColor
                                .prColor300
                                .withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          spacing: 8,
                          children: [
                            Icon(
                              Icons
                                  .bookmark_outline_rounded,
                              size: 17,
                              color:
                                  theme
                                      .lightModeColor
                                      .prColor300,
                            ),
                            Expanded(
                              child: Text(
                                'Linked Booking · ${bookingCustomerText(booking)}'
                                '${booking.customerPhone?.trim().isNotEmpty == true ? ' (${booking.customerPhone!.trim()})' : ''}',
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.w600,
                                  color:
                                      theme
                                          .lightModeColor
                                          .prColor300,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (!isEdit &&
                        activeRoomBooking != null)
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius:
                              BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.grey.shade300,
                          ),
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          child: CheckboxListTile(
                            dense: true,
                            contentPadding:
                                const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                            activeColor:
                                theme
                                    .lightModeColor
                                    .prColor300,
                            title: Text(
                              'Link to active booking',
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b3
                                        .fontSize,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Guest: ${bookingCustomerText(activeRoomBooking)}',
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            value: linkActiveBooking,
                            onChanged:
                                (v) => setDialogState(
                                  () =>
                                      linkActiveBooking =
                                          v ?? false,
                                ),
                          ),
                        ),
                      ),
                    // Optional Customer selector when no booking is linked
                    if (showCustomerPicker)
                      Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Text(
                            'Customer (Optional)',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(6),
                              onTap: () async {
                                final res =
                                    await pickCustomer(
                                      dialogCtx,
                                    );
                                if (res == null ||
                                    !res.chosen ||
                                    !dialogCtx.mounted) {
                                  return;
                                }
                                setDialogState(() {
                                  selectedCustomerUuid =
                                      res.customer?.uuid;
                                  selectedCustomerName =
                                      res.customer?.name;
                                  selectedCustomerPhone =
                                      res.customer?.phone;
                                });
                              },
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius:
                                      BorderRadius.circular(
                                        6,
                                      ),
                                  border: Border.all(
                                    color:
                                        Colors
                                            .grey
                                            .shade300,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons
                                          .person_outline_rounded,
                                      size: 18,
                                      color:
                                          Colors
                                              .grey
                                              .shade700,
                                    ),
                                    const SizedBox(
                                      width: 8,
                                    ),
                                    Expanded(
                                      child: Text(
                                        selectedCustomerName
                                                    ?.trim()
                                                    .isNotEmpty ==
                                                true
                                            ? '${selectedCustomerName!.trim()}${selectedCustomerPhone?.trim().isNotEmpty == true ? ' (${selectedCustomerPhone!.trim()})' : ''}'
                                            : 'None (Optional)',
                                        maxLines: 1,
                                        overflow:
                                            TextOverflow
                                                .ellipsis,
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b3
                                                  .fontSize,
                                          fontWeight:
                                              selectedCustomerName !=
                                                      null
                                                  ? FontWeight
                                                      .w600
                                                  : FontWeight
                                                      .w500,
                                          color:
                                              selectedCustomerName !=
                                                      null
                                                  ? Colors
                                                      .black87
                                                  : Colors
                                                      .grey
                                                      .shade500,
                                        ),
                                      ),
                                    ),
                                    if (selectedCustomerName !=
                                        null)
                                      InkWell(
                                        borderRadius:
                                            BorderRadius.circular(
                                              12,
                                            ),
                                        onTap: () {
                                          setDialogState(() {
                                            selectedCustomerUuid =
                                                null;
                                            selectedCustomerName =
                                                null;
                                            selectedCustomerPhone =
                                                null;
                                          });
                                        },
                                        child: Padding(
                                          padding:
                                              const EdgeInsets.all(
                                                2,
                                              ),
                                          child: Icon(
                                            Icons
                                                .close_rounded,
                                            size: 16,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade600,
                                          ),
                                        ),
                                      )
                                    else
                                      const Icon(
                                        Icons
                                            .keyboard_arrow_down_rounded,
                                        size: 20,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    // Title field (GeneralTextField)
                    GeneralTextField(
                      title: 'Title',
                      hint: 'e.g. Broken bathroom window',
                      controller: titleController,
                      minLines: 1,
                      lines: 1,
                      autoFocus: false,
                      theme: theme,
                    ),
                    // Message field (GeneralTextField, minLines: 2, maxLines: 4)
                    GeneralTextfieldOnly(
                      // title: 'Report Details / Message',
                      hint:
                          'Describe what happened or what needs attention...',
                      controller: messageController,
                      textInputAction:
                          TextInputAction.newline,
                      minLines: 2,
                      lines: 4,
                      autoFocus: false,
                      theme: theme,
                    ),
                    // Date & Time picker (same widget as Admin Booking Edit)
                    Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          'Date & Time:',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SetCustomReceiptCreatedDateWidget(
                          ignorePermission: true,
                          allowClear: false,
                          customDate: reportDate,
                          timeOfDay: reportTimeOfDay,
                          onDateChanged: (date) {
                            if (date != null) {
                              setDialogState(
                                () => reportDate = date,
                              );
                            }
                          },
                          onTimeChanged: (time) {
                            if (time != null) {
                              setDialogState(
                                () =>
                                    reportTimeOfDay = time,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );

  _disposeLater(titleController);
  _disposeLater(messageController);
  return saved;
}

/// Shows full details of a [RoomReport], with Edit, Delete, and optional
/// "View Booking" actions.
Future<void> showRoomReportDetailDialog({
  required BuildContext context,
  required ThemeProvider theme,
  required RoomReport report,
}) async {
  final canEdit = authorization(
    authorized: Authorizations().createRoomReport,
  );
  final canDelete = authorization(
    authorized: Authorizations().deleteRoomReport,
  );

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      final live =
          returnRoomReportsProvider(
            context: dialogCtx,
          ).reportByUuid(report.uuid) ??
          report;
      final linkedBooking =
          live.hasBooking
              ? returnBookingRecordsProvider()
                  .bookingByUuid(live.bookingUuid!)
              : null;

      return DialogTemplate(
        theme: theme,
        title: live.title,
        message:
            '${live.roomName} · ${formatDateWithTime(live.reportTime)}',
        showBottomActionButtons: false,
        topLeftWidget: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.of(dialogCtx).pop(),
          icon: const Icon(Icons.clear, size: 20),
        ),
        topRightWidget:
            (canEdit || canDelete)
                ? PopupMenuButton<String>(
                  color: Colors.white,
                  icon: const Icon(
                    Icons.more_vert,
                    size: 20,
                  ),
                  onSelected: (val) async {
                    if (val == 'edit') {
                      Navigator.of(dialogCtx).pop();
                      if (context.mounted) {
                        await showCreateOrEditRoomReportDialog(
                          context: context,
                          theme: theme,
                          existing: live,
                        );
                      }
                    } else if (val == 'delete') {
                      final ok = await showDialog<bool>(
                        context: dialogCtx,
                        builder:
                            (
                              confirmCtx,
                            ) => ConfirmationAlert(
                              theme: theme,
                              title: 'Delete Room Report?',
                              message:
                                  'Are you sure you want to delete "${live.title}" for ${live.roomName}?',
                              action:
                                  () => Navigator.of(
                                    confirmCtx,
                                  ).pop(true),
                            ),
                      );
                      if (ok == true) {
                        await returnRoomReportsProvider()
                            .deleteReport(live);
                        if (dialogCtx.mounted) {
                          Navigator.of(dialogCtx).pop();
                        }
                      }
                    }
                  },
                  itemBuilder:
                      (_) => [
                        if (canEdit)
                          PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              spacing: 8,
                              children: [
                                const Icon(
                                  Icons.edit_outlined,
                                  size: 16,
                                ),
                                Text(
                                  'Edit Report',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (canDelete)
                          PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              spacing: 8,
                              children: [
                                Icon(
                                  Icons.delete_outline,
                                  size: 16,
                                  color:
                                      Colors.red.shade700,
                                ),
                                Text(
                                  'Delete Report',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    color:
                                        Colors.red.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                )
                : null,
        action: () {},
        widget: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.grey.shade200,
                    ),
                  ),
                  child: Text(
                    live.message,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      height: 1.4,
                      color: Colors.black87,
                    ),
                  ),
                ),
                _ReportDetailRow(
                  label: 'Room',
                  value: live.roomName,
                  theme: theme,
                ),
                _ReportDetailRow(
                  label: 'Date & Time',
                  value: formatDateWithTime(
                    live.reportTime,
                  ),
                  theme: theme,
                ),
                _ReportDetailRow(
                  label: 'Reported By',
                  value:
                      live.staffName?.trim().isNotEmpty ==
                              true
                          ? live.staffName!.trim()
                          : '-',
                  theme: theme,
                ),
                if (live.customerName?.trim().isNotEmpty ==
                    true)
                  _ReportDetailRow(
                    label: 'Customer',
                    value:
                        '${live.customerName!.trim()}'
                        '${live.customerPhone?.trim().isNotEmpty == true ? ' (${live.customerPhone!.trim()})' : ''}',
                    theme: theme,
                  ),
                if (live.departmentName
                        ?.trim()
                        .isNotEmpty ==
                    true)
                  _ReportDetailRow(
                    label: 'Department',
                    value: live.departmentName!.trim(),
                    theme: theme,
                  ),
                if (linkedBooking != null)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.of(dialogCtx).pop();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => BookingDetailsPage(
                                  bookingUuid:
                                      linkedBooking.uuid,
                                ),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.open_in_new_rounded,
                        size: 16,
                      ),
                      label: Text(
                        'View Booking',
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _ReportDetailRow extends StatelessWidget {
  final String label;
  final String value;
  final ThemeProvider theme;

  const _ReportDetailRow({
    required this.label,
    required this.value,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: Colors.grey.shade600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}

/// Reusable section card embedded inside Room Details and Booking Details.
class RoomReportsSectionCard extends StatelessWidget {
  final ThemeProvider theme;
  final RoomClass? room;
  final BookingRecord? booking;
  final VoidCallback? onViewAll;

  const RoomReportsSectionCard({
    super.key,
    required this.theme,
    this.room,
    this.booking,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final canView = authorization(
      authorized: Authorizations().viewRoomReports,
    );
    final canCreate = authorization(
      authorized: Authorizations().createRoomReport,
    );
    if (!canView && !canCreate)
      return const SizedBox.shrink();

    final provider = returnRoomReportsProvider(
      context: context,
    );
    final List<RoomReport> reports =
        booking != null
            ? provider.reportsForBooking(booking!.uuid)
            : (room != null
                ? provider.reportsForRoom(room!.uuid)
                : const <RoomReport>[]);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Room Reports (${reports.length})',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            if (canView &&
                onViewAll != null &&
                reports.isNotEmpty)
              TextButton(
                onPressed: onViewAll,
                child: Text(
                  'View All',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (canCreate)
              TextButton.icon(
                onPressed: () async {
                  await showCreateOrEditRoomReportDialog(
                    context: context,
                    theme: theme,
                    room: room,
                    booking: booking,
                  );
                },
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  'Add Report',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (!canView)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.grey.shade200,
              ),
            ),
            child: Text(
              'Tap "Add Report" to submit an issue or incident report.',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          )
        else if (reports.isEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.grey.shade200,
              ),
            ),
            child: Text(
              booking != null
                  ? 'No reports recorded for this booking yet.'
                  : 'No reports recorded for this room yet.',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.grey.shade200,
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (
                    var i = 0;
                    i <
                        (reports.length > 5
                            ? 5
                            : reports.length);
                    i++
                  ) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        color: Colors.grey.shade200,
                      ),
                    ListTile(
                      dense: true,
                      onTap: () {
                        showRoomReportDetailDialog(
                          context: context,
                          theme: theme,
                          report: reports[i],
                        );
                      },
                      leading: Icon(
                        Icons.report_problem_outlined,
                        size: 18,
                        color:
                            reports[i].hasBooking
                                ? Colors.blue.shade700
                                : Colors.orange.shade800,
                      ),
                      title: Text(
                        reports[i].title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${formatDateWithTime(reports[i].reportTime)}'
                        '${reports[i].staffName?.trim().isNotEmpty == true ? ' · ${reports[i].staffName!.trim()}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 13,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
