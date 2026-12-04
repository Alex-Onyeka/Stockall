// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'created_room_attendant.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CreatedRoomAttendantAdapter extends TypeAdapter<CreatedRoomAttendant> {
  @override
  final int typeId = 186;

  @override
  CreatedRoomAttendant read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CreatedRoomAttendant(
      attendant: fields[0] as RoomAttendantClass,
    );
  }

  @override
  void write(BinaryWriter writer, CreatedRoomAttendant obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.attendant);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CreatedRoomAttendantAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
