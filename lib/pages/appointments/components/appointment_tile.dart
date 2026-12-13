import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/pages/appointments/components/appointment_actions.dart';
import 'package:stockall/pages/appointments/components/reschedule_dialog.dart';
import 'package:stockall/pages/services/components/service_line_info.dart';
import 'package:stockall/pages/services/components/service_status_control.dart';
import 'package:stockall/providers/theme_provider.dart';

enum _TileAction { reschedule, payment, open, cancel }

// One appointment: when, what, for whom, who does it, its status and
// whether it is paid. The status and staff are changed by tapping
// them; the menu has the rest. Tapping the tile opens its document.
class AppointmentTile extends StatelessWidget {
  final Appointment appointment;
  // The customer's, when they are saved with one.
  final String? phone;
  final ThemeProvider theme;

  const AppointmentTile({
    super.key,
    required this.appointment,
    required this.theme,
    this.phone,
  });

  Color get paymentColor => switch (appointment.payment) {
    AppointmentPayment.paid => Colors.green.shade700,
    AppointmentPayment.deposit => Colors.orange.shade800,
    AppointmentPayment.unpaid => Colors.grey.shade700,
  };

  Future<void> _run(BuildContext context, _TileAction action) async {
    switch (action) {
      case _TileAction.reschedule:
        await showRescheduleDialog(
          context: context,
          appointment: appointment,
        );
      case _TileAction.payment:
        await takeAppointmentPayment(context, appointment);
      case _TileAction.open:
        await openAppointmentDocument(context, appointment);
      case _TileAction.cancel:
        await cancelAppointment(context, appointment);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uuid = appointment.lineUuid;
    final length = appointment.line.scheduledEnd?.difference(
      appointment.start,
    );
    final small = TextStyle(
      fontSize: theme.mobileTexts.b4.fontSize,
      color: Colors.grey.shade600,
    );
    final canOpen = canOpenAppointmentDocument(appointment);
    final actions = {
      if (canRescheduleAppointment(appointment))
        _TileAction.reschedule: 'Reschedule',
      if (canTakeAppointmentPayment(appointment))
        _TileAction.payment: 'Take Payment',
      if (canOpen) _TileAction.open: 'Open ${appointment.documentLabel}',
      if (canCancelAppointment(appointment))
        _TileAction.cancel: 'Cancel Appointment',
    };
    final customer = [
      appointment.customerName ?? 'No Customer',
      if (phone != null && phone!.trim().isNotEmpty) phone!.trim(),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        key: ValueKey('appointment-$uuid'),
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: Colors.grey.shade300),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          mouseCursor:
              canOpen ? SystemMouseCursors.click : MouseCursor.defer,
          onTap:
              canOpen
                  ? () => openAppointmentDocument(context, appointment)
                  : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                SizedBox(
                  width: 66,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('h:mm a').format(appointment.start.toLocal()),
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                          color: theme.lightModeColor.prColor250,
                        ),
                      ),
                      if (length != null && length > Duration.zero)
                        Text(appointmentLengthText(length), style: small),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        appointment.serviceName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b2.fontSize,
                          fontWeight: FontWeight.bold,
                          decoration:
                              appointment.isCalledOff
                                  ? TextDecoration.lineThrough
                                  : null,
                        ),
                      ),
                      Text(
                        customer,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                        ),
                      ),
                      ServiceLineInfo(
                        line: appointment.line,
                        orderUuid: appointment.order?.uuid,
                        invoiceUuid: appointment.invoice?.uuid,
                        receiptUuid: appointment.receipt?.uuid,
                        staffOnly: true,
                        theme: theme,
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          // Sized to its text: alone it fills the row.
                          IntrinsicWidth(
                            child: ServiceStatusControl(
                              line: appointment.line,
                              orderUuid: appointment.order?.uuid,
                              invoiceUuid: appointment.invoice?.uuid,
                              receiptUuid: appointment.receipt?.uuid,
                              theme: theme,
                              confirmChange:
                                  (status) async =>
                                      status !=
                                          ServiceStatusCatalog.cancelled.key ||
                                      await confirmCancelAppointment(
                                        context,
                                        appointment,
                                      ),
                            ),
                          ),
                          Text(
                            '${appointment.payment.label} · '
                            '${formatMoneyMid(amount: appointment.amount, context: context)}',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                              fontWeight: FontWeight.bold,
                              color: paymentColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (actions.isNotEmpty)
                  PopupMenuButton<_TileAction>(
                    key: ValueKey('appointmentMenu-$uuid'),
                    tooltip: 'More',
                    color: Colors.white,
                    icon: const Icon(Icons.more_vert_rounded, size: 20),
                    onSelected: (action) => _run(context, action),
                    itemBuilder:
                        (_) => [
                          for (final action in actions.entries)
                            PopupMenuItem(
                              value: action.key,
                              child: Text(
                                action.value,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  color:
                                      action.key == _TileAction.cancel
                                          ? Colors.red.shade700
                                          : null,
                                ),
                              ),
                            ),
                        ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
