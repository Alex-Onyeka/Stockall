// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service_category_class.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ServiceCategoryClassAdapter extends TypeAdapter<ServiceCategoryClass> {
  @override
  final int typeId = 199;

  @override
  ServiceCategoryClass read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ServiceCategoryClass(
      uuid: fields[0] as String,
      shopId: fields[2] as int,
      name: fields[3] as String,
      createdAt: fields[1] as DateTime?,
      updatedAt: fields[4] as DateTime?,
      departmentId: fields[5] as String?,
      departmentName: fields[6] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, ServiceCategoryClass obj) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.createdAt)
      ..writeByte(2)
      ..write(obj.shopId)
      ..writeByte(3)
      ..write(obj.name)
      ..writeByte(4)
      ..write(obj.updatedAt)
      ..writeByte(5)
      ..write(obj.departmentId)
      ..writeByte(6)
      ..write(obj.departmentName);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceCategoryClassAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
