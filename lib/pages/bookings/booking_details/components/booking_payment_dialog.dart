import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/booking_payment_selector.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';

// Add Payment on Booking Details: an amount (starts at the balance, can't
// be more) and the payment method. Each payment is its own receipt.
// Returns the receipt when saved.
Future<TempMainReceipt?> showAddBookingPaymentDialog({
  required BuildContext context,
  required BookingRecord booking,
}) {
  return showDialog<TempMainReceipt>(
    context: context,
    builder: (_) => _AddPaymentDialog(booking: booking),
  );
}

class _AddPaymentDialog extends StatefulWidget {
  final BookingRecord booking;

  const _AddPaymentDialog({required this.booking});

  @override
  State<_AddPaymentDialog> createState() => _AddPaymentDialogState();
}

class _AddPaymentDialogState extends State<_AddPaymentDialog> {
  late final TextEditingController amountController = TextEditingController(
    text: formatLargeNumberDouble(bookingBalance(widget.booking)),
  );
  BookingPaymentChoice choice = const BookingPaymentChoice();
  String? error;
  bool isSaving = false;

  @override
  void dispose() {
    amountController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (isSaving) return;
    final provider = returnBookingRecordsProvider();
    // The latest copy, in case a sync changed it while the dialog was open.
    final booking =
        provider.bookingByUuid(widget.booking.uuid) ?? widget.booking;
    final amount = parseRoomAmount(amountController.text) ?? 0;
    final entries = choice.entriesFor(amount);
    final check = validateBookingPayment(
      amount: amount,
      balance: bookingBalance(booking),
      entries: entries,
      accountBalance: provider.accountBalanceFor(booking.customerUuid),
    );
    if (check != null) {
      setState(() => error = check);
      return;
    }
    final ok = await confirmHotelAction(
      context: context,
      theme: returnTheme(context, listen: false),
      title: 'Add Payment?',
      message:
          'Are you sure you want to record this payment of ${formatMoneyMid(amount: amount, context: context)} by ${PaymentBreakdown(entries).label}?',
    );
    if (!ok || !mounted || isSaving) return;
    setState(() {
      isSaving = true;
      error = null;
    });
    final usesBank =
        choice.option == BookingPaymentOption.bank ||
        choice.option == BookingPaymentOption.split;
    final result = await provider.addPayment(
      booking: booking,
      entries: entries,
      selectedBank: usesBank ? choice.bank : null,
    );
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(result.receipt);
    } else {
      setState(() {
        isSaving = false;
        error = result.error ?? 'The payment could not be saved.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final amount = parseRoomAmount(amountController.text) ?? 0;
    final balance = bookingBalance(widget.booking);
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 15,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add Payment',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    mouseCursor: SystemMouseCursors.click,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.clear, size: 20),
                  ),
                ],
              ),
              Text(
                'Balance on this booking: ${formatMoneyMid(amount: balance, context: context)}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.grey.shade700,
                ),
              ),
              MoneyTextfield(
                title: 'Amount',
                hint: 'e.g. 20,000',
                controller: amountController,
                theme: theme,
                onChanged: (_) => setState(() => error = null),
              ),
              BookingPaymentSelector(
                amount: amount,
                initial: choice,
                accountBalance: returnBookingRecordsProvider()
                    .accountBalanceFor(widget.booking.customerUuid),
                onChanged: (c) => setState(() => choice = c),
              ),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    color: Colors.red.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              MainButtonP(
                themeProvider: theme,
                text: isSaving ? 'Saving...' : 'Save Payment',
                action: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
