// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'temp_sub_staff.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TempSubStaffAdapter extends TypeAdapter<TempSubStaff> {
  @override
  final int typeId = 56;

  @override
  TempSubStaff read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TempSubStaff(
      uuid: fields[0] as String?,
      phone: fields[4] as String?,
      createdAt: fields[1] as DateTime,
      shopId: fields[2] as int,
      staffName: fields[3] as String?,
      departmentName: fields[5] as String?,
      departmentUuid: fields[6] as String?,
      updatedAt: fields[7] as DateTime?,
      turnOnSales: fields[8] as bool? ?? true,
      turnOnStorage: fields[9] as bool? ?? false,
      departmentUuids: (fields[10] as List?)?.cast<String>(),
      turnOnRoomAttendant: fields[11] as bool? ?? false,
      email: fields[12] as String?,
      turnOnServiceAttendant: fields[13] as bool? ?? false,
    );
  }

  @override
  void write(BinaryWriter writer, TempSubStaff obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.createdAt)
      ..writeByte(2)
      ..write(obj.shopId)
      ..writeByte(3)
      ..write(obj.staffName)
      ..writeByte(4)
      ..write(obj.phone)
      ..writeByte(5)
      ..write(obj.departmentName)
      ..writeByte(6)
      ..write(obj.departmentUuid)
      ..writeByte(7)
      ..write(obj.updatedAt)
      ..writeByte(8)
      ..write(obj.isSalesEnabled)
      ..writeByte(9)
      ..write(obj.isStorageEnabled)
      ..writeByte(10)
      ..write(obj.departmentUuids)
      ..writeByte(11)
      ..write(obj.isRoomAttendantEnabled)
      ..writeByte(12)
      ..write(obj.email)
      ..writeByte(13)
      ..write(obj.isServiceAttendantEnabled);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TempSubStaffAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
