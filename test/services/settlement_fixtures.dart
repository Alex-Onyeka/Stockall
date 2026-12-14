import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Shared by the tests that settle the money on a cancelled service: two
// services at 10,000 booked together, on an invoice or a receipt.

const braidingUuid = 'svc-braiding';
const nailsUuid = 'svc-nails';

ServiceModel _bookable(String uuid, String name) => ServiceModel(
  uuid: uuid,
  shopId: 1,
  name: name,
  cost: 1000,
  price: 10000,
  pricingMethod: ServicePricingMethod.fixed.value,
  enableScheduling: true,
  createdAt: created,
  updatedAt: created,
);

ServiceModel braiding() => _bookable(braidingUuid, 'Braiding');
ServiceModel nails() => _bookable(nailsUuid, 'Nails');

// A real-looking id: the customer's event log shows its first part.
const salonCustomerUuid = 'c0570000-0000-0000-0000-000000000001';

final bookedFor = DateTime.now().add(const Duration(days: 1));

List<TempProductSaleRecord> salonLines(
  String prefix, {
  String? receiptUuid,
  String? invoiceUuid,
}) => sales.buildSaleRecords(
  cartItems: [
    for (final service in [braiding(), nails()])
      serviceCartLine(
        service: service,
        quantity: 1,
        uuid: '$prefix-${service.name.toLowerCase()}',
        scheduledStart: bookedFor,
      ),
  ],
  createdAt: DateTime.now(),
  shopId: 1,
  staffId: 'staff-a',
  staffName: 'Ada',
  customerUuid: salonCustomerUuid,
  customerName: longCustomerName,
  departmentName: null,
  departmentUuid: null,
  receiptUuid: receiptUuid,
  invoiceUuid: invoiceUuid,
);

// A paid-up-front receipt for both services (20,000, cash).
TempMainReceipt salonReceipt(
  String uuid, {
  String? customerUuid = salonCustomerUuid,
  String? orderUuid,
  String? bookingUuid,
  double vat = 0,
  double discount = 0,
}) {
  final total = (20000 - discount) * (1 + vat / 100);
  return TempMainReceipt(
    uuid: uuid,
    createdAt: DateTime.now(),
    shopId: 1,
    staffId: currentUser().userId!,
    staffName: 'Ada',
    customerName: customerUuid == null ? null : longCustomerName,
    customerUuid: customerUuid,
    paymentMethod: PaymentMethods.cash,
    cashAlt: total,
    bank: 0,
    customerAccount: 0,
    paymentEntries: [PaymentEntry(method: PaymentMethods.cash, amount: total)],
    balance: null,
    isInvoice: false,
    salesTypeIndex: orderUuid == null ? 1 : 3,
    orderUuid: orderUuid,
    bookingUuid: bookingUuid,
    originalCost: 20000,
    fixedDiscount: discount == 0 ? null : discount,
    vat: vat == 0 ? null : vat,
    departmentUuidNew: null,
    departmentName: null,
    cartName: null,
    subStaffName: null,
    comment: null,
    items: salonLines(uuid, receiptUuid: uuid),
  );
}

// An invoice for both services (20,000).
TempInvoice salonInvoice(
  String uuid, {
  String? customerUuid = salonCustomerUuid,
  double vat = 0,
  double discount = 0,
}) {
  final lines = salonLines(uuid, invoiceUuid: uuid);
  if (discount > 0) {
    // As the cart shares a fixed discount over its lines.
    for (final line in lines) {
      line
        ..fixedDiscount = discount / 2
        ..discountedAmount = discount / 2
        ..revenue = line.revenue - discount / 2;
    }
  }
  return TempInvoice(
    uuid: uuid,
    createdAt: DateTime.now(),
    shopId: 1,
    staffId: currentUser().userId!,
    staffName: 'Ada',
    customerName: customerUuid == null ? null : longCustomerName,
    customerUuid: customerUuid,
    paymentMethod: PaymentMethods.cash,
    bank: 0,
    cashAlt: (20000 - discount) * (1 + vat / 100),
    originalCost: 20000,
    fixedDiscount: discount == 0 ? null : discount,
    vat: vat == 0 ? null : vat,
    departmentUuidNew: null,
    departmentName: null,
    cartName: null,
    subStaffName: null,
    comment: null,
    items: lines,
  );
}

// A cash payment on [invoice].
TempMainReceipt paymentOn(TempInvoice invoice, double amount, {String? uuid}) =>
    TempMainReceipt(
      uuid: uuid ?? '${invoice.uuid}-pay',
      createdAt: DateTime.now(),
      shopId: 1,
      staffId: currentUser().userId!,
      staffName: 'Ada',
      customerName: invoice.customerName,
      customerUuid: invoice.customerUuid,
      paymentMethod: PaymentMethods.cash,
      cashAlt: amount,
      bank: 0,
      customerAccount: 0,
      paymentEntries: [
        PaymentEntry(method: PaymentMethods.cash, amount: amount),
      ],
      balance: null,
      isInvoice: true,
      invoiceUuid: invoice.uuid,
      salesTypeIndex: 2,
      departmentUuidNew: null,
      departmentName: null,
      cartName: null,
      subStaffName: null,
      comment: null,
      items: [
        for (final line in invoice.getItems())
          line.copy()
            ..uuid = '${uuid ?? 'pay'}-${line.uuid}'
            ..revenue = line.revenue * amount / invoice.bankAndCash,
      ],
    );

extension on TempInvoice {
  double get bankAndCash => bank + cashAlt;
}

Future<void> storeReceipt(TempMainReceipt receipt) async {
  await MainReceiptFunc().createReceipt(receipt);
  await ReceiptsProvider().loadReceiptsOffline(1);
}

Future<void> storeInvoice(TempInvoice invoice, {double paid = 0}) async {
  await InvoicesFunc().createInvoices(invoice);
  if (paid > 0) {
    await MainReceiptFunc().createReceipt(paymentOn(invoice, paid));
  }
  await InvoicesProvider().loadInvoicesOffline(1);
  await ReceiptsProvider().loadReceiptsOffline(1);
}

TempInvoice savedInvoice(String uuid) =>
    InvoicesFunc().getInvoices().singleWhere((i) => i.uuid == uuid);

TempMainReceipt savedReceipt(String uuid) =>
    MainReceiptFunc().getSingleReceipt(uuid: uuid)!;

TempProductSaleRecord lineOf(List<TempProductSaleRecord> lines, String name) =>
    lines.singleWhere((line) => line.productName == name);

// Every permission a settlement can need, less [without].
void grantSettling({List<String> without = const []}) {
  final auth = Authorizations();
  final all = [
    ...servicesPermissions(),
    auth.makeRefund,
    auth.creditCustomersAccount,
    auth.deleteSale,
    auth.manageOrders,
  ];
  currentUser().access
    ..removeWhere(all.contains)
    ..addAll(all.where((permission) => !without.contains(permission)));
}

void grantAlso(List<String> permissions) => currentUser().access.addAll(
  permissions.where((permission) => !currentUser().access.contains(permission)),
);
