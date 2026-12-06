import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// The method saved on a refund receipt: Cash, the custom bank's name (or
// plain Bank), or Account.
String refundMethodName(int method, PaymentMethod? bank) {
  switch (method) {
    case BookingPaymentOption.bank:
      return bank?.displayName ?? PaymentMethods.bank;
    case BookingPaymentOption.account:
      return PaymentMethods.account;
    default:
      return PaymentMethods.cash;
  }
}

// One refund method (no split): Cash, Bank (plain Bank unless one of the
// shop's custom banks is picked; tap it again to clear) or the
// customer's Account. Used by Cancel and Refund Overpayment on Booking
// Details.
class RefundMethodPicker extends StatelessWidget {
  final ThemeProvider theme;
  final int method;
  final PaymentMethod? bank;
  // A saved customer and Manage Customer Account on.
  final bool accountAllowed;
  final ValueChanged<int> onMethod;
  // Null = plain Bank.
  final ValueChanged<PaymentMethod?> onBank;

  const RefundMethodPicker({
    super.key,
    required this.theme,
    required this.method,
    required this.bank,
    required this.accountAllowed,
    required this.onMethod,
    required this.onBank,
  });

  @override
  Widget build(BuildContext context) {
    final banks = returnShopProvider().getCustomPaymentMethods();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text('Refund By', style: theme.mobileTexts.b3.textStyleBold),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _chip('Cash', method == BookingPaymentOption.cash, () {
              onMethod(BookingPaymentOption.cash);
            }),
            _chip('Bank', method == BookingPaymentOption.bank, () {
              onMethod(BookingPaymentOption.bank);
            }),
            if (accountAllowed)
              _chip(
                'Customer Account',
                method == BookingPaymentOption.account,
                () => onMethod(BookingPaymentOption.account),
              ),
          ],
        ),
        if (method == BookingPaymentOption.bank && banks.isNotEmpty) ...[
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
                _chip(
                  b.displayName,
                  bank?.uuid == b.uuid,
                  () => onBank(bank?.uuid == b.uuid ? null : b),
                ),
            ],
          ),
        ],
        if (method == BookingPaymentOption.account)
          Text(
            'The refund is added to the customer\'s account balance.',
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: Colors.grey.shade700,
            ),
          ),
      ],
    );
  }

  Widget _chip(String text, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(text),
      selected: selected,
      showCheckmark: false,
      selectedColor: theme.lightModeColor.prColor250,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: theme.mobileTexts.b3.fontSize,
        fontWeight: selected ? FontWeight.bold : null,
        color: selected ? Colors.white : Colors.black87,
      ),
      onSelected: (_) => onTap(),
    );
  }
}
