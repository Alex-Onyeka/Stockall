// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deleted_service_attendant.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeletedServiceAttendantAdapter
    extends TypeAdapter<DeletedServiceAttendant> {
  @override
  final int typeId = 210;

  @override
  DeletedServiceAttendant read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DeletedServiceAttendant(
      attendantUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeletedServiceAttendant obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.attendantUuid)
      ..writeByte(1)
      ..write(obj.shopId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeletedServiceAttendantAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
