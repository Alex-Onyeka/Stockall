import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/service_attendants/unsynced/created_service_attendant.dart';
import 'package:stockall/classes/service_attendants/unsynced/deleted_service_attendant.dart';
import 'package:stockall/classes/service_attendants/unsynced/updated_service_attendant.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/services/unsynced/updated_service_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';

// Data saved by the version before service attendants must open in this
// one, and every new field must come back as it was saved.

// ServiceModelAdapter as it was on main (31 fields): writes what devices
// hold today.
class _MainServiceModelAdapter extends TypeAdapter<ServiceModel> {
  @override
  final int typeId = 194;

  @override
  ServiceModel read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, ServiceModel obj) {
    writer
      ..writeByte(31)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.name)
      ..writeByte(3)
      ..write(obj.description)
      ..writeByte(4)
      ..write(obj.serviceCode)
      ..writeByte(6)
      ..write(obj.image)
      ..writeByte(11)
      ..write(obj.cost)
      ..writeByte(12)
      ..write(obj.price)
      ..writeByte(13)
      ..write(obj.pricingType)
      ..writeByte(16)
      ..write(obj.requiresScheduling)
      ..writeByte(22)
      ..write(obj.allowDiscount)
      ..writeByte(23)
      ..write(obj.isActive)
      ..writeByte(24)
      ..write(obj.createdAt)
      ..writeByte(25)
      ..write(obj.updatedAt)
      ..writeByte(26)
      ..write(obj.startDate)
      ..writeByte(27)
      ..write(obj.end)
      ..writeByte(28)
      ..write(obj.quantity)
      ..writeByte(29)
      ..write(obj.comment)
      ..writeByte(30)
      ..write(obj.status)
      ..writeByte(31)
      ..write(obj.pricingMethod)
      ..writeByte(32)
      ..write(obj.unitName)
      ..writeByte(33)
      ..write(obj.unitPrice)
      ..writeByte(34)
      ..write(obj.enableScheduling)
      ..writeByte(38)
      ..write(obj.createdByUserId)
      ..writeByte(39)
      ..write(obj.allowedStatusesRaw)
      ..writeByte(40)
      ..write(obj.categories)
      ..writeByte(41)
      ..write(obj.departmentUuids)
      ..writeByte(42)
      ..write(obj.setCustomPrice)
      ..writeByte(43)
      ..write(obj.useMultiplePrices)
      ..writeByte(44)
      ..write(obj.pricesList)
      ..writeByte(45)
      ..write(obj.unavailableReason);
  }
}

// Collects what an adapter writes: the field count, then each field's
// number and value.
class _Recorder implements BinaryWriter {
  final fields = <int, Object?>{};
  int? _count;
  int? _field;

  @override
  void writeByte(int byte) {
    if (_count == null) {
      _count = byte;
    } else {
      _field = byte;
    }
  }

  @override
  void write<T>(T value, {bool writeTypeId = true}) => fields[_field!] = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// [current] as the version before this one wrote it: without [added].
class _OlderAdapter<T> extends TypeAdapter<T> {
  final TypeAdapter<T> current;
  final Set<int> added;

  _OlderAdapter(this.current, this.added);

  @override
  int get typeId => current.typeId;

  @override
  T read(BinaryReader reader) => throw UnimplementedError();

