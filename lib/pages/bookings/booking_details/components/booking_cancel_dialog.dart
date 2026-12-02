import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/components/refund_method_picker.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// Cancel on Booking Details. When something was paid, asks whether to
// refund: No refund, Full, or Partial (up to the net amount paid), paid
// back by one method. A refund is a receipt with negative amounts; a
// refund to Account credits the customer. Earlier payments are kept.
// Returns the result when the booking was cancelled.
Future<BookingResult?> showCancelBookingDialog({
  required BuildContext context,
  required BookingRecord booking,
}) {
  return showDialog<BookingResult>(
    context: context,
    builder: (_) => _CancelBookingDialog(booking: booking),
  );
}

class _CancelBookingDialog extends StatefulWidget {
  final BookingRecord booking;

  const _CancelBookingDialog({required this.booking});

  @override
  State<_CancelBookingDialog> createState() => _CancelBookingDialogState();
}

class _CancelBookingDialogState extends State<_CancelBookingDialog> {
  final reasonController = TextEditingController();
  final partialController = TextEditingController();
  RefundChoice refund = RefundChoice.none;
  // One method per refund.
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
    reasonController.dispose();
    partialController.dispose();
    super.dispose();
  }

  String get _methodName => refundMethodName(method, bank);

  Future<void> _save() async {
    if (isSaving) return;
    final booking = _booking;
    final amount = refundAmountFor(
      choice: refund,
      netPaid: booking.paid,
      partialAmount: parseRoomAmount(partialController.text),
    );
    if (refund != RefundChoice.none) {
      final check = validateRefund(
        amount: amount,
        netPaid: booking.paid,
        method: _methodName,
        accountAllowed: _accountAllowed,
      );
      if (check != null) {
        setState(() => error = check);
        return;
      }
    }
    final refunds = refund != RefundChoice.none && amount > 0;
    final ok = await confirmHotelAction(
      context: context,
      theme: returnTheme(context, listen: false),
      title: 'Cancel Booking?',
      message:
          refunds
              ? 'Are you sure you want to cancel this booking and refund ${formatMoneyMid(amount: amount, context: context)} by $_methodName?'
              : 'Are you sure you want to cancel this booking?',
    );
    if (!ok || !mounted || isSaving) return;
    setState(() {
      isSaving = true;
      error = null;
    });
    final reason = reasonController.text.trim();
    final result = await returnBookingRecordsProvider().cancelWithRefund(
      booking: booking,
      reason: reason.isEmpty ? null : reason,
      refundAmount: amount,
      refundMethod: _methodName,
      selectedBank: method == BookingPaymentOption.bank ? bank : null,
    );
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(result);
    } else {
      setState(() {
        isSaving = false;
        error = result.error ?? 'The booking could not be cancelled.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final booking = _booking;
    final hasPayments = booking.paid > bookingMoneyTolerance;
    String money(double v) => formatMoneyMid(amount: v, context: context);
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
                      'Cancel Booking',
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
                'The room is freed for these dates. This can\'t be undone.${hasPayments ? ' Payments already made are kept; choose whether to refund.' : ''}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.grey.shade700,
                ),
              ),
              GeneralTextField(
                title: 'Reason (Optional)',
                hint: 'e.g. Guest changed plans',
                controller: reasonController,
                lines: 1,
                theme: theme,
              ),
              if (hasPayments) ...[
                Text(
                  'Refund (paid so far: ${money(booking.paid)})',
                  style: theme.mobileTexts.b3.textStyleBold,
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final choice in RefundChoice.values)
                      _chip(
                        theme,
                        choice == RefundChoice.full
                            ? '${choice.label} (${money(booking.paid)})'
                            : choice.label,
                        refund == choice,
                        () => setState(() {
                          refund = choice;
                          error = null;
                        }),
                      ),
                  ],
                ),
                if (refund == RefundChoice.partial)
                  MoneyTextfield(
                    title: 'Refund Amount',
                    hint: 'Up to ${money(booking.paid)}',
                    controller: partialController,
                    theme: theme,
                    onChanged: (_) => setState(() => error = null),
                  ),
                if (refund != RefundChoice.none)
                  RefundMethodPicker(
                    theme: theme,
                    method: method,
                    bank: bank,
                    accountAllowed: _accountAllowed,
                    onMethod: (m) => setState(() => method = m),
                    onBank: (b) => setState(() => bank = b),
                  ),
              ],
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    color: Colors.red.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.lightModeColor.errorColor200,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  onPressed: isSaving ? null : _save,
                  child: Text(
                    isSaving
                        ? 'Cancelling...'
                        : refund == RefundChoice.none || !hasPayments
                        ? 'Cancel Booking'
                        : 'Cancel and Refund',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(
    ThemeProvider theme,
    String text,
    bool selected,
    VoidCallback onTap,
  ) {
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
