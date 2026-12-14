import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart' show roundMoney;
import 'package:uuid/uuid.dart';

// What becomes of the money on a service that was cancelled, or whose
// customer didn't show up. Staff choose each time: move it to the
// customer's account, refund it, or the shop keeps it.
//
// The choice is saved on the service's line. Money given back is a
// refund receipt (type 5, negative amounts) of its own, so an invoice's
// paid amount nets down and an original receipt never changes. On an
// invoice the line is then charged only what the shop kept; a receipt
// keeps its total.

//
// The shop's rules, waiting on Alex: each can be changed here alone.
//

// The choices, in the order they are offered.
const List<SettlementChoice> offeredSettlementChoices = [
  SettlementChoice.account,
  SettlementChoice.refund,
  SettlementChoice.kept,
];

// The statuses that ask what to do with the money, each with the choice
// picked to start with (null: none).
const Map<String, SettlementChoice?> settlementStatuses = {
  'cancelled': null,
  'no_show': SettlementChoice.kept,
};

// Whether staff can give back part of the money and keep the rest.
const bool settlementAllowsPart = true;

// Whether a refund takes back the loyalty reward its sale earned.
const bool refundTakesBackReward = false;

const double _tolerance = 0.01;

enum SettlementChoice {
  account('account', 'Customer\'s Account'),
  refund('refund', 'Refund'),
  kept('kept', 'Shop Keeps It'),
  // Nothing had been paid: the service only leaves the invoice's total.
  unpaid('unpaid', 'Nothing Paid');

  final String key;
  final String label;
  const SettlementChoice(this.key, this.label);

  bool get givesBack => this == account || this == refund;

  static SettlementChoice? fromKey(dynamic key) =>
      values.where((choice) => choice.key == key).firstOrNull;
}

// What staff chose. [amount] is what goes back (null: all of it); the
// shop keeps the rest. [method] is Cash, Bank or a custom bank's name.
class SettlementRequest {
  final SettlementChoice choice;
  final double? amount;
  final String? method;
  final PaymentMethod? bank;

  const SettlementRequest.account({this.amount})
    : choice = SettlementChoice.account,
      method = PaymentMethods.account,
      bank = null;

  const SettlementRequest.refund({
    this.amount,
    this.method = PaymentMethods.cash,
    this.bank,
  }) : choice = SettlementChoice.refund;

  const SettlementRequest.keep()
    : choice = SettlementChoice.kept,
      amount = null,
      method = null,
      bank = null;
}

// The settlement saved on a line. [choice] is null when the service was
// booked again: only [attempt] matters then, so the next refund of the
// same line gets an id of its own.
class ServiceSettlement {
  final int attempt;
  final SettlementChoice? choice;
  final bool onInvoice;
  // The line's part of the document's total, what was paid of it, and
  // how that was split.
  final double full;
  final double paid;
  final double returned;
  final double kept;
  final String? method;
  final String? receiptUuid;
  final String? previousStatus;
  // How much of the invoice's amount was saved as bank, to put it back.
  final double? bankShare;
  final DateTime? at;
  final String? byUuid;
  final String? byName;

  const ServiceSettlement({
    required this.attempt,
    required this.choice,
    required this.onInvoice,
    this.full = 0,
    this.paid = 0,
    this.returned = 0,
    this.kept = 0,
    this.method,
    this.receiptUuid,
    this.previousStatus,
    this.bankShare,
    this.at,
    this.byUuid,
    this.byName,
  });

  bool get isSettled => choice != null;
  bool get gaveBack => returned > 0.005;

  // The part of the line an invoice still charges.
  double get chargedShare =>
      !isSettled || !onInvoice
          ? 1
          : full <= 0
          ? 0
          : (kept / full).clamp(0.0, 1.0);

  ServiceSettlement reopened() => ServiceSettlement(
    attempt: attempt,
    choice: null,
    onInvoice: onInvoice,
  );

  // For an edited invoice: the same money kept, of a line that now
  // comes to [full].
  ServiceSettlement withFull(double full) => ServiceSettlement(
    attempt: attempt,
    choice: choice,
    onInvoice: onInvoice,
    full: full,
    paid: paid,
    returned: returned,
    kept: kept,
    method: method,
    receiptUuid: receiptUuid,
    previousStatus: previousStatus,
    bankShare: bankShare,
    at: at,
    byUuid: byUuid,
    byName: byName,
  );

