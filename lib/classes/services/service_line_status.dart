import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/services/documents/document_mappers.dart'
    show receiptKindOf;
import 'package:stockall/services/documents/document_model.dart'
    show DocReceiptKind;

export 'package:stockall/classes/services/service_quantity_label.dart';

// A sold service line's status (Phase 4): the choices, how a status
// key reads on screen, and who may change it.

// The live service's sale statuses, in the order the service lists
// them; null when the service is no longer on this device (deleted),
// so its lines' statuses are read-only. An appointment can also always
// be set to Booked, In Progress, Completed, Cancelled or No Show.
List<ServiceStatusDefinition>? serviceStatusChoices(
  String? serviceUuid, {
  bool isAppointment = false,
}) {
  final own = findService(serviceUuid)?.saleStatuses;
  if (!isAppointment) return own;
  return ServiceStatusCatalog.inCatalogOrder([
    ...?own,
    ...appointmentStatuses,
  ]);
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

// The status, uuid and name of a saved service line: an order's line
// or a receipt's or invoice's.
String? serviceLineSavedStatus(ServiceLineDetails line) => switch (line) {
  OrderItems() => line.serviceStatus,
  TempProductSaleRecord() => line.serviceStatus,
  _ => null,
};

void setServiceLineSavedStatus(ServiceLineDetails line, String statusKey) {
  if (line is OrderItems) line.serviceStatus = statusKey;
  if (line is TempProductSaleRecord) line.serviceStatus = statusKey;
}

String? serviceLineUuid(ServiceLineDetails line) => switch (line) {
  OrderItems() => line.uuid,
  TempProductSaleRecord() => line.uuid,
  _ => null,
};

String serviceLineName(ServiceLineDetails line) => switch (line) {
  OrderItems() => line.productName,
  TempProductSaleRecord() => line.productName,
  _ => 'Service',
};

// An order line that was all delivered: its receipt's line has the
// status and staff from then on.
bool isDeliveredOrderLine(ServiceLineDetails line) =>
    line is OrderItems && (line.remainingQuantity ?? line.quantity) <= 0;

// True for a receipt that pays an invoice: its lines copy the
// invoice's and carry no status of their own.
bool isInvoicePaymentReceipt(TempMainReceipt receipt) =>
    receiptKindOf(receipt) == DocReceiptKind.invoicePayment;

bool userCanUpdateServiceStatus() =>
    authorization(authorized: Authorizations().updateServiceStatus);

// Reschedule and cancel appointments, and see everyone's.
bool userCanManageAppointments() =>
    authorization(authorized: Authorizations().manageAppointments);

// Choose who does a service, when selling it or after.
bool userCanAssignServiceStaff() =>
    authorization(authorized: Authorizations().assignServiceStaff);

// Whether a service line's status can be changed here: the user has
// Update Service Status, the service still exists with sale
// statuses (or the line is an appointment), and the line is not on an
// invoice payment receipt.
bool canChangeServiceStatus({
  required String? serviceUuid,
  bool onInvoicePayment = false,
  bool isAppointment = false,
}) {
  if (onInvoicePayment || serviceUuid == null) return false;
  if (!userCanUpdateServiceStatus()) return false;
  final choices = serviceStatusChoices(
    serviceUuid,
    isAppointment: isAppointment,
  );
  return choices != null && choices.isNotEmpty;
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
