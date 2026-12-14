// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deleted_service_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeletedServiceRecordAdapter extends TypeAdapter<DeletedServiceRecord> {
  @override
  final int typeId = 198;

  @override
  DeletedServiceRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DeletedServiceRecord(
      recordUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeletedServiceRecord obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.recordUuid)
      ..writeByte(1)
      ..write(obj.shopId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeletedServiceRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
