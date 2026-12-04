// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deleted_room_attendant.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeletedRoomAttendantAdapter extends TypeAdapter<DeletedRoomAttendant> {
  @override
  final int typeId = 188;

  @override
  DeletedRoomAttendant read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DeletedRoomAttendant(
      attendantUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeletedRoomAttendant obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.attendantUuid)
      ..writeByte(1)
      ..write(obj.shopId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeletedRoomAttendantAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