  Map<String, dynamic> toJson() => {
    'attempt': attempt,
    'on': onInvoice ? 'invoice' : 'receipt',
    if (choice != null) ...{
      'choice': choice!.key,
      'full': full,
      'paid': paid,
      'returned': returned,
      'kept': kept,
      if (method != null) 'method': method,
      if (receiptUuid != null) 'receipt_uuid': receiptUuid,
      if (previousStatus != null) 'previous_status': previousStatus,
      if (bankShare != null) 'bank_share': bankShare,
      if (at != null) 'at': at!.toUtc().toIso8601String(),
      if (byUuid != null) 'by_uuid': byUuid,
      if (byName != null) 'by_name': byName,
    },
  };

  static ServiceSettlement? fromJson(Map<String, dynamic>? json) {
    if (json == null || json['attempt'] == null) return null;
    double money(String key) => (json[key] as num?)?.toDouble() ?? 0;
    return ServiceSettlement(
      attempt: (json['attempt'] as num).toInt(),
      choice: SettlementChoice.fromKey(json['choice']),
      onInvoice: json['on'] == 'invoice',
      full: money('full'),
      paid: money('paid'),
      returned: money('returned'),
      kept: money('kept'),
      method: json['method'] as String?,
      receiptUuid: json['receipt_uuid'] as String?,
      previousStatus: json['previous_status'] as String?,
      bankShare: (json['bank_share'] as num?)?.toDouble(),
      at: serviceTimeFromJson(json['at']),
      byUuid: json['by_uuid'] as String?,
      byName: json['by_name'] as String?,
    );
  }
}

// What a refund receipt gives money back for, saved on its one line.
class ServiceRefundSource {
  final String lineUuid;
  final String? receiptUuid;
  final String? invoiceUuid;
  final String number;
  final SettlementChoice? choice;

  const ServiceRefundSource({
    required this.lineUuid,
    required this.receiptUuid,
    required this.invoiceUuid,
    required this.number,
    required this.choice,
  });

  String get documentLabel => invoiceUuid != null ? 'Invoice' : 'Receipt';

  Map<String, dynamic> toJson() => {
    'refund_of': {
      'line_uuid': lineUuid,
      if (receiptUuid != null) 'receipt_uuid': receiptUuid,
      if (invoiceUuid != null) 'invoice_uuid': invoiceUuid,
      'number': number,
      if (choice != null) 'choice': choice!.key,
    },
  };

  static ServiceRefundSource? of(TempMainReceipt receipt) {
    if (!receipt.isServiceRefund) return null;
    final raw =
        receipt.items?.firstOrNull?.serviceSettlement?['refund_of'];
    if (raw is! Map || raw['line_uuid'] == null) return null;
    return ServiceRefundSource(
      lineUuid: raw['line_uuid'].toString(),
      receiptUuid: raw['receipt_uuid'] as String?,
      invoiceUuid: raw['invoice_uuid'] as String?,
      number: raw['number']?.toString() ?? '',
      choice: SettlementChoice.fromKey(raw['choice']),
    );
  }
}

// "Service Refund for Invoice #1042".
String serviceRefundLabel(TempMainReceipt receipt) {
  final source = ServiceRefundSource.of(receipt);
  return source == null
      ? 'Service Refund'
      : 'Service Refund for ${source.documentLabel} #${source.number}';
}

extension ServiceLineSettlement on ServiceLineDetails {
  // Null while nothing was decided (and when booked again).
  ServiceSettlement? get settlement {
    final saved = ServiceSettlement.fromJson(serviceSettlement);
    return saved?.isSettled == true ? saved : null;
  }

  int get nextSettlementAttempt =>
      (ServiceSettlement.fromJson(serviceSettlement)?.attempt ?? 0) + 1;

  bool get isSettled => settlement != null;

  // The part of an invoice's line it still charges: all of it until the
  // money on a called-off service is settled.
  double get invoiceChargedShare => settlement?.chargedShare ?? 1;
}

bool isCalledOffStatus(String? status) => calledOffStatuses.contains(status);

