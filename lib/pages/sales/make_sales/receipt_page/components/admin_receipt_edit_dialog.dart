import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/page2/components/set_custom_receipt_created_date_widget.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Top-right PopupMenu on Receipt Page replacing the standalone Settings button.
/// Always shows Printer Settings, and shows Admin Receipt Edit when the user
/// has the "Admin Record Edit" permission and a real receipt is open.
class ReceiptSettingsPopupMenu extends StatelessWidget {
  final ThemeProvider theme;
  final TempMainReceipt? receipt;
  final VoidCallback? onReceiptUpdated;

  const ReceiptSettingsPopupMenu({
    super.key,
    required this.theme,
    required this.receipt,
    this.onReceiptUpdated,
  });

  @override
  Widget build(BuildContext context) {
    final canAdminEdit =
        receipt != null &&
        authorization(
          authorized: Authorizations().adminRecordEdit,
        );

    return PopupMenuButton<String>(
      tooltip: 'Receipt Options',
      offset: const Offset(0, 34),
      color: Colors.white,
      onSelected: (value) async {
        if (value == 'printer_settings') {
          await showPrinterSettingsDialog(context);
        } else if (value == 'admin_receipt_edit' &&
            receipt != null) {
          final updated = await showAdminReceiptEditDialog(
            context: context,
            theme: theme,
            receipt: receipt!,
          );
          if (updated == true) {
            onReceiptUpdated?.call();
          }
        }
      },
      itemBuilder:
          (_) => [
            PopupMenuItem<String>(
              value: 'printer_settings',
              child: Row(
                spacing: 10,
                children: [
                  Icon(
                    Icons.print_outlined,
                    size: 18,
                    color: theme.lightModeColor.prColor300,
                  ),
                  Text(
                    'Printer Settings',
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (canAdminEdit)
              PopupMenuItem<String>(
                value: 'admin_receipt_edit',
                child: Row(
                  spacing: 10,
                  children: [
                    Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 18,
                      color:
                          theme.lightModeColor.prColor300,
                    ),
                    Text(
                      'Admin Receipt Edit',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
          ],
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 4,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 4,
          children: [
            Text(
              'Settings',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Icon(
              Icons.settings_outlined,
              color: Colors.amber,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}

/// Admin dialog for editing core metadata on an existing receipt:
/// Creator (Staff), Department, and Created Date & Time.
/// Confirms before saving, updates local + queued sync, and logs an audit event.
Future<bool?> showAdminReceiptEditDialog({
  required BuildContext context,
  required ThemeProvider theme,
  required TempMainReceipt receipt,
}) async {
  final userProvider = returnUserProvider(
    context,
    listen: false,
  );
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
          .where(
            (u) => u.userId != null && u.userId!.isNotEmpty,
          )
          .toList()
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(
            b.name.toLowerCase(),
          ),
        );

  final List<DepartmentClass> departments =
      List<DepartmentClass>.from(deptProvider.departments)
        ..sort(
          (a, b) => a.name.toLowerCase().compareTo(
            b.name.toLowerCase(),
          ),
        );

  final manageDepts =
      returnShopProvider().userShop()?.manageDepartments ==
      true;

  String? selectedStaffId = receipt.staffId;
  String? selectedStaffName = receipt.staffName;
  String? selectedDeptUuid = receipt.departmentUuidNew;
  String? selectedDeptName = receipt.departmentName;
  final originalLocal = receipt.createdAt.toLocal();
  DateTime customDate = originalLocal;
  TimeOfDay customTime = TimeOfDay.fromDateTime(
    originalLocal,
  );
  final double initialSignedTotal = receipt.getTotalRevenue();
  final double initialAbsTotal = initialSignedTotal.abs();
  final bool isNegativeReceipt =
      receipt.isBookingRefund ||
      receipt.isServiceRecordRefund ||
      initialSignedTotal < 0;
  final amountController = TextEditingController(
    text:
        initialAbsTotal == initialAbsTotal.roundToDouble()
            ? initialAbsTotal.toInt().toString()
            : initialAbsTotal.toStringAsFixed(2),
  );
  bool isSaving = false;

  void applyReceiptAmountOverride(
    TempMainReceipt target,
    double newAbsAmount,
  ) {
    final double sign = isNegativeReceipt ? -1.0 : 1.0;
    final double signedNew = sign * newAbsAmount;
    final double oldSigned = target.getTotalRevenue();

    if (target.paymentEntries != null &&
        target.paymentEntries!.isNotEmpty) {
      final entries = target.paymentEntries!;
      final List<PaymentEntry> updatedEntries;
      if (entries.length == 1) {
        updatedEntries = [
          PaymentEntry(
            method: entries.first.method,
            amount: signedNew,
          ),
        ];
      } else if (oldSigned.abs() > 0.0001) {
        final ratio = signedNew / oldSigned;
        double running = 0.0;
        updatedEntries = [];
        for (var i = 0; i < entries.length; i++) {
          final e = entries[i];
          final double amt =
              i == entries.length - 1
                  ? (signedNew - running)
                  : double.parse((e.amount * ratio).toStringAsFixed(2));
          running += amt;
          updatedEntries.add(
            PaymentEntry(method: e.method, amount: amt),
          );
        }
      } else {
        updatedEntries = [
          PaymentEntry(
            method: entries.first.method,
            amount: signedNew,
          ),
          ...entries.skip(1).map(
            (e) => PaymentEntry(method: e.method, amount: 0),
          ),
        ];
      }
      target.paymentEntries = updatedEntries;
      double nextBank = 0.0;
      double nextCash = 0.0;
      double nextAcct = 0.0;
      for (final e in updatedEntries) {
        if (PaymentMethods.isBankMethod(e.method)) {
          nextBank += e.amount;
        } else if (e.method == PaymentMethods.account) {
          nextAcct += e.amount;
        } else {
          nextCash += e.amount;
        }
      }
      target.bank = nextBank;
      target.cashAlt = nextCash;
      target.customerAccount = nextAcct != 0 ? nextAcct : null;
    } else {
      final double oldBank = target.bank;
      final double oldCash = target.cashAlt;
      final double oldAcct = target.customerAccount ?? 0.0;
      final nonZeroCount =
          (oldBank.abs() > 0.0001 ? 1 : 0) +
          (oldCash.abs() > 0.0001 ? 1 : 0) +
          (oldAcct.abs() > 0.0001 ? 1 : 0);

      if (nonZeroCount == 0) {
        if (PaymentMethods.isBankMethod(target.paymentMethod)) {
          target.bank = signedNew;
          target.cashAlt = 0;
          target.customerAccount = null;
        } else if (target.paymentMethod == PaymentMethods.account) {
          target.bank = 0;
          target.cashAlt = 0;
          target.customerAccount = signedNew;
        } else {
          target.bank = 0;
          target.cashAlt = signedNew;
          target.customerAccount = null;
        }
      } else if (nonZeroCount == 1) {
        if (oldBank.abs() > 0.0001) {
          target.bank = signedNew;
        } else if (oldAcct.abs() > 0.0001) {
          target.customerAccount = signedNew;
        } else {
          target.cashAlt = signedNew;
        }
      } else if (oldSigned.abs() > 0.0001) {
        final ratio = signedNew / oldSigned;
        final newBank = double.parse((oldBank * ratio).toStringAsFixed(2));
        final newAcct =
            oldAcct.abs() > 0.0001
                ? double.parse((oldAcct * ratio).toStringAsFixed(2))
                : 0.0;
        final newCash = signedNew - newBank - newAcct;
        target.bank = newBank;
        target.cashAlt = newCash;
        target.customerAccount = newAcct != 0 ? newAcct : null;
      } else {
        target.cashAlt = signedNew;
      }
    }

    if (target.isBookingReceipt || target.isServiceRecordReceipt) {
      target.originalCost = newAbsAmount;
    }
  }

  String fullStaffName(TempUserClass u) =>
      '${u.name} ${u.lastName ?? ''}'.trim();

  DateTime resolvedDateTime() {
    return DateTime(
      customDate.year,
      customDate.month,
      customDate.day,
      customTime.hour,
      customTime.minute,
    );
  }

  Future<T?> openSearchablePicker<T>({
    required BuildContext hostContext,
    required String title,
    required String searchHint,
    required List<
      ({T value, String label, String? subtitle})
    >
    options,
    required T? currentValue,
  }) async {
    final searchController = TextEditingController();
    final picked = await showDialog<
      ({bool selected, T? value})
    >(
      context: hostContext,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final q =
                searchController.text.trim().toLowerCase();
            final filtered =
                options.where((o) {
                  if (q.isEmpty) return true;
                  return o.label.toLowerCase().contains(
                        q,
                      ) ||
                      (o.subtitle ?? '')
                          .toLowerCase()
                          .contains(q);
                }).toList();

            final mq = MediaQuery.of(pickerCtx);
            final isMobile =
                screenWidth(pickerCtx) < mobileScreen;
            final safeHeight =
                mq.size.height -
                mq.padding.top -
                mq.padding.bottom -
                mq.viewInsets.bottom;
            final maxDialogBodyHeight =
                isMobile
                    ? (safeHeight - 240).clamp(120.0, 520.0)
                    : (safeHeight - 230).clamp(
                      180.0,
                      750.0,
                    );
            final targetHeight = (maxDialogBodyHeight - 10)
                .clamp(110.0, 740.0);

            return DialogTemplate(
              theme: theme,
              title: title,
              message:
                  'Select an option from the list below.',
              showBottomActionButtons: false,
              topRightWidget: IconButton(
                tooltip: 'Close',
                mouseCursor: SystemMouseCursors.click,
                onPressed:
                    () => Navigator.of(pickerCtx).pop(),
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
                        onChanged:
                            (_) => setPickerState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child:
                            filtered.isEmpty
                                ? Center(
                                  child: Text(
                                    'No results found.',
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
                                      (_, __) => Divider(
                                        height: 1,
                                        color:
                                            Colors
                                                .grey
                                                .shade200,
                                      ),
                                  itemBuilder: (_, i) {
                                    final item =
                                        filtered[i];
                                    final isSelected =
                                        item.value ==
                                        currentValue;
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
                                              selected:
                                                  true,
                                              value:
                                                  item.value,
                                            )),
                                        title: Text(
                                          item.label,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b3
                                                    .fontSize,
                                            fontWeight:
                                                isSelected
                                                    ? FontWeight
                                                        .bold
                                                    : FontWeight
                                                        .w500,
                                          ),
                                        ),
                                        subtitle:
                                            item.subtitle !=
                                                        null &&
                                                    item
                                                        .subtitle!
                                                        .isNotEmpty
                                                ? Text(
                                                  item.subtitle!,
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b4.fontSize,
                                                    color:
                                                        Colors.grey.shade600,
                                                  ),
                                                )
                                                : null,
                                        trailing:
                                            isSelected
                                                ? Icon(
                                                  Icons
                                                      .check,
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
    Future<void>.delayed(
      const Duration(milliseconds: 500),
      searchController.dispose,
    );
    if (picked == null || !picked.selected) return null;
    return picked.value;
  }

  final dialogResult = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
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
                  constraints: const BoxConstraints(
                    maxWidth: 600,
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(
                        3,
                      ),
                      onTap: onTap,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(
                          10,
                          8,
                          5,
                          8,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Colors.grey.shade200,
                          ),
                          borderRadius:
                              BorderRadius.circular(3),
                        ),
                        child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment
                                  .spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                displayValue,
                                maxLines: 1,
                                overflow:
                                    TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b3
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.bold,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          final selectedDateTime = resolvedDateTime();

          return DialogTemplate(
            theme: theme,
            title: 'Admin Receipt Edit',
            message:
                'Update the creator, department, date & time, or total amount for this receipt.',
            actionButtonText:
                isSaving ? 'Saving...' : 'Save',
            cancelText: 'Cancel',
            cancelAction:
                isSaving
                    ? () {}
                    : () => Navigator.of(
                      dialogContext,
                    ).pop(false),
            action: () async {
              if (isSaving) return;

              final parsedAmount = double.tryParse(
                amountController.text.replaceAll(',', '').trim(),
              );
              if (parsedAmount == null || parsedAmount < 0) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Invalid Amount',
                        message:
                            'Please enter a valid non-negative total amount.',
                      ),
                );
                return;
              }

              final bool amountChanged =
                  (parsedAmount - initialAbsTotal).abs() > 0.009;
              String money(double v) =>
                  formatMoneyMid(amount: v, context: dialogContext);

              final confirm = await showDialog<bool>(
                context: dialogContext,
                builder:
                    (confirmCtx) => ConfirmationAlert(
                      theme: theme,
                      title: 'Confirm Receipt Changes?',
                      message:
                          'Creator: ${selectedStaffName ?? 'Unchanged'}\n'
                          '${manageDepts ? 'Department: ${selectedDeptName ?? 'No Department'}\n' : ''}'
                          'Date & Time: ${formatDateWithTime(selectedDateTime)}\n'
                          'Total Amount: ${money(parsedAmount)}${amountChanged ? ' (was ${money(initialAbsTotal)})' : ''}\n\n'
                          'Are you sure you want to save these changes to this receipt?',
                      actionButtonText: 'Save Changes',
                      action:
                          () => Navigator.of(
                            confirmCtx,
                          ).pop(true),
                    ),
              );
              if (confirm != true ||
                  !dialogContext.mounted) {
                return;
              }

              setDialogState(() => isSaving = true);
              final prevStaff =
                  receipt.staffName ?? 'Unknown';
              final prevDept =
                  receipt.departmentName ?? 'None';
              final prevDate = formatDateWithTime(
                receipt.createdAt.toLocal(),
              );

              receipt.staffId = selectedStaffId;
              receipt.staffName = selectedStaffName;
              if (manageDepts) {
                receipt.departmentUuidNew =
                    selectedDeptUuid;
                receipt.departmentName = selectedDeptName;
              }
              receipt.createdAt = selectedDateTime;
              if (amountChanged) {
                applyReceiptAmountOverride(receipt, parsedAmount);
              }

              final saved =
                  await returnReceiptProviderSingle()
                      .updateReceipt(
                        receipt,
                        refreshCustomerAccounts: false,
                      );
              if (saved == null) {
                if (dialogContext.mounted) {
                  setDialogState(() => isSaving = false);
                  showDialog(
                    context: dialogContext,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'Update Failed',
                          message:
                              'Could not update this receipt. Please try again.',
                        ),
                  );
                }
                return;
              }

              await returnReceiptProviderSingle()
                  .loadReceiptsOffline(shopId());
              returnReceiptProviderSingle()
                  .updateReceiptsSync();

              final acting = currentUser();
              final actingName =
                  '${acting.name} ${acting.lastName ?? ''}'
                      .trim();
              final shortRef =
                  (receipt.uuid ?? '')
                      .split('-')
                      .first
                      .toUpperCase();
              await returnEventsLogProvider().createLog(
                TempEventLogClass(
                  shopId: receipt.shopId,
                  tableName: 'receipts',
                  title: 'Admin Receipt Edit #$shortRef',
                  event: 'updated',
                  message:
                      'Edited by $actingName · '
                      'Staff: $prevStaff → ${selectedStaffName ?? 'Unknown'}'
                      '${manageDepts ? ' · Dept: $prevDept → ${selectedDeptName ?? 'None'}' : ''}'
                      ' · Date: $prevDate → ${formatDateWithTime(selectedDateTime)}'
                      '${amountChanged ? ' · Amount: ${formatLargeNumberDouble(initialAbsTotal)} → ${formatLargeNumberDouble(parsedAmount)}' : ''}',
                  amount: receipt.getTotalRevenue(),
                  staffName: actingName,
                  departmentName: receipt.departmentName,
                  departmentUuid: receipt.departmentUuidNew,
                ),
              );

              if (dialogContext.mounted) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            widget: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  unitStyleSelector(
                    label: 'Select Creator (Staff):',
                    displayValue:
                        (selectedStaffName != null &&
                                selectedStaffName!
                                    .trim()
                                    .isNotEmpty)
                            ? selectedStaffName!
                            : 'Not Set',
                    onTap: () async {
                      final pickedId =
                          await openSearchablePicker<
                            String
                          >(
                            hostContext: dialogContext,
                            title: 'Select Creator (Staff)',
                            searchHint:
                                'Search staff by name or role...',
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
                                .where(
                                  (u) =>
                                      u.userId == pickedId,
                                )
                                .firstOrNull;
                        if (matched != null) {
                          selectedStaffName = fullStaffName(
                            matched,
                          );
                        }
                      });
                    },
                  ),
                  if (manageDepts)
                    unitStyleSelector(
                      label: 'Select Department:',
                      displayValue:
                          (selectedDeptName != null &&
                                  selectedDeptName!
                                      .trim()
                                      .isNotEmpty)
                              ? selectedDeptName!
                              : 'No Department',
                      onTap: () async {
                        const noneSentinel =
                            '__no_department__';
                        final pickedUuid =
                            await openSearchablePicker<
                              String
                            >(
                              hostContext: dialogContext,
                              title: 'Select Department',
                              searchHint:
                                  'Search department...',
                              currentValue:
                                  selectedDeptUuid ??
                                  noneSentinel,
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
                                    .where(
                                      (d) =>
                                          d.uuid ==
                                          pickedUuid,
                                    )
                                    .firstOrNull
                                    ?.name;
                          }
                        });
                      },
                    ),
                  Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      SizedBox(height: 10),
                      Divider(color: Colors.grey.shade300),
                      // SizedBox(height: 10),
                      Text(
                        'Created Time:',
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 2),
                      SetCustomReceiptCreatedDateWidget(
                        ignorePermission: true,
                        allowClear: false,
                        customDate: customDate,
                        timeOfDay: customTime,
                        onDateChanged: (date) {
                          if (date != null) {
                            setDialogState(
                              () => customDate = date,
                            );
                          }
                        },
                        onTimeChanged: (time) {
                          if (time != null) {
                            setDialogState(
                              () => customTime = time,
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      const SizedBox(height: 6),
                      Divider(color: Colors.grey.shade300),
                      Text(
                        'Total Amount (Override):',
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      EditCartTextField(
                        title: 'Total Amount',
                        hint: 'Enter custom total amount',
                        controller: amountController,
                        theme: theme,
                        showTitle: false,
                        autoFocus: false,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  Future<void>.delayed(
    const Duration(milliseconds: 500),
    amountController.dispose,
  );
  return dialogResult;
}
