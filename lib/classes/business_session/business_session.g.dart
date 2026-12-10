// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'business_session.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class BusinessSessionAdapter extends TypeAdapter<BusinessSession> {
  @override
  final int typeId = 191;

  @override
  BusinessSession read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return BusinessSession(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      departmentUuid: fields[2] as String?,
      departmentName: fields[3] as String?,
      openedAt: fields[4] as DateTime,
      openedByUserId: fields[5] as String?,
      openedByName: fields[6] as String?,
      closedAt: fields[7] as DateTime?,
      closedByUserId: fields[8] as String?,
      closedByName: fields[9] as String?,
      status: fields[10] as String,
      openMode: fields[11] as String?,
      closeMode: fields[12] as String?,
      updatedAt: fields[13] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, BusinessSession obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.departmentUuid)
      ..writeByte(3)
      ..write(obj.departmentName)
      ..writeByte(4)
      ..write(obj.openedAt)
      ..writeByte(5)
      ..write(obj.openedByUserId)
      ..writeByte(6)
      ..write(obj.openedByName)
      ..writeByte(7)
      ..write(obj.closedAt)
      ..writeByte(8)
      ..write(obj.closedByUserId)
      ..writeByte(9)
      ..write(obj.closedByName)
      ..writeByte(10)
      ..write(obj.status)
      ..writeByte(11)
      ..write(obj.openMode)
      ..writeByte(12)
      ..write(obj.closeMode)
      ..writeByte(13)
      ..write(obj.updatedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BusinessSessionAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
