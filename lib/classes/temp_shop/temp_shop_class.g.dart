// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'temp_shop_class.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class TempShopClassAdapter extends TypeAdapter<TempShopClass> {
  @override
  final int typeId = 7;

  @override
  TempShopClass read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return TempShopClass(
      shopId: fields[0] as int?,
      createdAt: fields[1] as DateTime,
      userId: fields[2] as String,
      email: fields[3] as String?,
      name: fields[4] as String,
      state: fields[5] as String?,
      city: fields[7] as String?,
      shopAddress: fields[8] as String?,
      categories: (fields[9] as List?)?.cast<String>(),
      colors: (fields[10] as List?)?.cast<String>(),
      country: fields[6] as String?,
      activeEmployee: fields[12] as String?,
      phoneNumber: fields[11] as String?,
      employees: (fields[13] as List?)?.cast<String>(),
      refCode: fields[14] as String?,
      currency: fields[15] as String,
      updateNumber: fields[16] as int?,
      isVerified: fields[17] as bool,
      printType: fields[18] as int?,
      language: fields[19] as String?,
      updatedAt: fields[20] as DateTime?,
      instaHandle: fields[23] as String?,
      faceBookHandle: fields[24] as String?,
      showEmail: fields[25] as bool?,
      showAddress: fields[27] as bool?,
      showFacebookDown: fields[29] as bool?,
      showInstaDown: fields[28] as bool?,
      showFirst: fields[30] as bool?,
      showSecond: fields[31] as bool?,
      showThird: fields[32] as bool?,
      showPhone: fields[26] as bool?,
      showFacebookTop: fields[34] as bool?,
      showInstaTop: fields[33] as bool?,
      showShopName: fields[36] as bool?,
      bottomText: fields[35] as String?,
      logoUrl: fields[37] as String?,
      imageHeight: fields[38] as int?,
      imageWidth: fields[39] as int?,
      isHeadQuarters: fields[40] as bool?,
      percentDiscount: fields[41] as double?,
      fixedDiscount: fields[42] as double?,
      isAllowedBySubscription: fields[43] as bool?,
      applyVAT: fields[44] as bool?,
      manageInventoryStorage: fields[45] as bool?,
      bulkSale: fields[46] as bool?,
      wholeSale: fields[48] as bool?,
      manageDepartments: fields[49] as bool?,
      printSalesDocket: fields[50] as bool?,
      closeSaleTimeString: fields[52] as String?,
      closeSaleTime: fields[51] as TimeOfDay?,
      trackCart: fields[53] as bool?,
      accessPin: fields[54] as String?,
      accessPinExpiresAt: fields[62] as DateTime?,
      manageProductions: fields[55] as bool?,
      manageProductionsStorage: fields[56] as bool?,
      manageProductionItems: fields[57] as bool?,
      customerPercentageReward: fields[59] as double?,
      manageCustomerReward: fields[58] as bool?,
      manageCustomerAccount: fields[60] as bool?,
      customPaymentMethods: (fields[61] as List?)?.cast<PaymentMethod>(),
      useItemImages: fields[63] as bool?,
      manageHotel: fields[64] as bool?,
      bookingStartTimeString: fields[65] as String?,
      bookingEndTimeString: fields[66] as String?,
      roomCleaningMinutes: fields[67] as int?,
      enableBusinessSessions: fields[68] as bool?,
      businessOpenRule: fields[69] as String?,
      businessCloseRule: fields[70] as String?,
      autoOpenTimeString: fields[71] as String?,
      autoCloseTimeString: fields[72] as String?,
      sessionControlledRecords: (fields[73] as List?)?.cast<String>(),
      useServiceCharge: fields[74] as bool?,
      serviceChargePercent: fields[75] as double?,
      departmentSessionSchedules: (fields[76] as Map?)?.cast<String, dynamic>(),
      manageOnlineCart: fields[77] as bool?,
      allowCloseWithOpenCarts: fields[78] as bool?,
      sessionPerDepartment: fields[79] as bool?,
      manageServices: fields[80] as bool?,
      overstayGraceMinutes: fields[81] as int?,
      cartPinRules: (fields[82] as Map?)?.cast<String, String>(),
      manageBookingsUnderDepartment: fields[83] as bool?,
      defaultEarlyCheckInBillingMode: fields[84] as int?,
      defaultEarlyCheckInCustomAmount: fields[85] as double?,
      defaultLateCheckOutBillingMode: fields[86] as int?,
      defaultLateCheckOutCustomAmount: fields[87] as double?,
      manageCustomersUnderDepartment: fields[88] as bool?,
      roomChangeBillingPolicy: fields[89] as int?,
    );
  }

  @override
  void write(BinaryWriter writer, TempShopClass obj) {
    writer
      ..writeByte(87)
      ..writeByte(0)
      ..write(obj.shopId)
      ..writeByte(1)
      ..write(obj.createdAt)
      ..writeByte(2)
      ..write(obj.userId)
      ..writeByte(3)
      ..write(obj.email)
      ..writeByte(4)
      ..write(obj.name)
      ..writeByte(5)
      ..write(obj.state)
      ..writeByte(6)
      ..write(obj.country)
      ..writeByte(7)
      ..write(obj.city)
      ..writeByte(8)
      ..write(obj.shopAddress)
      ..writeByte(9)
      ..write(obj.categories)
      ..writeByte(10)
      ..write(obj.colors)
      ..writeByte(11)
      ..write(obj.phoneNumber)
      ..writeByte(12)
      ..write(obj.activeEmployee)
      ..writeByte(13)
      ..write(obj.employees)
      ..writeByte(14)
      ..write(obj.refCode)
      ..writeByte(15)
      ..write(obj.currency)
      ..writeByte(16)
      ..write(obj.updateNumber)
      ..writeByte(17)
      ..write(obj.isVerified)
      ..writeByte(18)
      ..write(obj.printType)
      ..writeByte(19)
      ..write(obj.language)
      ..writeByte(20)
      ..write(obj.updatedAt)
      ..writeByte(23)
      ..write(obj.instaHandle)
      ..writeByte(24)
      ..write(obj.faceBookHandle)
      ..writeByte(25)
      ..write(obj.showEmail)
      ..writeByte(26)
      ..write(obj.showPhone)
      ..writeByte(27)
      ..write(obj.showAddress)
      ..writeByte(28)
      ..write(obj.showInstaDown)
      ..writeByte(29)
      ..write(obj.showFacebookDown)
      ..writeByte(30)
      ..write(obj.showFirst)
      ..writeByte(31)
      ..write(obj.showSecond)
      ..writeByte(32)
      ..write(obj.showThird)
      ..writeByte(33)
      ..write(obj.showInstaTop)
      ..writeByte(34)
      ..write(obj.showFacebookTop)
      ..writeByte(35)
      ..write(obj.bottomText)
      ..writeByte(36)
      ..write(obj.showShopName)
      ..writeByte(37)
      ..write(obj.logoUrl)
      ..writeByte(38)
      ..write(obj.imageHeight)
      ..writeByte(39)
      ..write(obj.imageWidth)
      ..writeByte(40)
      ..write(obj.isHeadQuarters)
      ..writeByte(41)
      ..write(obj.percentDiscount)
      ..writeByte(42)
      ..write(obj.fixedDiscount)
      ..writeByte(43)
      ..write(obj.isAllowedBySubscription)
      ..writeByte(44)
      ..write(obj.applyVAT)
      ..writeByte(45)
      ..write(obj.manageInventoryStorage)
      ..writeByte(46)
      ..write(obj.bulkSale)
      ..writeByte(48)
      ..write(obj.wholeSale)
      ..writeByte(49)
      ..write(obj.manageDepartments)
      ..writeByte(50)
      ..write(obj.printSalesDocket)
      ..writeByte(51)
      ..write(obj.closeSaleTime)
      ..writeByte(52)
      ..write(obj.closeSaleTimeString)
      ..writeByte(53)
      ..write(obj.trackCart)
      ..writeByte(54)
      ..write(obj.accessPin)
      ..writeByte(62)
      ..write(obj.accessPinExpiresAt)
      ..writeByte(55)
      ..write(obj.manageProductions)
      ..writeByte(56)
      ..write(obj.manageProductionsStorage)
      ..writeByte(57)
      ..write(obj.manageProductionItems)
      ..writeByte(58)
      ..write(obj.manageCustomerReward)
      ..writeByte(59)
      ..write(obj.customerPercentageReward)
      ..writeByte(60)
      ..write(obj.manageCustomerAccount)
      ..writeByte(61)
      ..write(obj.customPaymentMethods)
      ..writeByte(63)
      ..write(obj.useItemImages)
      ..writeByte(64)
      ..write(obj.manageHotel)
      ..writeByte(65)
      ..write(obj.bookingStartTimeString)
      ..writeByte(66)
      ..write(obj.bookingEndTimeString)
      ..writeByte(67)
      ..write(obj.roomCleaningMinutes)
      ..writeByte(68)
      ..write(obj.enableBusinessSessions)
      ..writeByte(69)
      ..write(obj.businessOpenRule)
      ..writeByte(70)
      ..write(obj.businessCloseRule)
      ..writeByte(71)
      ..write(obj.autoOpenTimeString)
      ..writeByte(72)
      ..write(obj.autoCloseTimeString)
      ..writeByte(73)
      ..write(obj.sessionControlledRecords)
      ..writeByte(74)
      ..write(obj.useServiceCharge)
      ..writeByte(75)
      ..write(obj.serviceChargePercent)
      ..writeByte(76)
      ..write(obj.departmentSessionSchedules)
      ..writeByte(77)
      ..write(obj.manageOnlineCart)
      ..writeByte(78)
      ..write(obj.allowCloseWithOpenCarts)
      ..writeByte(79)
      ..write(obj.sessionPerDepartment)
      ..writeByte(80)
      ..write(obj.manageServices)
      ..writeByte(81)
      ..write(obj.overstayGraceMinutes)
      ..writeByte(82)
      ..write(obj.cartPinRules)
      ..writeByte(83)
      ..write(obj.manageBookingsUnderDepartment)
      ..writeByte(84)
      ..write(obj.defaultEarlyCheckInBillingMode)
      ..writeByte(85)
      ..write(obj.defaultEarlyCheckInCustomAmount)
      ..writeByte(86)
      ..write(obj.defaultLateCheckOutBillingMode)
      ..writeByte(87)
      ..write(obj.defaultLateCheckOutCustomAmount)
      ..writeByte(88)
      ..write(obj.manageCustomersUnderDepartment)
      ..writeByte(89)
      ..write(obj.roomChangeBillingPolicy);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TempShopClassAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
