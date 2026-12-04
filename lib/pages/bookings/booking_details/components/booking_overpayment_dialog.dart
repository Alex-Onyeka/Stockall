import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/components/refund_method_picker.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';

// Refund Overpayment on Booking Details: gives back what was paid above
// the booking amount, less what the booking's invoices still owe (up to
// that amount), by one method. Creates a refund
// receipt (type 5); a refund to Account credits the customer. The
// booking stays as it is. Returns the receipt when saved.
Future<TempMainReceipt?> showRefundOverpaymentDialog({
  required BuildContext context,
  required BookingRecord booking,
}) {
  return showDialog<TempMainReceipt>(
    context: context,
    builder: (_) => _OverpaymentDialog(booking: booking),
  );
}

class _OverpaymentDialog extends StatefulWidget {
  final BookingRecord booking;

  const _OverpaymentDialog({required this.booking});

  @override
  State<_OverpaymentDialog> createState() => _OverpaymentDialogState();
}

class _OverpaymentDialogState extends State<_OverpaymentDialog> {
  late final TextEditingController amountController = TextEditingController(
    text: formatLargeNumberDouble(
      returnBookingRecordsProvider().refundableOverpayment(widget.booking),
    ),
  );
  final noteController = TextEditingController();
  int method = BookingPaymentOption.cash;
  // Null = plain Bank (no custom bank is picked for you).
  PaymentMethod? bank;
  String? error;
  bool isSaving = false;

  BookingRecord get _booking =>
      returnBookingRecordsProvider().bookingByUuid(widget.booking.uuid) ??
      widget.booking;

  bool get _accountAllowed =>
      returnBookingRecordsProvider().accountBalanceFor(
        _booking.customerUuid,
      ) !=
      null;

  @override
  void dispose() {
    amountController.dispose();
    noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (isSaving) return;
    final booking = _booking;
    final amount = parseRoomAmount(amountController.text) ?? 0;
    final methodName = refundMethodName(method, bank);
    final check = validateOverpaymentRefund(
      amount: amount,
      overpaid: returnBookingRecordsProvider().refundableOverpayment(booking),
      method: methodName,
      accountAllowed: _accountAllowed,
    );
    if (check != null) {
      setState(() => error = check);
      return;
    }
    final ok = await confirmHotelAction(
      context: context,
      theme: returnTheme(context, listen: false),
      title: 'Refund Overpayment?',
      message:
          'Are you sure you want to refund ${formatMoneyMid(amount: amount, context: context)} by $methodName?',
    );
    if (!ok || !mounted || isSaving) return;
    setState(() {
      isSaving = true;
      error = null;
    });
    final note = noteController.text.trim();
    final result = await returnBookingRecordsProvider().refundOverpayment(
      booking: booking,
      amount: amount,
      method: methodName,
      selectedBank: method == BookingPaymentOption.bank ? bank : null,
      comment: note.isEmpty ? 'Overpayment refund' : note,
    );
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(result.receipt);
    } else {
      setState(() {
        isSaving = false;
        error = result.error ?? 'The refund could not be saved.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final overpaid = returnBookingRecordsProvider().refundableOverpayment(
      _booking,
    );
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
            spacing: 14,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Refund Overpayment',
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
                'Overpaid by ${formatMoneyMid(amount: overpaid, context: context)}. The refund is saved as a receipt and the booking is not changed.',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.grey.shade700,
                ),
              ),
              MoneyTextfield(
                title: 'Refund Amount',
                hint:
                    'Up to ${formatMoneyMid(amount: overpaid, context: context)}',
                controller: amountController,
                theme: theme,
                onChanged: (_) => setState(() => error = null),
              ),
              RefundMethodPicker(
                theme: theme,
                method: method,
                bank: bank,
                accountAllowed: _accountAllowed,
                onMethod: (m) => setState(() => method = m),
                onBank: (b) => setState(() => bank = b),
              ),
              GeneralTextField(
                title: 'Note (Optional)',
                hint: 'e.g. Stay shortened',
                controller: noteController,
                lines: 1,
                theme: theme,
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
                text: isSaving ? 'Saving...' : 'Save Refund',
                action: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
