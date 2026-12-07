// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'temp_product_class.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TempProductClassAdapter extends TypeAdapter<TempProductClass> {
  @override
  final int typeId = 5;

  @override
  TempProductClass read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TempProductClass(
      id: fields[0] as int?,
      name: fields[1] as String,
      brand: fields[3] as String?,
      category: fields[5] as String?,
      barcode: fields[6] as String?,
      unit: fields[7] as String,
      isRefundable: fields[8] as bool,
      color: fields[9] as String?,
      sizeType: fields[10] as String?,
      size: fields[11] as String?,
      costPrice: fields[12] as double,
      sellingPrice: fields[13] as double?,
      discount: fields[14] as double?,
      startDate: fields[15] as DateTime?,
      endDate: fields[16] as DateTime?,
      quantity: fields[17] as double?,
      shopId: fields[2] as int,
      createdAt: fields[4] as DateTime?,
      setCustomPrice: fields[18] as bool,
      departmentName: fields[19] as String?,
      departmentUuid: fields[20] as String?,
      lowQtty: fields[21] as double?,
      expiryDate: fields[22] as DateTime?,
      isManaged: fields[23] as bool,
      updatedAt: fields[24] as DateTime?,
      uuid: fields[25] as String?,
      totalQttyInStorage: fields[26] as int?,
      totalQttyInStorageDouble: fields[27] as double?,
      groupUnit: fields[28] as String?,
      qttyPerGroup: fields[29] as double?,
      categoryUuid: fields[30] as String?,
      wholeSalePrice: fields[31] as double?,
      storageUuid: fields[32] as String?,
      categories: (fields[33] as List?)?.cast<String>(),
      useGroupUnit: fields[34] as bool?,
      unitsList: (fields[35] as List?)?.cast<ProductUnitsClass>(),
      pricesList: (fields[36] as List?)?.cast<ProductPricesClass>(),
      widthDimension: fields[37] as double?,
      heightDimension: fields[38] as double?,
      quantityType: fields[39] as int?,
      manageSalesWastage: fields[40] as bool?,
      dimensionUnit: fields[41] as String?,
      dimensionUnitConversion: fields[42] as double?,
      deriveQuantityFromPrice: fields[43] as bool?,
      globalProductId: fields[44] as String?,
      globalDepartmentProductId: fields[45] as String?,
      departmentUuids: (fields[46] as List?)?.cast<String>(),
      imageUrl: fields[47] as String?,
      imageUrls: (fields[48] as List?)?.cast<String>(),
      isGroupProduct: fields[49] as bool?,
      groupProductItems: (fields[50] as List?)?.cast<GroupProductItem>(),
      groupProductUseSumPrice: fields[51] as bool?,
      groupProductShowItems: fields[52] as bool?,
    );
  }

  @override
  void write(BinaryWriter writer, TempProductClass obj) {
    writer
      ..writeByte(53)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.shopId)
      ..writeByte(3)
      ..write(obj.brand)
      ..writeByte(4)
      ..write(obj.createdAt)
      ..writeByte(5)
      ..write(obj.category)
      ..writeByte(6)
      ..write(obj.barcode)
      ..writeByte(7)
      ..write(obj.unit)
      ..writeByte(8)
      ..write(obj.isRefundable)
      ..writeByte(9)
      ..write(obj.color)
      ..writeByte(10)
      ..write(obj.sizeType)
      ..writeByte(11)
      ..write(obj.size)
      ..writeByte(12)
      ..write(obj.costPrice)
      ..writeByte(13)
      ..write(obj.sellingPrice)
      ..writeByte(14)
      ..write(obj.discount)
      ..writeByte(15)
      ..write(obj.startDate)
      ..writeByte(16)
      ..write(obj.endDate)
      ..writeByte(17)
      ..write(obj.quantity)
      ..writeByte(18)
      ..write(obj.setCustomPrice)
      ..writeByte(19)
      ..write(obj.departmentName)
      ..writeByte(20)
      ..write(obj.departmentUuid)
      ..writeByte(21)
      ..write(obj.lowQtty)
      ..writeByte(22)
      ..write(obj.expiryDate)
      ..writeByte(23)
      ..write(obj.isManaged)
      ..writeByte(24)
      ..write(obj.updatedAt)
      ..writeByte(25)
      ..write(obj.uuid)
      ..writeByte(26)
      ..write(obj.totalQttyInStorage)
      ..writeByte(27)
      ..write(obj.totalQttyInStorageDouble)
      ..writeByte(28)
      ..write(obj.groupUnit)
      ..writeByte(29)
      ..write(obj.qttyPerGroup)
      ..writeByte(30)
      ..write(obj.categoryUuid)
      ..writeByte(31)
      ..write(obj.wholeSalePrice)
      ..writeByte(32)
      ..write(obj.storageUuid)
      ..writeByte(33)
      ..write(obj.categories)
      ..writeByte(34)
      ..write(obj.useGroupUnit)
      ..writeByte(35)
      ..write(obj.unitsList)
      ..writeByte(36)
      ..write(obj.pricesList)
      ..writeByte(37)
      ..write(obj.widthDimension)
      ..writeByte(38)
      ..write(obj.heightDimension)
      ..writeByte(39)
      ..write(obj.quantityType)
      ..writeByte(40)
      ..write(obj.manageSalesWastage)
      ..writeByte(41)
      ..write(obj.dimensionUnit)
      ..writeByte(42)
      ..write(obj.dimensionUnitConversion)
      ..writeByte(43)
      ..write(obj.deriveQuantityFromPrice)
      ..writeByte(44)
      ..write(obj.globalProductId)
      ..writeByte(45)
      ..write(obj.globalDepartmentProductId)
      ..writeByte(46)
      ..write(obj.departmentUuids)
      ..writeByte(47)
      ..write(obj.imageUrl)
      ..writeByte(48)
      ..write(obj.imageUrls)
      ..writeByte(49)
      ..write(obj.isGroupProduct)
      ..writeByte(50)
      ..write(obj.groupProductItems)
      ..writeByte(51)
      ..write(obj.groupProductUseSumPrice)
      ..writeByte(52)
      ..write(obj.groupProductShowItems);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TempProductClassAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
