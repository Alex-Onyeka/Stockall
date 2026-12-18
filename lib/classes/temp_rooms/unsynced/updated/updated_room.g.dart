// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_room.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedRoomAdapter extends TypeAdapter<UpdatedRoom> {
  @override
  final int typeId = 174;

  @override
  UpdatedRoom read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return UpdatedRoom(
      room: fields[0] as RoomClass,
      housekeepingOnly: fields[1] as bool?,
    );
  }

  @override
  void write(BinaryWriter writer, UpdatedRoom obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.room)
      ..writeByte(1)
      ..write(obj.housekeepingOnly);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpdatedRoomAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
