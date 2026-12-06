// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'booking_room_service.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class BookingRoomServiceAdapter
    extends TypeAdapter<BookingRoomService> {
  @override
  final int typeId = 184;

  @override
  BookingRoomService read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return BookingRoomService(
      uuid: fields[0] as String,
      time: fields[1] as DateTime,
      note: fields[2] as String?,
      subStaffUuid: fields[3] as String?,
      subStaffName: fields[4] as String?,
      createdAt: fields[5] as DateTime,
      staffId: fields[6] as String?,
      staffName: fields[7] as String?,
      amount: (fields[8] as num?)?.toDouble(),
      isExtra: fields[9] as bool? ?? false,
      receiptUuid: fields[10] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, BookingRoomService obj) {
    writer
      ..writeByte(11)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.time)
      ..writeByte(2)
      ..write(obj.note)
      ..writeByte(3)
      ..write(obj.subStaffUuid)
      ..writeByte(4)
      ..write(obj.subStaffName)
      ..writeByte(5)
      ..write(obj.createdAt)
      ..writeByte(6)
      ..write(obj.staffId)
      ..writeByte(7)
      ..write(obj.staffName)
      ..writeByte(8)
      ..write(obj.amount)
      ..writeByte(9)
      ..write(obj.isExtra)
      ..writeByte(10)
      ..write(obj.receiptUuid);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookingRoomServiceAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
