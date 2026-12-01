// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'service_record.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ServiceRecordModelAdapter extends TypeAdapter<ServiceRecordModel> {
  @override
  final int typeId = 162;

  @override
  ServiceRecordModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ServiceRecordModel(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      createdAt: fields[2] as DateTime,
      updatedAt: fields[3] as DateTime,
      userId: fields[4] as String?,
      userName: fields[5] as String?,
      departmentId: fields[6] as String?,
      departmentName: fields[7] as String?,
      customerId: fields[8] as String?,
      customerName: fields[9] as String?,
      subtotal: (fields[10] as double?) ?? 0.0,
      discount: (fields[11] as double?) ?? 0.0,
      discountedAmount: (fields[12] as double?) ?? 0.0,
      vat: (fields[13] as double?) ?? 0.0,
      totalAmount: (fields[14] as double?) ?? 0.0,
      totalCost: (fields[15] as double?) ?? 0.0,
      profit: (fields[16] as double?) ?? 0.0,
      margin: (fields[17] as double?) ?? 0.0,
      amountPaid: (fields[18] as double?) ?? 0.0,
      balance: (fields[19] as double?) ?? 0.0,
      paymentMethod: (fields[20] as int?) ?? 0,
      paymentStatus: (fields[21] as int?) ?? 0,
      serviceStatus: fields[22] as int?,
      itemCount: (fields[23] as int?) ?? 0,
      comment: fields[24] as String?,
      paymentRecordsRaw: (fields[25] as List?)?.cast<dynamic>(),
      itemsRaw: (fields[26] as List?)?.cast<dynamic>(),
      transactionStatus: fields[27] as String?,
      scheduledStart: fields[28] as DateTime?,
      scheduledEnd: fields[29] as DateTime?,
      assignedStaffType: fields[30] as String?,
      assignedUserId: fields[31] as String?,
      assignedSubStaffUuid: fields[32] as String?,
      assignedStaffName: fields[33] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, ServiceRecordModel obj) {
    writer
      ..writeByte(34)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.createdAt)
      ..writeByte(3)
      ..write(obj.updatedAt)
      ..writeByte(4)
      ..write(obj.userId)
      ..writeByte(5)
      ..write(obj.userName)
      ..writeByte(6)
      ..write(obj.departmentId)
      ..writeByte(7)
      ..write(obj.departmentName)
      ..writeByte(8)
      ..write(obj.customerId)
      ..writeByte(9)
      ..write(obj.customerName)
      ..writeByte(10)
      ..write(obj.subtotal)
      ..writeByte(11)
      ..write(obj.discount)
      ..writeByte(12)
      ..write(obj.discountedAmount)
      ..writeByte(13)
      ..write(obj.vat)
      ..writeByte(14)
      ..write(obj.totalAmount)
      ..writeByte(15)
      ..write(obj.totalCost)
      ..writeByte(16)
      ..write(obj.profit)
      ..writeByte(17)
      ..write(obj.margin)
      ..writeByte(18)
      ..write(obj.amountPaid)
      ..writeByte(19)
      ..write(obj.balance)
      ..writeByte(20)
      ..write(obj.paymentMethod)
      ..writeByte(21)
      ..write(obj.paymentStatus)
      ..writeByte(22)
      ..write(obj.serviceStatus)
      ..writeByte(23)
      ..write(obj.itemCount)
      ..writeByte(24)
      ..write(obj.comment)
      ..writeByte(25)
      ..write(obj.paymentRecordsRaw)
      ..writeByte(26)
      ..write(obj.itemsRaw)
      ..writeByte(27)
      ..write(obj.transactionStatus)
      ..writeByte(28)
      ..write(obj.scheduledStart)
      ..writeByte(29)
      ..write(obj.scheduledEnd)
      ..writeByte(30)
      ..write(obj.assignedStaffType)
      ..writeByte(31)
      ..write(obj.assignedUserId)
      ..writeByte(32)
      ..write(obj.assignedSubStaffUuid)
      ..writeByte(33)
      ..write(obj.assignedStaffName);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceRecordModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
