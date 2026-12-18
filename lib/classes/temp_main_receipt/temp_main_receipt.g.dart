// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'temp_main_receipt.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TempMainReceiptAdapter extends TypeAdapter<TempMainReceipt> {
  @override
  final int typeId = 3;

  @override
  TempMainReceipt read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TempMainReceipt(
      id: fields[0] as int?,
      barcode: fields[1] as String?,
      createdAt: fields[2] as DateTime,
      shopId: fields[3] as int,
      staffId: fields[4] as String?,
      staffName: fields[5] as String?,
      customerId: fields[6] as int?,
      customerName: fields[7] as String?,
      paymentMethod: fields[8] as String,
      bank: fields[10] as double,
      cashAlt: fields[9] as double,
      departmentName: fields[11] as String?,
      departmentUuid: fields[12] as int?,
      isInvoice: fields[13] as bool,
      uuid: fields[14] as String?,
      customerUuid: fields[15] as String?,
      generalDiscount: fields[16] as double?,
      fixedDiscount: fields[17] as double?,
      vat: fields[18] as double?,
      originalCost: fields[19] as double?,
      invoiceUuid: fields[20] as String?,
      balance: fields[21] as double?,
      subStaffUuid: fields[22] as String?,
      departmentUuidNew: fields[23] as String?,
      cartName: fields[24] as String?,
      subStaffName: fields[25] as String?,
      comment: fields[26] as String?,
      customerAccount: fields[27] as double?,
      orderUuid: fields[28] as String?,
      salesTypeIndex: fields[29] as int?,
      items: (fields[30] as List?)?.cast<TempProductSaleRecord>(),
      tempItems: (fields[31] as List?)?.cast<TempProductSaleRecord>(),
      paymentEntries: (fields[32] as List?)?.cast<PaymentEntry>(),
      selectedBank: fields[33] as PaymentMethod?,
      bookingUuid: fields[34] as String?,
      roomUuid: fields[35] as String?,
      roomName: fields[36] as String?,
      bookingStart: fields[37] as DateTime?,
      bookingEnd: fields[38] as DateTime?,
      sessionUuid: fields[39] as String?,
      serviceCharge: fields[40] as double?,
      checkoutStaffUuid: fields[41] as String?,
      checkoutStaffName: fields[42] as String?,
      serviceRecordUuid: fields[43] as String?,
      serviceRecordServiceUuid: fields[44] as String?,
      serviceRecordServiceName: fields[45] as String?,
      serviceRecordStart: fields[46] as DateTime?,
      serviceRecordEnd: fields[47] as DateTime?,
      customerPhone: fields[48] as String?,
      customerIdNumber: fields[49] as String?,
      serviceRecordAttendantName: fields[50] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, TempMainReceipt obj) {
    writer
      ..writeByte(51)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.barcode)
      ..writeByte(2)
      ..write(obj.createdAt)
      ..writeByte(3)
      ..write(obj.shopId)
      ..writeByte(4)
      ..write(obj.staffId)
      ..writeByte(5)
      ..write(obj.staffName)
      ..writeByte(6)
      ..write(obj.customerId)
      ..writeByte(7)
      ..write(obj.customerName)
      ..writeByte(8)
      ..write(obj.paymentMethod)
      ..writeByte(9)
      ..write(obj.cashAlt)
      ..writeByte(10)
      ..write(obj.bank)
      ..writeByte(11)
      ..write(obj.departmentName)
      ..writeByte(12)
      ..write(obj.departmentUuid)
      ..writeByte(13)
      ..write(obj.isInvoice)
      ..writeByte(14)
      ..write(obj.uuid)
      ..writeByte(15)
      ..write(obj.customerUuid)
      ..writeByte(16)
      ..write(obj.generalDiscount)
      ..writeByte(17)
      ..write(obj.fixedDiscount)
      ..writeByte(18)
      ..write(obj.vat)
      ..writeByte(19)
      ..write(obj.originalCost)
      ..writeByte(20)
      ..write(obj.invoiceUuid)
      ..writeByte(21)
      ..write(obj.balance)
      ..writeByte(22)
      ..write(obj.subStaffUuid)
      ..writeByte(23)
      ..write(obj.departmentUuidNew)
      ..writeByte(24)
      ..write(obj.cartName)
      ..writeByte(25)
      ..write(obj.subStaffName)
      ..writeByte(26)
      ..write(obj.comment)
      ..writeByte(27)
      ..write(obj.customerAccount)
      ..writeByte(28)
      ..write(obj.orderUuid)
      ..writeByte(29)
      ..write(obj.salesTypeIndex)
      ..writeByte(30)
      ..write(obj.items)
      ..writeByte(31)
      ..write(obj.tempItems)
      ..writeByte(32)
      ..write(obj.paymentEntries)
      ..writeByte(33)
      ..write(obj.selectedBank)
      ..writeByte(34)
      ..write(obj.bookingUuid)
      ..writeByte(35)
      ..write(obj.roomUuid)
      ..writeByte(36)
      ..write(obj.roomName)
      ..writeByte(37)
      ..write(obj.bookingStart)
      ..writeByte(38)
      ..write(obj.bookingEnd)
      ..writeByte(39)
      ..write(obj.sessionUuid)
      ..writeByte(40)
      ..write(obj.serviceCharge)
      ..writeByte(41)
      ..write(obj.checkoutStaffUuid)
      ..writeByte(42)
      ..write(obj.checkoutStaffName)
      ..writeByte(43)
      ..write(obj.serviceRecordUuid)
      ..writeByte(44)
      ..write(obj.serviceRecordServiceUuid)
      ..writeByte(45)
      ..write(obj.serviceRecordServiceName)
      ..writeByte(46)
      ..write(obj.serviceRecordStart)
      ..writeByte(47)
      ..write(obj.serviceRecordEnd)
      ..writeByte(48)
      ..write(obj.customerPhone)
      ..writeByte(49)
      ..write(obj.customerIdNumber)
      ..writeByte(50)
      ..write(obj.serviceRecordAttendantName);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TempMainReceiptAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
