// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_unavailable_period.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RoomUnavailablePeriodAdapter
    extends TypeAdapter<RoomUnavailablePeriod> {
  @override
  final int typeId = 172;

  @override
  RoomUnavailablePeriod read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return RoomUnavailablePeriod(
      uuid: fields[0] as String,
      start: fields[1] as DateTime,
      end: fields[2] as DateTime?,
      reason: fields[3] as String?,
      createdAt: fields[4] as DateTime,
      staffUuid: fields[5] as String?,
      staffName: fields[6] as String?,
    );
  }

  @override
  void write(
    BinaryWriter writer,
    RoomUnavailablePeriod obj,
  ) {
    writer
      ..writeByte(7)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.start)
      ..writeByte(2)
      ..write(obj.end)
      ..writeByte(3)
      ..write(obj.reason)
      ..writeByte(4)
      ..write(obj.createdAt)
      ..writeByte(5)
      ..write(obj.staffUuid)
      ..writeByte(6)
      ..write(obj.staffName);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoomUnavailablePeriodAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
