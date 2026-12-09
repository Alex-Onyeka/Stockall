// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'manage_services_local.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ManageServicesLocalAdapter extends TypeAdapter<ManageServicesLocal> {
  @override
  final int typeId = 193;

  @override
  ManageServicesLocal read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ManageServicesLocal(
      uuid: fields[0] as String,
      isOn: fields[1] as bool,
    );
  }

  @override
  void write(BinaryWriter writer, ManageServicesLocal obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.isOn);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ManageServicesLocalAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
