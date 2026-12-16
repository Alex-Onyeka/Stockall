// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service_attendant.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ServiceAttendantAdapter extends TypeAdapter<ServiceAttendant> {
  @override
  final int typeId = 207;

  @override
  ServiceAttendant read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ServiceAttendant(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      name: fields[2] as String,
      phone: fields[3] as String?,
      departmentUuid: fields[4] as String?,
      departmentName: fields[5] as String?,
      isActive: fields[6] == null ? true : fields[6] as bool,
      createdAt: fields[7] as DateTime?,
      updatedAt: fields[8] as DateTime?,
    );
  }

  @override
  void write(BinaryWriter writer, ServiceAttendant obj) {
    writer
      ..writeByte(9)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.name)
      ..writeByte(3)
      ..write(obj.phone)
      ..writeByte(4)
      ..write(obj.departmentUuid)
      ..writeByte(5)
      ..write(obj.departmentName)
      ..writeByte(6)
      ..write(obj.isActive)
      ..writeByte(7)
      ..write(obj.createdAt)
      ..writeByte(8)
      ..write(obj.updatedAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceAttendantAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
