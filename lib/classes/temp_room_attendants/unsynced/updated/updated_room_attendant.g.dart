// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_room_attendant.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedRoomAttendantAdapter extends TypeAdapter<UpdatedRoomAttendant> {
  @override
  final int typeId = 187;

  @override
  UpdatedRoomAttendant read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UpdatedRoomAttendant(
      attendant: fields[0] as RoomAttendantClass,
    );
  }

  @override
  void write(BinaryWriter writer, UpdatedRoomAttendant obj) {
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
      other is UpdatedRoomAttendantAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
