// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ServiceRecordAdapter extends TypeAdapter<ServiceRecord> {
  @override
  final int typeId = 195;

  @override
  ServiceRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ServiceRecord(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      serviceUuid: fields[2] as String,
      serviceName: fields[3] as String,
      customerUuid: fields[4] as String?,
      customerName: fields[5] as String?,
      start: fields[6] as DateTime,
      end: fields[7] as DateTime?,
      endedAt: fields[8] as DateTime?,
      quantity: fields[9] as double,
      unitName: fields[10] as String?,
      ratePriceUuid: fields[11] as String?,
      rateName: fields[12] as String?,
      unitPrice: fields[13] as double,
      isCustomPrice: fields[14] as bool,
      subtotal: fields[15] as double,
      discount: fields[16] as double?,
      discountType: fields[17] as int?,
      amount: fields[18] as double,
      amountPaid: fields[19] as double?,
      serviceStatus: fields[20] as String?,
      cancelledAt: fields[21] as DateTime?,
      cancelReason: fields[22] as String?,
      comment: fields[23] as String?,
      staffId: fields[24] as String?,
      staffName: fields[25] as String?,
      subStaffUuid: fields[26] as String?,
      subStaffName: fields[27] as String?,
      departmentUuid: fields[28] as String?,
      departmentName: fields[29] as String?,
      sessionUuid: fields[30] as String?,
      createdAt: fields[31] as DateTime,
      updatedAt: fields[32] as DateTime?,
      attendantUuid: fields[34] as String?,
      attendantUserId: fields[35] as String?,
      attendantName: fields[36] as String?,
      startedAt: fields[37] as DateTime?,
      noShowAt: fields[38] as DateTime?,
      bufferMinutes: fields[39] as int?,
      customerAdditionalInfo: fields[40] as String?,
      tagNumber: fields[41] as String?,
      intakeNotes: fields[42] as String?,
      extraServicesRaw: (fields[43] as List?)?.cast<dynamic>(),
    );
  }

  @override
  void write(BinaryWriter writer, ServiceRecord obj) {
    writer
      ..writeByte(43)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.serviceUuid)
      ..writeByte(3)
      ..write(obj.serviceName)
      ..writeByte(4)
      ..write(obj.customerUuid)
      ..writeByte(5)
      ..write(obj.customerName)
      ..writeByte(6)
      ..write(obj.start)
      ..writeByte(7)
      ..write(obj.end)
      ..writeByte(8)
      ..write(obj.endedAt)
      ..writeByte(9)
      ..write(obj.quantity)
      ..writeByte(10)
      ..write(obj.unitName)
      ..writeByte(11)
      ..write(obj.ratePriceUuid)
      ..writeByte(12)
      ..write(obj.rateName)
      ..writeByte(13)
      ..write(obj.unitPrice)
      ..writeByte(14)
      ..write(obj.isCustomPrice)
      ..writeByte(15)
      ..write(obj.subtotal)
      ..writeByte(16)
      ..write(obj.discount)
      ..writeByte(17)
      ..write(obj.discountType)
      ..writeByte(18)
      ..write(obj.amount)
      ..writeByte(19)
      ..write(obj.amountPaid)
      ..writeByte(20)
      ..write(obj.serviceStatus)
      ..writeByte(21)
      ..write(obj.cancelledAt)
      ..writeByte(22)
      ..write(obj.cancelReason)
      ..writeByte(23)
      ..write(obj.comment)
      ..writeByte(24)
      ..write(obj.staffId)
      ..writeByte(25)
      ..write(obj.staffName)
      ..writeByte(26)
      ..write(obj.subStaffUuid)
      ..writeByte(27)
      ..write(obj.subStaffName)
      ..writeByte(28)
      ..write(obj.departmentUuid)
      ..writeByte(29)
      ..write(obj.departmentName)
      ..writeByte(30)
      ..write(obj.sessionUuid)
      ..writeByte(31)
      ..write(obj.createdAt)
      ..writeByte(32)
      ..write(obj.updatedAt)
      ..writeByte(34)
      ..write(obj.attendantUuid)
      ..writeByte(35)
      ..write(obj.attendantUserId)
      ..writeByte(36)
      ..write(obj.attendantName)
      ..writeByte(37)
      ..write(obj.startedAt)
      ..writeByte(38)
      ..write(obj.noShowAt)
      ..writeByte(39)
      ..write(obj.bufferMinutes)
      ..writeByte(40)
      ..write(obj.customerAdditionalInfo)
      ..writeByte(41)
      ..write(obj.tagNumber)
      ..writeByte(42)
      ..write(obj.intakeNotes)
      ..writeByte(43)
      ..write(obj.extraServicesRaw);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceRecordAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
