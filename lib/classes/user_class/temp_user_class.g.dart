// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'temp_user_class.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TempUserClassAdapter extends TypeAdapter<TempUserClass> {
  @override
  final int typeId = 0;

  @override
  TempUserClass read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TempUserClass(
      userId: fields[0] as String?,
      createdAt: fields[1] as DateTime?,
      password: fields[2] as String?,
      name: fields[3] as String,
      lastName: fields[4] as String?,
      email: fields[5] as String?,
      phone: fields[6] as String?,
      role: fields[7] as String,
      authUserId: fields[8] as String?,
      departmentName: fields[9] as String?,
      departmentUuid: fields[10] as String?,
      pin: fields[11] as String?,
      departmentUuids: (fields[12] as List?)?.cast<String>(),
      access: (fields[13] as List).cast<String>(),
      username: fields[14] as String?,
      isStaffAccount: (fields[15] as bool?) ?? false,
      isActive: (fields[16] as bool?) ?? true,
      roleUuid: fields[17] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, TempUserClass obj) {
    writer
      ..writeByte(18)
      ..writeByte(0)
      ..write(obj.userId)
      ..writeByte(1)
      ..write(obj.createdAt)
      ..writeByte(2)
      ..write(obj.password)
      ..writeByte(3)
      ..write(obj.name)
      ..writeByte(4)
      ..write(obj.lastName)
      ..writeByte(5)
      ..write(obj.email)
      ..writeByte(6)
      ..write(obj.phone)
      ..writeByte(7)
      ..write(obj.role)
      ..writeByte(8)
      ..write(obj.authUserId)
      ..writeByte(9)
      ..write(obj.departmentName)
      ..writeByte(10)
      ..write(obj.departmentUuid)
      ..writeByte(11)
      ..write(obj.pin)
      ..writeByte(12)
      ..write(obj.departmentUuids)
      ..writeByte(13)
      ..write(obj.access)
      ..writeByte(14)
      ..write(obj.username)
      ..writeByte(15)
      ..write(obj.isStaffAccount)
      ..writeByte(16)
      ..write(obj.isActive)
      ..writeByte(17)
      ..write(obj.roleUuid);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TempUserClassAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
