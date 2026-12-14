import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/components/refund_method_picker.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// What staff answered: how the money is settled, or (null) that it is
// decided later.
class SettlementAnswer {
  final SettlementRequest? request;

  const SettlementAnswer(this.request);
}

// Asks what happens to the money on a service being called off
// ([statusKey]) or called off earlier ([calledOffAlready]). Null when
// staff went back.
Future<SettlementAnswer?> showServiceSettlementDialog({
  required BuildContext context,
  required ServiceLineDetails line,
  required String statusKey,
  required SettlementQuote quote,
  required String? customerUuid,
  required String? customerName,
  bool calledOffAlready = false,
}) => showDialog<SettlementAnswer>(
  context: context,
  builder:
      (_) => ServiceSettlementDialog(
        line: line,
        statusKey: statusKey,
        quote: quote,
        customerUuid: customerUuid,
        customerName: customerName,
        calledOffAlready: calledOffAlready,
      ),
);

class ServiceSettlementDialog extends StatefulWidget {
  final ServiceLineDetails line;
  final String statusKey;
  final SettlementQuote quote;
  final String? customerUuid;
  final String? customerName;
  final bool calledOffAlready;

  const ServiceSettlementDialog({
    super.key,
    required this.line,
    required this.statusKey,
    required this.quote,
    required this.customerUuid,
    required this.customerName,
    required this.calledOffAlready,
  });

  @override
  State<ServiceSettlementDialog> createState() =>
      _ServiceSettlementDialogState();
}

class _ServiceSettlementDialogState extends State<ServiceSettlementDialog> {
  late SettlementChoice? choice = settlementStatuses[widget.statusKey];
  int method = BookingPaymentOption.cash;
  PaymentMethod? bank;
  String? error;
  late final amountController = TextEditingController(
    text: _plain(widget.quote.paid),
  );

  // 2500, 2500.5: what the money field takes.
  String _plain(double amount) {
    final text = amount.toStringAsFixed(2);
    return text.endsWith('.00') ? text.substring(0, text.length - 3) : text;
  }

  double get amount =>
      double.tryParse(amountController.text.replaceAll(',', '').trim()) ?? 0;

  @override
  void dispose() {
    amountController.dispose();
    super.dispose();
  }

  String? _unavailable(SettlementChoice option) => ServicesProvider()
      .settlementChoiceError(option, customerUuid: widget.customerUuid);

  String _detail(SettlementChoice option) => switch (option) {
    SettlementChoice.account =>
      'Added to ${widget.customerName ?? 'the customer'}\'s balance.',
    SettlementChoice.refund => 'Given back by cash or bank.',
    _ => 'Nothing is given back.',
  };

  void _confirm() {
    final picked = choice;
    if (picked == null) {
      setState(() => error = 'Choose what happens to the money.');
      return;
    }
    if (!picked.givesBack) {
      Navigator.of(
        context,
      ).pop(const SettlementAnswer(SettlementRequest.keep()));
      return;
    }
    final back = settlementAllowsPart ? amount : widget.quote.paid;
    final problem = settlementAmountError(back, widget.quote);
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    Navigator.of(context).pop(
      SettlementAnswer(
        picked == SettlementChoice.account
            ? SettlementRequest.account(amount: back)
            : SettlementRequest.refund(
              amount: back,
              method: refundMethodName(method, bank),
              bank: method == BookingPaymentOption.bank ? bank : null,
            ),
      ),
    );
  }

