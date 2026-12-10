// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'item_history.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ItemHistoryAdapter extends TypeAdapter<ItemHistory> {
  @override
  final int typeId = 97;

  @override
  ItemHistory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ItemHistory(
      uuid: fields[0] as String?,
      createdAt: fields[1] as DateTime?,
      shopId: fields[2] as int,
      title: fields[3] as String,
      itemName: fields[4] as String?,
      departmentName: fields[10] as String?,
      departmentUuid: fields[11] as String?,
      staffId: fields[8] as String?,
      staffName: fields[9] as String?,
      newValue: fields[6] as String?,
      oldValue: fields[7] as String?,
      itemUuid: fields[5] as String?,
      quantityChange: fields[12] as double?,
      desc: fields[13] as String?,
      isIncreased: fields[14] as bool?,
      unit: fields[15] as String?,
      primaryUnit: fields[16] as String?,
      event: fields[17] as String?,
      isManaged: fields[18] as bool?,
      source: fields[19] as String?,
      destination: fields[20] as String?,
      supplierUuid: fields[21] as String?,
      supplierName: fields[22] as String?,
      trackingNumber: fields[23] as String?,
      sessionUuid: fields[24] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, ItemHistory obj) {
    writer
      ..writeByte(25)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.createdAt)
      ..writeByte(2)
      ..write(obj.shopId)
      ..writeByte(3)
      ..write(obj.title)
      ..writeByte(4)
      ..write(obj.itemName)
      ..writeByte(5)
      ..write(obj.itemUuid)
      ..writeByte(6)
      ..write(obj.newValue)
      ..writeByte(7)
      ..write(obj.oldValue)
      ..writeByte(8)
      ..write(obj.staffId)
      ..writeByte(9)
      ..write(obj.staffName)
      ..writeByte(10)
      ..write(obj.departmentName)
      ..writeByte(11)
      ..write(obj.departmentUuid)
      ..writeByte(12)
      ..write(obj.quantityChange)
      ..writeByte(13)
      ..write(obj.desc)
      ..writeByte(14)
      ..write(obj.isIncreased)
      ..writeByte(15)
      ..write(obj.unit)
      ..writeByte(16)
      ..write(obj.primaryUnit)
      ..writeByte(17)
      ..write(obj.event)
      ..writeByte(18)
      ..write(obj.isManaged)
      ..writeByte(19)
      ..write(obj.source)
      ..writeByte(20)
      ..write(obj.destination)
      ..writeByte(21)
      ..write(obj.supplierUuid)
      ..writeByte(22)
      ..write(obj.supplierName)
      ..writeByte(23)
      ..write(obj.trackingNumber)
      ..writeByte(24)
      ..write(obj.sessionUuid);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ItemHistoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
