import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/page2/components/set_custom_receipt_created_date_widget.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Admin dialog for editing core metadata on an existing booking record:
/// Creator (Staff), Department, Created Time, Check-In Date & Time, and
/// Check-Out Date & Time.
Future<bool?> showAdminBookingEditDialog({
  required BuildContext context,
  required ThemeProvider theme,
  required BookingRecord booking,
}) async {
  final userProvider = returnUserProvider(context, listen: false);
  if (userProvider.usersMain.isEmpty) {
    await userProvider.fetchUsersByShopOffline();
  }
  final deptProvider = returnDepartmentProvider();
  if (deptProvider.departments.isEmpty) {
    await deptProvider.getDepartmentsOffline();
  }
  if (!context.mounted) return false;

  final List<TempUserClass> staffList =
      userProvider.usersMain
          .where((u) => u.userId != null && u.userId!.isNotEmpty)
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  final List<DepartmentClass> departments = List<DepartmentClass>.from(
    deptProvider.departments,
  )..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  final manageDepts =
      returnShopProvider().userShop()?.bookingsByDepartment == true;

  String? selectedStaffId = booking.staffId;
  String? selectedStaffName = booking.staffName;
  String? selectedDeptUuid = booking.departmentUuid;
  String? selectedDeptName = booking.departmentName;

  final initialCreated = booking.createdAt.toLocal();
  DateTime createdDate = initialCreated;
  TimeOfDay createdTime = TimeOfDay.fromDateTime(initialCreated);

  final initialCheckIn = (booking.checkedInAt ?? booking.start).toLocal();
  DateTime checkInDate = initialCheckIn;
  TimeOfDay checkInTime = TimeOfDay.fromDateTime(initialCheckIn);

  final initialCheckOut = (booking.checkedOutAt ?? booking.end).toLocal();
  DateTime checkOutDate = initialCheckOut;
  TimeOfDay checkOutTime = TimeOfDay.fromDateTime(initialCheckOut);

  // 0 = Keep Current Amount, 1 = Recalculate for New Dates, 2 = Custom Amount
  int amountMode = 0;
  final customAmountController = TextEditingController(
    text: formatLargeNumberDouble(booking.amount),
  );
  final room = returnRoomsProvider().roomByUuid(booking.roomUuid);

  bool isSaving = false;

  String fullStaffName(TempUserClass u) =>
      '${u.name} ${u.lastName ?? ''}'.trim();

  DateTime combine(DateTime d, TimeOfDay t) =>
      DateTime(d.year, d.month, d.day, t.hour, t.minute);

  Future<T?> openSearchablePicker<T>({
    required BuildContext hostContext,
    required String title,
    required String searchHint,
    required List<({T value, String label, String? subtitle})> options,
    required T? currentValue,
  }) async {
    final searchController = TextEditingController();
    final picked = await showDialog<({bool selected, T? value})>(
      context: hostContext,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final q = searchController.text.trim().toLowerCase();
            final filtered =
                options.where((o) {
                  if (q.isEmpty) return true;
                  return o.label.toLowerCase().contains(q) ||
                      (o.subtitle ?? '').toLowerCase().contains(q);
                }).toList();

            final mq = MediaQuery.of(pickerCtx);
            final isMobile = screenWidth(pickerCtx) < mobileScreen;
            final safeHeight =
                mq.size.height -
                mq.padding.top -
                mq.padding.bottom -
                mq.viewInsets.bottom;
            final maxDialogBodyHeight =
                isMobile
                    ? (safeHeight - 240).clamp(120.0, 520.0)
                    : (safeHeight - 230).clamp(180.0, 750.0);
            final targetHeight = (maxDialogBodyHeight - 10).clamp(110.0, 740.0);

            return DialogTemplate(
              theme: theme,
              title: title,
              message: 'Select an option from the list below.',
              showBottomActionButtons: false,
              topRightWidget: IconButton(
                tooltip: 'Close',
                mouseCursor: SystemMouseCursors.click,
                onPressed: () => Navigator.of(pickerCtx).pop(),
                icon: const Icon(Icons.clear, size: 20),
              ),
              action: () {},
              widget: SizedBox(
                width: 440,
                height: targetHeight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      GeneralTextfieldOnly(
                        hint: searchHint,
                        controller: searchController,
                        lines: 1,
                        theme: theme,
                        autoFocus: false,
                        onChanged: (_) => setPickerState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child:
                            filtered.isEmpty
                                ? Center(
                                  child: Text(
                                    'No results found.',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b3.fontSize,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                )
                                : ListView.separated(
                                  itemCount: filtered.length,
                                  separatorBuilder:
                                      (_, __) => Divider(
                                        height: 1,
                                        color: Colors.grey.shade200,
                                      ),
                                  itemBuilder: (_, i) {
                                    final item = filtered[i];
                                    final isSelected =
                                        item.value == currentValue;
                                    return Material(
                                      type: MaterialType.transparency,
                                      child: ListTile(
                                        dense: true,
                                        onTap:
                                            () => Navigator.of(pickerCtx).pop((
                                              selected: true,
                                              value: item.value,
                                            )),
                                        title: Text(
                                          item.label,
                                          style: TextStyle(
                                            fontSize:
                                                theme.mobileTexts.b3.fontSize,
                                            fontWeight:
                                                isSelected
                                                    ? FontWeight.bold
                                                    : FontWeight.w500,
                                          ),
                                        ),
                                        subtitle:
                                            item.subtitle != null &&
                                                    item.subtitle!.isNotEmpty
                                                ? Text(
                                                  item.subtitle!,
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme
                                                            .mobileTexts
                                                            .b4
                                                            .fontSize,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                )
                                                : null,
                                        trailing:
                                            isSelected
                                                ? Icon(
                                                  Icons.check,
                                                  size: 18,
                                                  color:
                                                      theme
                                                          .lightModeColor
                                                          .prColor300,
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
    searchController.dispose();
    if (picked == null || !picked.selected) return null;
    return picked.value;
  }

  final dialogResult = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      String money(double v) =>
          formatMoneyMid(amount: v, context: dialogContext);

      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final currentCheckIn = combine(checkInDate, checkInTime);
          final currentCheckOut = combine(checkOutDate, checkOutTime);
          final datesValid = currentCheckOut.isAfter(currentCheckIn);
          final recalculated =
              (room != null && datesValid)
                  ? priceBooking(
                    prices: room.getPrices(),
                    start: currentCheckIn,
                    end: currentCheckOut,
                    bookingType: booking.bookingType,
                    billingMode:
                        booking.billingMode ?? FullTimeBillingMode.roundUp,
                    selectedPriceUuid:
                        booking.isCustomRate ? booking.ratePriceUuid : null,
                    discount: booking.discount,
                    discountType:
                        booking.discountType ?? BookingDiscountType.percentage,
                    extraHoursCustomAmount: booking.extraHoursCustomAmount,
                  )
                  : null;
          final parsedCustom = parseRoomAmount(customAmountController.text);
          final double effectiveAmount =
              amountMode == 0
                  ? booking.amount
                  : amountMode == 1
                  ? (recalculated != null && recalculated.hasRate
                      ? recalculated.total
                      : booking.amount)
                  : roundMoney(parsedCustom ?? 0);
          final double effectiveTotal = roundMoney(
            effectiveAmount + booking.overstayCharge,
          );
          final double diffAfter = roundMoney(effectiveTotal - booking.paid);

          Widget amountModeChip({
            required int value,
            required String label,
          }) {
            final selected = amountMode == value;
            final primary = theme.lightModeColor.prColor300;
            return ChoiceChip(
              label: Text(
                label,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                  color: selected ? Colors.white : Colors.grey.shade800,
                ),
              ),
              selected: selected,
              selectedColor: primary,
              backgroundColor: Colors.grey.shade100,
              showCheckmark: false,
              onSelected: (_) => setDialogState(() => amountMode = value),
            );
          }
          Widget unitStyleSelector({
            required String label,
            required String displayValue,
            required VoidCallback onTap,
          }) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 5,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 450),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(3),
                      onTap: onTap,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(10, 8, 5, 8),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade200),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                displayValue,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const Icon(Icons.keyboard_arrow_down),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          final dialogMq = MediaQuery.of(dialogContext);
          final dialogIsMobile = screenWidth(dialogContext) < mobileScreen;
          final dialogSafeHeight =
              dialogMq.size.height -
              dialogMq.padding.top -
              dialogMq.padding.bottom -
              dialogMq.viewInsets.bottom;
          final dialogMaxBodyHeight =
              dialogIsMobile
                  ? (dialogSafeHeight - 250).clamp(160.0, 500.0)
                  : (dialogSafeHeight - 240).clamp(200.0, 680.0);

          return DialogTemplate(
            theme: theme,
            title: 'Admin Booking Edit',
            message:
                'Update the creator, department, created time, or check-in/check-out times for this booking.',
            actionButtonText: isSaving ? 'Saving...' : 'Save',
            cancelText: 'Cancel',
            cancelAction:
                isSaving ? () {} : () => Navigator.of(dialogContext).pop(false),
            action: () async {
              if (isSaving) return;

              final resolvedCreated = combine(createdDate, createdTime);
              final resolvedCheckIn = combine(checkInDate, checkInTime);
              final resolvedCheckOut = combine(checkOutDate, checkOutTime);

              if (!resolvedCheckOut.isAfter(resolvedCheckIn)) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Invalid Dates',
                        message:
                            'Check-out date & time must be after check-in date & time.',
                      ),
                );
                return;
              }
              if (amountMode == 1 &&
                  (recalculated == null || !recalculated.hasRate)) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'No Room Rate',
                        message:
                            'Could not recalculate a rate for this room. Keep the current amount or enter a custom amount.',
                      ),
                );
                return;
              }
              if (amountMode == 2 &&
                  (parsedCustom == null || parsedCustom < 0)) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Invalid Amount',
                        message: 'Enter a valid non-negative room amount.',
                      ),
                );
                return;
              }

              final confirm = await showDialog<bool>(
                context: dialogContext,
                builder:
                    (confirmCtx) => ConfirmationAlert(
                      theme: theme,
                      title: 'Confirm Booking Changes?',
                      message:
                          'Creator: ${selectedStaffName ?? 'Unchanged'}\n'
                          '${manageDepts ? 'Department: ${selectedDeptName ?? 'No Department'}\n' : ''}'
                          'Created Time: ${formatDateWithTime(resolvedCreated)}\n'
                          'Check-In: ${formatDateWithTime(resolvedCheckIn)}\n'
                          'Check-Out: ${formatDateWithTime(resolvedCheckOut)}\n'
                          'Room Amount: ${money(effectiveAmount)}'
                          '${amountMode == 0 ? ' (Unchanged)' : amountMode == 1 ? ' (Recalculated)' : ' (Custom)'}\n\n'
                          'Are you sure you want to save these changes to this booking?',
                      actionButtonText: 'Save Changes',
                      action: () => Navigator.of(confirmCtx).pop(true),
                    ),
              );
              if (confirm != true || !dialogContext.mounted) {
                return;
              }

              setDialogState(() => isSaving = true);
              final res = await returnBookingRecordsProvider().adminEditBooking(
                booking: booking,
                staffId: selectedStaffId,
                staffName: selectedStaffName,
                updateDepartment: manageDepts,
                departmentUuid: selectedDeptUuid,
                departmentName: selectedDeptName,
                createdAt: resolvedCreated,
                start: resolvedCheckIn,
                end: resolvedCheckOut,
                updateAmount: amountMode != 0,
                newSubtotal:
                    amountMode == 1
                        ? recalculated?.subtotal
                        : amountMode == 2
                        ? effectiveAmount
                        : null,
                newAmount: amountMode != 0 ? effectiveAmount : null,
                newBilledHours:
                    amountMode == 1 ? recalculated?.billedHours : null,
                isCustomAmount:
                    amountMode == 2
                        ? true
                        : amountMode == 1
                        ? false
                        : null,
              );
              if (!res.isOk) {
                if (dialogContext.mounted) {
                  setDialogState(() => isSaving = false);
                  showDialog(
                    context: dialogContext,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'Update Failed',
                          message:
                              res.error ??
                              'Could not update this booking. Please try again.',
                        ),
                  );
                }
                return;
              }

              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            widget: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 460,
                maxHeight: dialogMaxBodyHeight,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    unitStyleSelector(
                      label: 'Select Creator (Staff):',
                      displayValue:
                          (selectedStaffName != null &&
                                  selectedStaffName!.trim().isNotEmpty)
                              ? selectedStaffName!
                              : 'Not Set',
                      onTap: () async {
                        final pickedId = await openSearchablePicker<String>(
                          hostContext: dialogContext,
                          title: 'Select Creator (Staff)',
                          searchHint: 'Search staff by name or role...',
                          currentValue: selectedStaffId,
                          options: [
                            for (final u in staffList)
                              (
                                value: u.userId!,
                                label: fullStaffName(u),
                                subtitle: u.role,
                              ),
                          ],
                        );
                        if (pickedId == null) return;
                        setDialogState(() {
                          selectedStaffId = pickedId;
                          final matched =
                              staffList
                                  .where((u) => u.userId == pickedId)
                                  .firstOrNull;
                          if (matched != null) {
                            selectedStaffName = fullStaffName(matched);
                          }
                        });
                      },
                    ),
                    if (manageDepts)
                      unitStyleSelector(
                        label: 'Select Department:',
                        displayValue:
                            (selectedDeptName != null &&
                                    selectedDeptName!.trim().isNotEmpty)
                                ? selectedDeptName!
                                : 'No Department',
                        onTap: () async {
                          const noneSentinel = '__no_department__';
                          final pickedUuid = await openSearchablePicker<String>(
                            hostContext: dialogContext,
                            title: 'Select Department',
                            searchHint: 'Search department...',
                            currentValue: selectedDeptUuid ?? noneSentinel,
                            options: [
                              (
                                value: noneSentinel,
                                label: 'No Department',
                                subtitle: null,
                              ),
                              for (final d in departments)
                                (
                                  value: d.uuid,
                                  label: d.name,
                                  subtitle: null,
                                ),
                            ],
                          );
                          if (pickedUuid == null) return;
                          setDialogState(() {
                            if (pickedUuid == noneSentinel) {
                              selectedDeptUuid = null;
                              selectedDeptName = null;
                            } else {
                              selectedDeptUuid = pickedUuid;
                              selectedDeptName =
                                  departments
                                      .where((d) => d.uuid == pickedUuid)
                                      .firstOrNull
                                      ?.name;
                            }
                          });
                        },
                      ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          'Created Time:',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SetCustomReceiptCreatedDateWidget(
                          ignorePermission: true,
                          allowClear: false,
                          customDate: createdDate,
                          timeOfDay: createdTime,
                          onDateChanged: (date) {
                            if (date != null) {
                              setDialogState(() => createdDate = date);
                            }
                          },
                          onTimeChanged: (time) {
                            if (time != null) {
                              setDialogState(() => createdTime = time);
                            }
                          },
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          'Check-In Date & Time:',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SetCustomReceiptCreatedDateWidget(
                          ignorePermission: true,
                          allowClear: false,
                          customDate: checkInDate,
                          timeOfDay: checkInTime,
                          onDateChanged: (date) {
                            if (date != null) {
                              setDialogState(() => checkInDate = date);
                            }
                          },
                          onTimeChanged: (time) {
                            if (time != null) {
                              setDialogState(() => checkInTime = time);
                            }
                          },
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          'Check-Out Date & Time:',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SetCustomReceiptCreatedDateWidget(
                          ignorePermission: true,
                          allowClear: false,
                          customDate: checkOutDate,
                          timeOfDay: checkOutTime,
                          onDateChanged: (date) {
                            if (date != null) {
                              setDialogState(() => checkOutDate = date);
                            }
                          },
                          onTimeChanged: (time) {
                            if (time != null) {
                              setDialogState(() => checkOutTime = time);
                            }
                          },
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Text(
                          'Room Amount:',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            amountModeChip(
                              value: 0,
                              label: 'Keep Current',
                            ),
                            amountModeChip(
                              value: 1,
                              label: 'Recalculate',
                            ),
                            amountModeChip(
                              value: 2,
                              label: 'Custom Amount',
                            ),
                          ],
                        ),
                        if (amountMode == 2)
                          EditCartTextField(
                            title: 'Custom Room Amount',
                            hint: 'Enter room amount',
                            controller: customAmountController,
                            theme: theme,
                            showTitle: false,
                            autoFocus: false,
                            onChanged: (_) => setDialogState(() {}),
                          ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            spacing: 4,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Room Amount',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                  Text(
                                    amountMode == 0
                                        ? money(booking.amount)
                                        : '${money(booking.amount)} → ${money(effectiveAmount)}',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey.shade900,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Already Paid',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                  Text(
                                    money(booking.paid),
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    diffAfter > bookingMoneyTolerance
                                        ? 'Balance After Edit'
                                        : diffAfter < -bookingMoneyTolerance
                                        ? 'Overpaid After Edit'
                                        : 'Payment Status',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          diffAfter > bookingMoneyTolerance
                                              ? Colors.orange.shade900
                                              : Colors.green.shade800,
                                    ),
                                  ),
                                  Text(
                                    diffAfter > bookingMoneyTolerance
                                        ? money(diffAfter)
                                        : diffAfter < -bookingMoneyTolerance
                                        ? money(-diffAfter)
                                        : 'Fully Paid',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          diffAfter > bookingMoneyTolerance
                                              ? Colors.orange.shade900
                                              : Colors.green.shade800,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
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
  customAmountController.dispose();
  return dialogResult;
}
