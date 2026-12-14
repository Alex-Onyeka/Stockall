import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/orders/order_page/deliver_order_items/deliver_order_page.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/services/components/service_settlement_dialog.dart';

// What can be done with an appointment from the Appointments page, and
// who may. Once an order's line is delivered its receipt has the
// appointment, so the line itself is read-only.

bool canRescheduleAppointment(Appointment appointment) =>
    !isDeliveredOrderLine(appointment.line) && userCanManageAppointments();

bool canCancelAppointment(Appointment appointment) =>
    appointment.status != ServiceStatusCatalog.cancelled.key &&
    !isDeliveredOrderLine(appointment.line) &&
    userCanManageAppointments() &&
    userCanUpdateServiceStatus();

// The same permissions as the Orders, Invoices and Sales pages.
bool canOpenAppointmentDocument(Appointment appointment) {
  bool has(String permission) => authorization(authorized: permission);
  final all = Authorizations();
  if (appointment.order != null) return has(all.manageOrders);
  if (appointment.invoice != null) {
    return has(all.viewInvoices) || has(all.updateInvoice);
  }
  return has(all.viewSales) || has(all.makeSale);
}

bool canTakeAppointmentPayment(Appointment appointment) =>
    appointment.payment != AppointmentPayment.paid &&
    !appointment.isCalledOff &&
    !isDeliveredOrderLine(appointment.line) &&
    canOpenAppointmentDocument(appointment);

Future<void> openAppointmentDocument(
  BuildContext context,
  Appointment appointment,
) => Navigator.of(context).push(
  MaterialPageRoute(
    builder:
        (_) => ReceiptPage(
          isMain: false,
          response: CheckoutResponse(
            order: appointment.order,
            invoice: appointment.invoice,
            receipt: appointment.receipt,
          ),
        ),
  ),
);

// An order is paid for as it is delivered; an invoice on its own page.
Future<void> takeAppointmentPayment(
  BuildContext context,
  Appointment appointment,
) {
  final order = appointment.order;
  if (order == null) return openAppointmentDocument(context, appointment);
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => DeliverOrdersPage(order: order)),
  );
}

// What cancelling does to the money, said before it is done.
String cancelAppointmentText(Appointment appointment, String amountPaid) {
  final document = appointment.documentLabel.toLowerCase();
  final paid = appointment.amountPaid > 0.01;
  if (appointment.order != null) {
    return 'It is marked Cancelled and left out of the order\'s total.'
        '${paid ? ' The $amountPaid already paid on this order stays as '
                'it is.' : ''}';
  }
  // Money paid for the service itself is asked about instead
  // (changeSoldServiceStatus): what is paid here is for the others.
  if (paid) {
    return 'Only the status changes. $amountPaid has been paid on this '
        '$document, and nothing is refunded.';
  }
  return appointment.invoice != null
      ? 'It is marked Cancelled and left out of the invoice\'s total.'
      : 'Only the status changes. The $document\'s total stays the same.';
}

Future<bool> confirmCancelAppointment(
  BuildContext context,
  Appointment appointment,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => ConfirmationAlert(
          theme: returnTheme(dialogContext),
          title: 'Cancel Appointment?',
          message: cancelAppointmentText(
            appointment,
            formatMoneyMid(
              amount: appointment.amountPaid,
              context: dialogContext,
            ),
          ),
          actionButtonText: 'Cancel It',
          cancelButtonText: 'Keep It',
          action: () => Navigator.of(dialogContext).pop(true),
        ),
  );
  return confirmed == true;
}

Future<void> cancelAppointment(
  BuildContext context,
  Appointment appointment,
) async {
  final result = await changeSoldServiceStatus(
    context: context,
    line: appointment.line,
    orderUuid: appointment.order?.uuid,
    invoiceUuid: appointment.invoice?.uuid,
    receiptUuid: appointment.receipt?.uuid,
    statusKey: ServiceStatusCatalog.cancelled.key,
    confirm: () => confirmCancelAppointment(context, appointment),
  );
  if (result == null || result.saved || !context.mounted) return;
  await showDialog(
    context: context,
    builder:
        (dialogContext) => InfoAlert(
          theme: returnTheme(dialogContext),
          title: 'Not Cancelled',
          message: result.error ?? 'The appointment could not be cancelled.',
        ),
  );
}
