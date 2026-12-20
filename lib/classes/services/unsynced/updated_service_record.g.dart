// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_service_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedServiceRecordAdapter extends TypeAdapter<UpdatedServiceRecord> {
  @override
  final int typeId = 197;

  @override
  UpdatedServiceRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UpdatedServiceRecord(
      record: fields[0] as ServiceRecord,
      changedColumns: (fields[1] as List?)?.cast<String>(),
    );
  }

  @override
  void write(BinaryWriter writer, UpdatedServiceRecord obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.record)
      ..writeByte(1)
      ..write(obj.changedColumns);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UpdatedServiceRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
