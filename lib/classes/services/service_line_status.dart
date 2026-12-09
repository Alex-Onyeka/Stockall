import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/services/documents/document_mappers.dart'
    show receiptKindOf;
import 'package:stockall/services/documents/document_model.dart'
    show DocReceiptKind;

// A sold service line's status (Phase 4): the choices, how a status
// key reads on screen, and who may change it.

// The live service's sale statuses, in the order the service lists
// them; null when the service is no longer on this device (deleted),
// so its lines' statuses are read-only.
List<ServiceStatusDefinition>? serviceStatusChoices(
  String? serviceUuid,
) {
  return findService(serviceUuid)?.saleStatuses;
}

// Label and colour for [key]: the service's own definition, then the
// preset with that key, then the key itself in grey (a custom status
// of a deleted service).
ServiceStatusDefinition serviceStatusDefinition(
  String key,
  String? serviceUuid,
) {
  final own = findService(serviceUuid)?.getStatusDefinition(key);
  if (own != null) return own;
  final preset = ServiceStatusCatalog.findByKey(key);
  if (preset != null) return preset;
  final words =
      key
          .split('_')
          .where((word) => word.isNotEmpty)
          .map(
            (word) =>
                '${word[0].toUpperCase()}${word.substring(1)}',
          )
          .join(' ');
  return ServiceStatusDefinition(
    key: key,
    label: words.isEmpty ? key : words,
    colorValue: Colors.grey.shade600.toARGB32(),
  );
}

// True for a receipt that pays an invoice: its lines copy the
// invoice's and carry no status of their own.
bool isInvoicePaymentReceipt(TempMainReceipt receipt) =>
    receiptKindOf(receipt) == DocReceiptKind.invoicePayment;

bool userCanUpdateServiceStatus() =>
    authorization(authorized: Authorizations().updateServiceStatus);

// Whether a service line's status can be changed here: the user has
// Update Service Status, the service still exists with sale
// statuses, and the line is not on an invoice payment receipt.
bool canChangeServiceStatus({
  required String? serviceUuid,
  bool onInvoicePayment = false,
}) {
  if (onInvoicePayment || serviceUuid == null) return false;
  if (!userCanUpdateServiceStatus()) return false;
  final choices = serviceStatusChoices(serviceUuid);
  return choices != null && choices.isNotEmpty;
}

// "1 Hour", "2.5 Hours", "3 Services".
String serviceQuantityLabel(double quantity, String? unit) =>
    '${formatDimension(quantity)} ${serviceUnitLabel(quantity, unit)}';

// The unit for [quantity]: "Hour" for 1, "Hours" otherwise.
String serviceUnitLabel(double quantity, String? unit) {
  final name =
      (unit == null || unit.trim().isEmpty || unit == 'Others')
          ? 'Unit'
          : unit.trim();
  return quantity == 1 ? name : pluralUnit(name);
}

String pluralUnit(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('s') ||
      lower.endsWith('x') ||
      lower.endsWith('z') ||
      lower.endsWith('ch') ||
      lower.endsWith('sh')) {
    // "Hours" stays as it is; "Box" → "Boxes".
    if (lower.endsWith('s') && !lower.endsWith('ss')) return name;
    return '${name}es';
  }
  if (lower.length > 1 &&
      lower.endsWith('y') &&
      !'aeiou'.contains(lower[lower.length - 2])) {
    return '${name.substring(0, name.length - 1)}ies';
  }
  return '${name}s';
}

// What a status save did: whether it was saved, why not, and the
// event log entry it passed to createLog.
class ServiceStatusChange {
  final bool saved;
  final String? error;
  final TempEventLogClass? log;

  const ServiceStatusChange.saved(this.log)
    : saved = true,
      error = null;

  const ServiceStatusChange.refused(String this.error)
    : saved = false,
      log = null;
}
