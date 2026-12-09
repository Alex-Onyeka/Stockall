import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/booking_payment_selector.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';

// Add Payment on Booking Details: an amount (starts at the balance, can't
// be more) and the payment method. The balance is the room's plus what
// the booking's invoices still owe; the payment settles the invoices
// first, oldest first, then the room (addPaymentWithOrders), and the
// confirmation says how it's split. Each part is its own receipt.
// Returns true when saved.
Future<bool> showAddBookingPaymentDialog({
  required BuildContext context,
  required BookingRecord booking,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _AddPaymentDialog(booking: booking),
  );
  return saved == true;
}

class _AddPaymentDialog extends StatefulWidget {
  final BookingRecord booking;

  const _AddPaymentDialog({required this.booking});

  @override
  State<_AddPaymentDialog> createState() => _AddPaymentDialogState();
}

class _AddPaymentDialogState extends State<_AddPaymentDialog> {
  late final TextEditingController amountController = TextEditingController(
    text: formatLargeNumberDouble(
      returnBookingRecordsProvider().bookingMoneyFor(widget.booking).balance,
    ),
  );
  BookingPaymentChoice choice = const BookingPaymentChoice();
  String? error;
  bool isSaving = false;
  String? _lastAltKey;

  @override
  void initState() {
    super.initState();
    amountController.addListener(_projectPayment);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _projectPayment();
    });
  }

  @override
  void dispose() {
    amountController.removeListener(_projectPayment);
    amountController.dispose();
    super.dispose();
  }

  void _projectPayment() {
    final provider = returnBookingRecordsProvider();
    final booking =
        provider.bookingByUuid(widget.booking.uuid) ?? widget.booking;
    final money = provider.bookingMoneyFor(booking);
    final paying = parseRoomAmount(amountController.text) ?? 0;
    final payload = <String, dynamic>{
      'mode': 'booking_payment',
      'window_title': 'Payment - ${booking.roomName}',
      'room_name': booking.roomName,
      'customer_name': bookingCustomerText(booking),
      'balance_before': money.balance,
      'paying_now': paying,
      'payment_method': choice.summary,
    };
    final key = payload.toString();
    if (key == _lastAltKey) return;
    _lastAltKey = key;
    returnMultiDisplayProvider().showHotelView(payload);
  }

  Future<void> _save() async {
    if (isSaving) return;
    final provider = returnBookingRecordsProvider();
    // The latest copy, in case a sync changed it while the dialog was open.
    final booking =
        provider.bookingByUuid(widget.booking.uuid) ?? widget.booking;
    final amount = parseRoomAmount(amountController.text) ?? 0;
    final entries = choice.entriesFor(amount);
    final orders = provider.ordersForBooking(booking.uuid);
    final money = bookingMoneyOf(booking, orders);
    final check =
        validateBookingPayment(
          amount: amount,
          balance: money.balance,
          entries: entries,
          accountBalance: provider.accountBalanceFor(booking.customerUuid),
        ) ??
        bookingPaymentAccountError(
          parts: allocateBookingPayment(
            entries: entries,
            orders: orders,
            roomBalance: money.roomBalance,
          ),
          customerUuid: booking.customerUuid,
        );
    if (check != null) {
      setState(() => error = check);
      return;
    }
    final parts = allocateBookingPayment(
      entries: entries,
      orders: orders,
      roomBalance: money.roomBalance,
    );
    String fmt(double v) => formatMoneyMid(amount: v, context: context);
    // Only spelled out when an invoice takes part of it.
    final split =
        parts.any((p) => !p.isRoom)
            ? '\n\n${parts.map((p) => p.isRoom ? 'Room: ${fmt(p.total)}' : 'Invoice #${p.invoice!.number}: ${fmt(p.total)}').join('\n')}'
            : '';
    final ok = await confirmHotelAction(
      context: context,
      theme: returnTheme(context, listen: false),
      title: 'Add Payment?',
      message:
          'Are you sure you want to record this payment of ${fmt(amount)} by ${PaymentBreakdown(entries).label}?$split',
    );
    if (!ok || !mounted || isSaving) return;
    setState(() {
      isSaving = true;
      error = null;
    });
    final usesBank =
        choice.option == BookingPaymentOption.bank ||
        choice.option == BookingPaymentOption.split;
    final result = await provider.addPaymentWithOrders(
      booking: booking,
      entries: entries,
      banks: usesBank ? choice.banks : const [],
    );
    if (!mounted) return;
    if (result.isOk) {
      Navigator.of(context).pop(true);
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
    final money = returnBookingRecordsProvider().bookingMoneyFor(
      widget.booking,
    );
    final balance = money.balance;
    String fmt(double v) => formatMoneyMid(amount: v, context: context);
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
                'Balance on this booking: ${fmt(balance)}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  color: Colors.grey.shade700,
                ),
              ),
              if (money.invoicesOwed > 0)
                Text(
                  'Room ${fmt(money.roomBalance > 0 ? money.roomBalance : 0)}  |  Invoices ${fmt(money.invoicesOwed)}. Invoices are paid first, oldest first, then the room.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade600,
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
                onChanged: (c) {
                  setState(() => choice = c);
                  _projectPayment();
                },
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
