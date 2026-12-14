import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/services/record_service/record_service_page.dart';
import 'package:stockall/pages/services/service_record_details/components/service_record_order_dialog.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Service Record Details page (mirrors Hotel's BookingDetailsPage).
/// Supports:
/// - Viewing schedule (start, optional end, endedAt) & live state
/// - Updating customizable per-service status
/// - Manually ending the service (before end time or when end time is not set)
/// - Adding items (Pay Now or Add to Record) via [showServiceRecordOrderDialog]
/// - Recording payments (allocating across unpaid added items then service charge)
/// - Editing, Cancelling (with optional refund), and Deleting the record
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

class _ServiceRecordDetailsPageState extends State<ServiceRecordDetailsPage> {
  bool isBusy = false;

  void _info(ThemeProvider theme, String title, String message) {
    showDialog(
      context: context,
      builder: (_) => InfoAlert(theme: theme, title: title, message: message),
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
        service?.saleStatuses.any((s) => s.key == 'completed') == true;
    setState(() => isBusy = true);
    final res = await returnServiceRecordsProvider().endServiceRecord(
      record,
      completedStatusKey: hasCompleted ? 'completed' : null,
    );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (!res.isOk) {
      _info(theme, 'Failed', res.error ?? 'Could not end service.');
    }
  }

  Future<void> _addItems(ThemeProvider theme, ServiceRecord record) async {
    if (record.isCancelled) {
      _info(
        theme,
        'Record Cancelled',
        'Items cannot be added to a cancelled service record.',
      );
      return;
    }
    await showServiceRecordOrderDialog(context: context, record: record);
    if (mounted) setState(() {});
  }

  Future<void> _addPayment(
    ThemeProvider theme,
    ServiceRecord record,
    ServiceRecordMoney money,
  ) async {
    if (money.owed <= 0.01) {
      _info(theme, 'Fully Paid', 'This service record has no remaining balance.');
      return;
    }
    final amountController = TextEditingController(
      text: money.owed.toStringAsFixed(2),
    );
    String method = PaymentMethods.cash;

    await showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return DialogTemplate(
              theme: theme,
              title: 'Add Payment',
              message:
                  'Balance due: ${formatMoneyMid(amount: money.owed, context: context)}',
              actionButtonText: 'Record Payment',
              cancelText: 'Cancel',
              cancelAction: () => Navigator.of(dialogCtx).pop(),
              action: () async {
                final amt =
                    double.tryParse(
                      amountController.text.replaceAll(',', '').trim(),
                    ) ??
                    0;
                if (amt <= 0.01) return;
                Navigator.of(dialogCtx).pop();
                setState(() => isBusy = true);
                final res = await returnServiceRecordsProvider()
                    .addPaymentWithOrders(
                      record: record,
                      entries: [PaymentEntry(method: method, amount: amt)],
                    );
                if (!mounted) return;
                setState(() => isBusy = false);
                if (!res.isOk) {
                  _info(
                    theme,
                    'Payment Failed',
                    res.error ?? 'Could not record payment.',
                  );
                }
              },
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 12,
                children: [
                  TextField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  DropdownButtonFormField<String>(
                    value: method,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: PaymentMethods.cash,
                        child: Text('Cash'),
                      ),
                      DropdownMenuItem(
                        value: PaymentMethods.bank,
                        child: Text('Bank / Transfer'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => method = v);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    amountController.dispose();
  }

  Future<void> _cancelRecord(ThemeProvider theme, ServiceRecord record) async {
    final reasonController = TextEditingController();
    final refundController = TextEditingController(
      text: record.paid > 0 ? record.paid.toStringAsFixed(2) : '0',
    );
    String refundMethod = PaymentMethods.cash;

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
              actionButtonText: 'Cancel Record',
              cancelText: 'Keep',
              cancelAction: () => Navigator.of(dialogCtx).pop(),
              action: () async {
                final refundAmt =
                    record.paid > 0
                        ? (double.tryParse(
                                  refundController.text
                                      .replaceAll(',', '')
                                      .trim(),
                                ) ??
                                0)
                            .clamp(0.0, record.paid)
                        : 0.0;
                Navigator.of(dialogCtx).pop();
                setState(() => isBusy = true);
                final res = await returnServiceRecordsProvider()
                    .cancelServiceRecord(
                      record: record,
                      reason:
                          reasonController.text.trim().isEmpty
                              ? null
                              : reasonController.text.trim(),
                      refundPayments:
                          refundAmt > 0.01
                              ? [
                                PaymentEntry(
                                  method: refundMethod,
                                  amount: refundAmt,
                                ),
                              ]
                              : const [],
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
                  if (record.paid > 0.01) ...[
                    TextField(
                      controller: refundController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText:
                            'Refund Amount (Max ${formatMoneyMid(amount: record.paid, context: context)})',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    DropdownButtonFormField<String>(
                      value: refundMethod,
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
                          child: Text('Bank / Transfer'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setDialogState(() => refundMethod = v);
                      },
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
    reasonController.dispose();
    refundController.dispose();
  }

  Future<void> _deleteRecord(ThemeProvider theme, ServiceRecord record) async {
    final ok = await _confirm(
      theme,
      title: 'Delete Service Record?',
      message:
          'Are you sure you want to permanently delete this service record?',
      actionText: 'Delete',
    );
    if (!ok || !mounted) return;
    setState(() => isBusy = true);
    await returnServiceRecordsProvider().deleteServiceRecord(record);
    if (!mounted) return;
    setState(() => isBusy = false);
    Navigator.of(context).pop();
  }

  ({String label, Color color}) _stateBadge(ServiceRecordState state) {
    switch (state) {
      case ServiceRecordState.active:
        return (label: 'Active', color: Colors.green.shade700);
      case ServiceRecordState.upcoming:
        return (label: 'Scheduled', color: Colors.blue.shade700);
      case ServiceRecordState.ended:
        return (label: 'Ended', color: Colors.grey.shade700);
      case ServiceRecordState.cancelled:
        return (label: 'Cancelled', color: Colors.red.shade700);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final provider = returnServiceRecordsProvider(context: context);
    returnReceiptProvider(context);
    returnInvoicesProvider(context: context);
    final servicesProvider = returnServicesProvider(context: context);

    final record = provider.recordByUuid(widget.recordUuid);
    if (record == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: appBar(
          context: context,
          title: 'Service Record',
        ),
        body: const Center(child: Text('Service record not found.')),
      );
    }

    final service =
        servicesProvider.services
            .where((s) => s.uuid == record.serviceUuid)
            .firstOrNull;
    final state = serviceRecordStateOf(record);
    final badge = _stateBadge(state);
    final money = provider.moneyOf(record);
    final orders = provider.ordersForRecord(record.uuid);
    final paymentReceipts = provider.paymentReceiptsForRecord(record.uuid);
    final fmt = DateFormat('EEE, d MMM yyyy · h:mm a');
    final statuses = service?.saleStatuses ?? const <ServiceStatusDefinition>[];
    final canEnd =
        !record.isCancelled &&
        record.endedAt == null &&
        !isServiceRecordCompletedStatus(record);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: appBar(
        context: context,
        title: 'Service Record Details',
        widget: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (service != null && !record.isCancelled)
              IconButton(
                tooltip: 'Edit Record',
                onPressed: () {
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
                },
                icon: const Icon(Icons.edit_outlined),
              ),
            PopupMenuButton<String>(
              onSelected: (val) {
                if (val == 'cancel') _cancelRecord(theme, record);
                if (val == 'delete') _deleteRecord(theme, record);
              },
              itemBuilder:
                  (_) => [
                    if (!record.isCancelled)
                      const PopupMenuItem(
                        value: 'cancel',
                        child: Text('Cancel Record'),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text(
                        'Delete Record',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    // Header Card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  record.serviceName,
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.h3.fontSize,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badge.color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: badge.color.withValues(alpha: 0.4),
                                  ),
                                ),
                                child: Text(
                                  badge.label,
                                  style: TextStyle(
                                    color: badge.color,
                                    fontWeight: FontWeight.bold,
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            'Customer: ${record.customerName?.isNotEmpty == true ? record.customerName : 'Walk-in Customer'}',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          Text(
                            'Start: ${fmt.format(record.start)}',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          Text(
                            record.endedAt != null
                                ? 'Ended: ${fmt.format(record.endedAt!)}'
                                : record.end != null
                                ? 'Scheduled End: ${fmt.format(record.end!)}'
                                : 'End: Open-ended (until ended manually)',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          if (record.subStaffName?.isNotEmpty == true)
                            Text(
                              'Attendant: ${record.subStaffName}',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          if (record.comment?.isNotEmpty == true)
                            Text(
                              'Note: ${record.comment}',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                color: Colors.grey.shade700,
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Customizable Service Status Picker
                    if (statuses.isNotEmpty && !record.isCancelled)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Text(
                              'Status',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b2.fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value:
                                    statuses.any(
                                          (s) => s.key == record.serviceStatus,
                                        )
                                        ? record.serviceStatus
                                        : null,
                                decoration: const InputDecoration(
                                  isDense: true,
                                  border: OutlineInputBorder(),
                                  hintText: 'Select status',
                                ),
                                items:
                                    statuses
                                        .map(
                                          (s) => DropdownMenuItem(
                                            value: s.key,
                                            child: Row(
                                              spacing: 8,
                                              children: [
                                                CircleAvatar(
                                                  radius: 4,
                                                  backgroundColor: s.color,
                                                ),
                                                Text(s.label),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                onChanged: (val) async {
                                  if (val == null ||
                                      val == record.serviceStatus) {
                                    return;
                                  }
                                  await provider.updateServiceStatus(
                                    record,
                                    val,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Quick Action Buttons (End Service, Add Items, Add Payment)
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        if (canEnd)
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange.shade700,
                              foregroundColor: Colors.white,
                            ),
                            onPressed:
                                () => _endService(theme, record, service),
                            icon: const Icon(Icons.stop_circle_outlined, size: 18),
                            label: const Text('End Service'),
                          ),
                        if (!record.isCancelled)
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: theme.lightModeColor.prColor300,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () => _addItems(theme, record),
                            icon: const Icon(Icons.add_shopping_cart, size: 18),
                            label: const Text('Add Items'),
                          ),
                        if (!record.isCancelled && money.owed > 0.01)
                          OutlinedButton.icon(
                            onPressed: () => _addPayment(theme, record, money),
                            icon: const Icon(Icons.payments_outlined, size: 18),
                            label: const Text('Add Payment'),
                          ),
                      ],
                    ),

                    // Financial Summary Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Text(
                            'Billing Summary',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b2.fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          _MoneyRow(
                            label: 'Service Charge',
                            value: formatMoneyMid(
                              amount: money.serviceAmount,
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
                          const Divider(),
                          _MoneyRow(
                            label: 'Total',
                            value: formatMoneyMid(
                              amount: money.total,
                              context: context,
                            ),
                            bold: true,
                          ),
                          _MoneyRow(
                            label: 'Paid',
                            value: formatMoneyMid(
                              amount: money.paid,
                              context: context,
                            ),
                            valueColor: Colors.green.shade700,
                          ),
                          _MoneyRow(
                            label: 'Balance Due',
                            value: formatMoneyMid(
                              amount: money.owed,
                              context: context,
                            ),
                            bold: true,
                            valueColor:
                                money.owed > 0.01
                                    ? Colors.red.shade700
                                    : Colors.green.shade700,
                          ),
                        ],
                      ),
                    ),

                    // Added Items Section
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Added Items (${orders.length})',
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b2.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (!record.isCancelled)
                                TextButton.icon(
                                  onPressed: () => _addItems(theme, record),
                                  icon: const Icon(Icons.add, size: 16),
                                  label: const Text('Add Items'),
                                ),
                            ],
                          ),
                          if (orders.isEmpty)
                            Text(
                              'No items added to this service record yet.',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                color: Colors.grey.shade600,
                              ),
                            )
                          else
                            ...orders.map((entry) {
                              final kindLabel =
                                  entry.kind == ServiceRecordOrderKind.sale
                                      ? 'Paid'
                                      : entry.isPaid
                                      ? 'Bill Paid'
                                      : 'Added to Record';
                              final kindColor =
                                  entry.isPaid
                                      ? Colors.green.shade700
                                      : Colors.orange.shade800;
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  entry.summary,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  '${DateFormat('d MMM, h:mm a').format(entry.createdAt)} · $kindLabel',
                                  style: TextStyle(color: kindColor),
                                ),
                                trailing: Text(
                                  formatMoneyMid(
                                    amount: entry.total,
                                    context: context,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                onTap: () {
                                  if (entry.receipt != null ||
                                      entry.invoice != null) {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder:
                                            (_) => ReceiptPage(
                                              response:
                                                  entry.invoice != null
                                                      ? CheckoutResponse(
                                                        invoice: entry.invoice,
                                                      )
                                                      : CheckoutResponse(
                                                        receipt: entry.receipt,
                                                      ),
                                              isMain: false,
                                            ),
                                      ),
                                    );
                                  }
                                },
                              );
                            }),
                        ],
                      ),
                    ),

                    // Payments & Refunds Section
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: [
                          Text(
                            'Payments (${paymentReceipts.length})',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b2.fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (paymentReceipts.isEmpty)
                            Text(
                              'No direct payments recorded yet.',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                color: Colors.grey.shade600,
                              ),
                            )
                          else
                            ...paymentReceipts.map((r) {
                              final isRefund = r.isServiceRecordRefund;
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(
                                  isRefund
                                      ? Icons.undo
                                      : Icons.check_circle_outline,
                                  color:
                                      isRefund
                                          ? Colors.red.shade600
                                          : Colors.green.shade700,
                                ),
                                title: Text(
                                  isRefund
                                      ? 'Refund (${r.paymentMethod})'
                                      : 'Payment (${r.paymentMethod})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  DateFormat('d MMM yyyy, h:mm a')
                                      .format(r.createdAt),
                                ),
                                trailing: Text(
                                  '${isRefund ? '-' : ''}${formatMoneyMid(amount: r.getTotalRevenue(), context: context)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color:
                                        isRefund
                                            ? Colors.red.shade700
                                            : Colors.green.shade700,
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    ),

                    if (!record.isCancelled && money.owed > 0.01)
                      MainButtonP(
                        themeProvider: theme,
                        action: () => _addPayment(theme, record, money),
                        text:
                            'Pay Balance (${formatMoneyMid(amount: money.owed, context: context)})',
                      ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
          if (isBusy)
            Container(
              color: Colors.black26,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _MoneyRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _MoneyRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.bold : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
