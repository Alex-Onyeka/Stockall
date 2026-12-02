// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'created_booking_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class CreatedBookingRecordAdapter
    extends TypeAdapter<CreatedBookingRecord> {
  @override
  final int typeId = 181;

  @override
  CreatedBookingRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return CreatedBookingRecord(
      booking: fields[0] as BookingRecord,
    );
  }

  @override
  void write(
    BinaryWriter writer,
    CreatedBookingRecord obj,
  ) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.booking);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CreatedBookingRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
