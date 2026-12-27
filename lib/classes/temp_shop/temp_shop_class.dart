import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';

part 'temp_shop_class.g.dart';

@HiveType(typeId: 7)
class TempShopClass {
  @HiveField(0)
  final int? shopId;

  @HiveField(1)
  final DateTime createdAt;

  @HiveField(2)
  String userId;

  @HiveField(3)
  String? email;

  @HiveField(4)
  String name;

  @HiveField(5)
  String? state;

  @HiveField(6)
  String? country;

  @HiveField(7)
  String? city;

  @HiveField(8)
  String? shopAddress;

  @HiveField(9)
  List<String>? categories;

  @HiveField(10)
  List<String>? colors;

  @HiveField(11)
  String? phoneNumber;

  @HiveField(12)
  String? activeEmployee;

  @HiveField(13)
  List<String>? employees;

  @HiveField(14)
  String? refCode;

  @HiveField(15)
  String currency;

  @HiveField(16)
  int? updateNumber;

  @HiveField(17)
  bool isVerified;

  @HiveField(18)
  int? printType;

  @HiveField(19)
  String? language;

  @HiveField(20)
  DateTime? updatedAt;

  @HiveField(23)
  String? instaHandle;

  @HiveField(24)
  String? faceBookHandle;

  @HiveField(25)
  bool? showEmail;

  @HiveField(26)
  bool? showPhone;

  @HiveField(27)
  bool? showAddress;

  @HiveField(28)
  bool? showInstaDown;

  @HiveField(29)
  bool? showFacebookDown;

  @HiveField(30)
  bool? showFirst;

  @HiveField(31)
  bool? showSecond;

  @HiveField(32)
  bool? showThird;

  @HiveField(33)
  bool? showInstaTop;

  @HiveField(34)
  bool? showFacebookTop;

  @HiveField(35)
  String? bottomText;

  @HiveField(36)
  bool? showShopName;

  @HiveField(37)
  String? logoUrl;

  @HiveField(38)
  int? imageHeight;

  @HiveField(39)
  int? imageWidth;

  @HiveField(40)
  bool? isHeadQuarters;

  @HiveField(41)
  double? percentDiscount;

  @HiveField(42)
  double? fixedDiscount;

  @HiveField(43)
  bool? isAllowedBySubscription;

  @HiveField(44)
  bool? applyVAT;

  @HiveField(45)
  bool? manageInventoryStorage;

  @HiveField(46)
  bool? bulkSale;

  // @HiveField(47)
  // bool? useGroupUnit;

  @HiveField(48)
  bool? wholeSale;

  @HiveField(49)
  bool? manageDepartments;

  @HiveField(50)
  bool? printSalesDocket;

  @HiveField(51)
  TimeOfDay? closeSaleTime;

  @HiveField(52)
  String? closeSaleTimeString;

  @HiveField(53)
  bool? trackCart;

  @HiveField(54)
  String? accessPin;

  @HiveField(62)
  DateTime? accessPinExpiresAt;

  bool get isAccessPinValid =>
      accessPin != null &&
      accessPin!.isNotEmpty &&
      accessPinExpiresAt != null &&
      DateTime.now().isBefore(accessPinExpiresAt!);

  static Map<String, dynamic>? accessPinToJson(
    String? pin,
    DateTime? expiresAt,
  ) {
    if (pin == null || pin.isEmpty) return null;
    return {
      'pin': pin,
      'expires_at': expiresAt?.toUtc().toIso8601String(),
    };
  }

  @HiveField(55)
  bool? manageProductions;

  @HiveField(56)
  bool? manageProductionsStorage;

  @HiveField(57)
  bool? manageProductionItems;

  @HiveField(58)
  bool? manageCustomerReward;

  @HiveField(59)
  double? customerPercentageReward;

  @HiveField(60)
  bool? manageCustomerAccount;

  @HiveField(61)
  List<PaymentMethod>? customPaymentMethods;

  @HiveField(63)
  bool? useItemImages;

  // Field 62 is accessPinExpiresAt; field 80 is manageServices.
  @HiveField(64)
  bool? manageHotel;

  @HiveField(65)
  String? bookingStartTimeString;

  @HiveField(66)
  String? bookingEndTimeString;

  // Minutes after check-out before room switches from Cleaning to Ready.
  // Null means manual; new/unset shops default to 15 in DB migration.
  @HiveField(67)
  int? roomCleaningMinutes;

  @HiveField(68)
  bool? enableBusinessSessions;

  /// 'manual', 'autoImmediate', or 'autoScheduled'
  @HiveField(69)
  String? businessOpenRule;

