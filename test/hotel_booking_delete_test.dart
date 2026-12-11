import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/created/created_booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/deleted/deleted_booking_records_func.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/invoices/unsync_funcs/deleted/deleted_invoices_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/deleted/deleted_receipts_func.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/local_database/orders_func/unsync_funcs/deleted/deleted_orders_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/customers_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/sales_provider.dart';

import 'hotel_screen_harness.dart';

// Delete Booking (BookingRecordsProvider.deleteBooking), saved for real:
// only a cancelled or checked-out booking; on its own, or with "Also
// delete payments and orders". Plain async tests, so Hive saves run on
// the real clock.

final provider = BookingRecordsProvider();

const saleUuid = 'de1e7e01-0000-0000-0000-000000000001';
const invoiceUuid = 'de1e7e02-0000-0000-0000-000000000002';
const invoicePaymentUuid = 'de1e7e03-0000-0000-0000-000000000003';
const orderUuid = 'de1e7e04-0000-0000-0000-000000000004';
const deliveryUuid = 'de1e7e05-0000-0000-0000-000000000005';

TempMainReceipt receipt(
  String uuid, {
  required int type,
  required double cash,
  String? bookingUuid,
  String? invoiceUuid,
  String? orderUuid,
}) => TempMainReceipt(
  uuid: uuid,
  barcode: '123456789012',
  createdAt: DateTime.now(),
  shopId: 1,
  staffId: 'staff-a',
  staffName: 'Ada',
  paymentMethod: PaymentMethods.cash,
  bank: 0,
  cashAlt: cash,
  customerAccount: 0,
  isInvoice: type == 2,
  salesTypeIndex: type,
  departmentName: null,
  departmentUuidNew: null,
  cartName: null,
  subStaffName: null,
  comment: null,
  customerName: bolaName,
  customerUuid: bolaUuid,
  bookingUuid: bookingUuid,
  invoiceUuid: invoiceUuid,
  orderUuid: orderUuid,
);

// A sale, an invoice with a payment and an order with a delivery made
// from [bookingUuid], stored as if already uploaded (so deleting each
// queues it for the server).
Future<void> seedOrders(String bookingUuid) async {
  await MainReceiptFunc().createReceipt(
    receipt(saleUuid, type: 1, cash: 4000, bookingUuid: bookingUuid),
  );
  await InvoicesFunc().createInvoices(
    TempInvoice(
      uuid: invoiceUuid,
      createdAt: DateTime.now(),
      shopId: 1,
      staffId: 'staff-a',
      staffName: 'Ada',
      paymentMethod: PaymentMethods.cash,
      bank: 0,
      cashAlt: 6000,
      customerName: bolaName,
      customerUuid: bolaUuid,
      departmentName: null,
      departmentUuidNew: null,
      cartName: null,
      subStaffName: null,
      comment: null,
      bookingUuid: bookingUuid,
    ),
  );
  await MainReceiptFunc().createReceipt(
    receipt(invoicePaymentUuid, type: 2, cash: 1000, invoiceUuid: invoiceUuid),
  );
  await OrdersFunc().createOrder(
    Orders(
      uuid: orderUuid,
      createdAt: DateTime.now(),
      shopId: 1,
      customerName: bolaName,
      customerId: bolaUuid,
      orderItems: [],
      updatedAt: null,
      barcode: null,
      vat: null,
      comment: null,
      originalCost: 8000,
      balance: 8000,
      total: 8000,
      cartName: null,
      fixedDiscount: null,
      generalDiscount: null,
      subStaffName: null,
      subStaffUuid: null,
      bookingUuid: bookingUuid,
    ),
  );
  await MainReceiptFunc().createReceipt(
    receipt(deliveryUuid, type: 3, cash: 2000, orderUuid: orderUuid),
  );
  await ReceiptsProvider().loadReceiptsOffline(1);
  await InvoicesProvider().loadInvoicesOffline(1);
  await OrdersProvider().loadOrdersOffline(1);
}

// Bola's account balance as saved. (The fixture's customer uuid isn't a
// real uuid, so the customer event log fails after each balance change
// is saved and the customers aren't reloaded; reload them here.)
Future<double> bolaBalance() async {
  await CustomersProvider().fetchCustomersOffline();
  return provider.accountBalanceFor(bolaUuid)!;
}

