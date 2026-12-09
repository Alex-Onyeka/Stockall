// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_room_category.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedRoomCategoryAdapter
    extends TypeAdapter<UpdatedRoomCategory> {
  @override
  final int typeId = 178;

  @override
  UpdatedRoomCategory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return UpdatedRoomCategory(
      category: fields[0] as RoomCategoryClass,
    );
  }

  @override
  void write(BinaryWriter writer, UpdatedRoomCategory obj) {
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
      other is UpdatedRoomCategoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