  /// 'manual' or 'autoScheduled'
  @HiveField(70)
  String? businessCloseRule;

  /// HH:mm string when businessOpenRule == 'autoScheduled'
  @HiveField(71)
  String? autoOpenTimeString;

  /// HH:mm string when businessCloseRule == 'autoScheduled'
  @HiveField(72)
  String? autoCloseTimeString;

  /// Record type keys controlled by business sessions (null = all controlled).
  @HiveField(73)
  List<String>? sessionControlledRecords;

  @HiveField(74)
  bool? useServiceCharge;

  @HiveField(75)
  double? serviceChargePercent;

  /// Optional per-department open/close schedule overrides keyed by deptUuid.
  @HiveField(76)
  Map<String, dynamic>? departmentSessionSchedules;

  @HiveField(77)
  bool? manageOnlineCart;

  @HiveField(78)
  bool? allowCloseWithOpenCarts;

  @HiveField(79)
  bool? sessionPerDepartment;

  @HiveField(80)
  bool? manageServices;

  /// Overstay grace period in minutes after booking end. Null or <= 0 means no
  /// grace period (disabled).
  @HiveField(81)
  int? overstayGraceMinutes;

  /// Per-action PIN rules when Manage Cart Operations (trackCart) is enabled.
  /// Maps activity key -> 'none' | 'active_staff' | 'admin'.
  @HiveField(82)
  Map<String, String>? cartPinRules;

  /// Rooms > Manage Room Settings > Manage Bookings Under Department.
  /// Null or true: a booking belongs to the department it was made in
  /// and follows the department rules. False: bookings belong to no
  /// department and every staff member sees them all.
  @HiveField(83)
  bool? manageBookingsUnderDepartment;

  /// Default FullTimeBillingMode for early check-in / late check-out bookings.
  /// Null or 0 = Charge Extra Day (roundUp).
  @HiveField(84)
  int? defaultEarlyCheckInBillingMode;

  /// Default custom extra-hours amount when
  /// defaultEarlyCheckInBillingMode == FullTimeBillingMode.customAmount.
  @HiveField(85)
  double? defaultEarlyCheckInCustomAmount;

  /// Default FullTimeBillingMode for late check-out / overstay bookings.
  /// Null or 0 = Charge Extra Day (roundUp).
  @HiveField(86)
  int? defaultLateCheckOutBillingMode;

  /// Default custom extra-hours amount when
  /// defaultLateCheckOutBillingMode == FullTimeBillingMode.customAmount.
  @HiveField(87)
  double? defaultLateCheckOutCustomAmount;

  /// Customers > Customer Settings > Manage Customers Under Department.
  /// Null or true: customers belong to departments and follow department
  /// visibility rules. False: customers are general across all departments,
  /// and Customer Details displays all of a customer's records regardless
  /// of department.
  @HiveField(88)
  bool? manageCustomersUnderDepartment;

  /// Rooms > Room Settings > Room Change Billing Policy.
  /// Null or 0 = Let staff choose during room change,
  /// 1 = Always Simple Room Swap, 2 = Always Split Billing.
  @HiveField(89)
  int? roomChangeBillingPolicy;

  TempShopClass({
    this.shopId,
    required this.createdAt,
    required this.userId,
    this.email,
    required this.name,
    this.state,
    this.city,
    this.shopAddress,
    this.categories,
    this.colors,
    this.country,
    this.activeEmployee,
    this.phoneNumber,
    this.employees,
    this.refCode,
    required this.currency,
    this.updateNumber,
    required this.isVerified,
    this.printType,
    this.language,
    this.updatedAt,
    // this.plan,
    // this.nextPayment,
    this.instaHandle,
    this.faceBookHandle,
    this.showEmail = true,
    this.showAddress = false,
    this.showFacebookDown = false,
    this.showInstaDown = false,
    this.showFirst = true,
    this.showSecond = true,
    this.showThird = true,
    this.showPhone = false,
    this.showFacebookTop = false,
    this.showInstaTop = false,
    this.showShopName = true,
    this.bottomText,
    this.logoUrl,
    this.imageHeight,
    this.imageWidth,
    this.isHeadQuarters,
    this.percentDiscount,
    this.fixedDiscount,
    this.isAllowedBySubscription,
    this.applyVAT,
    required this.manageInventoryStorage,
    this.bulkSale,
    // required this.useGroupUnit,
    required this.wholeSale,
    required this.manageDepartments,
    required this.printSalesDocket,
    required this.closeSaleTimeString,
    this.closeSaleTime,
    required this.trackCart,
    required this.accessPin,
    this.accessPinExpiresAt,
    required this.manageProductions,
    required this.manageProductionsStorage,
    required this.manageProductionItems,
    required this.customerPercentageReward,
    required this.manageCustomerReward,
    required this.manageCustomerAccount,
    this.customPaymentMethods,
    this.useItemImages,
    this.manageHotel,
    this.bookingStartTimeString,
    this.bookingEndTimeString,
    this.roomCleaningMinutes = 15,
    this.enableBusinessSessions,
    this.businessOpenRule,
    this.businessCloseRule,
    this.autoOpenTimeString,
    this.autoCloseTimeString,
    this.sessionControlledRecords,
    this.useServiceCharge,
    this.serviceChargePercent,
    this.departmentSessionSchedules,
    this.manageOnlineCart,
    this.allowCloseWithOpenCarts,
    this.sessionPerDepartment,
    this.manageServices,
    this.overstayGraceMinutes,
    this.cartPinRules,
    this.manageBookingsUnderDepartment,
    this.defaultEarlyCheckInBillingMode,
    this.defaultEarlyCheckInCustomAmount,
    this.defaultLateCheckOutBillingMode,
    this.defaultLateCheckOutCustomAmount,
    this.manageCustomersUnderDepartment,
    this.roomChangeBillingPolicy,
  });