  Widget _option(ThemeProvider theme, SettlementChoice option) {
    final unavailable = _unavailable(option);
    final selected = choice == option;
    final color =
        unavailable != null
            ? Colors.grey.shade500
            : selected
            ? theme.lightModeColor.prColor250
            : Colors.black87;
    return InkWell(
      key: ValueKey('settlementChoice-${option.key}'),
      borderRadius: BorderRadius.circular(10),
      mouseCursor:
          unavailable == null ? SystemMouseCursors.click : MouseCursor.defer,
      onTap:
          unavailable != null
              ? null
              : () => setState(() {
                choice = option;
                error = null;
              }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color:
              selected
                  ? theme.lightModeColor.prColor250.withValues(alpha: 0.06)
                  : Colors.grey.shade50,
          border: Border.all(
            color:
                selected
                    ? theme.lightModeColor.prColor250
                    : Colors.grey.shade200,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          spacing: 10,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
              color: color,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.label,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b2.fontSize,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                  Text(
                    unavailable ?? _detail(option),
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    String money(double amount) =>
        formatMoneyBig(amount: amount, context: context);
    final paid = widget.quote.paid;
    final givesBack = choice?.givesBack == true;
    final kept = paid - amount;
    return DialogTemplate(
      theme: theme,
      title:
          widget.calledOffAlready
              ? 'Settle Deposit'
              : widget.statusKey == 'no_show'
              ? 'Customer Didn\'t Show?'
              : widget.line.isAppointment
              ? 'Cancel Appointment?'
              : 'Cancel Service?',
      message:
          '${serviceLineName(widget.line)}: ${money(paid)} has been paid. '
          'What happens to it?',
      cancelText: 'Go Back',
      actionButtonText: switch (choice) {
        SettlementChoice.refund => 'Refund',
        SettlementChoice.account => 'Move to Account',
        SettlementChoice.kept => 'Keep It',
        _ => 'Confirm',
      },
      action: _confirm,
      widget: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            for (final option in offeredSettlementChoices)
              _option(theme, option),
            if (givesBack) ...[
              if (choice == SettlementChoice.refund)
                RefundMethodPicker(
                  theme: theme,
                  method: method,
                  bank: bank,
                  // The account is a choice of its own above.
                  accountAllowed: false,
                  onMethod: (picked) => setState(() => method = picked),
                  onBank: (picked) => setState(() => bank = picked),
                ),
              if (settlementAllowsPart)
                MoneyTextfield(
                  key: const ValueKey('settlementAmount'),
                  title: 'Amount to Give Back',
                  hint: 'Enter Amount',
                  controller: amountController,
                  theme: theme,
                  onChanged: (_) => setState(() => error = null),
                ),
              if (settlementAllowsPart && kept >= 0.005 && amount > 0)
                Text(
                  'The shop keeps ${money(kept)}.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
            if (error != null)
              Text(
                error!,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: theme.lightModeColor.errorColor200,
                ),
              ),
            if (!widget.calledOffAlready)
              Align(
                child: TextButton(
                  key: const ValueKey('settlementLater'),
                  onPressed:
                      () => Navigator.of(
                        context,
                      ).pop(const SettlementAnswer(null)),
                  child: Text(
                    'Decide Later',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                      color: theme.lightModeColor.prColor250,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Asks to open business for the records giving money back makes, in the
// document's department. False when it stays closed.
Future<bool> _openForSettlement(
  BuildContext context,
  SettlementRequest request, {
  required String? receiptUuid,
  required String? invoiceUuid,
}) async {
  final services = ServicesProvider();
  final department = services.settlementDepartment(
    receiptUuid: receiptUuid,
    invoiceUuid: invoiceUuid,
  );
  for (final type in services.settlementRecordTypes(request.choice)) {
    if (!context.mounted ||
        !await ensureBusinessOpenForRecord(
          context,
          recordType: type,
          departmentUuid: department.uuid,
          departmentName: department.name,
        )) {
      return false;
    }
  }
  return true;
}

// The page's copy of the line follows the saved row.
void _follow(
  ServiceLineDetails line, {
  String? receiptUuid,
  String? invoiceUuid,
}) {
  final saved = ServicesProvider().savedServiceLine(
    receiptUuid: receiptUuid,
    invoiceUuid: invoiceUuid,
    lineUuid: serviceLineUuid(line) ?? '',
  );
  if (saved == null) return;
  if (line is TempProductSaleRecord) line.serviceStatus = saved.serviceStatus;
  line.serviceSettlement = saved.serviceSettlement;
}

// Sets a sold service's status, from any page. Calling off a service
// that money was paid for first asks what happens to the money; without
// money [confirm] is asked instead, when given. Null when staff went
// back.
Future<ServiceStatusChange?> changeSoldServiceStatus({
  required BuildContext context,
  required ServiceLineDetails line,
  required String statusKey,
  String? receiptUuid,
  String? invoiceUuid,
  String? orderUuid,
  Future<bool> Function()? confirm,
}) async {
  final services = ServicesProvider();
  final lineUuid = serviceLineUuid(line) ?? '';
  final asksAboutMoney =
      orderUuid == null &&
      settlementStatuses.containsKey(statusKey) &&
      !line.isSettled &&
      userCanUpdateServiceStatus();
  final quote =
      asksAboutMoney
          ? await services.settlementQuote(
            receiptUuid: receiptUuid,
            invoiceUuid: invoiceUuid,
            lineUuid: lineUuid,
          )
          : null;
  if (!context.mounted) return null;

  SettlementRequest? request;
  if (quote?.hasMoney == true) {
    final customer = services.settlementCustomer(
      receiptUuid: receiptUuid,
      invoiceUuid: invoiceUuid,
    );
    final answer = await showServiceSettlementDialog(
      context: context,
      line: line,
      statusKey: statusKey,
      quote: quote!,
      customerUuid: customer.uuid,
      customerName: customer.name,
    );
    if (answer == null || !context.mounted) return null;
    request = answer.request;
  } else if (await confirm?.call() == false) {
    return null;
  }
  if (request != null &&
      (!context.mounted ||
          !await _openForSettlement(
            context,
            request,
            receiptUuid: receiptUuid,
            invoiceUuid: invoiceUuid,
          ))) {
    return null;
  }
  final change =
      request == null
          ? await services.setServiceLineStatus(
            receiptUuid: receiptUuid,
            invoiceUuid: invoiceUuid,
            orderUuid: orderUuid,
            lineUuid: lineUuid,
            statusKey: statusKey,
          )
          : await services.settleServiceLine(
            receiptUuid: receiptUuid,
            invoiceUuid: invoiceUuid,
            lineUuid: lineUuid,
            statusKey: statusKey,
            request: request,
          );
  if (change.saved) {
    setServiceLineSavedStatus(line, statusKey);
    if (orderUuid == null) {
      _follow(line, receiptUuid: receiptUuid, invoiceUuid: invoiceUuid);
    }
  }
  return change;
}

// Under a called-off service on a receipt or invoice: what became of its
// money, with Settle Deposit while nothing was decided and Undo after.
// Nothing for any other line.
class ServiceSettlementRow extends StatefulWidget {
  final ServiceLineDetails line;
  final String? receiptUuid;
  final String? invoiceUuid;
  final ThemeProvider theme;
  final VoidCallback? onChanged;

  const ServiceSettlementRow({
    super.key,
    required this.line,
    required this.theme,
    this.receiptUuid,
    this.invoiceUuid,
    this.onChanged,
  });

  @override
  State<ServiceSettlementRow> createState() => _ServiceSettlementRowState();
}

class _ServiceSettlementRowState extends State<ServiceSettlementRow> {
  bool saving = false;

  String get lineUuid => serviceLineUuid(widget.line) ?? '';

  Future<void> _run(Future<ServiceStatusChange?> Function() work) async {
    setState(() => saving = true);
    final change = await work();
    if (!mounted) return;
    setState(() => saving = false);
    if (change == null) return;
    if (change.saved) {
      _follow(
        widget.line,
        receiptUuid: widget.receiptUuid,
        invoiceUuid: widget.invoiceUuid,
      );
      setState(() {});
      widget.onChanged?.call();
      return;
    }
    await showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: widget.theme,
            title: 'Not Saved',
            message: change.error ?? 'The settlement could not be saved.',
          ),
    );
  }

  Future<ServiceStatusChange?> _settle() async {
    final services = ServicesProvider();
    final quote = await services.settlementQuote(
      receiptUuid: widget.receiptUuid,
      invoiceUuid: widget.invoiceUuid,
      lineUuid: lineUuid,
    );
    if (!mounted) return null;
    if (quote == null) {
      return const ServiceStatusChange.refused(
        'This service could not be found.',
      );
    }
    var request = const SettlementRequest.keep();
    if (quote.hasMoney) {
      final customer = services.settlementCustomer(
        receiptUuid: widget.receiptUuid,
        invoiceUuid: widget.invoiceUuid,
      );
      final answer = await showServiceSettlementDialog(
        context: context,
        line: widget.line,
        statusKey: serviceLineSavedStatus(widget.line) ?? '',
        quote: quote,
        customerUuid: customer.uuid,
        customerName: customer.name,
        calledOffAlready: true,
      );
      if (answer?.request == null || !mounted) return null;
      request = answer!.request!;
      if (!await _openForSettlement(
        context,
        request,
        receiptUuid: widget.receiptUuid,
        invoiceUuid: widget.invoiceUuid,
      )) {
        return null;
      }
    }
    return services.settleServiceLine(
      receiptUuid: widget.receiptUuid,
      invoiceUuid: widget.invoiceUuid,
      lineUuid: lineUuid,
      request: request,
    );
  }

  Future<ServiceStatusChange?> _undo(ServiceSettlement settlement) async {
    final previous = settlement.previousStatus;
    final status =
        previous == null
            ? ''
            : ' The service goes back to '
                '${serviceStatusDefinition(previous, widget.line.serviceUuid).label}.';
    final back = formatMoneyBig(
      amount: settlement.returned,
      context: context,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => ConfirmationAlert(
            theme: widget.theme,
            title: 'Undo Settlement?',
            message:
                '${!settlement.gaveBack
                    ? 'The money is no longer marked as kept.'
                    : settlement.choice == SettlementChoice.account
                    ? '$back comes off the customer\'s account, and its '
                        'refund receipt is deleted.'
                    : 'The refund receipt for $back is deleted. Make sure '
                        'the shop has the money.'}'
                '$status',
            actionButtonText: 'Undo It',
            cancelButtonText: 'Go Back',
            action: () => Navigator.of(dialogContext).pop(true),
          ),
    );
    if (confirmed != true) return null;
    return ServicesProvider().undoSettlement(
      receiptUuid: widget.receiptUuid,
      invoiceUuid: widget.invoiceUuid,
      lineUuid: lineUuid,
    );
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    if (!isCalledOffStatus(serviceLineSavedStatus(line))) {
      return const SizedBox.shrink();
    }
    final settlement = line.settlement;
    final String text;
    final String? action;
    if (settlement != null) {
      text = settlementText(
        settlement,
        (amount) => formatMoneyBig(amount: amount, context: context),
      );
      // Nothing was paid: booking it again is all there is to undo.
      if (text.isEmpty) return const SizedBox.shrink();
      action =
          ServicesProvider().userCanUndoSettlement() ? 'Undo' : null;
    } else {
      final paid =
          ServicesProvider()
              .settlementQuoteHere(
                receiptUuid: widget.receiptUuid,
                invoiceUuid: widget.invoiceUuid,
                lineUuid: lineUuid,
              )
              ?.hasMoney ??
          false;
      text = paid ? 'Deposit not settled' : 'Still in the total';
      action =
          !userCanUpdateServiceStatus()
              ? null
              : paid
              ? 'Settle Deposit'
              : 'Remove From Total';
    }
    return Wrap(
      key: ValueKey('settlement-$lineUuid'),
      spacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          text,
          style: TextStyle(
            fontSize: widget.theme.mobileTexts.b4.fontSize,
            fontWeight: FontWeight.bold,
            color:
                settlement == null
                    ? Colors.orange.shade800
                    : Colors.grey.shade700,
          ),
        ),
        if (saving)
          const SizedBox(
            height: 12,
            width: 12,
            child: CircularProgressIndicator(strokeWidth: 1.5),
          )
        else if (action != null)
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: ValueKey('settlementAction-$lineUuid'),
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(5),
              onTap:
                  () => _run(
                    settlement == null ? _settle : () => _undo(settlement),
                  ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 4,
                ),
                child: Text(
                  action,
                  style: TextStyle(
                    fontSize: widget.theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                    color: widget.theme.lightModeColor.prColor250,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
