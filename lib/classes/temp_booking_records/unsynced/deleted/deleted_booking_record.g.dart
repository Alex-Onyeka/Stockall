// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'deleted_booking_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class DeletedBookingRecordAdapter
    extends TypeAdapter<DeletedBookingRecord> {
  @override
  final int typeId = 183;

  @override
  DeletedBookingRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return DeletedBookingRecord(
      bookingUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(
    BinaryWriter writer,
    DeletedBookingRecord obj,
  ) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.bookingUuid)
      ..writeByte(1)
      ..write(obj.shopId);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DeletedBookingRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
