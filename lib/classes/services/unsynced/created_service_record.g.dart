// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'created_service_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CreatedServiceRecordAdapter extends TypeAdapter<CreatedServiceRecord> {
  @override
  final int typeId = 196;

  @override
  CreatedServiceRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CreatedServiceRecord(
      record: fields[0] as ServiceRecord,
    );
  }

  @override
  void write(BinaryWriter writer, CreatedServiceRecord obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.record);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CreatedServiceRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
