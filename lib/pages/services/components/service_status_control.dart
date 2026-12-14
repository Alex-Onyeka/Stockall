import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/pages/services/components/service_settlement_dialog.dart';
import 'package:stockall/providers/theme_provider.dart';

// A sold service line's status, on the receipt, invoice and order
// pages, the Appointments page and the Services tab tiles. Tapping it opens the service's sale
// statuses (any can be picked) when the user has Update Service
// Status, the service still exists (or the line is an appointment),
// and the line is not on an invoice payment receipt or delivered from
// its order; otherwise it is read-only.
class ServiceStatusControl extends StatefulWidget {
  final ServiceLineDetails line;
  // The document the line is on: one of the three.
  final String? receiptUuid;
  final String? invoiceUuid;
  final String? orderUuid;
  final bool onInvoicePayment;
  final ThemeProvider theme;
  final void Function(String statusKey)? onChanged;
  // Asked before a picked status is saved; false leaves it as it is. Not
  // asked when calling the service off asks about its money instead.
  final Future<bool> Function(String statusKey)? confirmChange;

  const ServiceStatusControl({
    super.key,
    required this.line,
    required this.theme,
    this.receiptUuid,
    this.invoiceUuid,
    this.orderUuid,
    this.onInvoicePayment = false,
    this.onChanged,
    this.confirmChange,
  });

  @override
  State<ServiceStatusControl> createState() =>
      _ServiceStatusControlState();
}

class _ServiceStatusControlState extends State<ServiceStatusControl> {
  bool saving = false;

  String? get status => serviceLineSavedStatus(widget.line);

  bool get canChange =>
      !isDeliveredOrderLine(widget.line) &&
      canChangeServiceStatus(
        serviceUuid: widget.line.serviceUuid,
        onInvoicePayment: widget.onInvoicePayment,
        isAppointment: widget.line.isAppointment,
      );

  Future<void> pick() async {
    final choices =
        serviceStatusChoices(
          widget.line.serviceUuid,
          isAppointment: widget.line.isAppointment,
        ) ??
        const [];
    final chosen = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => DialogTemplate(
            theme: widget.theme,
            title: 'Change Status',
            message: serviceLineName(widget.line),
            showMainBottomActionButton: false,
            cancelText: 'Cancel',
            action: () => Navigator.of(dialogContext).pop(),
            cancelAction: () => Navigator.of(dialogContext).pop(),
            widget: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                for (final choice in choices)
                  InkWell(
                    key: ValueKey('serviceStatusChoice-${choice.key}'),
                    borderRadius: BorderRadius.circular(10),
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () => Navigator.of(dialogContext).pop(choice.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color:
                            choice.key == status
                                ? choice.color.withValues(alpha: 0.1)
                                : Colors.grey.shade50,
                        border: Border.all(
                          color:
                              choice.key == status
                                  ? choice.color.withValues(alpha: 0.6)
                                  : Colors.grey.shade200,
                          width: choice.key == status ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: choice.color,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              choice.label,
                              style: TextStyle(
                                fontSize: widget.theme.mobileTexts.b2.fontSize,
                                fontWeight:
                                    choice.key == status
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                                color:
                                    choice.key == status
                                        ? choice.color
                                        : Colors.black87,
                              ),
                            ),
                          ),
                          if (choice.key == status)
                            Icon(
                              Icons.check_circle_rounded,
                              size: 20,
                              color: choice.color,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
    );
    if (chosen == null || chosen == status || !mounted) return;
    setState(() => saving = true);
    final confirmChange = widget.confirmChange;
    // The page's copy of the line follows the saved row.
    final result = await changeSoldServiceStatus(
      context: context,
      line: widget.line,
      statusKey: chosen,
      receiptUuid: widget.receiptUuid,
      invoiceUuid: widget.invoiceUuid,
      orderUuid: widget.orderUuid,
      confirm: confirmChange == null ? null : () => confirmChange(chosen),
    );
    if (!mounted) return;
    setState(() => saving = false);
    if (result == null) return;
    if (result.saved) {
      widget.onChanged?.call(chosen);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Status set to ${serviceStatusDefinition(chosen, widget.line.serviceUuid).label}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: widget.theme,
              title: 'Status Not Changed',
              message: result.error ?? 'The status could not be saved.',
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = status;
    final editable = canChange;
    // No status and nothing to set it to: nothing to show.
    if (key == null && !editable) return const SizedBox.shrink();
    final definition =
        key == null
            ? null
            : serviceStatusDefinition(key, widget.line.serviceUuid);
    final color = definition?.color ?? Colors.grey.shade600;
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          if (saving)
            const SizedBox(
              height: 10,
              width: 10,
              child: CircularProgressIndicator(strokeWidth: 1.5),
            ),
          Flexible(
            child: Text(
              definition?.label ?? 'Set Status',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: widget.theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          if (editable)
            Icon(Icons.arrow_drop_down, size: 16, color: color),
        ],
      ),
    );
    return Align(
      alignment: Alignment.centerLeft,
      child: Material(
        key: ValueKey('serviceStatus-${serviceLineUuid(widget.line)}'),
        color: Colors.transparent,
        child: InkWell(
          mouseCursor:
              editable ? SystemMouseCursors.click : MouseCursor.defer,
          borderRadius: BorderRadius.circular(20),
          onTap: editable && !saving ? pick : null,
          child: chip,
        ),
      ),
    );
  }
}
