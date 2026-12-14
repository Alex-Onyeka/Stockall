import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_drafts/draft_items.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/providers/drafts_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// What a generated adapter saves for an object: field number -> value.
// Reading the fields from the adapter means a field added to a model
// later is checked too.
class _SavedFields implements BinaryWriter {
  final Map<int, Object?> fields = {};
  int? _count;
  int? _field;

  static Map<int, Object?> of<T>(TypeAdapter<T> adapter, T object) {
    final writer = _SavedFields();
    adapter.write(writer, object);
    expect(writer.fields, hasLength(writer._count!));
    return writer.fields;
  }

  // The field count first, then each field's number.
  @override
  void writeByte(int byte) {
    if (_count == null) {
      _count = byte;
    } else {
      _field = byte;
    }
  }

  @override
  void write<T>(T value, {bool writeTypeId = true}) {
    fields[_field!] = value;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      super.noSuchMethod(invocation);
}

// [copied] saves exactly what [original] does. Every field of
// [original] must be set, or a dropped one would go unnoticed.
void expectSameFields(
  Map<int, Object?> original,
  Map<int, Object?> copied,
) {
  expect(
    original.entries.where((e) => e.value == null).map((e) => e.key),
    isEmpty,
    reason: 'set these fields in the test',
  );
  expect(
    original.keys.where((field) => copied[field] != original[field]),
    isEmpty,
    reason: 'the copy lost or changed these fields',
  );
}

// Phase 3: serviceUuid on TempCartItem (27), TempProductSaleRecord
// (47), OrderItems (46) and DraftItems (36), and serviceStatus on
// TempProductSaleRecord (48), through JSON (the documents' items
// column), copy/copyWith and Hive. Item lines keep both null.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  // Through a JSON string, as the items column stores it.
  Map<String, dynamic> viaString(Map<String, dynamic> json) =>
      jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

  TempCartItem serviceLine() => serviceCartLine(
    service: consultation(),
    quantity: 2.5,
    uuid: 'line-svc',
  );

  List<TempProductSaleRecord> records({
    Iterable<TempProductSaleRecord> previous = const [],
  }) => sales.buildSaleRecords(
    cartItems: [
      sodaLine(2, uuid: 'line-soda'),
      serviceLine(),
      serviceCartLine(service: carWash(), quantity: 1, uuid: 'line-wash'),
    ],
    createdAt: DateTime.utc(2026, 3, 1),
    shopId: 1,
    staffId: 'staff-a',
    staffName: 'Ada',
    customerUuid: null,
    customerName: null,
    departmentName: null,
    departmentUuid: null,
    receiptUuid: 'rcpt-1',
    previousLines: previous,
  );

  OrderItems orderItem({String? serviceUuid}) => OrderItems.fromJson({
    'uuid': 'order-line-1',
    'order_id': 'order-1',
    'created_at': DateTime.utc(2026).toIso8601String(),
    'product_name': 'Consultation',
    'product_uuid': consultUuid,
    'staff_name': 'Ada',
    'staff_uuid': 'staff-a',
    'cost_price': 2000,
    'quantity': 2.5,
    'revenue': 12500,
    'custom_price_set': false,
    'is_product_managed': false,
    'set_total_price': false,
    'service_uuid': serviceUuid,
  });

  List<DraftItems> draftItems() => DraftsProvider().cartItemsToDraftItems(
    cartItems: [sodaLine(1, uuid: 'line-soda'), serviceLine()],
    draftId: 'draft-1',
  );

  group('JSON', () {
    test('TempCartItem', () {
      final back = TempCartItem.fromJson(viaString(serviceLine().toJson()));
      expect(back.serviceUuid, consultUuid);
      expect(back.isServiceLine, isTrue);
      expect(back.quantity, 2.5);
      final item = TempCartItem.fromJson(viaString(sodaLine(1).toJson()));
      expect(item.serviceUuid, isNull);
      expect(item.isServiceLine, isFalse);
    });

    test('TempProductSaleRecord keeps serviceUuid and serviceStatus', () {
      final built = records();
      final back =
          built
              .map((r) => TempProductSaleRecord.fromJson(viaString(r.toJson())))
              .toList();
      expect(back.map((r) => r.serviceUuid), [null, consultUuid, washUuid]);
      expect(back.map((r) => r.serviceStatus), [null, 'pending', null]);
      expect(back[1].toJson()['service_uuid'], consultUuid);
      expect(back[1].toJson()['service_status'], 'pending');
    });

    test('OrderItems', () {
      final back = OrderItems.fromJson(
        viaString(orderItem(serviceUuid: consultUuid).toJson()),
      );
      expect(back.serviceUuid, consultUuid);
      expect(back.isServiceLine, isTrue);
      expect(OrderItems.fromJson(viaString(orderItem().toJson())).serviceUuid,
          isNull);
    });

    test('DraftItems', () {
      final back =
          draftItems()
              .map((d) => DraftItems.fromJson(viaString(d.toJson())))
              .toList();
      expect(back.map((d) => d.serviceUuid), [null, consultUuid]);
      expect(back[1].isServiceLine, isTrue);
    });
  });