  int get effectiveRoomChangeBillingPolicy =>
      roomChangeBillingPolicy ?? 0;

  int get effectiveDefaultEarlyCheckInBillingMode =>
      defaultEarlyCheckInBillingMode ?? 0;

  int get effectiveDefaultLateCheckOutBillingMode =>
      defaultLateCheckOutBillingMode ?? 0;

  int get effectiveOverstayGraceMinutes =>
      (overstayGraceMinutes != null && overstayGraceMinutes! > 0)
          ? overstayGraceMinutes!
          : 0;

  double get effectiveServiceChargePercent =>
      (useServiceCharge == true && (serviceChargePercent ?? 0) > 0)
          ? serviceChargePercent!
          : 0.0;

  bool get isBusinessSessionsEnabled => enableBusinessSessions ?? false;

  bool get isPerDepartmentSessions =>
      manageDepartments == true && (sessionPerDepartment ?? true);

  // Bookings follow the department rules only with departments on and
  // Manage Bookings Under Department on (the default).
  bool get bookingsByDepartment =>
      manageDepartments == true && (manageBookingsUnderDepartment ?? true);

  // Customers follow the department rules only with departments on and
  // Manage Customers Under Department on (the default).
  bool get customersByDepartment =>
      manageDepartments == true && (manageCustomersUnderDepartment ?? true);

  String get effectiveBusinessOpenRule => businessOpenRule ?? 'manual';

  String get effectiveBusinessCloseRule => businessCloseRule ?? 'manual';

  DepartmentSessionSchedule? scheduleForDepartment(String? deptUuid) {
    if (deptUuid == null ||
        deptUuid.trim().isEmpty ||
        departmentSessionSchedules == null) {
      return null;
    }
    final raw = departmentSessionSchedules![deptUuid];
    if (raw is Map) {
      return DepartmentSessionSchedule.fromJson(
        Map<String, dynamic>.from(raw),
      );
    }
    return null;
  }

  String effectiveOpenRuleFor(String? deptUuid) =>
      scheduleForDepartment(deptUuid)?.openRule ?? effectiveBusinessOpenRule;

  String effectiveCloseRuleFor(String? deptUuid) =>
      scheduleForDepartment(deptUuid)?.closeRule ?? effectiveBusinessCloseRule;

  String? effectiveAutoOpenTimeFor(String? deptUuid) {
    final override = scheduleForDepartment(deptUuid);
    if (override == null) return autoOpenTimeString;
    if (override.autoOpenTimeString != null &&
        override.autoOpenTimeString!.trim().isNotEmpty) {
      return override.autoOpenTimeString;
    }
    if (override.openRule != null && override.openRule != 'autoScheduled') {
      return null;
    }
    return autoOpenTimeString;
  }

  String? effectiveAutoCloseTimeFor(String? deptUuid) {
    final override = scheduleForDepartment(deptUuid);
    if (override == null) return autoCloseTimeString;
    if (override.autoCloseTimeString != null &&
        override.autoCloseTimeString!.trim().isNotEmpty) {
      return override.autoCloseTimeString;
    }
    if (override.closeRule != null && override.closeRule != 'autoScheduled') {
      return null;
    }
    return autoCloseTimeString;
  }

