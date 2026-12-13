import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_drafts/draft_items.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/providers/drafts_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/orders_action_provider.dart';
import 'package:stockall/providers/orders_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Appointments Phase 1: the appointment time and staff member of a
// service line (TempCartItem 29-33, TempProductSaleRecord 50-55,
// OrderItems 47-52, DraftItems 37-41) through Hive, JSON, the cart,
// checkout, edits and delivery; and edits of an order, invoice or
// draft keeping the fields they don't change.

final tenAm = DateTime(2026, 12, 14, 10);
final elevenAm = DateTime(2026, 12, 14, 11);
final noon = DateTime(2026, 12, 14, 12);

final amaka = ServiceStaffAssignment.subStaff(
  subStaffUuid: 'sub-amaka',
  staffName: 'Amaka',
);
final bisi = ServiceStaffAssignment.realUser(
  userId: 'user-bisi',
  staffName: 'Bisi',
);

// Reads an adapter's fields back from a map, so a record can be read
// as an older version of the app saved it.
class _Fields implements BinaryReader, BinaryWriter {
  final Map<int, Object?> fields = {};
  List<int>? _order;
  int _next = 0;
  int? _field;

  @override
  void writeByte(int byte) {
    if (_order == null) {
      _order = [];
    } else {
      _field = byte;
    }
  }

  @override
  void write<T>(T value, {bool writeTypeId = true}) =>
      fields[_field!] = value;

  void startReading() {
    _order = null;
    _next = 0;
  }

  @override
  int readByte() {
    if (_order == null) {
      _order = fields.keys.toList();
      return _order!.length;
    }
    return _order![_next];
  }

