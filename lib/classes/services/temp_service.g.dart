// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'temp_service.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class ServiceModelAdapter extends TypeAdapter<ServiceModel> {
  @override
  final int typeId = 155;

  @override
  ServiceModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return ServiceModel(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      name: fields[2] as String,
      description: fields[3] as String?,
      serviceCode: fields[4] as String?,
      category: fields[5] as String?,
      image: fields[6] as String?,
      staffId: fields[7] as String?,
      staffName: fields[8] as String?,
      departmentId: fields[9] as String?,
      departmentName: fields[10] as String?,
      cost: fields[11] as double,
      price: fields[12] as double,
      pricingType: fields[13] as int,
      duration: fields[14] as int,
      durationUnit: fields[15] as int,
      requiresScheduling: fields[16] as bool,
      allowOverlapping: fields[17] as bool,
      locationType: fields[18] as int,
      location: fields[19] as String?,
      address: fields[20] as String?,
      isTaxable: fields[21] as bool,
      allowDiscount: fields[22] as bool,
      isActive: fields[23] as bool,
      createdAt: fields[24] as DateTime,
      updatedAt: fields[25] as DateTime,
      startDate: fields[26] as DateTime?,
      end: fields[27] as DateTime?,
      quantity: fields[28] as int?,
      comment: fields[29] as String?,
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
      ..writeByte(5)
      ..write(obj.category)
      ..writeByte(6)
      ..write(obj.image)
      ..writeByte(7)
      ..write(obj.staffId)
      ..writeByte(8)
      ..write(obj.staffName)
      ..writeByte(9)
      ..write(obj.departmentId)
      ..writeByte(10)
      ..write(obj.departmentName)
      ..writeByte(11)
      ..write(obj.cost)
      ..writeByte(12)
      ..write(obj.price)
      ..writeByte(13)
      ..write(obj.pricingType)
      ..writeByte(14)
      ..write(obj.duration)
      ..writeByte(15)
      ..write(obj.durationUnit)
      ..writeByte(16)
      ..write(obj.requiresScheduling)
      ..writeByte(17)
      ..write(obj.allowOverlapping)
      ..writeByte(18)
      ..write(obj.locationType)
      ..writeByte(19)
      ..write(obj.location)
      ..writeByte(20)
      ..write(obj.address)
      ..writeByte(21)
      ..write(obj.isTaxable)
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
      ..write(obj.comment);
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
