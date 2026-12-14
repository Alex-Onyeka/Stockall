// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deleted_service_category.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeletedServiceCategoryAdapter
    extends TypeAdapter<DeletedServiceCategory> {
  @override
  final int typeId = 202;

  @override
  DeletedServiceCategory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DeletedServiceCategory(
      categoryUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeletedServiceCategory obj) {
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
      other is DeletedServiceCategoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
