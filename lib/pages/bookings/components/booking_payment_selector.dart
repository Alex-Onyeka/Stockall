import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// What the selector currently holds. entriesFor builds the payment
// entries for an amount; validateBookingPayment checks them.
class BookingPaymentChoice {
  final int option;
  final PaymentMethod? bank;
  final double splitCash;
  final double splitBank;
  final double splitAccount;

  const BookingPaymentChoice({
    this.option = BookingPaymentOption.cash,
    this.bank,
    this.splitCash = 0,
    this.splitBank = 0,
    this.splitAccount = 0,
  });

  String? get bankName => bank?.displayName;

  List<PaymentEntry> entriesFor(double amount) => bookingPaymentEntries(
    option: option,
    amount: amount,
    bankName: bankName,
    splitCash: splitCash,
    splitBank: splitBank,
    splitAccount: splitAccount,
  );
}

// Payment method for a booking payment: Cash, Bank (plain or one of the
// shop's custom banks), Split (cash / bank / account amounts) or the
// customer's Account. Like PurchasePaymentChannelSelector, it reports
// through a callback instead of a provider.
// [accountBalance]: the saved customer's balance when Manage Customer
// Account is on, otherwise null (Account is then hidden).
class BookingPaymentSelector extends StatefulWidget {
  final double amount;
  final double? accountBalance;
  final ValueChanged<BookingPaymentChoice> onChanged;
  final BookingPaymentChoice? initial;
  final String title;

  const BookingPaymentSelector({
    super.key,
    required this.amount,
    required this.onChanged,
    this.accountBalance,
    this.initial,
    this.title = 'Payment Method',
  });

  @override
  State<BookingPaymentSelector> createState() =>
      _BookingPaymentSelectorState();
}

class _BookingPaymentSelectorState extends State<BookingPaymentSelector> {
  late int option = widget.initial?.option ?? BookingPaymentOption.cash;
  late PaymentMethod? bank = widget.initial?.bank;
  final cashController = TextEditingController();
  final bankController = TextEditingController();
  final accountController = TextEditingController();

  bool get _accountAllowed => widget.accountBalance != null;

  @override
  void initState() {
    super.initState();
    final banks = returnShopProvider().getCustomPaymentMethods();
    bank ??= banks.isEmpty ? null : banks.first;
    // Account was chosen but is no longer possible (customer changed).
    if (option == BookingPaymentOption.account && !_accountAllowed) {
      option = BookingPaymentOption.cash;
    }
    // The parent starts with the default bank too.
    WidgetsBinding.instance.addPostFrameCallback((_) => _report());
  }

  @override
  void didUpdateWidget(covariant BookingPaymentSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_accountAllowed &&
        (option == BookingPaymentOption.account ||
            accountController.text.isNotEmpty)) {
      option =
          option == BookingPaymentOption.account
              ? BookingPaymentOption.cash
              : option;
      accountController.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) => _report());
    }
  }

  @override
  void dispose() {
    cashController.dispose();
    bankController.dispose();
    accountController.dispose();
    super.dispose();
  }

  BookingPaymentChoice get _choice => BookingPaymentChoice(
    option: option,
    bank: bank,
    splitCash: parseRoomAmount(cashController.text) ?? 0,
    splitBank: parseRoomAmount(bankController.text) ?? 0,
    splitAccount:
        _accountAllowed ? (parseRoomAmount(accountController.text) ?? 0) : 0,
  );

  void _report() {
    if (mounted) widget.onChanged(_choice);
  }

  void _setOption(int value) {
    setState(() => option = value);
    _report();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final banks = returnShopProvider(context: context).getCustomPaymentMethods();
    final choice = _choice;
    final splitTotal = choice.splitCash + choice.splitBank + choice.splitAccount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Text(widget.title, style: theme.mobileTexts.b3.textStyleBold),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _chip(theme, 'Cash', BookingPaymentOption.cash),
            _chip(theme, 'Bank', BookingPaymentOption.bank),
            _chip(theme, 'Split', BookingPaymentOption.split),
            if (_accountAllowed)
              _chip(theme, 'Account', BookingPaymentOption.account),
          ],
        ),
        if ((option == BookingPaymentOption.bank ||
                option == BookingPaymentOption.split) &&
            banks.isNotEmpty)
          _bankChips(theme, banks),
        if (option == BookingPaymentOption.account)
          _note(
            theme,
            'Customer balance: ${formatMoneyMid(amount: widget.accountBalance ?? 0, context: context)}',
          ),
        if (option == BookingPaymentOption.split) ...[
          MoneyTextfield(
            title: 'Cash Amount',
            hint: '0',
            controller: cashController,
            theme: theme,
            onChanged: (_) => setState(_report),
          ),
          MoneyTextfield(
            title:
                bank == null ? 'Bank Amount' : 'Bank Amount (${bank!.displayName})',
            hint: '0',
            controller: bankController,
            theme: theme,
            onChanged: (_) => setState(_report),
          ),
          if (_accountAllowed)
            MoneyTextfield(
              title: 'Account Amount',
              hint: '0',
              controller: accountController,
              theme: theme,
              onChanged: (_) => setState(_report),
            ),
          _note(
            theme,
            'Split total ${formatMoneyMid(amount: splitTotal, context: context)} of ${formatMoneyMid(amount: widget.amount, context: context)}',
            isError: (splitTotal - widget.amount).abs() > bookingMoneyTolerance,
          ),
        ],
      ],
    );
  }

  Widget _chip(ThemeProvider theme, String label, int value) {
    final selected = option == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: theme.lightModeColor.prColor250,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: theme.mobileTexts.b3.fontSize,
        fontWeight: selected ? FontWeight.bold : null,
        color: selected ? Colors.white : Colors.black87,
      ),
      onSelected: (_) => _setOption(value),
    );
  }

  Widget _bankChips(ThemeProvider theme, List<PaymentMethod> banks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          'Select Bank Account:',
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade700,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final b in banks)
              ChoiceChip(
                avatar: Icon(
                  b.icon,
                  size: 16,
                  color:
                      bank?.uuid == b.uuid
                          ? Colors.white
                          : theme.lightModeColor.prColor250,
                ),
                label: Text(b.displayName),
                selected: bank?.uuid == b.uuid,
                showCheckmark: false,
                selectedColor: theme.lightModeColor.prColor250,
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: bank?.uuid == b.uuid ? Colors.white : Colors.black87,
                ),
                onSelected: (_) {
                  setState(() => bank = b);
                  _report();
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _note(ThemeProvider theme, String text, {bool isError = false}) {
    return Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b4.fontSize,
        fontWeight: FontWeight.w600,
        color: isError ? Colors.red.shade700 : Colors.grey.shade700,
      ),
    );
  }
}
