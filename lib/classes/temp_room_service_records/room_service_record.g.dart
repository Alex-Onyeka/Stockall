// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_service_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RoomServiceRecordAdapter
    extends TypeAdapter<RoomServiceRecord> {
  @override
  final int typeId = 203;

  @override
  RoomServiceRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return RoomServiceRecord(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      roomUuid: fields[2] as String,
      roomName: fields[3] as String?,
      serviceTime: fields[4] as DateTime,
      note: fields[5] as String?,
      subStaffUuid: fields[6] as String?,
      subStaffName: fields[7] as String?,
      staffId: fields[8] as String?,
      staffName: fields[9] as String?,
      departmentUuid: fields[10] as String?,
      departmentName: fields[11] as String?,
      createdAt: fields[12] as DateTime,
      updatedAt: fields[13] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, RoomServiceRecord obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.roomUuid)
      ..writeByte(3)
      ..write(obj.roomName)
      ..writeByte(4)
      ..write(obj.serviceTime)
      ..writeByte(5)
      ..write(obj.note)
      ..writeByte(6)
      ..write(obj.subStaffUuid)
      ..writeByte(7)
      ..write(obj.subStaffName)
      ..writeByte(8)
      ..write(obj.staffId)
      ..writeByte(9)
      ..write(obj.staffName)
      ..writeByte(10)
      ..write(obj.departmentUuid)
      ..writeByte(11)
      ..write(obj.departmentName)
      ..writeByte(12)
      ..write(obj.createdAt)
      ..writeByte(13)
      ..write(obj.updatedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoomServiceRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