  group('copies', () {
    test('TempCartItem.copyWith and previewWith keep serviceUuid', () {
      final line = serviceLine();
      expect(line.copyWith().serviceUuid, consultUuid);
      expect(line.copyWith(quantity: 3).serviceUuid, consultUuid);
      final preview = line.previewWith(
        quantity: 3,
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
      );
      expect(preview.serviceUuid, consultUuid);
      expect(preview.totalCost(), 15000);
    });

    test('TempProductSaleRecord.copy keeps both, and sets them', () {
      final record = records()[1];
      final copied = record.copy();
      expect(copied.serviceUuid, consultUuid);
      expect(copied.serviceStatus, 'pending');
      expect(record.copy(serviceStatus: 'completed').serviceStatus,
          'completed');
    });

    test('TempProductSaleRecord.copy keeps every saved field, the void '
        'reason included', () {
      final at = DateTime.utc(2026, 3, 1);
      final record = TempProductSaleRecord(
        productRecordId: 1,
        createdAt: at,
        productId: 2,
        productName: 'Consultation',
        shopId: 3,
        staffId: 'staff-a',
        customerId: 4,
        customerName: 'Ada Customer',
        staffName: 'Ada',
        recepitId: 5,
        discount: 6,
        quantity: 7,
        revenue: 8,
        discountedAmount: 9,
        originalCost: 10,
        costPrice: 11,
        customPriceSet: true,
        departmentName: 'Dept',
        departmentUuid: 'dept-a',
        addToStock: true,
        uuid: 'line-1',
        productUuid: consultUuid,
        customerUuid: adaUuid,
        receiptUuid: 'rcpt-1',
        isProductManaged: true,
        setTotalPrice: true,
        invoiceUuid: 'inv-1',
        fixedDiscount: 12,
        unit: 'Hour',
        useWholeSalePrice: true,
        useGroupQuantity: true,
        qttyPerGroup: 13,
        isVoid: true,
        unitsList: [sodaUnit],
        unitUuid: 'unit-1',
        pricesList: [sodaPrice],
        priceUuid: 'price-1',
        widthDimension: 14,
        heightDimension: 15,
        quantityType: 2,
        manageSalesWastage: true,
        isPercentageWastage: true,
        wastageAmount: 16,
        wastageUnitUuid: 'unit-2',
        dimensionUnit: 'm',
        dimensionUnitConversion: 17,
        voidReason: 'Wrong service',
        serviceUuid: consultUuid,
        serviceStatus: 'pending',
        scheduledStart: at,
        scheduledEnd: at.add(const Duration(hours: 1)),
        assignedStaffType: 'sub_staff',
        assignedStaffId: 'sub-1',
        assignedStaffName: 'Bisi',
        orderLineUuid: 'order-line-1',
        serviceSettlement: const {'attempt': 1, 'choice': 'kept'},
      );
      final adapter = TempProductSaleRecordAdapter();
      final copied = record.copy();
      expectSameFields(
        _SavedFields.of(adapter, record),
        _SavedFields.of(adapter, copied),
      );
      expect(copied.voidReason, 'Wrong service');
      expect(record.copy(voidReason: 'Duplicate').voidReason, 'Duplicate');
    });

    test('TempMainReceipt.copyWith keeps every saved field, the checkout '
        'staff included', () {
      final at = DateTime.utc(2026, 3, 1);
      final receipt = TempMainReceipt(
        id: 1,
        barcode: '12345',
        createdAt: at,
        shopId: 2,
        staffId: 'staff-a',
        staffName: 'Ada',
        customerId: 3,
        customerName: 'Ada Customer',
        paymentMethod: 'Cash',
        bank: 4,
        cashAlt: 5,
        departmentName: 'Dept',
        departmentUuid: 6,
        isInvoice: true,
        uuid: 'rcpt-1',
        customerUuid: adaUuid,
        generalDiscount: 7,
        fixedDiscount: 8,
        vat: 9,
        originalCost: 10,
        invoiceUuid: 'inv-1',
        balance: 11,
        subStaffUuid: 'sub-1',
        departmentUuidNew: 'dept-a',
        cartName: 'Cart 1',
        subStaffName: 'Bisi',
        comment: 'Note',
        customerAccount: 12,
        orderUuid: 'order-1',
        salesTypeIndex: 1,
        items: records(),
        tempItems: records(),
        paymentEntries: [PaymentEntry(method: 'Cash', amount: 5)],
        selectedBank: PaymentMethod(uuid: 'bank-1', bankName: 'GTB'),
        bookingUuid: 'booking-1',
        roomUuid: 'room-1',
        roomName: 'Room 1',
        bookingStart: at,
        bookingEnd: at.add(const Duration(days: 1)),
        sessionUuid: 'session-1',
        serviceCharge: 13,
        checkoutStaffUuid: 'staff-b',
        checkoutStaffName: 'Bola',
      );
      final adapter = TempMainReceiptAdapter();
      final copied = receipt.copyWith();
      expectSameFields(
        _SavedFields.of(adapter, receipt),
        _SavedFields.of(adapter, copied),
      );
      expect(copied.checkoutStaffUuid, 'staff-b');
      expect(copied.checkoutStaffName, 'Bola');
      final changed = receipt.copyWith(
        checkoutStaffUuid: 'staff-c',
        checkoutStaffName: 'Chi',
      );
      expect(changed.checkoutStaffUuid, 'staff-c');
      expect(changed.checkoutStaffName, 'Chi');
    });

    test('Orders.copyWith keeps every saved field, the checkout staff '
        'included', () {
      final at = DateTime.utc(2026, 3, 1);
      final order = Orders(
        uuid: 'order-1',
        createdAt: at,
        shopId: 1,
        staffId: 'staff-a',
        staffName: 'Ada',
        customerId: adaUuid,
        customerName: 'Ada Customer',
        departmentUuid: 'dept-a',
        departmentName: 'Dept',
        total: 2,
        orderItems: [orderItem(serviceUuid: consultUuid)],
        updatedAt: at,
        barcode: '12345',
        vat: 3,
        comment: 'Note',
        originalCost: 4,
        balance: 5,
        generalDiscount: 6,
        fixedDiscount: 7,
        cartName: 'Cart 1',
        subStaffName: 'Bisi',
        subStaffUuid: 'sub-1',
        bookingUuid: 'booking-1',
        sessionUuid: 'session-1',
        checkoutStaffUuid: 'staff-b',
        checkoutStaffName: 'Bola',
      );
      final adapter = OrdersAdapter();
      final copied = order.copyWith();
      expectSameFields(
        _SavedFields.of(adapter, order),
        _SavedFields.of(adapter, copied),
      );
      expect(copied.checkoutStaffUuid, 'staff-b');
      expect(copied.checkoutStaffName, 'Bola');
      final changed = order.copyWith(
        checkoutStaffUuid: 'staff-c',
        checkoutStaffName: 'Chi',
      );
      expect(changed.checkoutStaffUuid, 'staff-c');
      expect(changed.checkoutStaffName, 'Chi');
    });

    test('OrderItems.copyWith keeps serviceUuid', () {
      expect(
        orderItem(serviceUuid: consultUuid).copyWith().serviceUuid,
        consultUuid,
      );
    });
  });