// Cancelled or No Show, and nothing decided about its money yet.
bool isUnsettled(TempProductSaleRecord line) =>
    line.isServiceLine &&
    line.isVoid != true &&
    isCalledOffStatus(line.serviceStatus) &&
    !line.isSettled;

//
// How much money is on a service
//

// A line's part of its document's total, and how much of that was paid:
// its share of the payments, which is how payments are split over the
// lines of an invoice.
class SettlementQuote {
  final double full;
  final double paid;

  const SettlementQuote({required this.full, required this.paid});

  bool get hasMoney => paid > 0.005;
}

Iterable<TempProductSaleRecord> _sold(Iterable<TempProductSaleRecord> lines) =>
    lines.where((line) => line.isVoid != true);

double _share(
  Iterable<TempProductSaleRecord> lines,
  TempProductSaleRecord line,
) {
  final all = lines.fold<double>(0, (sum, item) => sum + item.revenue);
  return all <= 0 ? 0 : line.revenue / all;
}

// A sale's or delivery's receipt is paid in full.
SettlementQuote receiptSettlementQuote(
  TempMainReceipt receipt,
  TempProductSaleRecord line,
) {
  final full =
      receipt.getTotalRevenue() * _share(_sold(receipt.getItems()), line);
  return SettlementQuote(full: full, paid: roundMoney(full));
}

// What the shop kept on the settled services of an invoice. It is paid
// already, so payments are split over the other lines only.
double invoiceKept(Iterable<TempProductSaleRecord> lines) => _sold(
  lines,
).fold(0, (sum, line) => sum + (line.settlement?.kept ?? 0));

// [paid]: the invoice's payments less its refunds.
SettlementQuote invoiceSettlementQuote(
  TempInvoice invoice,
  TempProductSaleRecord line, {
  required double paid,
}) {
  final settled = line.settlement;
  if (settled != null) {
    return SettlementQuote(full: settled.full, paid: settled.paid);
  }
  final kept = invoiceKept(invoice.getItems());
  final open = _sold(invoice.getItems()).where((item) => !item.isSettled);
  final share = _share(open, line);
  final full = (invoice.getTotalMainRevenueInvoice() - kept) * share;
  return SettlementQuote(
    full: full,
    paid: roundMoney(
      ((paid - kept) * share).clamp(0.0, full < 0 ? 0.0 : full),
    ),
  );
}

double invoicePaid(
  TempInvoice invoice,
  Iterable<TempMainReceipt> receipts,
) => receipts
    .where((receipt) => receipt.invoiceUuid == invoice.uuid)
    .fold(0, (sum, receipt) => sum + receipt.getTotalRevenue());

// Why [amount] can't go back, or null.
String? settlementAmountError(double amount, SettlementQuote quote) {
  if (amount <= 0) return 'Enter an amount above zero.';
  if (amount - quote.paid > _tolerance) {
    return 'It can\'t be more than what was paid for this service.';
  }
  if (!settlementAllowsPart && quote.paid - amount > _tolerance) {
    return 'All of it goes back, or the shop keeps it.';
  }
  return null;
}

// The same for every device and every tap, so one settlement can never
// make two refund receipts.
String settlementReceiptUuid({
  required String documentUuid,
  required String lineUuid,
  required int attempt,
}) => const Uuid().v5(
  Namespace.url.value,
  'stockall:service-settlement:$documentUuid:$lineUuid:$attempt',
);

//
// An invoice's amounts
//

void _addToInvoice(TempInvoice invoice, double amount, {double? bankShare}) {
  if (amount.abs() < 0.000001) return;
  final old = invoice.bank + invoice.cashAlt;
  var total = old + amount;
  if (total.abs() < 0.000001) total = 0;
  final bank =
      bankShare ??
      (old > 0.000001
          ? invoice.bank / old
          : invoice.paymentMethod == PaymentMethods.cash
          ? 0.0
          : 1.0);
  invoice.bank = total * bank;
  invoice.cashAlt = total - invoice.bank;
  // They described the old amount, as when an invoice is edited.
  invoice.paymentEntries = null;
}

