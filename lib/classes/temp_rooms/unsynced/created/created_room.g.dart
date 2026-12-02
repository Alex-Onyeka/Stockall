// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'created_room.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CreatedRoomAdapter extends TypeAdapter<CreatedRoom> {
  @override
  final int typeId = 173;

  @override
  CreatedRoom read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return CreatedRoom(room: fields[0] as RoomClass);
  }

  @override
  void write(BinaryWriter writer, CreatedRoom obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.room);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CreatedRoomAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
