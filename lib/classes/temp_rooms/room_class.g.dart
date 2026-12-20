// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'room_class.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class RoomClassAdapter extends TypeAdapter<RoomClass> {
  @override
  final int typeId = 170;

  @override
  RoomClass read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return RoomClass(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      name: fields[2] as String,
      pricesList:
          (fields[3] as List?)?.cast<RoomPriceClass>(),
      setCustomPrice: fields[4] as bool,
      discount: fields[5] as double?,
      manageAvailability: fields[6] as bool,
      isAvailable: fields[7] as bool,
      unavailableReason: fields[8] as String?,
      manualBooked: fields[9] as bool,
      unavailablePeriods:
          (fields[10] as List?)
              ?.cast<RoomUnavailablePeriod>(),
      categories: (fields[11] as List?)?.cast<String>(),
      departmentUuids:
          (fields[12] as List?)?.cast<String>(),
      staffUuid: fields[13] as String?,
      staffName: fields[14] as String?,
      createdAt: fields[15] as DateTime,
      updatedAt: fields[16] as DateTime?,
      attendantUuids: (fields[17] as List?)?.cast<String>(),
      imageUrl: fields[18] as String?,
      imageUrls: (fields[19] as List?)?.cast<String>(),
      housekeepingStatus: fields[20] as int?,
      ordersRestricted:
          fields[21] == null ? false : fields[21] as bool,
      restrictedReason: fields[22] as String?,
      housekeepingUpdatedAt: fields[23] as DateTime?,
      housekeepingReadyAt: fields[24] as DateTime?,
      bookingStartTimeString: fields[25] as String?,
      bookingEndTimeString: fields[26] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, RoomClass obj) {
    writer
      ..writeByte(27)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.name)
      ..writeByte(3)
      ..write(obj.pricesList)
      ..writeByte(4)
      ..write(obj.setCustomPrice)
      ..writeByte(5)
      ..write(obj.discount)
      ..writeByte(6)
      ..write(obj.manageAvailability)
      ..writeByte(7)
      ..write(obj.isAvailable)
      ..writeByte(8)
      ..write(obj.unavailableReason)
      ..writeByte(9)
      ..write(obj.manualBooked)
      ..writeByte(10)
      ..write(obj.unavailablePeriods)
      ..writeByte(11)
      ..write(obj.categories)
      ..writeByte(12)
      ..write(obj.departmentUuids)
      ..writeByte(13)
      ..write(obj.staffUuid)
      ..writeByte(14)
      ..write(obj.staffName)
      ..writeByte(15)
      ..write(obj.createdAt)
      ..writeByte(16)
      ..write(obj.updatedAt)
      ..writeByte(17)
      ..write(obj.attendantUuids)
      ..writeByte(18)
      ..write(obj.imageUrl)
      ..writeByte(19)
      ..write(obj.imageUrls)
      ..writeByte(20)
      ..write(obj.housekeepingStatus)
      ..writeByte(21)
      ..write(obj.ordersRestricted)
      ..writeByte(22)
      ..write(obj.restrictedReason)
      ..writeByte(23)
      ..write(obj.housekeepingUpdatedAt)
      ..writeByte(24)
      ..write(obj.housekeepingReadyAt)
      ..writeByte(25)
      ..write(obj.bookingStartTimeString)
      ..writeByte(26)
      ..write(obj.bookingEndTimeString);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoomClassAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
