import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/components/appointment_time_fields.dart';
import 'package:stockall/providers/services_provider.dart';

// Moves an appointment to another time. Says when the person doing it
// is already down for something then, but doesn't stop it. Returns
// true once saved.
Future<bool> showRescheduleDialog({
  required BuildContext context,
  required Appointment appointment,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => RescheduleDialog(appointment: appointment),
  );
  return saved == true;
}

class RescheduleDialog extends StatefulWidget {
  final Appointment appointment;

  const RescheduleDialog({super.key, required this.appointment});

  @override
  State<RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<RescheduleDialog> {
  late final time = AppointmentTime.of(
    widget.appointment.line.scheduledStart,
    widget.appointment.line.scheduledEnd,
  );
  bool saving = false;
  String? error;

  // The line as it would be saved, to look for clashes.
  ServiceLineDetails get movedLine {
    final line = widget.appointment.line;
    final ServiceLineDetails copy =
        line is OrderItems
            ? line.copyWith()
            : (line as TempProductSaleRecord).copy();
    return copy
      ..scheduledStart = time.start
      ..scheduledEnd = time.end;
  }

  String? get clashNote {
    final clash =
        clashingAppointments(
          movedLine,
          ServicesProvider().appointments(),
          exceptLineUuid: widget.appointment.lineUuid,
        ).firstOrNull;
    return clash == null
        ? null
        : appointmentClashText(
          widget.appointment.line.assignedStaffName,
          clash,
        );
  }

  Future<void> save() async {
    final start = time.start;
    if (start == null || saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    final result = await ServicesProvider().rescheduleAppointment(
      orderUuid: widget.appointment.order?.uuid,
      invoiceUuid: widget.appointment.invoice?.uuid,
      receiptUuid: widget.appointment.receipt?.uuid,
      lineUuid: widget.appointment.lineUuid ?? '',
      start: start,
      end: time.end,
    );
    if (!mounted) return;
    if (result.saved) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      saving = false;
      error = result.error ?? 'The new time could not be saved.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final clash = clashNote;
    final customer = widget.appointment.customerName;
    return DialogTemplate(
      theme: theme,
      title: 'Reschedule',
      message:
          '${widget.appointment.serviceName}'
          '${customer == null ? '' : ' for $customer'}',
      actionButtonText: saving ? 'Saving…' : 'Save New Time',
      action: save,
      cancelText: 'Cancel',
      cancelAction: () => Navigator.of(context).pop(false),
      widget: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Text(
              'Now: ${appointmentTimeText(widget.appointment.start)}',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.grey.shade700,
              ),
            ),
            AppointmentTimeFields(
              theme: theme,
              value: time,
              canClear: false,
              onChanged: () => setState(() {}),
            ),
            if (clash != null)
              ServiceNote(
                key: const ValueKey('rescheduleClashNote'),
                theme: theme,
                icon: Icons.people_alt_outlined,
                text: clash,
              ),
            if (error != null)
              ServiceNote(
                key: const ValueKey('rescheduleError'),
                theme: theme,
                icon: Icons.error_outline_rounded,
                text: error!,
              ),
          ],
        ),
      ),
    );
  }
}
