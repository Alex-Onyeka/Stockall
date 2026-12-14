// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_service_category.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedServiceCategoryAdapter
    extends TypeAdapter<UpdatedServiceCategory> {
  @override
  final int typeId = 201;

  @override
  UpdatedServiceCategory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UpdatedServiceCategory(
      category: fields[0] as ServiceCategoryClass,
    );
  }

  @override
  void write(BinaryWriter writer, UpdatedServiceCategory obj) {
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
      other is UpdatedServiceCategoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