// Saves [settlement] on [line] of [invoice] and charges only what the
// shop kept: the total and the subtotal come down with it.
void settleInvoiceLine(
  TempInvoice invoice,
  TempProductSaleRecord line,
  ServiceSettlement settlement,
) {
  line.serviceSettlement = settlement.toJson();
  _addToInvoice(invoice, settlement.kept - settlement.full);
  if (invoice.originalCost != null) {
    invoice.originalCost =
        invoice.originalCost! -
        (line.originalCost ?? 0) * (1 - settlement.chargedShare);
  }
}

// The service is booked again, or its settlement undone: the invoice
// charges all of it again.
void reopenInvoiceLine(TempInvoice invoice, TempProductSaleRecord line) {
  final settlement = line.settlement;
  if (settlement == null) return;
  _addToInvoice(
    invoice,
    settlement.full - settlement.kept,
    bankShare: settlement.bankShare,
  );
  if (invoice.originalCost != null) {
    invoice.originalCost =
        invoice.originalCost! +
        (line.originalCost ?? 0) * (1 - settlement.chargedShare);
  }
  line.serviceSettlement = settlement.reopened().toJson();
}

double invoiceBankShare(TempInvoice invoice) {
  final total = invoice.bank + invoice.cashAlt;
  return total > 0.000001
      ? invoice.bank / total
      : invoice.paymentMethod == PaymentMethods.cash
      ? 0
      : 1;
}

// A fixed discount without the part that was on settled services: it
// left the invoice with them.
double? chargedInvoiceDiscount(TempInvoice invoice) {
  final fixed = invoice.fixedDiscount;
  if (fixed == null) return null;
  // Settlements are only on lines saved with the invoice.
  final gone = _sold(invoice.items ?? const []).fold<double>(
    0,
    (sum, line) =>
        sum + (line.discountedAmount ?? 0) * (1 - line.invoiceChargedShare),
  );
  return gone == 0 ? fixed : (fixed - gone).clamp(0.0, double.infinity);
}

// Every service was called off and nothing is charged.
bool isInvoiceCancelled(TempInvoice invoice) {
  // Settlements are only on lines saved with the invoice.
  final lines = _sold(invoice.items ?? const []);
  return lines.isNotEmpty &&
      lines.every((line) => line.isSettled && line.invoiceChargedShare == 0);
}

// An invoice's lines as it charges them, for its prints: a settled
// service's amounts are only what the shop kept, so the lines add up to
// the subtotal. The saved lines are not changed.
List<TempProductSaleRecord> chargedInvoiceLines(
  List<TempProductSaleRecord> lines,
) => [
  for (final line in lines)
    if (line.invoiceChargedShare == 1) line else _chargedLine(line),
];

TempProductSaleRecord _chargedLine(TempProductSaleRecord line) {
  final share = line.invoiceChargedShare;
  return line.copy()
    ..revenue = line.revenue * share
    ..originalCost = (line.originalCost ?? 0) * share
    ..discountedAmount =
        line.discountedAmount == null ? null : line.discountedAmount! * share;
}

// Why a payment on [invoice] can't be deleted (or lowered to
// [newAmount]): what was given back, or kept, would be more than what
// is left of the payments.
String? invoicePaymentDeleteError({
  required TempMainReceipt payment,
  required TempInvoice? invoice,
  required Iterable<TempMainReceipt> receipts,
  double newAmount = 0,
}) {
  if (invoice == null || payment.isServiceRefund) return null;
  final left =
      newAmount +
      invoicePaid(
        invoice,
        receipts.where((receipt) => receipt.uuid != payment.uuid),
      );
  // Older payments may not be on this device; nothing was settled then.
  if (!invoice.getItems().any((line) => line.settlement != null)) return null;
  if (left - invoiceKept(invoice.getItems()) >= -_tolerance) return null;
  return 'A cancelled service on this invoice was settled with this payment. '
      'Undo that settlement first.';
}

// A receipt that gave money back for one of its services stays as it is.
String? settledReceiptError(TempMainReceipt receipt) {
  final gaveBack = (receipt.items ?? const <TempProductSaleRecord>[]).any(
    (line) => line.settlement?.gaveBack == true,
  );
  return gaveBack
      ? 'Money was given back for a service on this receipt. Undo that '
          'settlement first.'
      : null;
}

//
// The refund receipt
//