Set<String?> receiptUuids() =>
    ReceiptsProvider().receipts.map((r) => r.uuid).toSet();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpHotelHarness);
  tearDownAll(tearDownHotelHarness);

  test('a booking that holds the room can\'t be deleted', () async {
    final result = await provider.deleteBooking(
      hotel.booking(hotel.activeBookingUuid),
      withRecords: true,
    );
    expect(result.isOk, isFalse);
    expect(result.error, contains('Cancel or check out the booking first'));
    expect(provider.bookingByUuid(hotel.activeBookingUuid), isNotNull);
    expect(provider.ordersForBooking(hotel.activeBookingUuid), hasLength(3));
  });

  test('on its own: only the booking goes; its payments stay', () async {
    final uuid = hotel.checkedOutBookingUuid;
    final payments = provider.receiptsForBooking(uuid);
    expect(payments, isNotEmpty);
    final result = await provider.deleteBooking(hotel.booking(uuid));
    expect(result.isOk, isTrue, reason: result.error);
    expect(provider.bookingByUuid(uuid), isNull);
    expect(receiptUuids(), containsAll(payments.map((r) => r.uuid)));
    // Never uploaded: dropped from the upload queue, nothing to delete on
    // the server.
    expect(CreatedBookingRecordsFunc().contains(uuid), isFalse);
    expect(DeletedBookingRecordsFunc().contains(uuid), isFalse);
  });

  test('with payments and orders: everything made from it goes, its '
      'New Order cart too, and Account payments go back', () async {
    // Bola's booking: one payment, 3,000 from their account and 2,000
    // cash. Cancelled
    // without a refund, then given orders and a New Order cart.
    final uuid = hotel.accountPaidBookingUuid;
    final cancelled = await provider.cancelWithRefund(
      booking: hotel.booking(uuid),
    );
    expect(cancelled.isOk, isTrue, reason: cancelled.error);
    await seedOrders(uuid);
    final sales = SalesProvider();
    await sales.startBookingCart(
      bookingUuid: uuid,
      customerUuid: bolaUuid,
      customerName: bolaName,
    );
    sales.endBookingCart();
    expect(sales.bookingMainCartFor(uuid), isNotNull);
    // As if uploaded, so its delete is queued for the server.
    await CreatedBookingRecordsFunc().delete(uuid);

    final records = provider.deleteRecordsFor(uuid);
    expect(records.text, '1 payment or refund, 1 sale, 1 invoice and 1 order');
    final bookingReceipts = records.bookingReceipts.map((r) => r.uuid);
    final accountBefore = await bolaBalance();

    // Deleting them too needs to be online and the delete permission for
    // each kind: payments and the sale (Delete Sales), the invoice
    // (Delete Invoice), the order (Delete Orders).
    final granted = [
      Authorizations().deleteSale,
      Authorizations().deleteInvoice,
      Authorizations().deleteOrders,
    ];
    currentUser().access.addAll(granted);
    provider.deleteRecordsOnlineCheck = () async => true;
    addTearDown(() {
      granted.forEach(currentUser().access.remove);
      provider.deleteRecordsOnlineCheck = null;
    });

    final result = await provider.deleteBooking(
      hotel.booking(uuid),
      withRecords: true,
    );
    expect(result.isOk, isTrue, reason: result.error);

    expect(provider.bookingByUuid(uuid), isNull);
    expect(DeletedBookingRecordsFunc().contains(uuid), isTrue);
    // Its payments and refunds, the sale, the invoice's payment and the
    // order's delivery.
    final left = receiptUuids();
    for (final r in [
      ...bookingReceipts,
      saleUuid,
      invoicePaymentUuid,
      deliveryUuid,
    ]) {
      expect(left.contains(r), isFalse, reason: r);
    }
    expect(provider.receiptsForBooking(uuid), isEmpty);
    expect(provider.ordersForBooking(uuid), isEmpty);
    expect(
      InvoicesProvider().invoicesMain.where((i) => i.uuid == invoiceUuid),
      isEmpty,
    );
    expect(OrdersProvider().orders.where((o) => o.uuid == orderUuid), isEmpty);
    // The uploaded ones are queued for deleting on the server.
    expect(
      DeletedReceiptsFunc().getReceiptIds().map((d) => d.receiptUuid),
      containsAll([saleUuid, invoicePaymentUuid, deliveryUuid]),
    );
    expect(
      DeletedInvoicesFunc().getInvoiceIds().map((d) => d.invoiceUuid),
      contains(invoiceUuid),
    );
    expect(
      DeletedOrdersFunc().getOrderIds().map((d) => d.orderUuid),
      contains(orderUuid),
    );
    // The New Order cart is gone, from memory and storage.
    expect(sales.bookingMainCartFor(uuid), isNull);
    expect(
      CartFunc().getMainCart().where((m) => m.bookingUuid == uuid),
      isEmpty,
    );
    // The 3,000 paid from Bola's account went back to it.
    expect(await bolaBalance(), accountBefore + 3000);
  });
}
