// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_room_service_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedRoomServiceRecordAdapter
    extends TypeAdapter<UpdatedRoomServiceRecord> {
  @override
  final int typeId = 205;

  @override
  UpdatedRoomServiceRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return UpdatedRoomServiceRecord(
      record: fields[0] as RoomServiceRecord,
    );
  }

  @override
  void write(
    BinaryWriter writer,
    UpdatedRoomServiceRecord obj,
  ) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.record);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpdatedRoomServiceRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
