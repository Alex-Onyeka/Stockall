// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_price_class.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RoomPriceClassAdapter
    extends TypeAdapter<RoomPriceClass> {
  @override
  final int typeId = 171;

  @override
  RoomPriceClass read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return RoomPriceClass(
      uuid: fields[0] as String,
      roomUuid: fields[1] as String,
      unit: fields[2] as int,
      name: fields[3] as String?,
      priceValue: fields[4] as double,
      createdAt: fields[5] as DateTime,
      staffUuid: fields[6] as String?,
      staffName: fields[7] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, RoomPriceClass obj) {
    writer
      ..writeByte(8)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.roomUuid)
      ..writeByte(2)
      ..write(obj.unit)
      ..writeByte(3)
      ..write(obj.name)
      ..writeByte(4)
      ..write(obj.priceValue)
      ..writeByte(5)
      ..write(obj.createdAt)
      ..writeByte(6)
      ..write(obj.staffUuid)
      ..writeByte(7)
      ..write(obj.staffName);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoomPriceClassAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
