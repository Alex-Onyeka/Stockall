// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deleted_room_category.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeletedRoomCategoryAdapter
    extends TypeAdapter<DeletedRoomCategory> {
  @override
  final int typeId = 179;

  @override
  DeletedRoomCategory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return DeletedRoomCategory(
      categoryUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeletedRoomCategory obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.categoryUuid)
      ..writeByte(1)
      ..write(obj.shopId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeletedRoomCategoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