  @override
  void write(BinaryWriter writer, T obj) {
    final recorder = _Recorder();
    current.write(recorder, obj);
    final old = {...recorder.fields}..removeWhere((k, _) => added.contains(k));
    expect(old.length, recorder.fields.length - added.length);
    writer.writeByte(old.length);
    old.forEach((field, value) {
      writer.writeByte(field);
      writer.write(value);
    });
  }
}

var _boxes = 0;

// Saves [item] with [writer], closes the box, and reads it with [reader].
Future<T> _reopen<T>(
  T item, {
  required TypeAdapter<T> reader,
  TypeAdapter<T>? writer,
}) async {
  final name = 'box${_boxes++}';
  Hive.registerAdapter<T>(writer ?? reader, override: true);
  final box = await Hive.openBox<T>(name);
  await box.put('item', item);
  await box.close();
  Hive.registerAdapter<T>(reader, override: true);
  final reopened = await Hive.openBox<T>(name);
  return reopened.get('item') as T;
}

ServiceModel _service() => ServiceModel(
  uuid: 'svc-1',
  shopId: 1,
  name: 'Haircut',
  description: 'Short back and sides',
  serviceCode: 'HC',
  cost: 500,
  price: 5000,
  createdAt: DateTime(2026, 12, 1, 9),
  updatedAt: DateTime(2026, 12, 2, 9),
  comment: 'note',
  unitName: 'Hour',
  unitPrice: 2500,
  enableScheduling: true,
  createdByUserId: 'owner-1',
  allowedStatusesRaw: ['booked', 'completed'],
  categories: ['Hair'],
  departmentUuids: ['dept-1'],
  setCustomPrice: true,
  useMultiplePrices: true,
  pricesList: [
    ProductPricesClass(
      uuid: 'price-1',
      createdAt: DateTime(2026, 12, 1),
      itemUuid: 'svc-1',
      name: 'Child',
      priceValue: 4000,
      isPrimary: false,
      staffName: 'Ada',
      staffUuid: 'staff-a',
    ),
  ],
  unavailableReason: 'Closed',
  attendantUuids: ['att-1', 'att-2'],
  durationMinutes: 45,
  bufferMinutes: 10,
);

ServiceRecord _record() => ServiceRecord(
  uuid: 'rec-1',
  shopId: 1,
  serviceUuid: 'svc-1',
  serviceName: 'Haircut',
  start: DateTime(2026, 12, 16, 10),
  end: DateTime(2026, 12, 16, 11),
  subtotal: 5000,
  amount: 5000,
  amountPaid: 2000,
  subStaffName: 'Old Name',
  createdAt: DateTime(2026, 12, 15),
  attendantUuid: 'att-1',
  attendantUserId: 'user-1',
  attendantName: 'Bola',
  startedAt: DateTime(2026, 12, 16, 9, 40),
  noShowAt: DateTime(2026, 12, 16, 10, 30),
  bufferMinutes: 10,
);

void main() {
  late Directory dir;

  setUpAll(() {
    dir = Directory.systemTemp.createTempSync('stockall_service_fields');
    Hive.init(dir.path);
    Hive.registerAdapter(ProductPricesClassAdapter());
  });

  tearDownAll(() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  group('A service', () {
    test('saved by main\'s adapter opens in the new one', () async {
      final read = await _reopen<ServiceModel>(
        _service(),
        writer: _MainServiceModelAdapter(),
        reader: ServiceModelAdapter(),
      );
      // The new fields weren't saved: nobody chosen, no duration, no buffer.
      expect(read.attendantUuids, isNull);
      expect(read.durationMinutes, isNull);
      expect(read.bufferMinutes, 0);
      // Everything main saved is unchanged.
      final expected = {..._service().toJson()}
        ..['attendant_uuids'] = read.toJson()['attendant_uuids']
        ..['duration_minutes'] = null
        ..['buffer_minutes'] = 0;
      expect(read.toJson(), expected);
      expect(read.pricesList!.single.priceValue, 4000);
    });

    test('brings the new fields back', () async {
      final read = await _reopen<ServiceModel>(
        _service(),
        reader: ServiceModelAdapter(),
      );
      expect(read.attendantUuids, ['att-1', 'att-2']);
      expect(read.durationMinutes, 45);
      expect(read.bufferMinutes, 10);
      expect(read.toJson(), _service().toJson());
    });

    test('keeps the new fields through JSON and copyWith', () {
      final json = _service().toJson();
      expect(json['attendant_uuids'], ['att-1', 'att-2']);
      expect(json['duration_minutes'], 45);
      expect(json['buffer_minutes'], 10);
      final back = ServiceModel.fromJson(json);
      expect(back.attendantUuids, ['att-1', 'att-2']);
      expect(back.durationMinutes, 45);
      expect(back.bufferMinutes, 10);

      final copy = back.copyWith(name: 'Trim');
      expect(copy.attendantUuids, ['att-1', 'att-2']);
      expect(copy.durationMinutes, 45);
      expect(copy.bufferMinutes, 10);
      expect(back.copyWith(clearDuration: true).durationMinutes, isNull);

      // A server row from before the migration.
      json
        ..remove('attendant_uuids')
        ..remove('duration_minutes')
        ..remove('buffer_minutes');
      final old = ServiceModel.fromJson(json);
      expect(old.attendantUuids ?? const [], isEmpty);
      expect(old.durationMinutes, isNull);
    });
  });

  group('A booking', () {
    const added = {34, 35, 36, 37, 38, 39};

    test('saved without the new fields opens in the new adapter', () async {
      final read = await _reopen<ServiceRecord>(
        _record(),
        writer: _OlderAdapter(ServiceRecordAdapter(), added),
        reader: ServiceRecordAdapter(),
      );
      expect(read.hasAttendant, isFalse);
      expect(read.startedAt, isNull);
      expect(read.isCalledOff, isFalse);
      expect(read.paid, 2000);
      // The sub-staff picked as attendant before still shows.
      expect(read.attendantLabel, 'Old Name');
    });

    test('brings the new fields back, also through JSON', () async {
      final read = await _reopen<ServiceRecord>(
        _record(),
        reader: ServiceRecordAdapter(),
      );
      expect(read.toJson(), _record().toJson());
      expect(read.attendantLabel, 'Bola');
      expect(read.isNoShow, isTrue);
      expect(ServiceRecord.fromJson(read.toJson()).toJson(), read.toJson());
    });
  });

  test('a receipt keeps the attendant, and an older one opens', () async {
    TempMainReceipt receipt() => TempMainReceipt(
      uuid: 'r-1',
      createdAt: DateTime(2026, 12, 16),
      shopId: 1,
      staffId: 'staff-a',
      staffName: 'Ada',
      paymentMethod: 'Cash',
      cashAlt: 5000,
      bank: 0,
      customerAccount: 0,
      isInvoice: false,
      departmentName: null,
      departmentUuidNew: null,
      cartName: null,
      subStaffName: null,
      comment: null,
      salesTypeIndex: 6,
      serviceRecordAttendantName: 'Bola',
    );
    final read = await _reopen<TempMainReceipt>(
      receipt(),
      reader: TempMainReceiptAdapter(),
    );
    expect(read.serviceRecordAttendantName, 'Bola');
    expect(
      TempMainReceipt.fromJson(read.toJson()).serviceRecordAttendantName,
      'Bola',
    );
    final old = await _reopen<TempMainReceipt>(
      receipt(),
      writer: _OlderAdapter(TempMainReceiptAdapter(), const {48}),
      reader: TempMainReceiptAdapter(),
    );
    expect(old.serviceRecordAttendantName, isNull);
    expect(old.cashAlt, 5000);
  });

  test('a queued booking change keeps its columns, and an older one opens',
      () async {
    Hive.registerAdapter<ServiceRecord>(ServiceRecordAdapter(), override: true);
    UpdatedServiceRecord change() =>
        UpdatedServiceRecord(record: _record(), changedColumns: ['comment']);
    final read = await _reopen<UpdatedServiceRecord>(
      change(),
      reader: UpdatedServiceRecordAdapter(),
    );
    expect(read.changedColumns, ['comment']);
    final old = await _reopen<UpdatedServiceRecord>(
      change(),
      writer: _OlderAdapter(UpdatedServiceRecordAdapter(), const {1}),
      reader: UpdatedServiceRecordAdapter(),
    );
    // Null: send every column, as main did.
    expect(old.changedColumns, isNull);
    expect(old.record.uuid, 'rec-1');
  });

  test('attendants and their queue entries round-trip', () async {
    final attendant = ServiceAttendant(
      uuid: 'att-1',
      shopId: 1,
      name: 'Bola',
      phone: '0800',
      departmentUuid: 'dept-1',
      departmentName: 'Barbing',
      isActive: false,
      createdAt: DateTime(2026, 12, 1),
      updatedAt: DateTime(2026, 12, 2),
    );
    final read = await _reopen<ServiceAttendant>(
      attendant,
      reader: ServiceAttendantAdapter(),
    );
    expect(read.toJson(), attendant.toJson());
    expect(read.isActive, isFalse);
    expect(ServiceAttendant.fromJson(read.toJson()).toJson(), read.toJson());

    final created = await _reopen<CreatedServiceAttendant>(
      CreatedServiceAttendant(attendant: attendant.copyWith()),
      reader: CreatedServiceAttendantAdapter(),
    );
    expect(created.attendant.toJson(), attendant.toJson());
    final updated = await _reopen<UpdatedServiceAttendant>(
      UpdatedServiceAttendant(attendant: attendant.copyWith()),
      reader: UpdatedServiceAttendantAdapter(),
    );
    expect(updated.attendant.toJson(), attendant.toJson());
    final deleted = await _reopen<DeletedServiceAttendant>(
      DeletedServiceAttendant(attendantUuid: 'att-1', shopId: 1),
      reader: DeletedServiceAttendantAdapter(),
    );
    expect((deleted.attendantUuid, deleted.shopId), ('att-1', 1));
  });
}