  @override
  dynamic read([int? typeId]) => fields[_order![_next++]];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

T readWithout<T>(TypeAdapter<T> adapter, T object, Set<int> missing) {
  final saved = _Fields();
  adapter.write(saved, object);
  saved.fields.removeWhere((field, _) => missing.contains(field));
  saved.startReading();
  return adapter.read(saved);
}

void expectDetails(ServiceLineDetails line, {String? reason}) {
  expect(line.scheduledStart, tenAm, reason: reason);
  expect(line.scheduledEnd, elevenAm, reason: reason);
  expect(line.assignedStaff?.staffType, ServiceStaffType.subStaff,
      reason: reason);
  expect(line.assignedStaffId, 'sub-amaka', reason: reason);
  expect(line.assignedStaffName, 'Amaka', reason: reason);
}

void expectNoDetails(ServiceLineDetails line) {
  expect(line.scheduledStart, isNull);
  expect(line.scheduledEnd, isNull);
  expect(line.assignedStaff, isNull);
  expect(line.assignedStaffType, isNull);
  expect(line.assignedStaffName, isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  Map<String, dynamic> viaString(Map<String, dynamic> json) =>
      jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

  TempCartItem booked({
    double hours = 1,
    String? uuid,
    DateTime? start,
    DateTime? end,
    ServiceStaffAssignment? staff,
  }) => serviceCartLine(
    service: consultation(),
    quantity: hours,
    uuid: uuid,
    scheduledStart: start ?? tenAm,
    scheduledEnd: end ?? (start == null ? elevenAm : null),
    assignedStaff: staff ?? amaka,
  );

  TempCartItem walkIn({double hours = 1, String? uuid}) =>
      serviceCartLine(service: consultation(), quantity: hours, uuid: uuid);

  TempProductSaleRecord saleLine(TempCartItem line) =>
      sales
          .buildSaleRecords(
            cartItems: [line],
            createdAt: DateTime(2026, 12, 13),
            shopId: 1,
            staffId: 'staff-a',
            staffName: 'Ada',
            customerUuid: null,
            customerName: null,
            departmentName: null,
            departmentUuid: null,
          )
          .single;

  DraftItems draftLine(TempCartItem line) =>
      DraftsProvider()
          .cartItemsToDraftItems(cartItems: [line], draftId: 'draft-1')
          .single;

  OrderItems orderLine() =>
      OrderItems.fromJson({
          'uuid': 'order-line-1',
          'order_id': 'order-1',
          'created_at': DateTime.utc(2026).toIso8601String(),
          'product_name': 'Consultation',
          'product_uuid': consultUuid,
          'staff_name': 'Ada',
          'staff_uuid': 'staff-a',
          'quantity': 1,
          'revenue': 5000,
          'custom_price_set': false,
          'is_product_managed': false,
          'set_total_price': false,
          'service_uuid': consultUuid,
        })
        ..serviceStatus = 'booked'
        ..setServiceDetailsFrom(booked());

  group('storage', () {
    test('Hive: all four lines keep the time, staff, status and order '
        'line', () async {
      final box = await Hive.openBox('appointment-lines-test');
      await box.putAll({
        'cart': booked(),
        'sale': saleLine(booked())..orderLineUuid = 'order-line-1',
        'order': orderLine(),
        'draft': draftLine(booked()),
      });
      await box.close();
      final back = await Hive.openBox('appointment-lines-test');
      for (final key in ['cart', 'sale', 'order', 'draft']) {
        expectDetails(back.get(key) as ServiceLineDetails, reason: key);
      }
      final sale = back.get('sale') as TempProductSaleRecord;
      expect(sale.orderLineUuid, 'order-line-1');
      expect(sale.serviceStatus, 'booked');
      expect((back.get('order') as OrderItems).serviceStatus, 'booked');
      await back.deleteFromDisk();
    });

    test('lines saved before these fields existed still open', () {
      final cart = readWithout(TempCartItemAdapter(), booked(), {
        for (var i = 29; i <= 33; i++) i,
      });
      final sale = readWithout(
        TempProductSaleRecordAdapter(),
        saleLine(booked())..orderLineUuid = 'x',
        {for (var i = 50; i <= 55; i++) i},
      );
      final order = readWithout(OrderItemsAdapter(), orderLine(), {
        for (var i = 47; i <= 52; i++) i,
      });
      final draft = readWithout(DraftItemsAdapter(), draftLine(booked()), {
        for (var i = 37; i <= 41; i++) i,
      });
      for (final ServiceLineDetails line in [cart, sale, order, draft]) {
        expectNoDetails(line);
        expect(line.serviceUuid, consultUuid);
      }
      expect(sale.orderLineUuid, isNull);
      expect(order.serviceStatus, isNull);
    });

    test('JSON: times go out in UTC and come back local; empty fields '
        'are left out', () {
      final lines = <Map<String, dynamic>, Function>{
        booked().toJson(): (j) => TempCartItem.fromJson(j),
        (saleLine(booked())..orderLineUuid = 'order-line-1').toJson():
            (j) => TempProductSaleRecord.fromJson(j),
        orderLine().toJson(): (j) => OrderItems.fromJson(j),
        draftLine(booked()).toJson(): (j) => DraftItems.fromJson(j),
      };
      lines.forEach((json, read) {
        expect(json['scheduled_start'], tenAm.toUtc().toIso8601String());
        expect(json['scheduled_start'], endsWith('Z'));
        final back = read(viaString(json)) as ServiceLineDetails;
        expect(back.scheduledStart!.isUtc, isFalse);
        expectDetails(back);
      });
      // Written by a device in another time zone.
      final abroad = TempCartItem.fromJson(
        viaString(booked().toJson())
          ..['scheduled_start'] = '2026-12-14T15:00:00+05:00',
      );
      expect(
        abroad.scheduledStart!.isAtSameMomentAs(
          DateTime.utc(2026, 12, 14, 10),
        ),
        isTrue,
      );

      final plain = [
        walkIn().toJson(),
        saleLine(walkIn()).toJson(),
        draftLine(walkIn()).toJson(),
        sodaLine(1).toJson(),
      ];
      for (final json in plain) {
        expect(
          json.keys.where(
            (key) =>
                key.startsWith('scheduled') || key.startsWith('assigned'),
          ),
          isEmpty,
        );
      }
      expect(saleLine(walkIn()).toJson(), isNot(contains('order_line_uuid')));
    });

    test('appointment_from and appointment_to: earliest and latest time; '
        'null once cleared; absent without a service', () {
      expect(appointmentDatesJson([sodaLine(1)]), isEmpty);
      expect(appointmentDatesJson([sodaLine(1), walkIn()]), {
        'appointment_from': null,
        'appointment_to': null,
      });
      expect(
        appointmentDatesJson([booked(start: noon), walkIn(), booked()]),
        {
          'appointment_from': tenAm.toUtc().toIso8601String(),
          'appointment_to': noon.toUtc().toIso8601String(),
        },
      );
    });
  });

  group('cart', () {
    test('another time or another person is another line; the same is the '
        'same line', () {
      expect(sales.isSameCartLine(booked(), booked()), isTrue);
      expect(sales.isSameCartLine(walkIn(), walkIn()), isTrue);
      expect(sales.isSameCartLine(booked(), walkIn()), isFalse);
      expect(sales.isSameCartLine(booked(), booked(start: noon)), isFalse);
      expect(sales.isSameCartLine(booked(), booked(staff: bisi)), isFalse);
      expect(sales.isSameCartLine(sodaLine(1), sodaLine(2)), isTrue);
    });

    test('copies keep them; editing a line can clear them', () async {
      final line = booked(uuid: 'edit-me');
      expectDetails(line.copyWith(quantity: 2));
      expectDetails(
        line.previewWith(
          quantity: 2,
          unitUuid: line.unitUuid,
          priceUuid: line.priceUuid,
          units: line.item.getUnitsList(),
          prices: line.item.getPricesList(),
          width: null,
          height: null,
          customPrice: null,
          setTotalPrice: false,
          wastageAmount: null,
          isPercentageWastage: null,
          wastageUnitUuid: null,
        ),
      );
      expectDetails(saleLine(line).copy());
      expectDetails(orderLine().copyWith());

      await storeCart(cart('clear-cart', items: [line]));
      await sales.replaceCartItem(
        existingLine: sales.currentCart().cartItems.single,
        newItem: walkIn(uuid: 'edit-me'),
        isCustomEdit: false,
      );
      expectNoDetails(sales.currentCart().cartItems.single);
      await sales.updateCurrentCartItem(booked(uuid: 'edit-me'));
      expectDetails(sales.currentCart().cartItems.single);
    });

    test('status: Booked with a time, the starting status without; a new '
        'time books it again', () {
      String? status({
        required DateTime? start,
        TempProductSaleRecord? previous,
      }) => serviceLineStatus(
        serviceUuid: consultUuid,
        lineUuid: 'line-1',
        scheduledStart: start,
        previousLines: [if (previous != null) previous],
      );
      expect(status(start: tenAm), 'booked');
      expect(status(start: null), 'pending');
      final saved = saleLine(booked(uuid: 'line-1'))
        ..serviceStatus = 'in_progress';
      expect(status(start: tenAm, previous: saved), 'in_progress');
      expect(status(start: noon, previous: saved), 'booked');
      expect(status(start: null, previous: saved), 'in_progress');
      saved.serviceStatus = 'booked';
      expect(status(start: null, previous: saved), 'pending');
    });
  });

  Future<BuildContext> host(WidgetTester tester) async {
    late BuildContext context;
    await pumpSales(
      tester,
      Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    );
    return context;
  }

  // On the real clock, without drawing a frame after: a delivery opens
  // the receipt page, which must not be drawn here.
  Future<T?> quiet<T>(WidgetTester tester, Future<T> Function() body) async {
    final result = await tester.runAsync(body);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    return result;
  }

  Future<CheckoutResponse?> checkout(
    WidgetTester tester,
    BuildContext context,
    TempCart c, {
    List<PaymentEntry> payments = const [],
    double? partPayment,
  }) => quiet<CheckoutResponse?>(tester, () async {
    await storeSoda();
    await storeCart(c);
    return sales.checkoutMain(
      context: context,
      salesCartItem: sales.currentCart(),
      shopId: 1,
      payments: payments,
      partPayment: partPayment,
    );
  });

  // The cart an edit of a saved document opens, as onEditOrder and
  // onEditInvoice build it.
  TempCart editCart({
    required String id,
    required int type,
    required List<TempCartItem> lines,
    required DateTime createdDate,
    String? orderUuid,
    String? invoiceUuid,
    String? receiptUuid,
  }) =>
      cart(
          'edit-$id',
          type: type,
          items: lines,
          customerUuid: adaUuid,
          customerName: longCustomerName,
        )
        ..orderUuidEdit = orderUuid
        ..invoiceUuidEdit = invoiceUuid
        ..receiptUuidEdit = receiptUuid
        ..isReceiptEdit = true
        ..createdDate = createdDate
        ..tempCartItems = lines.map((l) => l.copyWith()).toList();

  testWidgets('a receipt, an invoice with a deposit and a draft keep the '
      'time and staff', (tester) async {
    final context = await host(tester);
    final sold = await checkout(
      tester,
      context,
      cart('appt1111-0000', items: [booked(), walkIn(), sodaLine(1)]),
      payments: cash(10500),
    );
    final lines = sold!.receipt!.getItems();
    expectDetails(lines.singleWhere((l) => l.isAppointment));
    expect(lines.singleWhere((l) => l.isAppointment).serviceStatus, 'booked');
    final plain = lines.singleWhere(
      (l) => l.isServiceLine && !l.isAppointment,
    );
    expectNoDetails(plain);
    expect(plain.serviceStatus, 'pending');
    expect(
      sold.receipt!.toJson()['appointment_from'],
      tenAm.toUtc().toIso8601String(),
    );

    final billed = await checkout(
      tester,
      context,
      cart(
        'appt2222-0000',
        type: 2,
        items: [booked()],
        customerUuid: adaUuid,
        customerName: longCustomerName,
      ),
      payments: cash(2000),
      partPayment: 2000,
    );
    final invoice = billed!.invoice!;
    expectDetails(invoice.getItems().single);
    expect(invoice.getItems().single.serviceStatus, 'booked');
    expect(
      invoice.toJson()['appointment_to'],
      tenAm.toUtc().toIso8601String(),
    );
    final deposit = MainReceiptFunc().getReceipts().firstWhere(
      (r) => r.invoiceUuid == invoice.uuid,
    );
    expectDetails(deposit.getItems().single);
    expect(deposit.getItems().single.serviceStatus, isNull);
    // Back into a cart, for an edit.
    expectDetails(
      InvoicesProvider()
          .convertInvoiceToCartItems(
            invoice: invoice,
            saleRecords: invoice.getItems(),
            context: context,
          )
          .single,
    );
    expectDetails(
      sales
          .convertReceiptToCartItems(
            receipt: sold.receipt!,
            saleRecords: lines,
            context: context,
          )
          .singleWhere((l) => l.isAppointment),
    );

    await quiet(tester, () async {
      await storeCart(cart('appt3333-0000', type: 4, items: [booked()]));
      expect(await sales.saveDraft(), isTrue);
    });
    final draft = DraftsProvider().drafts.firstWhere(
      (d) => d.draftItems.any((i) => i.isAppointment),
    );
    expectDetails(draft.draftItems.single);
    expectDetails(
      DraftsProvider().convertDraftToCartItems(draft: draft).single,
    );
  });

  Orders storedOrder(String uuid) =>
      OrdersProvider().orders.singleWhere((o) => o.uuid == uuid);

  testWidgets('delivery keeps the status, time and staff; deleting the '
      'receipt restores the right one of two lines of one service', (
    tester,
  ) async {
    final context = await host(tester);
    final placed = await checkout(
      tester,
      context,
      cart(
        'appt4444-0000',
        type: 3,
        items: [
          booked(uuid: 'ten'),
          booked(uuid: 'twelve', start: noon, staff: bisi),
          walkIn(uuid: 'walk-in'),
        ],
      ),
    );
    final uuid = placed!.order!.uuid!;
    var order = storedOrder(uuid);
    OrderItems line(String id) =>
        order.orderItems.singleWhere((l) => l.uuid == id);
    expectDetails(line('ten'));
    expect(line('ten').serviceStatus, 'booked');
    expect(line('walk-in').serviceStatus, isNull);
    expect(
      order.toJson()['appointment_to'],
      noon.toUtc().toIso8601String(),
    );

    // In Progress, then delivered.
    line('ten').serviceStatus = 'in_progress';
    final actions = OrdersActionProvider()..clearAll();
    actions.addAllItemsToList(items: order.orderItems);
    await quiet(
      tester,
      () => OrdersProvider().makeOrderItemDelivery(
        order: order,
        context: context,
        cashAmount: 15000,
        bankAmount: 0,
        customerAmount: 0,
      ),
    );
    final receipt = MainReceiptFunc().getReceipts().singleWhere(
      (r) => r.orderUuid == uuid,
    );
    TempProductSaleRecord delivered(String id) =>
        receipt.getItems().singleWhere((l) => l.orderLineUuid == id);
    expectDetails(delivered('ten'));
    expect(delivered('ten').serviceStatus, 'in_progress');
    expect(delivered('twelve').scheduledStart, noon);
    expect(delivered('twelve').assignedStaffId, 'user-bisi');
    expect(delivered('twelve').serviceStatus, 'booked');
    expect(delivered('walk-in').serviceStatus, 'pending');
    order = storedOrder(uuid);
    expect(order.orderItems.map((l) => l.remainingQuantity), [0, 0, 0]);

    // Only the noon line comes back, then the rest.
    Future<void> undo(List<TempProductSaleRecord> records) => quiet(
      tester,
      () => OrdersProvider().deleteDeliveryReceipt(
        receipt: receipt,
        records: records,
        orderUuid: uuid,
      ),
    );
    await undo([delivered('twelve')]);
    order = storedOrder(uuid);
    expect(line('twelve').remainingQuantity, 1);
    expect(line('ten').remainingQuantity, 0);
    expect(line('walk-in').remainingQuantity, 0);
  });

  testWidgets('a delivery receipt from before order lines were saved '
      'still restores by service', (tester) async {
    final context = await host(tester);
    final placed = await checkout(
      tester,
      context,
      cart('appt5555-0000', type: 3, items: [walkIn(uuid: 'only')]),
    );
    final uuid = placed!.order!.uuid!;
    final order = storedOrder(uuid);
    OrdersActionProvider()
      ..clearAll()
      ..addAllItemsToList(items: order.orderItems);
    await quiet(
      tester,
      () => OrdersProvider().makeOrderItemDelivery(
        order: order,
        context: context,
        cashAmount: 5000,
        bankAmount: 0,
        customerAmount: 0,
      ),
    );
    expect(storedOrder(uuid).orderItems.single.remainingQuantity, 0);
    final receipt = MainReceiptFunc().getReceipts().singleWhere(
      (r) => r.orderUuid == uuid,
    );
    final old = receipt.getItems().single..orderLineUuid = null;
    await quiet(
      tester,
      () => OrdersProvider().deleteDeliveryReceipt(
        receipt: receipt,
        records: [old],
        orderUuid: uuid,
      ),
    );
    expect(storedOrder(uuid).orderItems.single.remainingQuantity, 1);
  });

  // What an edit must leave as it was. Departments are off in the test
  // shop, which is when an edit used to clear the department.
  testWidgets('editing an order keeps its barcode, session, department and '
      'every other field it doesn\'t change', (tester) async {
    final context = await host(tester);
    final placed = await checkout(
      tester,
      context,
      cart(
        'appt6666-0000',
        type: 3,
        items: [booked(uuid: 'ten')],
        customerUuid: adaUuid,
        customerName: longCustomerName,
      ),
    );
    final uuid = placed!.order!.uuid!;
    final saved =
        storedOrder(uuid)
          ..sessionUuid = 'session-1'
          ..departmentUuid = 'dept-a'
          ..departmentName = 'Salon'
          ..cartName = 'Ada at ten'
          ..bookingUuid = 'booking-x'
          ..checkoutStaffUuid = 'staff-z'
          ..checkoutStaffName = 'Zara';
    saved.orderItems.single.serviceStatus = 'in_progress';
    final barcode = saved.barcode;
    expect(barcode, isNotEmpty);
    final createdAt = saved.createdAt;
    await quiet(tester, () => OrdersFunc().createOrder(saved));

    final lines = OrdersProvider().convertOrderToCartItems(
      order: saved,
      saleRecords: saved.orderItems,
      context: context,
    );
    expectDetails(lines.single);
    final res = await checkout(
      tester,
      context,
      editCart(
        id: uuid,
        type: 3,
        lines: [...lines, sodaLine(2)],
        createdDate: createdAt,
        orderUuid: uuid,
      ),
    );
    expect(res?.order?.uuid, uuid);
    final after = storedOrder(uuid);
    expect(after.orderItems, hasLength(2));
    expect(after.total, 6000);
    expect(after.barcode, barcode);
    expect(after.sessionUuid, 'session-1');
    expect(after.departmentUuid, 'dept-a');
    expect(after.departmentName, 'Salon');
    expect(after.cartName, 'Ada at ten');
    expect(after.bookingUuid, 'booking-x');
    expect(after.checkoutStaffUuid, 'staff-z');
    expect(after.checkoutStaffName, 'Zara');
    expect(after.createdAt, createdAt);
    final service = after.orderItems.singleWhere((l) => l.isServiceLine);
    expectDetails(service);
    expect(service.serviceStatus, 'in_progress');
    expect(service.departmentUuid, 'dept-a');
  });

  testWidgets('editing an invoice keeps the same fields', (tester) async {
    final context = await host(tester);
    final placed = await checkout(
      tester,
      context,
      cart(
        'appt7777-0000',
        type: 2,
        items: [booked(uuid: 'ten')],
        customerUuid: adaUuid,
        customerName: longCustomerName,
      ),
    );
    final uuid = placed!.invoice!.uuid!;
    TempInvoice stored() =>
        InvoicesFunc().getInvoices().singleWhere((i) => i.uuid == uuid);
    final saved =
        stored()
          ..sessionUuid = 'session-1'
          ..departmentUuidNew = 'dept-a'
          ..departmentUuid = 7
          ..departmentName = 'Salon'
          ..cartName = 'Ada at ten'
          ..bookingUuid = 'booking-x'
          ..checkoutStaffUuid = 'staff-z'
          ..checkoutStaffName = 'Zara';
    final barcode = saved.barcode;
    final createdAt = saved.createdAt;
    expect(barcode, isNotEmpty);
    await quiet(tester, () async {
      await InvoicesFunc().updateInvoice(saved);
      await InvoicesProvider().loadInvoicesOffline(1);
    });

    final lines = InvoicesProvider().convertInvoiceToCartItems(
      invoice: saved,
      saleRecords: saved.getItems(),
      context: context,
    );
    final res = await checkout(
      tester,
      context,
      editCart(
        id: uuid,
        type: 2,
        lines: [...lines, sodaLine(2)],
        createdDate: saved.createdAt,
        invoiceUuid: uuid,
      ),
    );
    expect(res?.invoice?.uuid, uuid);
    final after = stored();
    expect(after.getItems(), hasLength(2));
    expect(after.barcode, barcode);
    expect(after.sessionUuid, 'session-1');
    expect(after.departmentUuidNew, 'dept-a');
    expect(after.departmentUuid, 7);
    expect(after.departmentName, 'Salon');
    expect(after.cartName, 'Ada at ten');
    expect(after.bookingUuid, 'booking-x');
    expect(after.checkoutStaffUuid, 'staff-z');
    expect(after.checkoutStaffName, 'Zara');
    expect(after.createdAt, createdAt);
    expectDetails(after.getItems().singleWhere((l) => l.isServiceLine));
  });

  testWidgets('editing a receipt keeps its checkout staff, room and every '
      'other field it doesn\'t change', (tester) async {
    final context = await host(tester);
    final placed = await checkout(
      tester,
      context,
      cart(
        'appt7788-0000',
        items: [booked(uuid: 'ten')],
        customerUuid: adaUuid,
        customerName: longCustomerName,
      ),
      payments: [PaymentEntry(method: PaymentMethods.bank, amount: 5000)],
    );
    final uuid = placed!.receipt!.uuid!;
    TempMainReceipt stored() =>
        MainReceiptFunc().getReceipts().singleWhere((r) => r.uuid == uuid);
    final saved =
        stored()
          ..customerId = 5
          ..balance = 12
          ..sessionUuid = 'session-1'
          ..departmentUuidNew = 'dept-a'
          ..departmentUuid = 7
          ..departmentName = 'Salon'
          ..cartName = 'Ada at ten'
          ..bookingUuid = 'booking-x'
          ..roomUuid = 'room-1'
          ..roomName = 'Room 1'
          ..bookingStart = tenAm
          ..bookingEnd = noon
          ..paymentMethod = 'GTB'
          ..selectedBank = PaymentMethod(uuid: 'bank-1', bankName: 'GTB')
          ..checkoutStaffUuid = 'staff-z'
          ..checkoutStaffName = 'Zara';
    final barcode = saved.barcode;
    final createdAt = saved.createdAt;
    await quiet(tester, () async {
      await MainReceiptFunc().createReceipt(saved);
      await ReceiptsProvider().loadReceiptsOffline(1);
    });

    Future<void> edit(double paid, List<TempCartItem> extra) async {
      final before = stored();
      final lines = sales.convertReceiptToCartItems(
        receipt: before,
        saleRecords: before.getItems().map((l) => l.copy()).toList(),
        context: context,
      );
      final res = await checkout(
        tester,
        context,
        editCart(
          id: '$uuid-$paid',
          type: 1,
          lines: [...lines, ...extra],
          createdDate: createdAt,
          receiptUuid: uuid,
        ),
        payments: [PaymentEntry(method: PaymentMethods.bank, amount: paid)],
      );
      expect(res?.receipt?.uuid, uuid);
    }

    void expectKept(TempMainReceipt after) {
      expect(after.barcode, barcode);
      expect(after.createdAt, createdAt);
      expect(after.customerId, 5);
      expect(after.balance, 12);
      expect(after.sessionUuid, 'session-1');
      expect(after.departmentUuidNew, 'dept-a');
      expect(after.departmentUuid, 7);
      expect(after.departmentName, 'Salon');
      expect(after.cartName, 'Ada at ten');
      expect(after.bookingUuid, 'booking-x');
      expect(after.roomUuid, 'room-1');
      expect(after.roomName, 'Room 1');
      expect(after.bookingStart, tenAm);
      expect(after.bookingEnd, noon);
      expect(after.checkoutStaffUuid, 'staff-z');
      expect(after.checkoutStaffName, 'Zara');
      expectDetails(after.getItems().singleWhere((l) => l.isServiceLine));
    }

    // The same payment: the bank stays too.
    await edit(5000, const []);
    expectKept(stored());
    expect(stored().paymentMethod, 'GTB');
    expect(stored().selectedBank?.bankName, 'GTB');

    // Another amount, with an item added.
    await edit(6000, [sodaLine(2)]);
    expectKept(stored());
    expect(stored().getItems(), hasLength(2));
    expect(stored().bank, 6000);
  });

  testWidgets('a voided line is not saved into an order: not in its total, '
      'remaining quantity, delivery or stock', (tester) async {
    final context = await host(tester);
    final voided =
        sodaLine(3)
          ..uuid = 'voided-soda'
          ..isVoid = true;
    final placed = await checkout(
      tester,
      context,
      cart(
        'appt7799-0000',
        type: 3,
        items: [booked(uuid: 'ten'), sodaLine(2)..uuid = 'soda', voided],
      ),
    );
    final uuid = placed!.order!.uuid!;
    final order = storedOrder(uuid);
    expect(order.orderItems.map((l) => l.uuid), ['ten', 'soda']);
    expect(order.total, 6000);
    expect(
      order.orderItems.fold<double>(0, (s, l) => s + l.remainingQuantity!),
      3,
    );

    // An edit that removes the soda leaves no line behind.
    final lines = OrdersProvider().convertOrderToCartItems(
      order: order,
      saleRecords: order.orderItems,
      context: context,
    );
    for (final line in lines.where((l) => !l.isServiceLine)) {
      line.isVoid = true;
    }
    await checkout(
      tester,
      context,
      editCart(
        id: uuid,
        type: 3,
        lines: lines,
        createdDate: order.createdAt,
        orderUuid: uuid,
      ),
    );
    final edited = storedOrder(uuid);
    expect(edited.orderItems.map((l) => l.uuid), ['ten']);
    expect(edited.total, 5000);

    final stock = sodaStock();
    OrdersActionProvider()
      ..clearAll()
      ..addAllItemsToList(items: edited.orderItems);
    await quiet(
      tester,
      () => OrdersProvider().makeOrderItemDelivery(
        order: edited,
        context: context,
        cashAmount: 5000,
        bankAmount: 0,
        customerAmount: 0,
      ),
    );
    final receipt = MainReceiptFunc().getReceipts().singleWhere(
      (r) => r.orderUuid == uuid,
    );
    expect(receipt.getItems().single.serviceUuid, consultUuid);
    expect(sodaStock(), stock);
  });

  testWidgets('saving a draft again keeps its session and department', (
    tester,
  ) async {
    await host(tester);
    await quiet(tester, () async {
      await storeCart(cart('appt8888-0000', type: 4, items: [booked()]));
      await sales.saveDraft();
    });
    final draft =
        DraftsProvider().drafts.first
          ..sessionUuid = 'session-1'
          ..departmentUuid = 'dept-a'
          ..departmentName = 'Salon'
          ..cartName = 'Ada at ten';
    await quiet(tester, () async {
      await DraftsProvider().updateDraft(draft: draft);
      await storeCart(
        cart(
          'appt8889-0000',
          type: 4,
          items: [
            ...DraftsProvider().convertDraftToCartItems(draft: draft),
            sodaLine(1),
          ],
        )..draftUuid = draft.uuid,
      );
      expect(await sales.saveDraft(), isTrue);
      await DraftsProvider().loadDraftsOffline(1);
    });
    // `drafts` shows the current department's; none is selected here.
    final after = DraftsProvider().drafts.singleWhere(
      (d) => d.uuid == draft.uuid,
    );
    expect(after.draftItems, hasLength(2));
    expect(after.sessionUuid, 'session-1');
    expect(after.departmentUuid, 'dept-a');
    expect(after.departmentName, 'Salon');
    expect(after.cartName, 'Ada at ten');
    expect(after.createdAt, draft.createdAt);
  });

  test('paying on the invoice page keeps every field of the invoice', () {
    final at = DateTime.utc(2026, 12, 1);
    final invoice = TempInvoice(
      id: 1,
      barcode: '12345',
      createdAt: at,
      shopId: 1,
      staffId: 'staff-a',
      staffName: 'Ada',
      customerName: 'Customer',
      paymentMethod: 'GTB',
      bank: 2,
      cashAlt: 3,
      departmentName: 'Salon',
      departmentUuid: 4,
      uuid: 'inv-1',
      customerUuid: adaUuid,
      generalDiscount: 5,
      fixedDiscount: 6,
      vat: 7,
      originalCost: 8,
      updatedAt: at,
      subStaffUuid: 'sub-1',
      departmentUuidNew: 'dept-a',
      cartName: 'Cart',
      subStaffName: 'Sub',
      comment: 'Note',
      items: [saleLine(booked())],
      tempItems: [saleLine(booked())],
      paymentEntries: [PaymentEntry(method: 'Cash', amount: 3)],
      selectedBank: PaymentMethod(uuid: 'bank-1', bankName: 'GTB'),
      bookingUuid: 'booking-1',
      sessionUuid: 'session-1',
      checkoutStaffUuid: 'staff-z',
      checkoutStaffName: 'Zara',
      serviceCharge: 9,
    );
    final before = _Fields();
    final after = _Fields();
    TempInvoiceAdapter().write(before, invoice);
    TempInvoiceAdapter().write(after, invoiceForPayment(invoice));
    expect(
      before.fields.entries.where((e) => e.value == null).map((e) => e.key),
      isEmpty,
      reason: 'set these fields in the test',
    );
    final method =
        before.fields.entries.singleWhere((e) => e.value == 'GTB').key;
    expect(
      before.fields.keys.where(
        (field) =>
            field != method && before.fields[field] != after.fields[field],
      ),
      isEmpty,
      reason: 'the payment lost or changed these fields',
    );
  });
}
