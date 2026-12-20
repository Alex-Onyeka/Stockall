// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_service_attendant.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedServiceAttendantAdapter
    extends TypeAdapter<UpdatedServiceAttendant> {
  @override
  final int typeId = 209;

  @override
  UpdatedServiceAttendant read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UpdatedServiceAttendant(
      attendant: fields[0] as ServiceAttendant,
    );
  }

  @override
  void write(BinaryWriter writer, UpdatedServiceAttendant obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.attendant);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpdatedServiceAttendantAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
