import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// A sold service line's status, on the receipt and invoice pages and
// on the Services tab tiles. Tapping it opens the service's sale
// statuses (any can be picked) when the user has Update Service
// Status, the service still exists, and the line is not on an
// invoice payment receipt; otherwise it is read-only.
class ServiceStatusControl extends StatefulWidget {
  final TempProductSaleRecord line;
  // The document the line is on: one of the two.
  final String? receiptUuid;
  final String? invoiceUuid;
  final bool onInvoicePayment;
  final ThemeProvider theme;
  final void Function(String statusKey)? onChanged;

  const ServiceStatusControl({
    super.key,
    required this.line,
    required this.theme,
    this.receiptUuid,
    this.invoiceUuid,
    this.onInvoicePayment = false,
    this.onChanged,
  });

  @override
  State<ServiceStatusControl> createState() =>
      _ServiceStatusControlState();
}

class _ServiceStatusControlState extends State<ServiceStatusControl> {
  bool saving = false;

  String? get status => widget.line.serviceStatus;

  bool get canChange => canChangeServiceStatus(
    serviceUuid: widget.line.serviceUuid,
    onInvoicePayment: widget.onInvoicePayment,
  );

  Future<void> pick() async {
    final choices =
        serviceStatusChoices(widget.line.serviceUuid) ?? const [];
    final chosen = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            backgroundColor: Colors.white,
            title: Text(
              'Change Status',
              style: TextStyle(
                fontSize: widget.theme.mobileTexts.h4.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.line.productName,
                      style: TextStyle(
                        fontSize: widget.theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final choice in choices)
                      ListTile(
                        key: ValueKey('serviceStatusChoice-${choice.key}'),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.circle,
                          size: 12,
                          color: choice.color,
                        ),
                        title: Text(choice.label),
                        trailing:
                            choice.key == status
                                ? const Icon(Icons.check, size: 18)
                                : null,
                        onTap:
                            () => Navigator.of(dialogContext).pop(choice.key),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
    );
    if (chosen == null || chosen == status || !mounted) return;
    setState(() => saving = true);
    final result = await ServicesProvider().setServiceLineStatus(
      receiptUuid: widget.receiptUuid,
      invoiceUuid: widget.invoiceUuid,
      lineUuid: widget.line.uuid ?? '',
      statusKey: chosen,
    );
    if (!mounted) return;
    setState(() {
      saving = false;
      // The page's copy of the line follows the saved row.
      if (result.saved) widget.line.serviceStatus = chosen;
    });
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
        key: ValueKey('serviceStatus-${widget.line.uuid}'),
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
