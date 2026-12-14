// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'created_service_category.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CreatedServiceCategoryAdapter
    extends TypeAdapter<CreatedServiceCategory> {
  @override
  final int typeId = 200;

  @override
  CreatedServiceCategory read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CreatedServiceCategory(
      category: fields[0] as ServiceCategoryClass,
    );
  }

  @override
  void write(BinaryWriter writer, CreatedServiceCategory obj) {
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
      other is CreatedServiceCategoryAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
