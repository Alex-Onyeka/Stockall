// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'booking_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class BookingRecordAdapter
    extends TypeAdapter<BookingRecord> {
  @override
  final int typeId = 180;

  @override
  BookingRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++)
        reader.readByte(): reader.read(),
    };
    return BookingRecord(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      roomUuid: fields[2] as String,
      roomName: fields[3] as String,
      customerUuid: fields[4] as String?,
      customerName: fields[5] as String?,
      start: fields[6] as DateTime,
      end: fields[7] as DateTime,
      bookingType: fields[8] as int,
      billedHours: fields[9] as int,
      rateUnit: fields[10] as int?,
      ratePriceUuid: fields[11] as String?,
      rateName: fields[12] as String?,
      rateValue: fields[13] as double?,
      isCustomRate: fields[14] as bool,
      subtotal: fields[15] as double,
      discount: fields[16] as double?,
      isCustomAmount: fields[17] as bool,
      amount: fields[18] as double,
      status: fields[19] as int,
      cancelledAt: fields[20] as DateTime?,
      cancelReason: fields[21] as String?,
      comment: fields[22] as String?,
      staffId: fields[23] as String?,
      staffName: fields[24] as String?,
      departmentUuid: fields[25] as String?,
      departmentName: fields[26] as String?,
      createdAt: fields[27] as DateTime,
      updatedAt: fields[28] as DateTime?,
      amountPaid: fields[29] as double?,
      discountType: fields[30] as int?,
      roomServices:
          (fields[31] as List?)?.cast<BookingRoomService>(),
      checkedInAt: fields[32] as DateTime?,
      sessionUuid: fields[33] as String?,
      checkedOutAt: fields[34] as DateTime?,
      overstayMinutes: fields[35] as int?,
      overstayAmount: fields[36] as double?,
      billingMode: fields[37] as int?,
      customerPhone: fields[38] as String?,
      customerIdNumber: fields[39] as String?,
      extraHoursCustomAmount: fields[40] as double?,
      lateCheckOutBillingMode: fields[41] as int?,
      lateCheckOutCustomAmount: fields[42] as double?,
      customerAdditionalInfo: fields[43] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, BookingRecord obj) {
    writer
      ..writeByte(44)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.roomUuid)
      ..writeByte(3)
      ..write(obj.roomName)
      ..writeByte(4)
      ..write(obj.customerUuid)
      ..writeByte(5)
      ..write(obj.customerName)
      ..writeByte(6)
      ..write(obj.start)
      ..writeByte(7)
      ..write(obj.end)
      ..writeByte(8)
      ..write(obj.bookingType)
      ..writeByte(9)
      ..write(obj.billedHours)
      ..writeByte(10)
      ..write(obj.rateUnit)
      ..writeByte(11)
      ..write(obj.ratePriceUuid)
      ..writeByte(12)
      ..write(obj.rateName)
      ..writeByte(13)
      ..write(obj.rateValue)
      ..writeByte(14)
      ..write(obj.isCustomRate)
      ..writeByte(15)
      ..write(obj.subtotal)
      ..writeByte(16)
      ..write(obj.discount)
      ..writeByte(17)
      ..write(obj.isCustomAmount)
      ..writeByte(18)
      ..write(obj.amount)
      ..writeByte(19)
      ..write(obj.status)
      ..writeByte(20)
      ..write(obj.cancelledAt)
      ..writeByte(21)
      ..write(obj.cancelReason)
      ..writeByte(22)
      ..write(obj.comment)
      ..writeByte(23)
      ..write(obj.staffId)
      ..writeByte(24)
      ..write(obj.staffName)
      ..writeByte(25)
      ..write(obj.departmentUuid)
      ..writeByte(26)
      ..write(obj.departmentName)
      ..writeByte(27)
      ..write(obj.createdAt)
      ..writeByte(28)
      ..write(obj.updatedAt)
      ..writeByte(29)
      ..write(obj.amountPaid)
      ..writeByte(30)
      ..write(obj.discountType)
      ..writeByte(31)
      ..write(obj.roomServices)
      ..writeByte(32)
      ..write(obj.checkedInAt)
      ..writeByte(33)
      ..write(obj.sessionUuid)
      ..writeByte(34)
      ..write(obj.checkedOutAt)
      ..writeByte(35)
      ..write(obj.overstayMinutes)
      ..writeByte(36)
      ..write(obj.overstayAmount)
      ..writeByte(37)
      ..write(obj.billingMode)
      ..writeByte(38)
      ..write(obj.customerPhone)
      ..writeByte(39)
      ..write(obj.customerIdNumber)
      ..writeByte(40)
      ..write(obj.extraHoursCustomAmount)
      ..writeByte(41)
      ..write(obj.lateCheckOutBillingMode)
      ..writeByte(42)
      ..write(obj.lateCheckOutCustomAmount)
      ..writeByte(43)
      ..write(obj.customerAdditionalInfo);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BookingRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
