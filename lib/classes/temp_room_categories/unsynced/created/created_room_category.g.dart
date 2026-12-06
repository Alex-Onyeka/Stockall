// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'created_room_category.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CreatedRoomCategoryAdapter
    extends TypeAdapter<CreatedRoomCategory> {
  @override
  final int typeId = 177;

  @override
  CreatedRoomCategory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return CreatedRoomCategory(
      category: fields[0] as RoomCategoryClass,
    );
  }

  @override
  void write(BinaryWriter writer, CreatedRoomCategory obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.category);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CreatedRoomCategoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