  group('Hive', () {
    test('every line type writes and reads the new fields', () async {
      final cartBox = await Hive.openBox<TempCartItem>('svc_rt_cart');
      final recordBox = await Hive.openBox<TempProductSaleRecord>(
        'svc_rt_record',
      );
      final orderBox = await Hive.openBox<OrderItems>('svc_rt_order');
      final draftBox = await Hive.openBox<DraftItems>('svc_rt_draft');

      await cartBox.put('svc', serviceLine());
      await cartBox.put('item', sodaLine(1));
      final built = records();
      await recordBox.put('item', built[0]);
      await recordBox.put('svc', built[1]);
      await orderBox.put('svc', orderItem(serviceUuid: consultUuid));
      final drafts = draftItems();
      await draftBox.put('item', drafts[0]);
      await draftBox.put('svc', drafts[1]);

      // Read back from disk, not from the box's memory.
      await cartBox.close();
      await recordBox.close();
      await orderBox.close();
      await draftBox.close();
      final cartBack = await Hive.openBox<TempCartItem>('svc_rt_cart');
      final recordBack = await Hive.openBox<TempProductSaleRecord>(
        'svc_rt_record',
      );
      final orderBack = await Hive.openBox<OrderItems>('svc_rt_order');
      final draftBack = await Hive.openBox<DraftItems>('svc_rt_draft');

      expect(cartBack.get('svc')!.serviceUuid, consultUuid);
      expect(cartBack.get('item')!.serviceUuid, isNull);
      expect(recordBack.get('svc')!.serviceUuid, consultUuid);
      expect(recordBack.get('svc')!.serviceStatus, 'pending');
      expect(recordBack.get('item')!.serviceUuid, isNull);
      expect(recordBack.get('item')!.serviceStatus, isNull);
      expect(orderBack.get('svc')!.serviceUuid, consultUuid);
      expect(draftBack.get('svc')!.serviceUuid, consultUuid);
      expect(draftBack.get('item')!.serviceUuid, isNull);
    });
  });

  group('buildSaleRecords status', () {
    test('new service lines start at the starting status; items and '
        'services with no sale statuses have none', () {
      final built = records();
      expect(built[0].serviceStatus, isNull);
      expect(built[1].serviceStatus, 'pending');
      expect(built[2].serviceStatus, isNull);
      expect(built[1].isProductManaged, isFalse);
      expect(built[1].productUuid, consultUuid);
    });

    test('a line already saved keeps its status', () {
      final previous = records().map((r) => r.copy()).toList();
      previous[1] = previous[1].copy(serviceStatus: 'completed');
      final rebuilt = records(previous: previous);
      expect(rebuilt[1].serviceStatus, 'completed');
    });
  });
}
