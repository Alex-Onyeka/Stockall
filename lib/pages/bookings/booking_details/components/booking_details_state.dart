import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/book_room_page.dart';
import 'package:stockall/pages/bookings/book_room/components/booking_price_breakdown.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_cancel_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_overpayment_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_payment_dialog.dart';
import 'package:stockall/pages/bookings/components/booking_chips.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// Body and actions shared by booking_details_mobile.dart and
// booking_details_desktop.dart. The booking is read by uuid on every
// build. On open (online), the amount paid is checked against the
// server's receipts, which also fills in older payments.
mixin BookingDetailsState<T extends StatefulWidget> on State<T> {
  String get bookingUuid;

  bool isBusy = false;
  bool isCheckingPayments = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => checkPayments());
  }

  Future<void> checkPayments() async {
    if (!mounted) return;
    setState(() => isCheckingPayments = true);
    await returnBookingRecordsProvider().refreshBookingPayments(bookingUuid);
    if (mounted) setState(() => isCheckingPayments = false);
  }

  void _setBusy(bool value) {
    if (mounted) setState(() => isBusy = value);
  }

  void _info(ThemeProvider theme, String title, String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(theme: theme, title: title, message: message),
    );
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(
      context,
    )?.showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: TextStyle(
            fontSize:
                returnTheme(context, listen: false).mobileTexts.b3.fontSize,
          ),
        ),
      ),
    );
  }

  //
  // Actions
  //

  void openReceipt(TempMainReceipt receipt) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => ReceiptPage(
              isMain: false,
              response: CheckoutResponse(receipt: receipt),
            ),
      ),
    );
  }

  Future<void> addPayment(BookingRecord booking) async {
    final receipt = await showAddBookingPaymentDialog(
      context: context,
      booking: booking,
    );
    if (receipt != null) _snack('Payment saved.');
  }

  Future<void> refundOverpayment(BookingRecord booking) async {
    final receipt = await showRefundOverpaymentDialog(
      context: context,
      booking: booking,
    );
    if (receipt != null) _snack('Refund saved.');
  }

  Future<void> editBooking(BookingRecord booking) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => BookRoomPage(booking: booking)),
    );
    if (saved == true) _snack('Booking updated.');
  }

  // What happens to the amount, for the check-out confirmation.
  String _checkOutAmountText(BookingRecord booking, BookingCheckOut out) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    if (!out.recalculated) {
      return 'The amount stays ${money(booking.amount)}.';
    }
    if (out.keptAtPaid) {
      return 'For the time stayed the amount would be ${money(out.stayedAmount!)}, but it can\'t go below the ${money(booking.paid)} already paid, so it becomes ${money(out.amount)} (was ${money(booking.amount)}).';
    }
    return 'The amount is recalculated for the time stayed: ${money(out.amount)} (was ${money(booking.amount)}).';
  }

  void checkOut(ThemeProvider theme, BookingRecord booking) {
    final out = checkOutFor(booking, DateTime.now());
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Check Out?',
          message:
              'The booking ends at ${formatDateWithTime(out.end)} and ${booking.roomName} is free from then. ${_checkOutAmountText(booking, out)} Are you sure you want to proceed?',
          action: () async {
            Navigator.of(confirmContext).pop();
            _setBusy(true);
            final result = await returnBookingRecordsProvider().checkOut(
              booking,
            );
            _setBusy(false);
            if (result.isOk) {
              _snack('Checked out.');
              final updated = result.booking;
              if (updated != null &&
                  bookingBalance(updated) > bookingMoneyTolerance) {
                _offerPayment(theme, updated);
              }
            } else {
              _info(
                theme,
                'Not Checked Out',
                result.error ?? 'Please try again.',
              );
            }
          },
        );
      },
    );
  }

  // After check out, when money is still owed: Add Payment opens the
  // usual payment dialog.
  void _offerPayment(ThemeProvider theme, BookingRecord booking) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Balance Remaining',
          message:
              'Checked out. ${formatMoneyMid(amount: bookingBalance(booking), context: context)} is still owed on this booking. Would you like to add a payment now?',
          actionButtonText: 'Add Payment',
          action: () {
            Navigator.of(dialogContext).pop();
            addPayment(booking);
          },
        );
      },
    );
  }

  Future<void> cancel(BookingRecord booking) async {
    final result = await showCancelBookingDialog(
      context: context,
      booking: booking,
    );
    if (result == null) return;
    _snack(
      result.receipt == null
          ? 'Booking cancelled.'
          : 'Booking cancelled and refund saved.',
    );
  }

  //
  // Body
  //

  Widget detailsBody(ThemeProvider theme) {
    final provider = returnBookingRecordsProvider(context: context);
    // Receipts list and the rooms' status timer.
    returnReceiptProvider(context);
    returnRoomsProvider(context: context);
    final booking = provider.bookingByUuid(bookingUuid);
    if (booking == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 60),
        child: EmptyWidgetDisplayOnly(
          title: 'Booking Not Found',
          subText: 'This booking may have been deleted.',
          icon: Icons.event_note_rounded,
          theme: theme,
          height: 35,
        ),
      );
    }
    final now = DateTime.now();
    final receipts = provider.receiptsForBooking(booking.uuid);
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(theme, booking, now),
            const SizedBox(height: 15),
            _actions(theme, booking, now),
            const SizedBox(height: 25),
            _moneySection(theme, booking),
            const SizedBox(height: 25),
            _paymentsSection(theme, receipts),
            const SizedBox(height: 25),
            _section(theme, 'Price'),
            const SizedBox(height: 8),
            BookingPriceBreakdown(
              theme: theme,
              price: bookingPriceOf(booking),
              bookingType: booking.bookingType,
            ),
            const SizedBox(height: 25),
            _infoSection(theme, booking),
            const SizedBox(height: 20),
          ],
        ),
        if (isBusy)
          Positioned.fill(
            child: Container(
              color: const Color.fromARGB(120, 255, 255, 255),
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 80),
              child: CircularProgressIndicator(
                color: theme.lightModeColor.prColor300,
              ),
            ),
          ),
      ],
    );
  }

  Widget _section(ThemeProvider theme, String text, {Widget? trailing}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: theme.mobileTexts.b1.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _header(ThemeProvider theme, BookingRecord booking, DateTime now) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.grey.shade100,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  booking.roomName,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.h4.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              BookingChip.state(bookingStateOf(booking, now), theme),
            ],
          ),
          Text(
            bookingCustomerText(booking),
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            bookingDatesText(booking),
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              color: theme.lightModeColor.secColor200,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            '${BookingType.label(booking.bookingType)}  |  ${billedTimeText(bookingPriceOf(booking), booking.bookingType)}',
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: Colors.grey.shade700,
            ),
          ),
          if (booking.isCancelled)
            Text(
              'Cancelled${booking.cancelledAt == null ? '' : ' on ${formatDateWithTime(booking.cancelledAt!)}'}${booking.cancelReason?.trim().isNotEmpty == true ? ': ${booking.cancelReason!.trim()}' : ''}',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.red.shade800,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions(ThemeProvider theme, BookingRecord booking, DateTime now) {
    final canPay =
        !booking.isCancelled &&
        bookingBalance(booking) > bookingMoneyTolerance;
    final buttons = <Widget>[
      if (booking.holdsRoom)
        _outlinedButton(
          theme,
          text: 'Edit',
          icon: Icons.edit_outlined,
          color: theme.lightModeColor.prColor300,
          onTap: () => editBooking(booking),
        ),
      if (canCheckOut(booking, now))
        _outlinedButton(
          theme,
          text: 'Check Out',
          icon: Icons.logout_rounded,
          color: theme.lightModeColor.prColor300,
          onTap: () => checkOut(theme, booking),
        ),
      if (booking.holdsRoom)
        _outlinedButton(
          theme,
          text: 'Cancel',
          icon: Icons.cancel_outlined,
          color: Colors.red.shade600,
          onTap: () => cancel(booking),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (canPay)
          MainButtonP(
            themeProvider: theme,
            text: 'Add Payment',
            action: () => addPayment(booking),
          ),
        if (canRefundOverpayment(booking))
          _outlinedButton(
            theme,
            text:
                'Refund Overpayment (${formatMoneyMid(amount: overpaidAmount(booking), context: context)})',
            icon: Icons.undo_rounded,
            color: Colors.purple.shade700,
            onTap: () => refundOverpayment(booking),
          ),
        if (buttons.isNotEmpty)
          Row(
            spacing: 10,
            children: [for (final b in buttons) Expanded(child: b)],
          ),
        if (booking.holdsRoom && !canCheckOut(booking, now))
          Text(
            'Check out is available once the booking has started.',
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: Colors.grey.shade600,
            ),
          ),
      ],
    );
  }

  Widget _moneySection(ThemeProvider theme, BookingRecord booking) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final balance = bookingBalance(booking);
    final status = bookingPaymentStatus(booking);
    final overpaid = status == BookingPaymentStatus.overpaid;
    final rows = <(String, String, Color?)>[
      ('Amount', money(booking.amount), null),
      ('Amount paid', money(booking.paid), null),
      if (!booking.isCancelled)
        (
          overpaid ? 'Overpaid by' : 'Balance',
          money(overpaid ? -balance : balance),
          overpaid
              ? Colors.purple.shade800
              : balance > bookingMoneyTolerance
              ? Colors.red.shade800
              : Colors.green.shade800,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(
          theme,
          'Payment',
          trailing:
              booking.isCancelled
                  ? null
                  : BookingChip.payment(status, theme),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            spacing: 6,
            children: [
              for (final row in rows)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                        ),
                      ),
                    ),
                    Text(
                      row.$2,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.bold,
                        color: row.$3,
                      ),
                    ),
                  ],
                ),
              if (isCheckingPayments)
                Row(
                  spacing: 8,
                  children: [
                    SizedBox(
                      height: 12,
                      width: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                    Text(
                      'Checking payments with the server...',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _paymentsSection(ThemeProvider theme, List<TempMainReceipt> receipts) {
    final rejected =
        returnReceiptProviderSingle()
            .rejectedReceipts()
            .map((r) => r.uuid)
            .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(theme, 'Payments and Refunds'),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child:
              receipts.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(15),
                    child: Text(
                      'No payments yet.',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (var i = 0; i < receipts.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, color: Colors.grey.shade300),
                        _receiptRow(
                          theme,
                          receipts[i],
                          rejected.contains(receipts[i].uuid),
                        ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _receiptRow(
    ThemeProvider theme,
    TempMainReceipt receipt,
    bool isRejected,
  ) {
    final isRefund = receipt.salesTypeIndex == BookingReceiptType.refund;
    final methods = receipt
        .displayPayments()
        .map((p) => p.method)
        .toSet()
        .join(', ');
    return ListTile(
      dense: true,
      mouseCursor: SystemMouseCursors.click,
      onTap: () => openReceipt(receipt),
      title: Text(
        '${isRefund ? 'Refund' : 'Payment'}  |  $methods',
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${formatDateWithTime(receipt.createdAt)}${receipt.staffName == null ? '' : '  |  ${receipt.staffName}'}${isRejected ? '\nRejected by the server, waiting on this device' : ''}',
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          color: isRejected ? Colors.red.shade700 : null,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Text(
            formatMoneyMid(amount: receipt.getTotalRevenue(), context: context),
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
              color:
                  isRefund
                      ? Colors.red.shade700
                      : theme.lightModeColor.prColor300,
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: Colors.grey.shade500,
          ),
        ],
      ),
    );
  }

  Widget _infoSection(ThemeProvider theme, BookingRecord booking) {
    final rows = <(String, String)>[
      ('Booked', formatDateWithTime(booking.createdAt)),
      if (booking.staffName != null) ('Booked By', booking.staffName!),
      if (booking.departmentName != null)
        ('Department', booking.departmentName!),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(theme, 'Details'),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, color: Colors.grey.shade300),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  child: Row(
                    spacing: 15,
                    children: [
                      Expanded(
                        child: Text(
                          rows[i].$1,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          rows[i].$2,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _outlinedButton(
    ThemeProvider theme, {
    required String text,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: isBusy ? null : onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      ),
      icon: Icon(icon, size: 18),
      label: Text(
        text,
        style: TextStyle(
          fontSize: theme.mobileTexts.b3.fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
