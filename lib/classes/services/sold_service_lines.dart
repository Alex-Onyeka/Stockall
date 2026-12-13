import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/receipts_provider.dart'
    show paymentFilterMatches;
import 'package:stockall/services/documents/document_mappers.dart'
    show receiptKindOf;
import 'package:stockall/services/documents/document_model.dart'
    show DocReceiptKind;

// The status keys of services that were not sold after all.
const _notSoldStatuses = {'cancelled', 'no_show'};

// The Sales page's Services view (Phase 4): one entry per sold
// service line, from sale receipts (a booking's cart and an order's
// delivery included) and from invoices (paid or not). Invoice
// payment receipts copy their invoice's lines, so they are left out
// and an invoice gives one entry, not one per payment.
class SoldServiceLine {
  final TempProductSaleRecord line;
  final TempMainReceipt? receipt;
  final TempInvoice? invoice;

  const SoldServiceLine.onReceipt(TempMainReceipt this.receipt, this.line)
    : invoice = null;

  const SoldServiceLine.onInvoice(TempInvoice this.invoice, this.line)
    : receipt = null;

  bool get isInvoice => invoice != null;

  String? get documentUuid => receipt?.uuid ?? invoice?.uuid;

  // The number the receipt and invoice pages show.
  String get number {
    final barcode = receipt?.barcode ?? invoice?.barcode;
    if (barcode != null && barcode.trim().isNotEmpty) {
      return barcode.trim();
    }
    final uuid = documentUuid ?? '';
    try {
      return returnOnlyDigits(uuid);
    } on ArgumentError {
      return uuid.length > 8 ? uuid.substring(0, 8).toUpperCase() : uuid;
    }
  }

  String get documentLabel => isInvoice ? 'Invoice' : 'Receipt';

  DateTime get date => receipt?.createdAt ?? invoice!.createdAt;

  String get staffName => receipt?.staffName ?? invoice?.staffName ?? '';

  String? get customerName {
    final name = receipt?.customerName ?? invoice?.customerName;
    return (name == null || name.trim().isEmpty) ? null : name.trim();
  }

  String get serviceName => line.productName;

  double get amount => line.revenue;

  String? get status => line.serviceStatus;

  // Cancelled and No Show lines are still listed, but they are not
  // part of the Services sold total or count.
  bool get countsAsSold => !_notSoldStatuses.contains(status);

  String quantityLabel() => serviceQuantityLabel(line.quantity, line.unit);
}

// Receipts that are sales of their own: plain sales (a booking's
// cart included, which saves as a sale with its bookingUuid) and
// order deliveries. Not invoice payments, booking payments or
// booking refunds.
bool receiptListsServices(TempMainReceipt receipt) {
  final kind = receiptKindOf(receipt);
  return kind == DocReceiptKind.sale ||
      kind == DocReceiptKind.orderDelivery;
}

// Every non-void service line on [receipts] and [invoices], newest
// first.
List<SoldServiceLine> soldServiceLines({
  required Iterable<TempMainReceipt> receipts,
  required Iterable<TempInvoice> invoices,
}) {
  final lines = <SoldServiceLine>[
    for (final receipt in receipts)
      if (receiptListsServices(receipt))
        for (final line in receipt.getItemsNoVoid())
          if (line.isServiceLine) SoldServiceLine.onReceipt(receipt, line),
    for (final invoice in invoices)
      for (final line in invoice.getItemsNoVoid() ?? <TempProductSaleRecord>[])
        if (line.isServiceLine) SoldServiceLine.onInvoice(invoice, line),
  ];
  lines.sort((a, b) => b.date.compareTo(a.date));
  return lines;
}

// [lines] with [statusKey] (null for all), whose service or
// customer name contains [search] (case ignored).
List<SoldServiceLine> filterSoldServiceLines(
  List<SoldServiceLine> lines, {
  String? statusKey,
  String? search,
}) {
  final query = search?.trim().toLowerCase() ?? '';
  return lines.where((sold) {
    if (statusKey != null && sold.status != statusKey) return false;
    if (query.isEmpty) return true;
    return sold.serviceName.toLowerCase().contains(query) ||
        (sold.customerName?.toLowerCase().contains(query) ?? false);
  }).toList();
}

