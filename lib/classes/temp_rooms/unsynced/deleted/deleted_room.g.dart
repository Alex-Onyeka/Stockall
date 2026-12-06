// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deleted_room.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeletedRoomAdapter extends TypeAdapter<DeletedRoom> {
  @override
  final int typeId = 175;

  @override
  DeletedRoom read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return DeletedRoom(
      roomUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeletedRoom obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.roomUuid)
      ..writeByte(1)
      ..write(obj.shopId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeletedRoomAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
