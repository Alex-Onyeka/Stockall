// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'group_product_item.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class GroupProductItemAdapter extends TypeAdapter<GroupProductItem> {
  @override
  final int typeId = 191;

  @override
  GroupProductItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return GroupProductItem(
      productUuid: fields[0] as String,
      productName: fields[1] as String,
      quantity: fields[2] as double,
      unitUuid: fields[3] as String?,
      unitName: fields[4] as String?,
      unitConversion: fields[5] as double?,
      costPrice: fields[6] as double?,
      isManaged: fields[7] as bool?,
    );
  }

  @override
  void write(BinaryWriter writer, GroupProductItem obj) {
    writer
      ..writeByte(8)
      ..writeByte(0)
      ..write(obj.productUuid)
      ..writeByte(1)
      ..write(obj.productName)
      ..writeByte(2)
      ..write(obj.quantity)
      ..writeByte(3)
      ..write(obj.unitUuid)
      ..writeByte(4)
      ..write(obj.unitName)
      ..writeByte(5)
      ..write(obj.unitConversion)
      ..writeByte(6)
      ..write(obj.costPrice)
      ..writeByte(7)
      ..write(obj.isManaged);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GroupProductItemAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
