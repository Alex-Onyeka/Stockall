// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'temp_service.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ServiceModelAdapter extends TypeAdapter<ServiceModel> {
  @override
  final int typeId = 194;

  @override
  ServiceModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    final bool legacyActive = (fields[23] as bool?) ?? true;
    final bool legacyReqSched = (fields[16] as bool?) ?? false;
    final int? legacyPricingType = fields[13] as int?;
    return ServiceModel(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      name: fields[2] as String,
      description: fields[3] as String?,
      serviceCode: fields[4] as String?,
      image: fields[6] as String?,
      cost: (fields[11] as double?) ?? 0.0,
      price: (fields[12] as double?) ?? 0.0,
      pricingType: legacyPricingType,
      requiresScheduling: legacyReqSched,
      allowDiscount: (fields[22] as bool?) ?? true,
      isActive: legacyActive,
      createdAt: fields[24] as DateTime,
      updatedAt: fields[25] as DateTime,
      startDate: fields[26] as DateTime?,
      end: fields[27] as DateTime?,
      quantity: fields[28] as int?,
      comment: fields[29] as String?,
      status: fields[30] as String?,
      pricingMethod: fields[31] as String?,
      unitName: fields[32] as String?,
      unitPrice: fields[33] as double?,
      enableScheduling: fields[34] as bool?,
      createdByUserId: fields[38] as String?,
      allowedStatusesRaw: (fields[39] as List?)?.cast<dynamic>(),
      categories: (fields[40] as List?)?.cast<String>(),
      departmentUuids: (fields[41] as List?)?.cast<String>(),
      setCustomPrice: fields[42] as bool? ?? false,
      useMultiplePrices: fields[43] as bool? ?? false,
      pricesList: (fields[44] as List?)?.cast<ProductPricesClass>(),
    );
  }

  @override
  void write(BinaryWriter writer, ServiceModel obj) {
    writer
      ..writeByte(30)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.name)
      ..writeByte(3)
      ..write(obj.description)
      ..writeByte(4)
      ..write(obj.serviceCode)
      ..writeByte(6)
      ..write(obj.image)
      ..writeByte(11)
      ..write(obj.cost)
      ..writeByte(12)
      ..write(obj.price)
      ..writeByte(13)
      ..write(obj.pricingType)
      ..writeByte(16)
      ..write(obj.requiresScheduling)
      ..writeByte(22)
      ..write(obj.allowDiscount)
      ..writeByte(23)
      ..write(obj.isActive)
      ..writeByte(24)
      ..write(obj.createdAt)
      ..writeByte(25)
      ..write(obj.updatedAt)
      ..writeByte(26)
      ..write(obj.startDate)
      ..writeByte(27)
      ..write(obj.end)
      ..writeByte(28)
      ..write(obj.quantity)
      ..writeByte(29)
      ..write(obj.comment)
      ..writeByte(30)
      ..write(obj.status)
      ..writeByte(31)
      ..write(obj.pricingMethod)
      ..writeByte(32)
      ..write(obj.unitName)
      ..writeByte(33)
      ..write(obj.unitPrice)
      ..writeByte(34)
      ..write(obj.enableScheduling)
      ..writeByte(38)
      ..write(obj.createdByUserId)
      ..writeByte(39)
      ..write(obj.allowedStatusesRaw)
      ..writeByte(40)
      ..write(obj.categories)
      ..writeByte(41)
      ..write(obj.departmentUuids)
      ..writeByte(42)
      ..write(obj.setCustomPrice)
      ..writeByte(43)
      ..write(obj.useMultiplePrices)
      ..writeByte(44)
      ..write(obj.pricesList);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