// Type 5, as a room booking's refund, but never with the booking's
// uuid: it would lower what was paid on the room. An invoice's refund
// carries the invoice's uuid, so its paid amount nets down. The line has
// no quantity: nothing was sold.
TempMainReceipt buildServiceRefundReceipt({
  required TempProductSaleRecord line,
  required TempMainReceipt? receipt,
  required TempInvoice? invoice,
  required String number,
  required SettlementChoice choice,
  required SettlementQuote quote,
  required double amount,
  required String method,
  required String uuid,
  required DateTime createdAt,
  required String staffId,
  required String staffName,
  String? departmentUuid,
  String? departmentName,
  PaymentMethod? selectedBank,
  String? comment,
}) {
  final isCash = method == PaymentMethods.cash;
  final isAccount = method == PaymentMethods.account;
  final part = quote.full <= 0 ? 0.0 : amount / quote.full;
  double? back(double? value) => value == null ? null : -value * part;
  final customerUuid = invoice?.customerUuid ?? receipt?.customerUuid;
  final customerName = invoice?.customerName ?? receipt?.customerName;
  final refunded =
      line.copy(
          serviceSettlement:
              ServiceRefundSource(
                lineUuid: line.uuid ?? '',
                receiptUuid: receipt?.uuid,
                invoiceUuid: invoice?.uuid,
                number: number,
                choice: choice,
              ).toJson(),
        )
        ..uuid = const Uuid().v5(Namespace.url.value, '$uuid:line')
        ..createdAt = createdAt
        ..receiptUuid = uuid
        ..invoiceUuid = null
        ..orderLineUuid = null
        ..serviceStatus = null
        ..staffId = staffId
        ..staffName = staffName
        ..quantity = 0
        ..revenue = -line.revenue * part
        ..costPrice = back(line.costPrice)
        ..originalCost = back(line.originalCost)
        ..discountedAmount = back(line.discountedAmount);
  return TempMainReceipt(
    uuid: uuid,
    createdAt: createdAt,
    shopId: invoice?.shopId ?? receipt!.shopId,
    staffId: staffId,
    staffName: staffName,
    customerName: customerName,
    customerUuid: customerUuid,
    paymentMethod: method,
    cashAlt: isCash ? -amount : 0,
    bank: !isCash && !isAccount ? -amount : 0,
    customerAccount: isAccount ? -amount : 0,
    paymentEntries: [PaymentEntry(method: method, amount: -amount)],
    selectedBank: isCash || isAccount ? null : selectedBank,
    balance: null,
    isInvoice: invoice != null,
    invoiceUuid: invoice?.uuid,
    salesTypeIndex: 5,
    departmentUuidNew: departmentUuid,
    departmentName: departmentName,
    cartName: null,
    subStaffName: null,
    comment: comment,
    items: [refunded],
  );
}

// "Cancelled": the status printed beside what became of the money.
String calledOffLabel(String? status) =>
    ServiceStatusCatalog.findByKey(status)?.label ?? 'Cancelled';

// What a called-off service's line says about its money, after its
// status: "₦2,500.00 refunded, ₦7,500.00 kept". Empty when there is
// nothing to add.
String settlementText(
  ServiceSettlement settlement,
  String Function(double amount) money,
) {
  final back = settlement.returned;
  return [
    if (back >= 0.005)
      '${money(back)} '
          '${settlement.choice == SettlementChoice.account ? 'moved to account' : 'refunded'}',
    if (settlement.kept >= 0.005) '${money(settlement.kept)} kept',
  ].join(', ');
}

// Everything printed under a receipt's or invoice's service: what became
// of it if it was called off, its time and who does it.
List<String> saleLineNotes(
  TempProductSaleRecord line,
  String Function(double amount) money,
) => [...saleLineSettlementNotes(line, money), ...serviceLineNotes(line)];

// Under a receipt's or invoice's service: "Cancelled - ₦2,500.00 kept".
// Empty while the service is on.
List<String> saleLineSettlementNotes(
  TempProductSaleRecord line,
  String Function(double amount) money,
) {
  if (!line.isServiceLine || !isCalledOffStatus(line.serviceStatus)) {
    return const [];
  }
  final settlement = line.settlement;
  final text = settlement == null ? '' : settlementText(settlement, money);
  return [
    [calledOffLabel(line.serviceStatus), if (text.isNotEmpty) text].join(' - '),
  ];
}
