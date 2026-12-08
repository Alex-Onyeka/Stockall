// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'unsynced_business_session.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UnsyncedBusinessSessionAdapter
    extends TypeAdapter<UnsyncedBusinessSession> {
  @override
  final int typeId = 192;

  @override
  UnsyncedBusinessSession read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UnsyncedBusinessSession(
      session: fields[0] as BusinessSession,
      action: fields[1] as String,
    );
  }

  @override
  void write(BinaryWriter writer, UnsyncedBusinessSession obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.session)
      ..writeByte(1)
      ..write(obj.action);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UnsyncedBusinessSessionAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
