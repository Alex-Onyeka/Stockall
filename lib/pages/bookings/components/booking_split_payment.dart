import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// Split payment for a booking, working and looking like Make Sales page
// 2's split (PaymentMethodSection), which reads the cart and so can't be
// reused here: it starts empty, "+ Add Payment Method" adds Cash, Bank,
// each custom bank or the customer's Account, each with its amount (a
// new one starts with what is left), and Remaining shows what is still
// to split. Reports the rows on every change.
class BookingSplitPayment extends StatefulWidget {
  // The amount being paid.
  final double amount;
  // The saved customer's balance (Manage Customer Account on), else null:
  // Account can't be added.
  final double? accountBalance;
  final List<BookingSplitRow> initial;
  final ValueChanged<List<BookingSplitRow>> onChanged;

  const BookingSplitPayment({
    super.key,
    required this.amount,
    required this.accountBalance,
    required this.onChanged,
    this.initial = const [],
  });

  @override
  State<BookingSplitPayment> createState() => _BookingSplitPaymentState();
}

class _BookingSplitPaymentState extends State<BookingSplitPayment> {
  final List<String> _active = [];
  final Map<String, TextEditingController> _controllers = {};

  bool get _accountAllowed => widget.accountBalance != null;

  List<PaymentMethod> get _banks =>
      returnShopProvider().getCustomPaymentMethods();

  @override
  void initState() {
    super.initState();
    for (final row in widget.initial) {
      if (_active.contains(row.key)) continue;
      if (row.key == PaymentMethods.account && !_accountAllowed) continue;
      _active.add(row.key);
      _controllerFor(row.key).text =
          row.amount > 0 ? row.amount.toStringAsFixed(2) : '';
    }
  }

