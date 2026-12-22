import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/service_record_print_and_download.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/booking_payment_selector.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/services/components/extra_service_picker_dialog.dart';
import 'package:stockall/pages/services/components/intake_items_list_field.dart';
import 'package:stockall/pages/services/components/service_record_badge.dart';
import 'package:stockall/pages/services/record_service/record_service_page.dart';
import 'package:stockall/pages/services/service_record_details/components/service_record_order_dialog.dart';
import 'package:stockall/providers/service_records_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Polished Service Record Details page modeled after Hotel's BookingDetailsPage.
/// Every mutating action (status change, end service, payment, cancel, delete,
/// add items) requires explicit user confirmation.
class ServiceRecordDetailsPage extends StatefulWidget {
  final String recordUuid;

  const ServiceRecordDetailsPage({
    super.key,
    required this.recordUuid,
  });

  @override
  State<ServiceRecordDetailsPage> createState() =>
      _ServiceRecordDetailsPageState();
}

class _ServiceRecordDetailsPageState
    extends State<ServiceRecordDetailsPage> {
  bool isBusy = false;

  @override
  void initState() {
    super.initState();
    // Another device may have taken payments: check the amount paid.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        returnServiceRecordsProvider().refreshPayments(
          widget.recordUuid,
        );
      }
    });
  }

  void _info(
    ThemeProvider theme,
    String title,
    String message,
  ) {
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

  Future<bool> _confirm(
    ThemeProvider theme, {
    required String title,
    required String message,
    String? actionText,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => ConfirmationAlert(
            theme: theme,
            title: title,
            message: message,
            actionButtonText: actionText,
            action: () => Navigator.of(ctx).pop(true),
          ),
    );
    return ok == true;
  }

  Future<void> _changeStatus(
    ThemeProvider theme,
    ServiceRecord record,
    ServiceStatusDefinition nextStatus,
  ) async {
    if (nextStatus.key == record.serviceStatus) return;
    // Cancelling asks for the reason and the refund.
    if (nextStatus.key ==
        ServiceStatusCatalog.cancelled.key) {
      return _cancelRecord(theme, record);
    }
    final ok = await _confirm(
      theme,
      title: 'Change Status?',
      message:
          'Are you sure you want to change the status of "${record.serviceName}" to "${nextStatus.label}"?',
      actionText: 'Update',
    );
    if (!ok || !mounted) return;
    setState(() => isBusy = true);
    final res = await returnServiceRecordsProvider()
        .updateServiceStatus(record, nextStatus.key);
    if (!mounted) return;
    setState(() => isBusy = false);
    if (!res.isOk) {
      _info(
        theme,
        'Failed',
        res.error ?? 'Could not update status.',
      );
    }
  }

  Future<void> _endService(
    ThemeProvider theme,
    ServiceRecord record,
    ServiceModel? service,
  ) async {
    final ok = await _confirm(
      theme,
      title: 'End Service Now?',
      message:
          'This will end "${record.serviceName}" at the current time and free up the service for new bookings. Proceed?',
      actionText: 'End Service',
    );
    if (!ok || !mounted) return;
    final hasCompleted =
        service?.saleStatuses.any(
          (s) => s.key == 'completed',
        ) ==
        true;
    setState(() => isBusy = true);
    final res = await returnServiceRecordsProvider()
        .endServiceRecord(
          record,
          completedStatusKey:
              hasCompleted ? 'completed' : null,
        );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (!res.isOk) {
      _info(
        theme,
        'Failed',
        res.error ?? 'Could not end service.',
      );
    }
  }

  Future<void> _addItems(
    ThemeProvider theme,
    ServiceRecord record,
  ) async {
    if (record.isCalledOff) {
      _info(
        theme,
        record.isNoShow ? 'No-Show' : 'Record Cancelled',
        record.isNoShow
            ? 'Items cannot be added to a no-show.'
            : 'Items cannot be added to a cancelled service record.',
      );
      return;
    }
    await showServiceRecordOrderDialog(
      context: context,
      record: record,
    );
    if (mounted) setState(() {});
  }

  Future<void> _addPayment(
    ThemeProvider theme,
    ServiceRecord record,
    ServiceRecordMoney money,
  ) async {
    if (money.owed <= 0.01) {
      _info(
        theme,
        'Fully Paid',
        'This service record has no remaining balance.',
      );
      return;
    }
    if (!await _openForReceipts() || !mounted) return;
    final amountController = TextEditingController(
      text: money.owed.toStringAsFixed(2),
    );
    var paymentChoice = const BookingPaymentChoice();
    final accountBalance = _accountBalanceForCustomer(
      record,
    );

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final enteredAmt =
                double.tryParse(
                  amountController.text
                      .replaceAll(',', '')
                      .trim(),
                ) ??
                0;
            return DialogTemplate(
              theme: theme,
              title: 'Add Payment',
              message:
                  'Balance due: ${formatMoneyMid(amount: money.owed, context: context)}',
              actionButtonText: 'Continue',
              cancelText: 'Cancel',
              cancelAction:
                  () => Navigator.of(dialogCtx).pop(),
              action: () async {
                final amt =
                    double.tryParse(
                      amountController.text
                          .replaceAll(',', '')
                          .trim(),
                    ) ??
                    0;
                if (amt <= 0.01) return;
                final entries = paymentChoice.entriesFor(
                  amt,
                );
                final payErr = validateBookingPayment(
                  amount: amt,
                  balance: money.owed,
                  entries: entries,
                  accountBalance: accountBalance,
                );
                if (payErr != null) {
                  _info(theme, 'Check Payment', payErr);
                  return;
                }
                Navigator.of(dialogCtx).pop();
                final confirmed = await _confirm(
                  theme,
                  title: 'Confirm Payment?',
                  message:
                      'Record a ${paymentChoice.summary} payment of ${formatMoneyMid(amount: amt, context: context)} for "${record.serviceName}"?',
                  actionText: 'Record Payment',
                );
                if (!confirmed || !mounted) return;
                setState(() => isBusy = true);
                final res =
                    await returnServiceRecordsProvider()
                        .addPaymentWithOrders(
                          record: record,
                          entries: entries,
                          selectedBank: paymentChoice.bank,
                        );
                if (!mounted) return;
                setState(() => isBusy = false);
                if (!res.isOk) {
                  _info(
                    theme,
                    'Payment Failed',
                    res.error ??
                        'Could not record payment.',
                  );
                }
              },
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  TextField(
                    controller: amountController,
                    onChanged: (_) => setDialogState(() {}),
                    keyboardType:
                        const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  BookingPaymentSelector(
                    amount: enteredAmt,
                    accountBalance: accountBalance,
                    initial: paymentChoice,
                    onChanged:
                        (c) => setDialogState(
                          () => paymentChoice = c,
                        ),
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
      amountController.dispose,
    );
  }

  double? _accountBalanceForCustomer(ServiceRecord record) {
    if (record.customerUuid == null ||
        record.customerUuid!.isEmpty) {
      return null;
    }
    if (returnShopProvider()
            .userShop()
            ?.manageCustomerAccount !=
        true) {
      return null;
    }
    final cust =
        returnCustomers(context, listen: false)
            .customersMain()
            .where((c) => c.uuid == record.customerUuid)
            .firstOrNull;
    return cust?.balance;
  }

  Future<void> _payBalanceAndComplete(
    ThemeProvider theme,
    ServiceRecord record,
    ServiceRecordMoney money,
    ServiceModel? service,
  ) async {
    if (money.owed <= 0.01) return;
    if (!await _openForReceipts() || !mounted) return;
    var paymentChoice = const BookingPaymentChoice();
    final accountBalance = _accountBalanceForCustomer(
      record,
    );
    final balanceStr = formatMoneyMid(
      amount: money.owed,
      context: context,
    );

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return DialogTemplate(
              theme: theme,
              title: 'Pay Balance & Complete',
              message:
                  'Collect the remaining balance ($balanceStr) and mark "${record.serviceName}" as completed.',
              actionButtonText: 'Pay & Complete',
              cancelText: 'Cancel',
              cancelAction:
                  () => Navigator.of(dialogCtx).pop(),
              action: () async {
                final entries = paymentChoice.entriesFor(
                  money.owed,
                );
                final payErr = validateBookingPayment(
                  amount: money.owed,
                  balance: money.owed,
                  entries: entries,
                  accountBalance: accountBalance,
                );
                if (payErr != null) {
                  _info(theme, 'Check Payment', payErr);
                  return;
                }
                Navigator.of(dialogCtx).pop();
                final confirmed = await _confirm(
                  theme,
                  title: 'Confirm Pay & Complete?',
                  message:
                      'Record a ${paymentChoice.summary} payment of $balanceStr and end/complete "${record.serviceName}"?',
                  actionText: 'Proceed',
                );
                if (!confirmed || !mounted) return;
                setState(() => isBusy = true);
                final payRes =
                    await returnServiceRecordsProvider()
                        .addPaymentWithOrders(
                          record: record,
                          entries: entries,
                          selectedBank: paymentChoice.bank,
                        );
                if (!mounted) return;
                if (!payRes.isOk) {
                  setState(() => isBusy = false);
                  _info(
                    theme,
                    'Payment Failed',
                    payRes.error ??
                        'Could not record payment.',
                  );
                  return;
                }
                final latest =
                    returnServiceRecordsProvider()
                        .recordByUuid(record.uuid) ??
                    record;
                final completedKey =
                    service?.saleStatuses
                        .where(
                          (s) =>
                              isCompletedStatusKey(s.key),
                        )
                        .firstOrNull
                        ?.key;
                final endRes =
                    await returnServiceRecordsProvider()
                        .endServiceRecord(
                          latest,
                          completedStatusKey: completedKey,
                        );
                if (!mounted) return;
                setState(() => isBusy = false);
                if (!endRes.isOk) {
                  _info(
                    theme,
                    'Could Not Complete',
                    endRes.error ??
                        'Payment was recorded, but the service could not be ended.',
                  );
                }
              },
              widget: BookingPaymentSelector(
                amount: money.owed,
                accountBalance: accountBalance,
                initial: paymentChoice,
                onChanged:
                    (c) => setDialogState(
                      () => paymentChoice = c,
                    ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _addExtraService(
    ThemeProvider theme,
    ServiceRecord record,
  ) async {
    final picked = await showExtraServicePickerDialog(
      context: context,
      theme: theme,
      excludeServiceUuid: record.serviceUuid,
      defaultStart: record.start,
      defaultAttendantUuid: record.attendantUuid,
      defaultAttendantUserId: record.attendantUserId,
      defaultAttendantName: record.attendantLabel,
    );
    if (picked == null || !mounted) return;
    setState(() => isBusy = true);
    final updated = [...record.extraServices, picked];
    final res = await returnServiceRecordsProvider()
        .updateExtraServices(record, updated);
    if (!mounted) return;
    setState(() => isBusy = false);
    if (!res.isOk) {
      _info(
        theme,
        'Not Saved',
        res.error ?? 'Could not add service.',
      );
    }
  }

  Future<void> _removeExtraService(
    ThemeProvider theme,
    ServiceRecord record,
    int index,
  ) async {
    final extras = List<ServiceRecordExtraService>.from(
      record.extraServices,
    );
    if (index < 0 || index >= extras.length) return;
    final item = extras[index];
    final ok = await _confirm(
      theme,
      title: 'Remove Service?',
      message:
          'Remove "${item.serviceName}" from this visit?',
      actionText: 'Remove',
    );
    if (!ok || !mounted) return;
    extras.removeAt(index);
    setState(() => isBusy = true);
    final res = await returnServiceRecordsProvider()
        .updateExtraServices(record, extras);
    if (!mounted) return;
    setState(() => isBusy = false);
    if (!res.isOk) {
      _info(
        theme,
        'Not Removed',
        res.error ?? 'Could not remove service.',
      );
    }
  }

  Future<void> _cancelRecord(
    ThemeProvider theme,
    ServiceRecord record,
  ) async {
    final reasonController = TextEditingController();
    // Without the permission, what was paid stays on the booking for someone
    // else to refund.
    final canRefund =
        record.paid > 0.01 &&
        authorization(
          authorized: Authorizations().refundServiceRecord,
        );
    final refundController = TextEditingController(
      text:
          canRefund ? record.paid.toStringAsFixed(2) : '0',
    );
    var refundChoice = const BookingPaymentChoice();

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return DialogTemplate(
              theme: theme,
              title: 'Cancel Service Record?',
              message:
                  'This will cancel "${record.serviceName}" and free up the time slot.',
              actionButtonText: 'Continue',
              cancelText: 'Keep',
              cancelAction:
                  () => Navigator.of(dialogCtx).pop(),
              action: () async {
                final refundAmt =
                    canRefund
                        ? (double.tryParse(
                                  refundController.text
                                      .replaceAll(',', '')
                                      .trim(),
                                ) ??
                                0)
                            .clamp(0.0, record.paid)
                        : 0.0;
                final reason =
                    reasonController.text.trim().isEmpty
                        ? null
                        : reasonController.text.trim();
                final refundEntries =
                    refundAmt > 0.01
                        ? refundChoice.entriesFor(refundAmt)
                        : const <PaymentEntry>[];
                if (refundAmt > 0.01) {
                  final err = validateBookingPayment(
                    amount: refundAmt,
                    balance: record.paid,
                    entries: refundEntries,
                  );
                  if (err != null) {
                    _info(theme, 'Check Refund', err);
                    return;
                  }
                }
                Navigator.of(dialogCtx).pop();
                final confirmed = await _confirm(
                  theme,
                  title: 'Confirm Cancellation?',
                  message:
                      refundAmt > 0.01
                          ? 'Cancel "${record.serviceName}" and issue a ${refundChoice.summary} refund of ${formatMoneyMid(amount: refundAmt, context: context)}?'
                          : 'Are you sure you want to cancel "${record.serviceName}"?',
                  actionText: 'Cancel Record',
                );
                if (!confirmed || !mounted) return;
                if (refundAmt > 0.01 &&
                    !await _openForReceipts())
                  return;
                if (!mounted) return;
                setState(() => isBusy = true);
                final res =
                    await returnServiceRecordsProvider()
                        .cancelServiceRecord(
                          record: record,
                          reason: reason,
                          refundPayments: refundEntries,
                          selectedBank: refundChoice.bank,
                        );
                if (!mounted) return;
                setState(() => isBusy = false);
                if (!res.isOk) {
                  _info(
                    theme,
                    'Failed',
                    res.error ?? 'Could not cancel record.',
                  );
                }
              },
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  TextField(
                    controller: reasonController,
                    decoration: const InputDecoration(
                      labelText: 'Reason (Optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (record.paid > 0.01 && !canRefund)
                    Text(
                      '${formatMoneyMid(amount: record.paid, context: context)} was paid and stays on the booking. You need the Refund Service Record permission to refund it.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  if (canRefund) ...[
                    TextField(
                      controller: refundController,
                      onChanged:
                          (_) => setDialogState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                      decoration: InputDecoration(
                        labelText:
                            'Refund Amount (Max ${formatMoneyMid(amount: record.paid, context: context)})',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    BookingPaymentSelector(
                      title: 'Refund Method',
                      amount: (double.tryParse(
                                refundController.text
                                    .replaceAll(',', '')
                                    .trim(),
                              ) ??
                              0)
                          .clamp(0.0, record.paid),
                      initial: refundChoice,
                      onChanged:
                          (c) => setDialogState(
                            () => refundChoice = c,
                          ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
    Future.delayed(const Duration(milliseconds: 300), () {
      reasonController.dispose();
      refundController.dispose();
    });
  }

  // Pays back money still held on a cancelled booking or overpaid record.
  Future<void> _refundHeld(
    ThemeProvider theme,
    ServiceRecord record, {
    double? maxAmount,
    bool isOverpayment = false,
  }) async {
    if (!await _openForReceipts() || !mounted) return;
    final cap = maxAmount ?? record.paid;
    final amountController = TextEditingController(
      text: cap.toStringAsFixed(2),
    );
    var refundChoice = const BookingPaymentChoice();
    await showDialog(
      context: context,
      builder:
          (dialogCtx) => StatefulBuilder(
            builder: (ctx, setDialogState) {
              final enteredAmt =
                  double.tryParse(
                    amountController.text
                        .replaceAll(',', '')
                        .trim(),
                  ) ??
                  0;
              return DialogTemplate(
                theme: theme,
                title:
                    isOverpayment
                        ? 'Refund Overpayment'
                        : 'Refund Payment',
                message:
                    isOverpayment
                        ? 'Overpaid on this service record: ${formatMoneyMid(amount: cap, context: context)}'
                        : 'Held on this ${record.isNoShow ? 'no-show' : 'cancelled booking'}: ${formatMoneyMid(amount: cap, context: context)}',
                actionButtonText: 'Refund',
                cancelText: 'Close',
                cancelAction:
                    () => Navigator.of(dialogCtx).pop(),
                action: () async {
                  final amount =
                      double.tryParse(
                        amountController.text
                            .replaceAll(',', '')
                            .trim(),
                      ) ??
                      0;
                  if (amount <= 0.01) return;
                  final entries = refundChoice.entriesFor(
                    amount,
                  );
                  final err = validateBookingPayment(
                    amount: amount,
                    balance: cap,
                    entries: entries,
                  );
                  if (err != null) {
                    _info(theme, 'Check Refund', err);
                    return;
                  }
                  Navigator.of(dialogCtx).pop();
                  setState(() => isBusy = true);
                  final res =
                      await returnServiceRecordsProvider()
                          .refundServiceRecord(
                            record: record,
                            payments: entries,
                            selectedBank: refundChoice.bank,
                            reason:
                                isOverpayment
                                    ? 'Overpayment refund'
                                    : null,
                          );
                  if (!mounted) return;
                  setState(() => isBusy = false);
                  if (!res.isOk) {
                    _info(
                      theme,
                      'Not Refunded',
                      res.error ??
                          'The refund could not be saved.',
                    );
                  }
                },
                widget: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    TextField(
                      controller: amountController,
                      onChanged:
                          (_) => setDialogState(() {}),
                      keyboardType:
                          const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                      decoration: const InputDecoration(
                        labelText: 'Refund Amount',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    BookingPaymentSelector(
                      title: 'Refund Method',
                      amount: enteredAmt,
                      initial: refundChoice,
                      onChanged:
                          (c) => setDialogState(
                            () => refundChoice = c,
                          ),
                    ),
                  ],
                ),
              );
            },
          ),
    );
    Future.delayed(
      const Duration(milliseconds: 300),
      amountController.dispose,
    );
  }

  Future<void> _deleteRecord(
    ThemeProvider theme,
    ServiceRecord record,
  ) async {
    final provider = returnServiceRecordsProvider();
    final payments =
        provider
            .paymentReceiptsForRecord(record.uuid)
            .length;
    final items =
        provider.ordersForRecord(record.uuid).length;
    // What the booking leaves behind in Sales.
    final kept = [
      if (payments > 0)
        '$payments payment or refund receipt(s)',
      if (items > 0)
        '$items added item sale(s) or invoice(s)',
    ].join(' and ');
    final ok = await _confirm(
      theme,
      title: 'Delete Service Record?',
      message:
          kept.isEmpty
              ? 'Are you sure you want to permanently delete this service record? This action cannot be undone.'
              : 'This booking has $kept. They stay in Sales and still count in your totals. To remove them, delete them first, or cancel the booking to refund it. Delete only the booking?',
      actionText: 'Delete',
    );
    if (!ok || !mounted) return;
    setState(() => isBusy = true);
    await returnServiceRecordsProvider()
        .deleteServiceRecord(record);
    if (!mounted) return;
    setState(() => isBusy = false);
    Navigator.of(context).pop();
  }

  // Payments and refunds are receipts: the business must be open for them.
  Future<bool> _openForReceipts() {
    final department =
        returnShopProvider()
                    .userShop()
                    ?.manageDepartments ==
                true
            ? currentDepartment()
            : null;
    return ensureBusinessOpenForRecord(
      context,
      recordType: BusinessSessionRecordTypes.receipts,
      departmentUuid: department?.uuid,
      departmentName: department?.name,
    );
  }

  // Runs [action]; when its time is taken, says by what and asks whether to
  // go ahead anyway.
  Future<void> _runOrForce(
    ThemeProvider theme, {
    required Future<ServiceRecordResult> Function(
      bool force,
    )
    action,
    required String anywayText,
    required String failedTitle,
  }) async {
    setState(() => isBusy = true);
    var res = await action(false);
    if (!mounted) return;
    setState(() => isBusy = false);
    if (res.conflicts.isNotEmpty) {
      final clash = res.conflicts.first;
      final ok = await _confirm(
        theme,
        title: 'Time Already Booked',
        message:
            '${res.error} (${clash.serviceName}, ${DateFormat('d MMM, h:mm a').format(clash.start)}${clash.customerName?.isNotEmpty == true ? ', ${clash.customerName}' : ''}). $anywayText?',
        actionText: anywayText,
      );
      if (!ok || !mounted) return;
      setState(() => isBusy = true);
      res = await action(true);
      if (!mounted) return;
      setState(() => isBusy = false);
    }
    if (!res.isOk) {
      _info(
        theme,
        failedTitle,
        res.error ?? 'Please try again.',
      );
    }
  }

  Future<void> _startService(
    ThemeProvider theme,
    ServiceRecord record,
  ) async {
    final early = DateTime.now().isBefore(record.start);
    final ok = await _confirm(
      theme,
      title: early ? 'Start Early?' : 'Start Service Now?',
      message:
          early
              ? 'This is booked for ${DateFormat('d MMM, h:mm a').format(record.start)}. Starting now moves the booking to now.'
              : 'This marks "${record.serviceName}" as started.',
      actionText: 'Start Service',
    );
    if (!ok || !mounted) return;
    await _runOrForce(
      theme,
      action:
          (force) => returnServiceRecordsProvider()
              .startServiceRecord(record, force: force),
      anywayText: 'Start Anyway',
      failedTitle: 'Not Started',
    );
  }

  // What opening [record] again is called.
  String _reopenLabel(ServiceRecord record) =>
      record.isCancelled
          ? 'Undo Cancellation'
          : record.isNoShow
          ? 'Undo No-Show'
          : 'Reopen Record';

  Future<void> _reopen(
    ThemeProvider theme,
    ServiceRecord record,
  ) async {
    final refunded = returnServiceRecordsProvider()
        .paymentReceiptsForRecord(record.uuid)
        .any((r) => r.isServiceRecordRefund);
    final ok = await _confirm(
      theme,
      title: '${_reopenLabel(record)}?',
      message:
          'This opens "${record.serviceName}" again.${refunded ? ' What was refunded stays refunded and becomes owed.' : ''}',
      actionText: _reopenLabel(record),
    );
    if (!ok || !mounted) return;
    await _runOrForce(
      theme,
      action:
          (force) => returnServiceRecordsProvider()
              .reopenServiceRecord(record, force: force),
      anywayText: 'Reopen Anyway',
      failedTitle: 'Not Reopened',
    );
  }

  // Asks what to do with the deposit, if any. Keep is picked to begin with.
  Future<void> _markNoShow(
    ThemeProvider theme,
    ServiceRecord record, {
    required bool canRefund,
  }) async {
    final hasDeposit = record.paid > 0.01;
    final deposit = formatMoneyMid(
      amount: record.paid,
      context: context,
    );
    var refund = false;
    var method = PaymentMethods.cash;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (dialogCtx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => DialogTemplate(
                  theme: theme,
                  title: 'Mark as No-Show?',
                  message:
                      hasDeposit
                          ? 'The customer paid $deposit. What should happen to it?'
                          : 'This frees the time of "${record.serviceName}".',
                  actionButtonText: 'Mark as No-Show',
                  cancelText: 'Close',
                  cancelAction:
                      () => Navigator.of(
                        dialogCtx,
                      ).pop(false),
                  action:
                      () =>
                          Navigator.of(dialogCtx).pop(true),
                  widget: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 10,
                    children: [
                      if (hasDeposit)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('Keep'),
                              selected: !refund,
                              onSelected:
                                  (_) => setDialogState(
                                    () => refund = false,
                                  ),
                            ),
                            ChoiceChip(
                              label: const Text('Refund'),
                              selected: refund,
                              onSelected:
                                  canRefund
                                      ? (
                                        _,
                                      ) => setDialogState(
                                        () => refund = true,
                                      )
                                      : null,
                            ),
                          ],
                        ),
                      if (hasDeposit && !canRefund)
                        Text(
                          'You need the Refund Service Record permission to refund it.',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      if (refund)
                        DropdownButtonFormField<String>(
                          initialValue: method,
                          decoration: const InputDecoration(
                            labelText: 'Refund Method',
                            border: OutlineInputBorder(),
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: PaymentMethods.cash,
                              child: Text('Cash'),
                            ),
                            DropdownMenuItem(
                              value: PaymentMethods.bank,
                              child: Text(
                                'Bank / Transfer',
                              ),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null)
                              setDialogState(
                                () => method = v,
                              );
                          },
                        ),
                    ],
                  ),
                ),
          ),
    );
    if (ok != true || !mounted) return;
    if (refund && !await _openForReceipts()) return;
    if (!mounted) return;
    setState(() => isBusy = true);
    final res = await returnServiceRecordsProvider()
        .markNoShow(
          record: record,
          refundPayments: [
            if (refund)
              PaymentEntry(
                method: method,
                amount: record.paid,
              ),
          ],
        );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (!res.isOk) {
      _info(
        theme,
        'Not Saved',
        res.error ?? 'Please try again.',
      );
    }
  }

  void _openEdit(
    ServiceModel service,
    ServiceRecord record,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => RecordServicePage(
              service: service,
              editingRecord: record,
            ),
      ),
    );
  }

  // Another booking takes the same time. Two devices can make them while one
  // is offline.
  Widget _clashBanner(
    ThemeProvider theme,
    ServiceRecord record,
    List<ServiceRecord> clashes, {
    required ServiceModel? service,
    required bool canEdit,
  }) {
    final other = clashes.first;
    final customer = other.customerName?.trim() ?? '';
    final more = clashes.length - 1;
    final who =
        record.hasAttendant && record.attendantLabel != null
            ? record.attendantLabel!
            : 'This service';
    final hasAttendants =
        service != null &&
        returnServiceAttendantsProvider()
            .attendantsOf(service)
            .isNotEmpty;
    return Container(
      key: const ValueKey('serviceClashBanner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 20,
                color: Colors.red.shade700,
              ),
              Expanded(
                child: Text(
                  '$who is booked twice: ${other.serviceName} for ${customer.isEmpty ? 'a walk-in customer' : customer} at ${formatDateWithTime(other.start)}${more > 0 ? ', and $more more' : ''}.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade900,
                  ),
                ),
              ),
            ],
          ),
          if (canEdit && service != null)
            OutlinedButton(
              onPressed: () => _openEdit(service, record),
              child: Text(
                hasAttendants
                    ? 'Change Attendant or Time'
                    : 'Reschedule',
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final provider = returnServiceRecordsProvider(
      context: context,
    );
    returnReceiptProvider(context);
    returnInvoicesProvider(context: context);
    final servicesProvider = returnServicesProvider(
      context: context,
    );

    final record = provider.recordByUuid(widget.recordUuid);
    if (record == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: appBar(
          context: context,
          title: 'Service Record',
        ),
        body: const Center(
          child: Text('Service record not found.'),
        ),
      );
    }

    final service =
        servicesProvider.services
            .where((s) => s.uuid == record.serviceUuid)
            .firstOrNull;
    final state = serviceRecordStateOf(record);
    final badge = serviceRecordBadge(record);
    final clashes = provider.clashesOf(record);
    final money = provider.moneyOf(record);
    final orders = provider.ordersForRecord(record.uuid);
    final paymentReceipts = provider
        .paymentReceiptsForRecord(record.uuid);
    final fmt = DateFormat('EEE, d MMM yyyy · h:mm a');
    final canUpdateRecord = authorization(
      authorized: Authorizations().updateServiceRecord,
    );
    final statuses = [
      for (final status
          in service?.saleStatuses ??
              const <ServiceStatusDefinition>[])
        if (canUpdateRecord ||
            status.key !=
                ServiceStatusCatalog.cancelled.key)
          status,
    ];
    final canPay =
        canUpdateRecord &&
        !record.isCalledOff &&
        money.owed > 0.01;
    final canRefund = authorization(
      authorized: Authorizations().refundServiceRecord,
    );
    final canDelete = authorization(
      authorized: Authorizations().deleteServiceRecord,
    );
    final canUpdateStatus =
        canUpdateRecord ||
        authorization(
          authorized: Authorizations().updateServiceStatus,
        );
    final isOpen =
        !record.isCalledOff &&
        record.endedAt == null &&
        !isServiceRecordCompletedStatus(record);
    final canEnd =
        canUpdateRecord &&
        isOpen &&
        serviceRecordEndError(record) == null;
    final canStart =
        canUpdateRecord &&
        isOpen &&
        record.startedAt == null &&
        state != ServiceRecordState.ended;
    final menu = [
      if (canUpdateRecord &&
          serviceRecordNoShowError(record) == null)
        const PopupMenuItem(
          value: 'no_show',
          child: Text('Mark as No-Show'),
        ),
      if (canUpdateRecord && !isOpen)
        PopupMenuItem(
          value: 'reopen',
          child: Text(_reopenLabel(record)),
        ),
      if (canUpdateRecord && !record.isCalledOff)
        const PopupMenuItem(
          value: 'cancel',
          child: Text('Cancel Record'),
        ),
      if (canRefund &&
          record.isCalledOff &&
          record.paid > 0.01)
        const PopupMenuItem(
          value: 'refund',
          child: Text('Refund Payment'),
        ),
      if (canDelete)
        const PopupMenuItem(
          value: 'delete',
          child: Text(
            'Delete Record',
            style: TextStyle(color: Colors.red),
          ),
        ),
    ];
    final isDesktop =
        MediaQuery.of(context).size.width > mobileScreen;
    final primary = theme.lightModeColor.prColor300;

    final bodyContent = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isDesktop ? 24 : 16,
        14,
        isDesktop ? 24 : 16,
        30,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          if (clashes.isNotEmpty)
            _clashBanner(
              theme,
              record,
              clashes,
              service: service,
              canEdit: canUpdateRecord,
            ),
          // Hero Card (modeled after BookingDetailsPage)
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
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment:
                    CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: badge.color,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        spacing: 10,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding:
                                    const EdgeInsets.all(
                                      10,
                                    ),
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(
                                        10,
                                      ),
                                  color: primary.withValues(
                                    alpha: 0.1,
                                  ),
                                ),
                                child: Icon(
                                  Icons
                                      .design_services_rounded,
                                  size: 22,
                                  color: primary,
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
                                      record.serviceName,
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .h4
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 2,
                                    ),
                                    Text(
                                      record
                                                  .customerName
                                                  ?.isNotEmpty ==
                                              true
                                          ? record
                                              .customerName!
                                          : 'Walk-in Customer',
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b3
                                                .fontSize,
                                        color:
                                            Colors
                                                .grey
                                                .shade700,
                                      ),
                                    ),
                                    if (record
                                            .customerAdditionalInfo
                                            ?.trim()
                                            .isNotEmpty ==
                                        true)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(
                                              top: 2,
                                            ),
                                        child: Text(
                                          'Info: ${record.customerAdditionalInfo!.trim()}',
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
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                decoration: BoxDecoration(
                                  color: badge.color
                                      .withValues(
                                        alpha: 0.12,
                                      ),
                                  borderRadius:
                                      BorderRadius.circular(
                                        20,
                                      ),
                                  border: Border.all(
                                    color: badge.color
                                        .withValues(
                                          alpha: 0.35,
                                        ),
                                  ),
                                ),
                                child: Text(
                                  badge.label,
                                  style: TextStyle(
                                    color: badge.color,
                                    fontWeight:
                                        FontWeight.bold,
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.shade100,
                          ),
                          ...(() {
                            final mode =
                                service?.timingModeEnum ??
                                ServiceTimingMode.quick;
                            final startLabel =
                                switch (mode) {
                                  ServiceTimingMode.quick =>
                                    'Date & Time',
                                  ServiceTimingMode
                                      .dropOff =>
                                    'Drop-off Date',
                                  ServiceTimingMode
                                      .scheduled =>
                                    'Start',
                                };
                            final showEndLine =
                                mode !=
                                    ServiceTimingMode
                                        .quick ||
                                record.endedAt != null ||
                                record.end != null;
                            final endLabel = switch (mode) {
                              ServiceTimingMode.quick =>
                                record.endedAt != null
                                    ? 'Completed'
                                    : 'End',
                              ServiceTimingMode.dropOff =>
                                record.endedAt != null
                                    ? 'Picked Up'
                                    : record.end != null
                                    ? 'Pickup'
                                    : 'Pickup Date',
                              ServiceTimingMode.scheduled =>
                                record.endedAt != null
                                    ? 'Ended'
                                    : record.end != null
                                    ? 'Scheduled End'
                                    : 'End',
                            };
                            final endValue =
                                record.endedAt != null
                                    ? fmt.format(
                                      record.endedAt!,
                                    )
                                    : record.end != null
                                    ? fmt.format(
                                      record.end!,
                                    )
                                    : (mode ==
                                            ServiceTimingMode
                                                .dropOff
                                        ? 'Not Set'
                                        : 'Open-ended (manual end)');
                            return [
                              _InfoLine(
                                icon:
                                    mode ==
                                            ServiceTimingMode
                                                .quick
                                        ? Icons
                                            .calendar_today_outlined
                                        : Icons
                                            .login_rounded,
                                label: startLabel,
                                value: fmt.format(
                                  record.start,
                                ),
                              ),
                              if (showEndLine)
                                _InfoLine(
                                  icon:
                                      Icons.logout_rounded,
                                  label: endLabel,
                                  value: endValue,
                                ),
                            ];
                          })(),
                          if (record.startedAt != null)
                            _InfoLine(
                              icon:
                                  Icons.play_circle_outline,
                              label: 'Started',
                              value: fmt.format(
                                record.startedAt!,
                              ),
                            ),
                          if (record.attendantLabel != null)
                            _InfoLine(
                              icon: Icons.person_outline,
                              label: 'Attendant',
                              value: record.attendantLabel!,
                            ),
                          if (record.tagNumber
                                  ?.trim()
                                  .isNotEmpty ==
                              true)
                            _InfoLine(
                              icon:
                                  Icons
                                      .confirmation_number_outlined,
                              label: 'Claim Tag #',
                              value:
                                  record.tagNumber!.trim(),
                            ),
                          if (record.intakeNotes
                                  ?.trim()
                                  .isNotEmpty ==
                              true)
                            _InfoLine(
                              icon:
                                  Icons
                                      .inventory_2_outlined,
                              label: 'Intake Details',
                              value:
                                  IntakeItemsListField.formatInline(
                                    record.intakeNotes!,
                                  ),
                            ),
                          if (record.comment?.isNotEmpty ==
                              true)
                            _InfoLine(
                              icon: Icons.notes_rounded,
                              label: 'Note',
                              value: record.comment!,
                            ),
                          if (record
                                  .cancelReason
                                  ?.isNotEmpty ==
                              true)
                            _InfoLine(
                              icon: Icons.cancel_outlined,
                              label: 'Cancel Reason',
                              value: record.cancelReason!,
                              valueColor:
                                  Colors.red.shade700,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Quick Actions Row
          if (!record.isCalledOff && canUpdateRecord)
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (canStart)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          Colors.green.shade700,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          8,
                        ),
                      ),
                    ),
                    onPressed:
                        () => _startService(theme, record),
                    icon: const Icon(
                      Icons.play_circle_outline,
                      size: 18,
                    ),
                    label: const Text('Start Service'),
                  ),
                if (canEnd && canPay)
                  ElevatedButton.icon(
                    key: const ValueKey(
                      'payBalanceAndCompleteBtn',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.teal.shade700,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          8,
                        ),
                      ),
                    ),
                    onPressed:
                        () => _payBalanceAndComplete(
                          theme,
                          record,
                          money,
                          service,
                        ),
                    icon: const Icon(
                      Icons.check_circle_outline,
                      size: 18,
                    ),
                    label: const Text(
                      'Pay Balance & Complete',
                    ),
                  ),
                if (canEnd)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          Colors.orange.shade700,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          8,
                        ),
                      ),
                    ),
                    onPressed:
                        () => _endService(
                          theme,
                          record,
                          service,
                        ),
                    icon: const Icon(
                      Icons.stop_circle_outlined,
                      size: 18,
                    ),
                    label: const Text('End Service'),
                  ),
                if (!record.isCalledOff && canUpdateRecord)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          8,
                        ),
                      ),
                    ),
                    onPressed:
                        () => _addItems(theme, record),
                    icon: const Icon(
                      Icons.add_shopping_cart,
                      size: 18,
                    ),
                    label: Text(
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                      ),
                      'Add Items',
                    ),
                  ),
                if (canPay)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: primary,
                      side: BorderSide(color: primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          8,
                        ),
                      ),
                    ),
                    onPressed:
                        () => _addPayment(
                          theme,
                          record,
                          money,
                        ),
                    icon: const Icon(
                      Icons.payments_outlined,
                      size: 18,
                    ),
                    label: const Text('Add Payment'),
                  ),
              ],
            ),

          // Customizable Service Status Card (with Confirmation on every change!)
          if (statuses.isNotEmpty &&
              !record.isCalledOff &&
              canUpdateStatus)
            _SectionCard(
              icon: Icons.track_changes_rounded,
              title: 'Service Status',
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    statuses.map((s) {
                      final isSelected =
                          record.serviceStatus == s.key;
                      return ChoiceChip(
                        visualDensity:
                            VisualDensity.compact,
                        label: Text(s.label),
                        selected: isSelected,
                        selectedColor: s.color.withValues(
                          alpha: 0.16,
                        ),
                        labelStyle: TextStyle(
                          color:
                              isSelected
                                  ? s.color
                                  : Colors.grey.shade700,
                          fontWeight:
                              isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                        ),
                        onSelected:
                            (_) => _changeStatus(
                              theme,
                              record,
                              s,
                            ),
                      );
                    }).toList(),
              ),
            ),

          // Billing Summary Card (KPI tiles + breakdown like BookingDetailsPage)
          _SectionCard(
            icon: Icons.receipt_long_rounded,
            title: 'Billing Summary',
            child: Column(
              spacing: 10,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: _KpiTile(
                        label: 'Total',
                        value: formatMoneyMid(
                          amount: money.total,
                          context: context,
                        ),
                        color: primary,
                      ),
                    ),
                    Expanded(
                      child: _KpiTile(
                        label: 'Paid',
                        value: formatMoneyMid(
                          amount: money.paid,
                          context: context,
                        ),
                        color: Colors.green.shade700,
                      ),
                    ),
                    Expanded(
                      child: _KpiTile(
                        label: 'Balance',
                        value: formatMoneyMid(
                          amount: money.owed,
                          context: context,
                        ),
                        color:
                            money.owed > 0.01
                                ? Colors.red.shade700
                                : Colors.green.shade700,
                      ),
                    ),
                  ],
                ),
                Divider(
                  height: 1,
                  color: Colors.grey.shade200,
                ),
                _MoneyRow(
                  label: 'Service Charge',
                  value: formatMoneyMid(
                    amount: money.serviceAmount,
                    context: context,
                  ),
                ),
                if (money.extraServicesTotal > 0)
                  _MoneyRow(
                    label: 'Additional Services',
                    value: formatMoneyMid(
                      amount: money.extraServicesTotal,
                      context: context,
                    ),
                  ),
                if (money.itemsTotal > 0)
                  _MoneyRow(
                    label: 'Added Items',
                    value: formatMoneyMid(
                      amount: money.itemsTotal,
                      context: context,
                    ),
                  ),
                if (money.overpaid > 0.01) ...[
                  Divider(
                    height: 1,
                    color: Colors.grey.shade200,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Overpaid: ${formatMoneyMid(amount: money.overpaid, context: context)}',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange.shade800,
                          ),
                        ),
                      ),
                      if (canRefund)
                        TextButton.icon(
                          onPressed:
                              () => _refundHeld(
                                theme,
                                record,
                                maxAmount: money.overpaid,
                                isOverpayment: true,
                              ),
                          icon: const Icon(
                            Icons.undo_rounded,
                            size: 16,
                          ),
                          label: const Text(
                            'Refund Overpayment',
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),

          // Additional Services Section
          _SectionCard(
            icon: Icons.design_services_outlined,
            title:
                'Additional Services (${record.extraServices.length})',
            trailing:
                !record.isCalledOff && canUpdateRecord
                    ? TextButton.icon(
                      onPressed:
                          () => _addExtraService(
                            theme,
                            record,
                          ),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                        ),
                        'Add Service',
                      ),
                    )
                    : null,
            child:
                record.extraServices.isEmpty
                    ? Text(
                      'No additional services bundled in this visit.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    )
                    : Column(
                      spacing: 6,
                      children: [
                        for (
                          var i = 0;
                          i < record.extraServices.length;
                          i++
                        )
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius:
                                  BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.grey.shade200,
                              ),
                            ),
                            child: ListTile(
                              dense: true,
                              title: Text(
                                record
                                    .extraServices[i]
                                    .serviceName,
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b3
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                [
                                  'Qty: ${record.extraServices[i].quantity == record.extraServices[i].quantity.roundToDouble() ? record.extraServices[i].quantity.toInt() : record.extraServices[i].quantity}${record.extraServices[i].unitName != null ? ' ${record.extraServices[i].unitName}' : ''}',
                                  if (record
                                          .extraServices[i]
                                          .attendantName
                                          ?.trim()
                                          .isNotEmpty ==
                                      true)
                                    record
                                        .extraServices[i]
                                        .attendantName!
                                        .trim(),
                                  if (record
                                          .extraServices[i]
                                          .start !=
                                      null)
                                    formatDateWithTime(
                                      record
                                          .extraServices[i]
                                          .start!,
                                    ),
                                  if (record
                                          .extraServices[i]
                                          .tagNumber
                                          ?.trim()
                                          .isNotEmpty ==
                                      true)
                                    'Tag: ${record.extraServices[i].tagNumber!.trim()}',
                                  if (record
                                          .extraServices[i]
                                          .note
                                          ?.trim()
                                          .isNotEmpty ==
                                      true)
                                    record
                                        .extraServices[i]
                                        .note!
                                        .trim(),
                                ].join(' · '),
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                  color:
                                      Colors.grey.shade600,
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize:
                                    MainAxisSize.min,
                                children: [
                                  Text(
                                    formatMoneyMid(
                                      amount:
                                          record
                                              .extraServices[i]
                                              .amount,
                                      context: context,
                                    ),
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
                                  if (!record.isCalledOff &&
                                      canUpdateRecord)
                                    IconButton(
                                      tooltip: 'Remove',
                                      visualDensity:
                                          VisualDensity
                                              .compact,
                                      onPressed:
                                          () =>
                                              _removeExtraService(
                                                theme,
                                                record,
                                                i,
                                              ),
                                      icon: Icon(
                                        Icons.close,
                                        size: 16,
                                        color:
                                            Colors
                                                .grey
                                                .shade600,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
          ),

          // Added Items Section
          _SectionCard(
            icon: Icons.shopping_bag_outlined,
            title: 'Added Items (${orders.length})',
            trailing:
                !record.isCalledOff && canUpdateRecord
                    ? TextButton.icon(
                      onPressed:
                          () => _addItems(theme, record),
                      icon: const Icon(Icons.add, size: 16),
                      label: Text(
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                        ),
                        'Add Items',
                      ),
                    )
                    : null,
            child:
                orders.isEmpty
                    ? Text(
                      'No items added to this service record yet.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    )
                    : Column(
                      spacing: 6,
                      children:
                          orders.map((entry) {
                            final kindLabel =
                                entry.kind ==
                                        ServiceRecordOrderKind
                                            .sale
                                    ? 'Paid'
                                    : entry.isPaid
                                    ? 'Bill Paid'
                                    : 'Added to Record';
                            final kindColor =
                                entry.isPaid
                                    ? Colors.green.shade700
                                    : Colors
                                        .orange
                                        .shade800;
                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius:
                                    BorderRadius.circular(
                                      8,
                                    ),
                                border: Border.all(
                                  color:
                                      Colors.grey.shade200,
                                ),
                              ),
                              child: ListTile(
                                dense: true,
                                title: Text(
                                  entry.summary,
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  '${DateFormat('d MMM, h:mm a').format(entry.createdAt)} · $kindLabel',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                    color: kindColor,
                                  ),
                                ),
                                trailing: Text(
                                  formatMoneyMid(
                                    amount: entry.total,
                                    context: context,
                                  ),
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
                                onTap: () {
                                  if (entry.receipt !=
                                          null ||
                                      entry.invoice !=
                                          null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (
                                              _,
                                            ) => ReceiptPage(
                                              response:
                                                  entry.invoice !=
                                                          null
                                                      ? CheckoutResponse(
                                                        invoice:
                                                            entry.invoice,
                                                      )
                                                      : CheckoutResponse(
                                                        receipt:
                                                            entry.receipt,
                                                      ),
                                              isMain: false,
                                            ),
                                      ),
                                    );
                                  }
                                },
                              ),
                            );
                          }).toList(),
                    ),
          ),

          // Payments & Refunds Section
          _SectionCard(
            icon: Icons.payments_outlined,
            title:
                'Payments & Refunds (${paymentReceipts.length})',
            child:
                paymentReceipts.isEmpty
                    ? Text(
                      'No direct payments recorded yet.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    )
                    : Column(
                      spacing: 6,
                      children:
                          paymentReceipts.map((r) {
                            final isRefund =
                                r.isServiceRecordRefund;
                            return Container(
                              decoration: BoxDecoration(
                                color: Colors.grey.shade50,
                                borderRadius:
                                    BorderRadius.circular(
                                      8,
                                    ),
                                border: Border.all(
                                  color:
                                      Colors.grey.shade200,
                                ),
                              ),
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  isRefund
                                      ? Icons.undo
                                      : Icons
                                          .check_circle_outline,
                                  size: 20,
                                  color:
                                      isRefund
                                          ? Colors
                                              .red
                                              .shade600
                                          : Colors
                                              .green
                                              .shade700,
                                ),
                                title: Text(
                                  isRefund
                                      ? 'Refund (${r.paymentMethod})'
                                      : 'Payment (${r.paymentMethod})',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  DateFormat(
                                    'd MMM yyyy, h:mm a',
                                  ).format(r.createdAt),
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                  ),
                                ),
                                trailing: Text(
                                  '${isRefund ? '-' : ''}${formatMoneyMid(amount: r.getTotalRevenue().abs(), context: context)}',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                    color:
                                        isRefund
                                            ? Colors
                                                .red
                                                .shade700
                                            : Colors
                                                .green
                                                .shade700,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                    ),
          ),

          if (canPay)
            MainButtonP(
              themeProvider: theme,
              action:
                  () => _addPayment(theme, record, money),
              text:
                  'Pay Balance (${formatMoneyMid(amount: money.owed, context: context)})',
            ),
        ],
      ),
    );

    final innerScaffold = Scaffold(
      backgroundColor: Colors.white,
      appBar: appBar(
        context: context,
        title: 'Service Record Details',
        widget: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (service != null &&
                !record.isCalledOff &&
                canUpdateRecord)
              IconButton(
                tooltip: 'Edit Record',
                onPressed: () => _openEdit(service, record),
                icon: const Icon(Icons.edit_outlined),
              ),
            PopupMenuButton<String>(
              tooltip: 'More Options',
              offset: const Offset(-10, 40),
              color: Colors.white,
              onSelected: (val) async {
                if (val == 'settings') {
                  await showPrinterSettingsDialog(context);
                  return;
                }
                if (val == 'print') {
                  await printServiceRecord(
                    context: context,
                    theme: theme,
                    record: record,
                    money: money,
                    orders: orders,
                    payments: paymentReceipts,
                  );
                  return;
                }
                if (val == 'download') {
                  await downloadServiceRecordPdf(
                    context: context,
                    theme: theme,
                    record: record,
                    money: money,
                    orders: orders,
                    payments: paymentReceipts,
                  );
                  return;
                }
                if (val == 'no_show') {
                  _markNoShow(
                    theme,
                    record,
                    canRefund: canRefund,
                  );
                }
                if (val == 'reopen') _reopen(theme, record);
                if (val == 'cancel')
                  _cancelRecord(theme, record);
                if (val == 'refund')
                  _refundHeld(theme, record);
                if (val == 'delete')
                  _deleteRecord(theme, record);
              },
              itemBuilder:
                  (_) => [
                    PopupMenuItem<String>(
                      value: 'print',
                      child: Row(
                        spacing: 10,
                        children: [
                          Icon(
                            Icons.print_outlined,
                            size: 18,
                            color:
                                theme
                                    .lightModeColor
                                    .prColor300,
                          ),
                          Text(
                            'Print',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'download',
                      child: Row(
                        spacing: 10,
                        children: [
                          Icon(
                            Icons.download_outlined,
                            size: 18,
                            color:
                                theme
                                    .lightModeColor
                                    .prColor300,
                          ),
                          Text(
                            'Download PDF',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'settings',
                      child: Row(
                        spacing: 10,
                        children: [
                          Icon(
                            Icons.settings_outlined,
                            size: 18,
                            color: Colors.grey.shade700,
                          ),
                          Text(
                            'Printer Settings',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (menu.isNotEmpty)
                      const PopupMenuDivider(),
                    ...menu,
                  ],
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          bodyContent,
          if (isBusy)
            Container(
              color: Colors.black26,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: Colors.grey.shade100,
        body: Center(
          child: Container(
            constraints: const BoxConstraints(
              maxWidth: 780,
            ),
            margin: const EdgeInsets.symmetric(
              vertical: 28,
              horizontal: 20,
            ),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: const [
                BoxShadow(
                  color: Color.fromARGB(39, 4, 1, 41),
                  blurRadius: 10,
                ),
              ],
            ),
            child: innerScaffold,
          ),
        ),
      );
    }

    return innerScaffold;
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final Widget child;

  const _SectionCard({
    required this.icon,
    required this.title,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 17,
                color: theme.lightModeColor.prColor300,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (trailing != null) trailing!,
            ],
          ),
          child,
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoLine({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: valueColor ?? Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: color.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _MoneyRow extends StatelessWidget {
  final String label;
  final String value;

  const _MoneyRow({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            color: Colors.grey.shade700,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
