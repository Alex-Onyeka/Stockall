// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'created_room_service_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CreatedRoomServiceRecordAdapter
    extends TypeAdapter<CreatedRoomServiceRecord> {
  @override
  final int typeId = 204;

  @override
  CreatedRoomServiceRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return CreatedRoomServiceRecord(
      record: fields[0] as RoomServiceRecord,
    );
  }

  @override
  void write(
    BinaryWriter writer,
    CreatedRoomServiceRecord obj,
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
      other is CreatedRoomServiceRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
