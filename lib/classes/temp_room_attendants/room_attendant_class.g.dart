// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_attendant_class.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RoomAttendantClassAdapter extends TypeAdapter<RoomAttendantClass> {
  @override
  final int typeId = 185;

  @override
  RoomAttendantClass read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return RoomAttendantClass(
      uuid: fields[0] as String,
      createdAt: fields[1] as DateTime?,
      shopId: fields[2] as int,
      name: fields[3] as String,
      phone: fields[4] as String?,
      email: fields[5] as String?,
      departmentUuid: fields[6] as String?,
      departmentName: fields[7] as String?,
      updatedAt: fields[8] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, RoomAttendantClass obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.createdAt)
      ..writeByte(2)
      ..write(obj.shopId)
      ..writeByte(3)
      ..write(obj.name)
      ..writeByte(4)
      ..write(obj.phone)
      ..writeByte(5)
      ..write(obj.email)
      ..writeByte(6)
      ..write(obj.departmentUuid)
      ..writeByte(7)
      ..write(obj.departmentName)
      ..writeByte(8)
      ..write(obj.updatedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoomAttendantClassAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
