import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';

// Delete Booking's confirmation (a cancelled or checked-out booking).
// When the booking has payments or orders, a checkbox (off by default)
// also deletes them: "Also delete payments and orders". It needs the
// permission each kind's own Delete needs (Delete Sales for payments and
// sales, Delete Invoice, Delete Orders: only for the kinds it has), and
// to be [online]; otherwise it's off and says why, and the booking can
// still be deleted on its own.
//
// Returns null when cancelled, otherwise whether to delete the records
// too.
Future<bool?> confirmDeleteBooking({
  required BuildContext context,
  required ThemeProvider theme,
  required BookingRecord booking,
  required bool online,
}) {
  final records = returnBookingRecordsProvider().deleteRecordsFor(booking.uuid);
  final recordsText = records.text;
  final missing = records.missingDeletePermissions(
    (permission) => authorization(authorized: permission),
  );
  final canDeleteRecords = missing.isEmpty && online;
  final whyNot =
      missing.isNotEmpty
          ? 'Its $recordsText stay. Deleting them too needs ${permissionsText(missing)}, which you don\'t have.'
          : 'Its $recordsText stay. Deleting them too needs an internet connection, so the ones made on other devices are found as well.';
  // Lines still in its New Order and Order Service, not checked out.
  int lines(int kind) {
    final cart = returnSalesProvider().bookingMainCartFor(
      booking.uuid,
      kind: kind,
    );
    return cart == null
        ? 0
        : cart.cartQueue.fold<int>(0, (n, c) => n + c.cartItems.length);
  }

  final cartItems = lines(BookingCartKind.items);
  final cartServices = lines(BookingCartKind.services);
  final cartNote =
      [
        if (cartItems > 0)
          ' Its Order Items has $cartItems item${cartItems == 1 ? '' : 's'} not checked out; they will be discarded.',
        if (cartServices > 0)
          ' Its Service Order has $cartServices service${cartServices == 1 ? '' : 's'} not checked out; they will be discarded.',
      ].join();
  var alsoDelete = false;
  return showDialog<bool>(
    context: context,
    builder: (confirmContext) {
      return ConfirmationAlert(
        theme: theme,
        title: 'Delete Booking?',
        message:
            '${booking.roomName} for ${bookingCustomerText(booking)}, ${bookingDatesText(booking)}, will be deleted. This can\'t be undone.$cartNote',
        actionButtonText: 'Delete',
        content:
            recordsText == null
                ? null
                : StatefulBuilder(
                  builder:
                      (context, setState) => CheckboxListTile(
                        value: alsoDelete,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged:
                            canDeleteRecords
                                ? (v) => setState(() => alsoDelete = v ?? false)
                                : null,
                        title: Text(
                          'Also delete payments and orders',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b2.fontSize,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          canDeleteRecords
                              ? 'Deletes its $recordsText. Items from its sales, invoices and deliveries go back in stock, as their own Delete does, and Account payments go back to the customer\'s account. Unticked, they stay as they are.'
                              : whyNot,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                          ),
                        ),
                      ),
                ),
        action: () => Navigator.of(confirmContext).pop(alsoDelete),
      );
    },
  );
}