// [lines] whose payment matches the Sales page's payment chip
// ([paymentMethod] as ReceiptsProvider numbers it: 0 All, 1 Cash,
// 2 Bank, 3 Split, 4 Account, 5+ the custom [customMethod]). A
// receipt line goes by its receipt's payments. An invoice line goes
// by the invoice's payment receipts in [allReceipts] (those with its
// invoiceUuid): it matches a method any payment used, and Split when
// the payments together used 2+ methods. An unpaid invoice has no
// payments, so its lines show only under All.
List<SoldServiceLine> filterSoldServiceLinesByPayment(
  List<SoldServiceLine> lines, {
  required int paymentMethod,
  String? customMethod,
  required Iterable<TempMainReceipt> allReceipts,
}) {
  if (paymentMethod == 0) return lines;
  bool matches(List<TempMainReceipt> payments) => paymentFilterMatches(
    paymentMethod: paymentMethod,
    customMethod: customMethod,
    shows: (method) => payments.any((r) => r.showsPaymentMethod(method)),
    isSplit: () => PaymentBreakdown([
      for (final r in payments) ...r.paymentBreakdown().entries,
    ]).isSplit,
  );
  final byInvoice = <String, List<TempMainReceipt>>{};
  for (final r in allReceipts) {
    final id = r.invoiceUuid;
    if (id != null) byInvoice.putIfAbsent(id, () => []).add(r);
  }
  return lines.where((sold) {
    if (sold.receipt != null) return matches([sold.receipt!]);
    return matches(byInvoice[sold.invoice!.uuid] ?? const []);
  }).toList();
}

// The statuses present on [lines], each once, in first-seen order.
List<String> soldServiceStatuses(List<SoldServiceLine> lines) {
  final keys = <String>[];
  for (final sold in lines) {
    final key = sold.status;
    if (key != null && !keys.contains(key)) keys.add(key);
  }
  return keys;
}

// The value of the services sold in [lines], unpaid invoices
// included, Cancelled and No Show left out. Shown only in the
// Services view: it is a breakdown of sales, never added to a sales
// total.
double soldServicesTotal(List<SoldServiceLine> lines) => lines
    .where((sold) => sold.countsAsSold)
    .fold(0.0, (sum, sold) => sum + sold.amount);

// How many of [lines] that total adds up.
int soldServicesCount(List<SoldServiceLine> lines) =>
    lines.where((sold) => sold.countsAsSold).length;

// The Sales page's date window, as ReceiptsProvider filters receipts:
// a range, a chosen day, or today (business day).
({DateTime start, DateTime end}) salesWindow({
  DateTime? dateSet,
  DateTime? rangeStartDate,
  DateTime? rangeEndDate,
}) {
  if (rangeStartDate != null) {
    return (
      start: fourAm(rangeStartDate),
      end: fourAmNextDay(
        rangeEndDate ?? resolveBusinessDate(DateTime.now()),
      ),
    );
  }
  final day = dateSet ?? resolveBusinessDate(DateTime.now());
  return (start: fourAm(day), end: fourAmNextDay(day));
}

bool inSalesWindow(
  DateTime createdAt,
  ({DateTime start, DateTime end}) window,
) {
  final created = createdAt.toLocal();
  return !created.isBefore(window.start) && created.isBefore(window.end);
}

// Invoices for the Services view, filtered as the Sales page filters
// receipts: the date window, then the current department when the
// shop manages departments, otherwise the user's own invoices unless
// they can view all transaction records.
List<TempInvoice> salesWindowInvoices(
  Iterable<TempInvoice> invoices,
  ({DateTime start, DateTime end}) window,
) => visibleSalesInvoices(
  invoices.where((invoice) => inSalesWindow(invoice.createdAt, window)),
);

// [invoices] the Sales page may show, any date: the current
// department when the shop manages departments, otherwise the
// user's own invoices unless they can view all transaction records.
List<TempInvoice> visibleSalesInvoices(Iterable<TempInvoice> invoices) {
  final manageDepartments =
      returnShopProvider().userShop()?.manageDepartments == true;
  final viewAll = authorization(
    authorized: Authorizations().viewAllTransactionRecords,
  );
  return invoices.where((invoice) {
    if (manageDepartments) {
      return returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuid: invoice.departmentUuidNew,
      );
    }
    return viewAll || invoice.staffId == currentUser().userId;
  }).toList();
}
