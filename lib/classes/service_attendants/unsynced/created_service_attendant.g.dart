// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'created_service_attendant.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CreatedServiceAttendantAdapter
    extends TypeAdapter<CreatedServiceAttendant> {
  @override
  final int typeId = 208;

  @override
  CreatedServiceAttendant read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CreatedServiceAttendant(
      attendant: fields[0] as ServiceAttendant,
    );
  }

  @override
  void write(BinaryWriter writer, CreatedServiceAttendant obj) {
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
      other is CreatedServiceAttendantAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