  bool isRecordTypeControlled(String recordType) {
    if (!isBusinessSessionsEnabled) return false;
    final keys = BusinessSessionRecordTypes.controlledKeys(
      sessionControlledRecords,
    );
    return keys == null || keys.contains(recordType);
  }

  static TimeOfDay? _parseTimeString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return TimeOfDay(hour: h, minute: m);
  }

  TimeOfDay get effectiveBookingStartTime =>
      _parseTimeString(bookingStartTimeString) ??
      const TimeOfDay(hour: 12, minute: 0);

  TimeOfDay get effectiveBookingEndTime =>
      _parseTimeString(bookingEndTimeString) ??
      const TimeOfDay(hour: 12, minute: 0);

  factory TempShopClass.fromJson(
    Map<String, dynamic> json,
  ) {
    final rawAccessPinData = json['access_pin_data'];
    String? parsedAccessPin;
    DateTime? parsedAccessPinExpiresAt;
    if (rawAccessPinData is Map) {
      parsedAccessPin = rawAccessPinData['pin']?.toString();
      final rawExpiresAt = rawAccessPinData['expires_at'];
      if (rawExpiresAt != null) {
        parsedAccessPinExpiresAt =
            DateTime.tryParse(rawExpiresAt.toString())?.toLocal();
      }
    } else if (json['access_pin'] is String) {
      parsedAccessPin = json['access_pin'] as String;
    }

    return TempShopClass(
      shopId: json['shop_id'] as int?,
      // uuid: json['uuid'] as String?,
      country: json['country'] as String?,
      createdAt: DateTime.parse(
        json['created_at'] as String,
      ),
      userId: json['user_id'] as String,
      email: json['email'] as String?,
      name: json['name'] as String,
      state: json['state'] as String?,
      city: json['city'] as String?,
      shopAddress: json['shop_address'] as String?,
      categories:
          (json['categories'] as List?)?.cast<String>(),
      colors: (json['colors'] as List?)?.cast<String>(),
      activeEmployee: json['active_employee'] as String?,
      phoneNumber: json['phone_number'] as String?,
      employees:
          (json['employees'] as List?)?.cast<String>(),
      refCode: json['ref_code'] as String?,
      currency: json['currency'] as String,
      updateNumber: json['update_number'] as int?,
      isVerified: json['is_verified'] as bool,
      printType: json['print_type'] as int?,
      language: json['language'] as String?,
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at'] as String)
              : null,
      instaHandle: json['insta_handle'] as String?,
      faceBookHandle: json['facebook_handle'] as String?,
      showAddress: json['show_address'] as bool?,
      showEmail: json['show_email'] as bool?,
      showPhone: json['show_phone'] as bool?,
      showFirst: json['show_first'] as bool?,
      showSecond: json['show_second'] as bool?,
      showThird: json['show_third'] as bool?,
      showFacebookDown: json['show_facebook_down'] as bool?,
      showInstaDown: json['show_insta_down'] as bool?,
      showFacebookTop: json['show_facebook_top'] as bool?,
      showInstaTop: json['show_insta_top'] as bool?,
      bottomText: json['bottom_text'] as String?,
      showShopName: json['show_shop_name'] as bool?,
      logoUrl: json['logo_url'] as String?,
      imageHeight: json['image_height'] as int?,
      imageWidth: json['image_width'] as int?,
      isHeadQuarters: json['is_head_quarters'] as bool?,
      percentDiscount:
          (json['percent_discount'] as num?)?.toDouble(),
      fixedDiscount:
          (json['fixed_discount'] as num?)?.toDouble(),
      isAllowedBySubscription:
          json['is_allowed_by_subscription'] as bool?,
      applyVAT: json['apply_vat'] as bool?,
      manageInventoryStorage:
          json['manage_inventory_storage'] as bool?,
      bulkSale: json['bulk_sale'] as bool?,
      // useGroupUnit: json['use_group_unit'] as bool?,
      wholeSale: json['whole_sale'] as bool?,
      manageDepartments:
          json['manage_departments'] as bool?,
      printSalesDocket: json['print_sales_docket'] as bool?,
      closeSaleTimeString:
          json['close_sale_time'] as String?,
      trackCart: json['track_cart'] as bool?,
      accessPin: parsedAccessPin,
      accessPinExpiresAt: parsedAccessPinExpiresAt,
      manageProductions:
          json['manage_productions'] as bool?,
      manageProductionsStorage:
          json['manage_productions_storage'] as bool?,
      manageProductionItems:
          json['manage_production_items'] as bool? ?? false,
      manageCustomerReward:
          json['manage_customer_reward'] as bool?,
      customerPercentageReward:
          (json['customer_percentage_reward'] as num?)
              ?.toDouble(),
      manageCustomerAccount:
          json['manage_customer_account'] as bool?,
      customPaymentMethods:
          json['custom_payment_methods'] != null
              ? (json['custom_payment_methods'] as List)
                  .map((e) => PaymentMethod.fromJson(e))
                  .toList()
              : null,
      useItemImages: json['use_item_images'] as bool? ?? false,
      manageHotel: json['manage_hotel'] as bool?,
      bookingStartTimeString: json['booking_start_time'] as String?,
      bookingEndTimeString: json['booking_end_time'] as String?,
      roomCleaningMinutes:
          json.containsKey('room_cleaning_minutes')
              ? (json['room_cleaning_minutes'] as num?)?.toInt()
              : 15,
      enableBusinessSessions: json['enable_business_sessions'] as bool?,
      businessOpenRule: json['business_open_rule'] as String?,
      businessCloseRule: json['business_close_rule'] as String?,
      autoOpenTimeString: json['auto_open_time'] as String?,
      autoCloseTimeString: json['auto_close_time'] as String?,
      sessionControlledRecords:
          json['session_controlled_records'] != null
              ? List<String>.from(json['session_controlled_records'] as List)
              : null,
      useServiceCharge: json['use_service_charge'] as bool?,
      serviceChargePercent:
          (json['service_charge_percent'] as num?)?.toDouble(),
      departmentSessionSchedules:
          json['department_session_schedules'] is Map
              ? Map<String, dynamic>.from(
                json['department_session_schedules'] as Map,
              )
              : null,
      manageOnlineCart: json['manage_online_cart'] as bool?,
      allowCloseWithOpenCarts:
          json['allow_close_with_open_carts'] as bool?,
      sessionPerDepartment: json['session_per_department'] as bool?,
      manageServices: json['manage_services'] as bool?,
      overstayGraceMinutes:
          (json['overstay_grace_minutes'] as num?)?.toInt(),
      manageBookingsUnderDepartment:
          json['manage_bookings_under_department'] as bool?,
      cartPinRules:
          json['cart_pin_rules'] is Map
              ? Map<String, String>.from(
                (json['cart_pin_rules'] as Map).map(
                  (k, v) => MapEntry(k.toString(), v.toString()),
                ),
              )
              : null,
      defaultEarlyCheckInBillingMode:
          (json['default_early_check_in_billing_mode'] as num?)?.toInt(),
      defaultEarlyCheckInCustomAmount:
          (json['default_early_check_in_custom_amount'] as num?)?.toDouble(),
      defaultLateCheckOutBillingMode:
          (json['default_late_check_out_billing_mode'] as num?)?.toInt(),
      defaultLateCheckOutCustomAmount:
          (json['default_late_check_out_custom_amount'] as num?)?.toDouble(),
      manageCustomersUnderDepartment:
          json['manage_customers_under_department'] as bool?,
      roomChangeBillingPolicy:
          (json['room_change_billing_policy'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'shop_id': shopId,
      // 'uuid': uuid
      'created_at': createdAt.toIso8601String(),
      'user_id': userId,
      'email': email,
      'name': name,
      'state': state,
      'city': city,
      'country': country,
      'shop_address': shopAddress,
      'categories': categories ?? [],
      'colors': colors,
      'phone_number': phoneNumber,
      'employees': employees,
      'ref_code': refCode,
      'currency': currency,
      'update_number': updateNumber,
      'is_verified': isVerified,
      'print_type': printType,
      'language': language,
      'updated_at': updatedAt?.toIso8601String(),
      // 'plan': plan,
      // 'next_payment': nextPayment?.toIso8601String(),
      'insta_handle': instaHandle,
      'facebook_handle': faceBookHandle,
      'show_shop_name': showShopName,
      'show_email': showEmail,
      'show_phone': showPhone,
      'show_address': showAddress,
      'show_insta_down': showInstaDown,
      'show_facebook_down': showFacebookDown,
      'show_insta_top': showInstaTop,
      'show_facebook_top': showFacebookTop,
      'show_first': showFirst,
      'show_second': showSecond,
      'show_third': showThird,
      'bottom_text': bottomText,
      'logo_url': logoUrl,
      'image_width': imageWidth,
      'image_height': imageHeight,
      'is_head_quarters': isHeadQuarters,
      'percent_discount': percentDiscount?.toDouble(),
      'fixed_discount': fixedDiscount?.toDouble(),
      'apply_vat': applyVAT,
      'manage_inventory_storage': manageInventoryStorage,
      'bulk_sale': bulkSale,
      // 'use_group_unit': useGroupUnit,
      'whole_sale': wholeSale,
      'manage_departments': manageDepartments,
      'print_sales_docket': printSalesDocket,
      // 'close_sale_time': closeSaleTime,
      'close_sale_time': closeSaleTimeString,
      'track_cart': trackCart,
      'access_pin': accessPin,
      'access_pin_data': accessPinToJson(
        accessPin,
        accessPinExpiresAt,
      ),
      'manage_productions': manageProductions,
      'manage_productions_storage':
          manageProductionsStorage,
      'manage_production_items': manageProductionItems,
      'manage_customer_reward': manageCustomerReward,
      'customer_percentage_reward':
          customerPercentageReward,
      'manage_customer_account': manageCustomerAccount,
      'custom_payment_methods':
          customPaymentMethods
              ?.map((e) => e.toJson())
              .toList(),
      'use_item_images': useItemImages,
      // Only when set, so shop updates keep working on a database
      // that doesn't have the manage_hotel column yet.
      if (manageHotel != null) 'manage_hotel': manageHotel,
      if (bookingStartTimeString != null)
        'booking_start_time': bookingStartTimeString,
      if (bookingEndTimeString != null)
        'booking_end_time': bookingEndTimeString,
      if (roomCleaningMinutes != 15)
        'room_cleaning_minutes': roomCleaningMinutes,
      if (enableBusinessSessions != null) ...{
        'enable_business_sessions': enableBusinessSessions,
        'auto_open_time': autoOpenTimeString,
        'auto_close_time': autoCloseTimeString,
        'department_session_schedules': departmentSessionSchedules,
      } else ...{
        if (autoOpenTimeString != null) 'auto_open_time': autoOpenTimeString,
        if (autoCloseTimeString != null) 'auto_close_time': autoCloseTimeString,
        if (departmentSessionSchedules != null)
          'department_session_schedules': departmentSessionSchedules,
      },
      if (businessOpenRule != null)
        'business_open_rule': businessOpenRule,
      if (businessCloseRule != null)
        'business_close_rule': businessCloseRule,
      if (sessionControlledRecords != null)
        'session_controlled_records': sessionControlledRecords,
      if (useServiceCharge != null)
        'use_service_charge': useServiceCharge,
      if (serviceChargePercent != null)
        'service_charge_percent': serviceChargePercent,
      if (manageOnlineCart != null) 'manage_online_cart': manageOnlineCart,
      if (allowCloseWithOpenCarts != null)
        'allow_close_with_open_carts': allowCloseWithOpenCarts,
      if (sessionPerDepartment != null)
        'session_per_department': sessionPerDepartment,
      if (manageServices != null)
        'manage_services': manageServices,
      'overstay_grace_minutes': overstayGraceMinutes,
      if (cartPinRules != null) 'cart_pin_rules': cartPinRules,
      if (manageBookingsUnderDepartment != null)
        'manage_bookings_under_department': manageBookingsUnderDepartment,
      if (defaultEarlyCheckInBillingMode != null)
        'default_early_check_in_billing_mode': defaultEarlyCheckInBillingMode,
      'default_early_check_in_custom_amount': defaultEarlyCheckInCustomAmount,
      if (defaultLateCheckOutBillingMode != null)
        'default_late_check_out_billing_mode': defaultLateCheckOutBillingMode,
      'default_late_check_out_custom_amount': defaultLateCheckOutCustomAmount,
      if (manageCustomersUnderDepartment != null)
        'manage_customers_under_department': manageCustomersUnderDepartment,
      if (roomChangeBillingPolicy != null)
        'room_change_billing_policy': roomChangeBillingPolicy,
    };
  }

  TempShopClass copyWith({
    int? shopId,
    DateTime? createdAt,
    String? userId,
    String? email,
    String? name,
    String? state,
    String? country,
    String? city,
    String? shopAddress,
    List<String>? categories,
    List<String>? colors,
    String? phoneNumber,
    String? activeEmployee,
    List<String>? employees,
    String? refCode,
    String? currency,
    int? updateNumber,
    bool? isVerified,
    int? printType,
    String? language,
    DateTime? updatedAt,
    String? instaHandle,
    String? faceBookHandle,
    bool? showEmail,
    bool? showPhone,
    bool? showAddress,
    bool? showInstaDown,
    bool? showFacebookDown,
    bool? showFirst,
    bool? showSecond,
    bool? showThird,
    bool? showInstaTop,
    bool? showFacebookTop,
    String? bottomText,
    bool? showShopName,
    String? logoUrl,
    int? imageHeight,
    int? imageWidth,
    bool? isHeadQuarters,
    double? percentDiscount,
    double? fixedDiscount,
    bool? isAllowedBySubscription,
    bool? applyVAT,
    bool? manageInventoryStorage,
    bool? bulkSale,
    // bool? useGroupUnit,
    bool? wholeSale,
    bool? manageDepartments,
    bool? printSalesDocket,
    TimeOfDay? closeSaleTime,
    String? closeSaleTimeString,
    bool? trackCart,
    String? accessPin,
    DateTime? accessPinExpiresAt,
    bool? manageProductions,
    bool? manageProductionsStorage,
    bool? manageProductionItems,
    bool? manageCustomerReward,
    double? customerPercentageReward,
    bool? manageCustomerAccount,
    List<PaymentMethod>? customPaymentMethods,
    bool? useItemImages,
    bool? manageHotel,
    String? bookingStartTimeString,
    String? bookingEndTimeString,
    int? roomCleaningMinutes,
    bool? enableBusinessSessions,
    String? businessOpenRule,
    String? businessCloseRule,
    String? autoOpenTimeString,
    bool clearAutoOpenTime = false,
    String? autoCloseTimeString,
    bool clearAutoCloseTime = false,
    List<String>? sessionControlledRecords,
    bool? useServiceCharge,
    double? serviceChargePercent,
    Map<String, dynamic>? departmentSessionSchedules,
    bool clearDepartmentSessionSchedules = false,
    bool? manageOnlineCart,
    bool? allowCloseWithOpenCarts,
    bool? sessionPerDepartment,
    bool? manageServices,
    int? overstayGraceMinutes,
    bool clearOverstayGraceMinutes = false,
    Map<String, String>? cartPinRules,
    bool? manageBookingsUnderDepartment,
    int? defaultEarlyCheckInBillingMode,
    double? defaultEarlyCheckInCustomAmount,
    bool clearDefaultEarlyCheckInCustomAmount = false,
    int? defaultLateCheckOutBillingMode,
    double? defaultLateCheckOutCustomAmount,
    bool clearDefaultLateCheckOutCustomAmount = false,
    bool? manageCustomersUnderDepartment,
    int? roomChangeBillingPolicy,
  }) {
    return TempShopClass(
      shopId: shopId ?? this.shopId,
      createdAt: createdAt ?? this.createdAt,
      userId: userId ?? this.userId,
      email: email ?? this.email,
      name: name ?? this.name,
      state: state ?? this.state,
      country: country ?? this.country,
      city: city ?? this.city,
      shopAddress: shopAddress ?? this.shopAddress,
      categories: categories ?? this.categories,
      colors: colors ?? this.colors,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      activeEmployee: activeEmployee ?? this.activeEmployee,
      employees: employees ?? this.employees,
      refCode: refCode ?? this.refCode,
      currency: currency ?? this.currency,
      updateNumber: updateNumber ?? this.updateNumber,
      isVerified: isVerified ?? this.isVerified,
      printType: printType ?? this.printType,
      language: language ?? this.language,
      updatedAt: updatedAt ?? this.updatedAt,
      instaHandle: instaHandle ?? this.instaHandle,
      faceBookHandle: faceBookHandle ?? this.faceBookHandle,
      showEmail: showEmail ?? this.showEmail,
      showPhone: showPhone ?? this.showPhone,
      showAddress: showAddress ?? this.showAddress,
      showInstaDown: showInstaDown ?? this.showInstaDown,
      showFacebookDown:
          showFacebookDown ?? this.showFacebookDown,
      showFirst: showFirst ?? this.showFirst,
      showSecond: showSecond ?? this.showSecond,
      showThird: showThird ?? this.showThird,
      showInstaTop: showInstaTop ?? this.showInstaTop,
      showFacebookTop:
          showFacebookTop ?? this.showFacebookTop,
      bottomText: bottomText ?? this.bottomText,
      showShopName: showShopName ?? this.showShopName,
      logoUrl: logoUrl ?? this.logoUrl,
      imageHeight: imageHeight ?? this.imageHeight,
      imageWidth: imageWidth ?? this.imageWidth,
      isHeadQuarters: isHeadQuarters ?? this.isHeadQuarters,
      percentDiscount:
          percentDiscount ?? this.percentDiscount,
      fixedDiscount: fixedDiscount ?? this.fixedDiscount,
      isAllowedBySubscription:
          isAllowedBySubscription ??
          this.isAllowedBySubscription,
      applyVAT: applyVAT ?? this.applyVAT,
      manageInventoryStorage:
          manageInventoryStorage ??
          this.manageInventoryStorage,
      bulkSale: bulkSale ?? this.bulkSale,
      // useGroupUnit: useGroupUnit ?? this.useGroupUnit,
      wholeSale: wholeSale ?? this.wholeSale,
      manageDepartments:
          manageDepartments ?? this.manageDepartments,
      printSalesDocket:
          printSalesDocket ?? this.printSalesDocket,
      closeSaleTime: closeSaleTime ?? this.closeSaleTime,
      closeSaleTimeString:
          closeSaleTimeString ?? this.closeSaleTimeString,
      trackCart: trackCart ?? this.trackCart,
      accessPin: accessPin ?? this.accessPin,
      accessPinExpiresAt:
          accessPinExpiresAt ?? this.accessPinExpiresAt,
      manageProductions:
          manageProductions ?? this.manageProductions,
      manageProductionsStorage:
          manageProductionsStorage ??
          this.manageProductionsStorage,
      manageProductionItems:
          manageProductionItems ??
          this.manageProductionItems,
      customerPercentageReward:
          customerPercentageReward ??
          this.customerPercentageReward,
      manageCustomerReward:
          manageCustomerReward ?? this.manageCustomerReward,
      manageCustomerAccount:
          manageCustomerAccount ??
          this.manageCustomerAccount,
      customPaymentMethods:
          customPaymentMethods ?? this.customPaymentMethods,
      useItemImages: useItemImages ?? this.useItemImages,
      manageHotel: manageHotel ?? this.manageHotel,
      bookingStartTimeString:
          bookingStartTimeString ?? this.bookingStartTimeString,
      bookingEndTimeString: bookingEndTimeString ?? this.bookingEndTimeString,
      roomCleaningMinutes: roomCleaningMinutes ?? this.roomCleaningMinutes,
      enableBusinessSessions:
          enableBusinessSessions ?? this.enableBusinessSessions,
      businessOpenRule: businessOpenRule ?? this.businessOpenRule,
      businessCloseRule: businessCloseRule ?? this.businessCloseRule,
      autoOpenTimeString:
          clearAutoOpenTime
              ? null
              : (autoOpenTimeString ?? this.autoOpenTimeString),
      autoCloseTimeString:
          clearAutoCloseTime
              ? null
              : (autoCloseTimeString ?? this.autoCloseTimeString),
      sessionControlledRecords:
          sessionControlledRecords ?? this.sessionControlledRecords,
      useServiceCharge: useServiceCharge ?? this.useServiceCharge,
      serviceChargePercent:
          serviceChargePercent ?? this.serviceChargePercent,
      departmentSessionSchedules:
          clearDepartmentSessionSchedules
              ? null
              : (departmentSessionSchedules ??
                  this.departmentSessionSchedules),
      manageOnlineCart: manageOnlineCart ?? this.manageOnlineCart,
      allowCloseWithOpenCarts:
          allowCloseWithOpenCarts ?? this.allowCloseWithOpenCarts,
      sessionPerDepartment: sessionPerDepartment ?? this.sessionPerDepartment,
      manageServices:
          manageServices ?? this.manageServices,
      overstayGraceMinutes:
          clearOverstayGraceMinutes
              ? null
              : (overstayGraceMinutes ?? this.overstayGraceMinutes),
      cartPinRules: cartPinRules ?? this.cartPinRules,
      manageBookingsUnderDepartment:
          manageBookingsUnderDepartment ??
          this.manageBookingsUnderDepartment,
      defaultEarlyCheckInBillingMode:
          defaultEarlyCheckInBillingMode ?? this.defaultEarlyCheckInBillingMode,
      defaultEarlyCheckInCustomAmount:
          clearDefaultEarlyCheckInCustomAmount
              ? null
              : (defaultEarlyCheckInCustomAmount ??
                  this.defaultEarlyCheckInCustomAmount),
      defaultLateCheckOutBillingMode:
          defaultLateCheckOutBillingMode ?? this.defaultLateCheckOutBillingMode,
      defaultLateCheckOutCustomAmount:
          clearDefaultLateCheckOutCustomAmount
              ? null
              : (defaultLateCheckOutCustomAmount ??
                  this.defaultLateCheckOutCustomAmount),
      manageCustomersUnderDepartment:
          manageCustomersUnderDepartment ??
          this.manageCustomersUnderDepartment,
      roomChangeBillingPolicy:
          roomChangeBillingPolicy ?? this.roomChangeBillingPolicy,
    );
  }
}
