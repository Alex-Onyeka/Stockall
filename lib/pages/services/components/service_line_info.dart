import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/pages/services/components/service_settlement_dialog.dart';
import 'package:stockall/pages/services/components/service_staff_picker.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// "Mon 14 Dec, 10:00 AM · Amaka" on a saved service line (receipt,
// invoice, order). Tapping it changes the staff, for users with
// Assign Service Staff; a line with no one assigned offers "Assign
// Staff". Read-only on invoice payment receipts ([readOnly]) and once
// an order line is delivered. Under it, what became of the money on a
// cancelled service.
class ServiceLineInfo extends StatefulWidget {
  final ServiceLineDetails line;
  // The document the line is on: one of the three.
  final String? receiptUuid;
  final String? invoiceUuid;
  final String? orderUuid;
  final bool readOnly;
  // Only who does it: the Appointments page shows the time apart.
  final bool staffOnly;
  final ThemeProvider theme;
  final VoidCallback? onChanged;

  const ServiceLineInfo({
    super.key,
    required this.line,
    required this.theme,
    this.receiptUuid,
    this.invoiceUuid,
    this.orderUuid,
    this.readOnly = false,
    this.staffOnly = false,
    this.onChanged,
  });

  @override
  State<ServiceLineInfo> createState() => _ServiceLineInfoState();
}

class _ServiceLineInfoState extends State<ServiceLineInfo> {
  bool saving = false;

  bool get canChange =>
      !widget.readOnly &&
      !isDeliveredOrderLine(widget.line) &&
      userCanAssignServiceStaff();

  Future<void> pick() async {
    final picked = await showServiceStaffPicker(
      context: context,
      current: widget.line.assignedStaff,
    );
    if (picked == null ||
        !mounted ||
        sameServiceStaff(picked.staff, widget.line.assignedStaff)) {
      return;
    }
    setState(() => saving = true);
    final result = await ServicesProvider().setServiceLineStaff(
      receiptUuid: widget.receiptUuid,
      invoiceUuid: widget.invoiceUuid,
      orderUuid: widget.orderUuid,
      lineUuid: serviceLineUuid(widget.line) ?? '',
      staff: picked.staff,
    );
    if (!mounted) return;
    setState(() {
      saving = false;
      // The page's copy of the line follows the saved row.
      if (result.saved) widget.line.assignedStaff = picked.staff;
    });
    if (result.saved) {
      widget.onChanged?.call();
      return;
    }
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: widget.theme,
            title: 'Staff Not Changed',
            message: result.error ?? 'The staff could not be saved.',
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    if (widget.readOnly ||
        widget.orderUuid != null ||
        !isCalledOffStatus(serviceLineSavedStatus(line))) {
      return _staffAndTime(line);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _staffAndTime(line),
        ServiceSettlementRow(
          line: line,
          receiptUuid: widget.receiptUuid,
          invoiceUuid: widget.invoiceUuid,
          theme: widget.theme,
          onChanged: widget.onChanged,
        ),
      ],
    );
  }

  Widget _staffAndTime(ServiceLineDetails line) {
    final text =
        widget.staffOnly
            ? (line.assignedStaff == null
                ? 'Unassigned'
                : line.staffDisplayName ?? 'Staff')
            : serviceLineDetailsText(line);
    final editable = canChange;
    if (text.isEmpty && !editable) return const SizedBox.shrink();
    final offersStaff = editable && line.assignedStaff == null;
    final style = TextStyle(
      fontSize: widget.theme.mobileTexts.b4.fontSize,
      color: Colors.grey.shade700,
    );
    return Material(
      key: ValueKey('serviceLineInfo-${serviceLineUuid(line)}'),
      color: Colors.transparent,
      child: InkWell(
        mouseCursor:
            editable ? SystemMouseCursors.click : MouseCursor.defer,
        borderRadius: BorderRadius.circular(5),
        onTap: editable && !saving ? pick : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text.rich(
            TextSpan(
              text: text,
              children: [
                if (offersStaff)
                  TextSpan(
                    text: text.isEmpty ? 'Assign Staff' : ' · Assign Staff',
                    style: TextStyle(
                      color: widget.theme.lightModeColor.prColor250,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ),
    );
  }
}