  @override
  void didUpdateWidget(covariant BookingSplitPayment oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The customer changed and Account is no longer possible.
    if (!_accountAllowed && _active.contains(PaymentMethods.account)) {
      _active.remove(PaymentMethods.account);
      _controllers[PaymentMethods.account]?.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) => _report());
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String key) =>
      _controllers.putIfAbsent(key, TextEditingController.new);

  double _amountOf(String key) =>
      parseRoomAmount(_controllerFor(key).text) ?? 0;

  List<BookingSplitRow> get _rows => [
    for (final key in _active) BookingSplitRow(key, _amountOf(key)),
  ];

  void _report() {
    if (mounted) widget.onChanged(_rows);
  }

  String _label(String key) => PaymentMethod.labelForKey(key, _banks);

  String _fieldTitle(String key) {
    if (key == PaymentMethods.account) {
      return 'Customer Account (${formatMoneyMid(amount: widget.accountBalance ?? 0, context: context)})';
    }
    return _label(key);
  }

  void _alert(String title, String message) {
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: returnTheme(context, listen: false),
            title: title,
            message: message,
          ),
    );
  }

  // As in Make Sales: an amount can't be more than the total, and
  // Account can't be more than the customer's balance.
  void _onFieldChanged(String key, String value) {
    var amount = parseRoomAmount(value) ?? 0;
    if (amount - widget.amount > bookingMoneyTolerance) {
      _alert('Overpayment', '${_label(key)} cannot exceed total amount.');
      amount = widget.amount;
      _controllerFor(key).text = amount.toStringAsFixed(2);
    }
    if (key == PaymentMethods.account) {
      var balance = widget.accountBalance ?? 0;
      if (balance < 0) balance = 0;
      if (amount - balance > bookingMoneyTolerance) {
        _alert(
          'Insufficient Balance',
          'Customer Account cannot exceed the customer\'s balance of ${formatMoneyMid(amount: balance, context: context)}.',
        );
        _controllerFor(key).text = balance.toStringAsFixed(2);
      }
    }
    setState(() {});
    _report();
  }

  void _add(String key) {
    if (_active.contains(key)) return;
    final start = bookingSplitStartAmount(
      key: key,
      total: widget.amount,
      alreadySplit: _rows.fold(0.0, (sum, row) => sum + row.amount),
      accountBalance: widget.accountBalance,
    );
    setState(() {
      _active.add(key);
      _controllerFor(key).text = start > 0 ? start.toStringAsFixed(2) : '';
    });
    _report();
  }

  void _remove(String key) {
    setState(() {
      _active.remove(key);
      _controllerFor(key).clear();
    });
    _report();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final splitTotal = _rows.fold(0.0, (sum, row) => sum + row.amount);
    final remaining = roundMoney(widget.amount - splitTotal);
    final isOff = remaining.abs() > PaymentBreakdown.tolerance;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_active.isEmpty)
            _emptyState(theme)
          else
            for (final key in _active) _row(theme, key),
          const SizedBox(height: 10),
          _addButton(theme),
          const SizedBox(height: 14),
          Row(
            spacing: 5,
            children: [
              Text(
                'Remaining:',
                style: TextStyle(fontSize: theme.mobileTexts.b4.fontSize),
              ),
              Flexible(
                child: Text(
                  formatMoneyMid(amount: isOff ? remaining : 0, context: context),
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                    color: isOff ? Colors.red : Colors.green.shade700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  Widget _emptyState(ThemeProvider theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Column(
        children: [
          Icon(Icons.call_split_rounded, size: 28, color: Colors.grey.shade400),
          const SizedBox(height: 6),
          Text(
            'No payment methods selected yet.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Click "+ Add Payment Method" below to select which channels to split between.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(ThemeProvider theme, String key) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: EditCartTextField(
              key: ValueKey('booking-split-$key'),
              title: _fieldTitle(key),
              hint: 'Amount',
              controller: _controllerFor(key),
              theme: theme,
              onChanged: (value) => _onFieldChanged(key, value),
            ),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: IconButton(
              mouseCursor: SystemMouseCursors.click,
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: const Icon(Icons.clear, color: Colors.redAccent, size: 20),
              tooltip: 'Remove ${_label(key)}',
              onPressed: () => _remove(key),
            ),
          ),
        ],
      ),
    );
  }

  Widget _addButton(ThemeProvider theme) {
    final banks = _banks;
    final available = bookingSplitAvailableKeys(
      active: _active,
      banks: banks,
      accountAllowed: _accountAllowed,
    );
    if (available.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.grey.shade300),
          color: Colors.grey.shade100,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            Icon(
              Icons.check_circle_outline,
              size: 16,
              color: Colors.grey.shade600,
            ),
            Flexible(
              child: Text(
                'All available payment methods added',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return PopupMenuButton<String>(
      tooltip: 'Add payment method to split',
      onSelected: _add,
      itemBuilder: (context) {
        return [
          for (final key in available)
            PopupMenuItem<String>(
              value: key,
              child: _menuRow(theme, key, banks),
            ),
        ];
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          border: Border.all(color: theme.lightModeColor.prColor250),
          borderRadius: BorderRadius.circular(6),
          color: theme.lightModeColor.prColor250.withValues(alpha: 0.05),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            Icon(
              Icons.add_circle_outline,
              size: 16,
              color: theme.lightModeColor.prColor250,
            ),
            Text(
              '+ Add Payment Method',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.bold,
                color: theme.lightModeColor.prColor250,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuRow(ThemeProvider theme, String key, List<PaymentMethod> banks) {
    IconData icon;
    String label;
    String? typeLabel;
    if (key == PaymentMethods.cash) {
      icon = Icons.payments_outlined;
      label = 'Cash';
    } else if (key == PaymentMethods.bank) {
      icon = Icons.account_balance_outlined;
      label = 'Bank';
    } else if (key == PaymentMethods.account) {
      icon = Icons.person_outline_rounded;
      label =
          'Customer Account (${formatMoneyMid(amount: widget.accountBalance ?? 0, context: context)})';
    } else {
      final bank = banks.firstWhere((b) => b.uuid == key);
      icon = bank.icon;
      label = bank.displayName;
      typeLabel = bank.typeLabel;
    }
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.lightModeColor.prColor250),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (typeLabel != null) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              typeLabel,
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade700,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
