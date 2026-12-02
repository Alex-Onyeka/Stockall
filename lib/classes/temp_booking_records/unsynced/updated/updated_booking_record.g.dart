// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'updated_booking_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class UpdatedBookingRecordAdapter
    extends TypeAdapter<UpdatedBookingRecord> {
  @override
  final int typeId = 182;

  @override
  UpdatedBookingRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return UpdatedBookingRecord(
      booking: fields[0] as BookingRecord,
    );
  }

  @override
  void write(
    BinaryWriter writer,
    UpdatedBookingRecord obj,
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
      other is UpdatedBookingRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
