import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/booking_split_payment.dart';
import 'package:stockall/providers/theme_provider.dart';

// What the selector currently holds. entriesFor builds the payment
// entries for an amount; validateBookingPayment checks them.
class BookingPaymentChoice {
  final int option;
  // Bank: the custom bank picked, or null for plain Bank. Split: the only
  // custom bank in the split, if exactly one. Saved as the receipt's
  // selected bank.
  final PaymentMethod? bank;
  // Split: the methods as added (restored if the selector is rebuilt)
  // and the entries they save.
  final List<BookingSplitRow> splitRows;
  final List<PaymentEntry> splitEntries;
  // Every custom bank the payment uses, in the order added (Bank: the one
  // picked; Split: each with an amount). Add Payment saves each part's
  // own bank from these when it spreads the payment over invoices and the
  // room.
  final List<PaymentMethod> banks;

  const BookingPaymentChoice({
    this.option = BookingPaymentOption.cash,
    this.bank,
    this.splitRows = const [],
    this.splitEntries = const [],
    this.banks = const [],
  });

  String? get bankName => bank?.displayName;

  String get summary => switch (option) {
    BookingPaymentOption.bank =>
        (bankName != null && bankName!.trim().isNotEmpty)
            ? bankName!.trim()
            : PaymentMethods.bank,
    BookingPaymentOption.split => 'Split Payment',
    BookingPaymentOption.account => PaymentMethods.account,
    _ => PaymentMethods.cash,
  };

  List<PaymentEntry> entriesFor(double amount) =>
      option == BookingPaymentOption.split
          ? splitEntries
          : bookingPaymentEntries(
            option: option,
            amount: amount,
            bankName: bankName,
          );
}

// Payment method for a booking payment: Cash, Bank (plain Bank, or one
// of the shop's custom banks if picked), Split (Make Sales' add-as-you-go
// split, BookingSplitPayment) or the customer's Account. Like
// PurchasePaymentChannelSelector, it reports through a callback instead
// of a provider.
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
  // The custom bank for Bank; none = plain Bank (nothing is picked for
  // you).
  late PaymentMethod? bank =
      widget.initial?.option == BookingPaymentOption.bank
          ? widget.initial?.bank
          : null;
  late List<BookingSplitRow> splitRows = [...?widget.initial?.splitRows];

  bool get _accountAllowed => widget.accountBalance != null;

  @override
  void initState() {
    super.initState();
    // Account was chosen but is no longer possible (customer changed).
    if (option == BookingPaymentOption.account && !_accountAllowed) {
      option = BookingPaymentOption.cash;
      WidgetsBinding.instance.addPostFrameCallback((_) => _report());
    }
  }

  @override
  void didUpdateWidget(covariant BookingPaymentSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The split editor drops its own Account row.
    if (!_accountAllowed && option == BookingPaymentOption.account) {
      option = BookingPaymentOption.cash;
      WidgetsBinding.instance.addPostFrameCallback((_) => _report());
    }
  }

  BookingPaymentChoice get _choice {
    final banks = returnShopProvider().getCustomPaymentMethods();
    final isSplit = option == BookingPaymentOption.split;
    return BookingPaymentChoice(
      option: option,
      bank:
          isSplit
              ? bookingSplitSelectedBank(splitRows, banks)
              : option == BookingPaymentOption.bank
              ? bank
              : null,
      splitRows: splitRows,
      splitEntries: isSplit ? bookingSplitEntries(splitRows, banks) : const [],
      banks: [
        if (isSplit)
          for (final row in splitRows)
            if (row.amount > 0) ...banks.where((b) => b.uuid == row.key)
        else if (option == BookingPaymentOption.bank && bank != null)
          bank!,
      ],
    );
  }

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
        if (option == BookingPaymentOption.bank && banks.isNotEmpty)
          _bankChips(theme, banks),
        if (option == BookingPaymentOption.account)
          _note(
            theme,
            'Customer balance: ${formatMoneyMid(amount: widget.accountBalance ?? 0, context: context)}',
          ),
        if (option == BookingPaymentOption.split)
          BookingSplitPayment(
            amount: widget.amount,
            accountBalance: widget.accountBalance,
            initial: splitRows,
            onChanged: (rows) {
              setState(() => splitRows = rows);
              _report();
            },
          ),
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
          'Select Bank Account (Optional):',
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
                // Tap the picked bank again for plain Bank.
                onSelected: (_) {
                  setState(() => bank = bank?.uuid == b.uuid ? null : b);
                  _report();
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _note(ThemeProvider theme, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b4.fontSize,
        fontWeight: FontWeight.w600,
        color: Colors.grey.shade700,
      ),
    );
  }
}
