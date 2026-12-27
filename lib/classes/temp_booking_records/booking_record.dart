import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';

part 'booking_record.g.dart';

class BookingType {
  // Charges exact hours (a partial hour counts as a full hour).
  static const int shortTime = 0;
  // Rounds up to whole days (or per FullTimeBillingMode).
  static const int fullTime = 1;

  static String label(int type) =>
      type == shortTime ? 'Short-time' : 'Full-time';
}

// How full-time bookings handle extra partial-day hours (e.g. early check-in
// at 11am for a 12pm-to-12pm stay = 25h).
class FullTimeBillingMode {
  // Rounds any partial day up to a full extra day (e.g. 25h -> 2 days).
  static const int roundUp = 0;
  // Waives extra partial hours and charges only whole days, min 1 day (e.g. 25h -> 1 day).
  static const int waiveExtraHours = 1;
  // Charges whole days plus the extra hours (e.g. 25h -> 1 day, 1 hour).
  static const int addExtraHours = 2;
  // Charges whole days plus 50% of a day's cost for extra partial hours.
  static const int halfDay = 3;
  // Charges whole days plus 25% of a day's cost for extra partial hours.
  static const int quarterDay = 4;
  // Charges whole days plus a custom entered amount for extra partial hours.
  static const int customAmount = 5;

  // Canonical menu order for Early Check-In / Late Check-Out selection.
  static const List<int> orderedModes = [
    roundUp,
    halfDay,
    quarterDay,
    addExtraHours,
    waiveExtraHours,
    customAmount,
  ];

  static String label(int? mode) {
    switch (mode) {
      case halfDay:
        return 'Charge Half Day';
      case quarterDay:
        return 'Charge Quarterly';
      case addExtraHours:
        return 'Add Extra Hours';
      case waiveExtraHours:
        return 'Waive Extra Hours';
      case customAmount:
        return 'Custom Amount';
      default:
        return 'Charge Extra Day';
    }
  }

  static String description(int? mode) {
    switch (mode) {
      case halfDay:
        return 'Charges whole days plus 50% (half day) for early check-in or late check-out.';
      case quarterDay:
        return 'Charges whole days plus 25% (quarter day) for early check-in or late check-out.';
      case addExtraHours:
        return 'Charges whole days plus the extra hours (e.g. 11am today → 12pm tomorrow = 1 day, 1 hour).';
      case waiveExtraHours:
        return 'Waives extra partial-day hours and charges only whole days (e.g. 11am today → 12pm tomorrow = 1 day).';
      case customAmount:
        return 'Charges whole days plus a custom amount for early check-in or late check-out.';
      default:
        return 'Rounds any partial day up to a full extra day (e.g. 11am today → 12pm tomorrow = 2 days).';
    }
  }
}

// Management policy for how staff bill a mid-stay room change
// (Rooms > Manage Room Settings > Room Change Billing).
class RoomChangeBillingPolicy {
  // Show both options in the Change Room dialog so staff choose.
  static const int chooseDuringChange = 0;
  // Always use Simple Room Swap (no option picker shown).
  static const int alwaysSimpleSwap = 1;
  // Always use Split Billing (old room + new room; no option picker shown).
  static const int alwaysSplitBilling = 2;

  static const List<int> orderedPolicies = [
    chooseDuringChange,
    alwaysSimpleSwap,
    alwaysSplitBilling,
  ];

  static String label(int? policy) {
    switch (policy) {
      case alwaysSimpleSwap:
        return 'Always Simple Room Swap';
      case alwaysSplitBilling:
        return 'Always Split Billing (Old + New Room)';
      default:
        return 'Let Staff Choose During Room Change';
    }
  }

  static String description(int? policy) {
    switch (policy) {
      case alwaysSimpleSwap:
        return 'Always replace the room and recalculate the full stay at the new room\'s rate (or keep the current price). Staff are not asked to pick a billing option.';
      case alwaysSplitBilling:
        return 'Always charge the old room for time already spent plus the new room for the remaining stay. Staff are not asked to pick a billing option.';
      default:
        return 'Show both Simple Room Swap and Split Billing in the Change Room dialog so staff can choose the best option for the situation.';
    }
  }
}

// How BookingRecord.discount is read.
class BookingDiscountType {
  static const int percentage = 0;
  // A fixed amount off the subtotal (never more than it).
  static const int fixed = 1;

  static bool isFixed(int? type) => type == fixed;
}

class BookingStatus {
  static const int active = 0;
  static const int cancelled = 1;
  static const int checkedOut = 2;
  static const int reserved = 3;
  static const int noShow = 4;
}

// A room booking. Rooms are like items; bookings are like documents.
// Payments and refunds are receipts linked by bookingUuid.
@HiveType(typeId: 180)
class BookingRecord extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  int shopId;

  @HiveField(2)
  String roomUuid;

  // Snapshot so the booking still reads well if the room is renamed.
  @HiveField(3)
  String roomName;

  @HiveField(4)
  String? customerUuid;

  @HiveField(5)
  String? customerName;

  @HiveField(6)
  DateTime start;

  @HiveField(7)
  DateTime end;

  @HiveField(8)
  int bookingType;

  // Hours charged after rounding (short-time: hours; full-time: days × 24).
  @HiveField(9)
  int billedHours;

  // RoomPriceUnit of the rate used (custom for a named price).
  @HiveField(10)
  int? rateUnit;

  @HiveField(11)
  String? ratePriceUuid;

  @HiveField(12)
  String? rateName;

  @HiveField(13)
  double? rateValue;

  // True when staff picked the rate instead of the default.
  @HiveField(14)
  bool isCustomRate;

  // Amount from the rate, before discount.
  @HiveField(15)
  double subtotal;

  // Discount applied: a percentage, or a fixed amount when discountType
  // is BookingDiscountType.fixed.
  @HiveField(16)
  double? discount;

  // True when staff typed the amount (room allows custom price).
  @HiveField(17)
  bool isCustomAmount;

  // Final amount due.
  @HiveField(18)
  double amount;

  @HiveField(19)
  int status;

  @HiveField(20)
  DateTime? cancelledAt;

  @HiveField(21)
  String? cancelReason;

  @HiveField(22)
  String? comment;

  @HiveField(23)
  String? staffId;

  @HiveField(24)
  String? staffName;

  @HiveField(25)
  String? departmentUuid;

  @HiveField(26)
  String? departmentName;

  @HiveField(27)
  DateTime createdAt;

  @HiveField(28)
  DateTime? updatedAt;

  // Net amount paid: payment receipts (salesTypeIndex 4) minus refund
  // receipts (5). A cached total; the receipts are the source of truth
  // and it is repaired from the server's receipts (see
  // BookingRecordsProvider.repairAmountPaid).
  @HiveField(29)
  double? amountPaid;

  // How [discount] is read: null or 0 = a percentage, 1 = a fixed amount
  // (BookingDiscountType).
  @HiveField(30)
  int? discountType;

  // Room service records (cleaning etc.), in the order they were added.
  // Null until the first one is added.
  @HiveField(31)
  List<BookingRoomService>? roomServices;

  @HiveField(32)
  DateTime? checkedInAt;

  @HiveField(33)
  String? sessionUuid;

  // When the guest was checked out. [end] stays the booked end when they
  // left after it.
  @HiveField(34)
  DateTime? checkedOutAt;

  // How long after the booked end the guest left, in minutes. Null when
  // they left by it.
  @HiveField(35)
  int? overstayMinutes;

  // Charged for that time, on top of [amount] (the discount doesn't
  // apply to it). Null: never asked (within the grace period). 0: staff
  // skipped the charge.
  @HiveField(36)
  double? overstayAmount;

  // How full-time extra/early hours are billed (FullTimeBillingMode).
  // Null or 0 = roundUp (charge extra day).
  @HiveField(37)
  int? billingMode;

  @HiveField(38)
  String? customerPhone;

  @HiveField(39)
  String? customerIdNumber;

  // Custom extra amount charged for early check-in when
  // billingMode == FullTimeBillingMode.customAmount.
  @HiveField(40)
  double? extraHoursCustomAmount;

  // How late check-out / overstay is billed (FullTimeBillingMode).
  @HiveField(41)
  int? lateCheckOutBillingMode;

  // Custom extra amount charged for late check-out when
  // lateCheckOutBillingMode == FullTimeBillingMode.customAmount.
  @HiveField(42)
  double? lateCheckOutCustomAmount;

  @HiveField(43)
  String? customerAdditionalInfo;

  BookingRecord({
    required this.uuid,
    required this.shopId,
    required this.roomUuid,
    required this.roomName,
    this.customerUuid,
    this.customerName,
    required this.start,
    required this.end,
    required this.bookingType,
    required this.billedHours,
    this.rateUnit,
    this.ratePriceUuid,
    this.rateName,
    this.rateValue,
    this.isCustomRate = false,
    required this.subtotal,
    this.discount,
    this.isCustomAmount = false,
    required this.amount,
    this.status = BookingStatus.active,
    this.cancelledAt,
    this.cancelReason,
    this.comment,
    this.staffId,
    this.staffName,
    this.departmentUuid,
    this.departmentName,
    required this.createdAt,
    this.updatedAt,
    this.amountPaid,
    this.discountType,
    this.roomServices,
    this.checkedInAt,
    this.sessionUuid,
    this.checkedOutAt,
    this.overstayMinutes,
    this.overstayAmount,
    this.billingMode,
    this.customerPhone,
    this.customerIdNumber,
    this.extraHoursCustomAmount,
    this.lateCheckOutBillingMode,
    this.lateCheckOutCustomAmount,
    this.customerAdditionalInfo,
  });

  double get paid => amountPaid ?? 0;

  double get overstayCharge => overstayAmount ?? 0;

  List<BookingRoomService> getRoomServices() => roomServices ?? [];

  List<BookingRoomService> getRegularRoomServices() =>
      getRoomServices().where((s) => !s.isExtra).toList();

  List<BookingRoomService> getExtraServices() =>
      getRoomServices().where((s) => s.isExtra).toList();

  double get extraServicesTotal => getExtraServices().fold<double>(
    0.0,
    (sum, s) => sum + (s.amount ?? 0),
  );

  bool get isCancelled => status == BookingStatus.cancelled;

  bool get isReserved => status == BookingStatus.reserved;

  bool get isNoShow => status == BookingStatus.noShow;

  bool get isCheckedIn => status == BookingStatus.active;

  // Cancelled, checked-out, and no-show bookings never hold the room.
  bool get holdsRoom =>
      status == BookingStatus.active || status == BookingStatus.reserved;

  // [start, end): a booking ending at 12:00 doesn't cover 12:00.
  bool covers(DateTime moment) =>
      !moment.isBefore(start) && moment.isBefore(end);

  bool overlaps(DateTime rangeStart, DateTime rangeEnd) =>
      start.isBefore(rangeEnd) && end.isAfter(rangeStart);

  factory BookingRecord.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) =>
        json[key] != null
            ? DateTime.parse(json[key]).toLocal()
            : null;
    return BookingRecord(
      uuid: json['uuid'] as String,
      shopId: json['shop_id'] as int,
      roomUuid: json['room_uuid'] as String,
      roomName: json['room_name'] as String? ?? '',
      customerUuid: json['customer_uuid'] as String?,
      customerName: json['customer_name'] as String?,
      start: date('booking_start')!,
      end: date('booking_end')!,
      bookingType:
          json['booking_type'] as int? ?? BookingType.fullTime,
      billedHours: json['billed_hours'] as int? ?? 0,
      rateUnit: json['rate_unit'] as int?,
      ratePriceUuid: json['rate_price_uuid'] as String?,
      rateName: json['rate_name'] as String?,
      rateValue: (json['rate_value'] as num?)?.toDouble(),
      isCustomRate: json['is_custom_rate'] as bool? ?? false,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0,
      discount: (json['discount'] as num?)?.toDouble(),
      isCustomAmount: json['is_custom_amount'] as bool? ?? false,
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      status: json['status'] as int? ?? BookingStatus.active,
      cancelledAt: date('cancelled_at'),
      cancelReason: json['cancel_reason'] as String?,
      comment: json['comment'] as String?,
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      createdAt: date('created_at') ?? DateTime.now(),
      updatedAt: date('updated_at'),
      amountPaid: (json['amount_paid'] as num?)?.toDouble(),
      discountType: json['discount_type'] as int?,
      roomServices:
          json['room_services'] == null
              ? null
              : BookingRoomService.listFromJson(json['room_services']),
      sessionUuid: json['session_uuid'] as String?,
      checkedInAt: date('checked_in_at'),
      checkedOutAt: date('checked_out_at'),
      overstayMinutes: (json['overstay_minutes'] as num?)?.toInt(),
      overstayAmount: (json['overstay_amount'] as num?)?.toDouble(),
      billingMode: (json['billing_mode'] as num?)?.toInt(),
      customerPhone: json['customer_phone'] as String?,
      customerIdNumber: json['customer_id_number'] as String?,
      customerAdditionalInfo: json['customer_additional_info'] as String?,
      extraHoursCustomAmount:
          (json['extra_hours_custom_amount'] as num?)?.toDouble(),
      lateCheckOutBillingMode:
          (json['late_check_out_billing_mode'] as num?)?.toInt(),
      lateCheckOutCustomAmount:
          (json['late_check_out_custom_amount'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'room_uuid': roomUuid,
      'room_name': roomName,
      'customer_uuid': customerUuid,
      'customer_name': customerName,
      'booking_start': start.toUtc().toIso8601String(),
      'booking_end': end.toUtc().toIso8601String(),
      'booking_type': bookingType,
      'billed_hours': billedHours,
      'rate_unit': rateUnit,
      'rate_price_uuid': ratePriceUuid,
      'rate_name': rateName,
      'rate_value': rateValue,
      'is_custom_rate': isCustomRate,
      'subtotal': subtotal,
      'discount': discount,
      'is_custom_amount': isCustomAmount,
      'amount': amount,
      'status': status,
      'cancelled_at': cancelledAt?.toUtc().toIso8601String(),
      'cancel_reason': cancelReason,
      'comment': comment,
      'staff_id': staffId,
      'staff_name': staffName,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
      'amount_paid': paid,
      'discount_type': discountType,
      // Sent only once room service was recorded, so bookings without it
      // don't depend on the room_services column.
      if (roomServices != null)
        'room_services': roomServices!.map((e) => e.toJson()).toList(),
      if (sessionUuid != null) 'session_uuid': sessionUuid,
      // Set at check in, so sent only then (as checked_out_at).
      if (checkedInAt != null)
        'checked_in_at': checkedInAt!.toUtc().toIso8601String(),
      // Set at check out, so sent only then (as room_services).
      if (checkedOutAt != null)
        'checked_out_at': checkedOutAt!.toUtc().toIso8601String(),
      if (overstayMinutes != null) 'overstay_minutes': overstayMinutes,
      if (overstayAmount != null) 'overstay_amount': overstayAmount,
      if (billingMode != null && billingMode != FullTimeBillingMode.roundUp)
        'billing_mode': billingMode,
      if (customerPhone != null && customerPhone!.trim().isNotEmpty)
        'customer_phone': customerPhone!.trim(),
      if (customerIdNumber != null && customerIdNumber!.trim().isNotEmpty)
        'customer_id_number': customerIdNumber!.trim(),
      if (customerAdditionalInfo != null &&
          customerAdditionalInfo!.trim().isNotEmpty)
        'customer_additional_info': customerAdditionalInfo!.trim(),
      if (extraHoursCustomAmount != null)
        'extra_hours_custom_amount': extraHoursCustomAmount,
      if (lateCheckOutBillingMode != null &&
          lateCheckOutBillingMode != FullTimeBillingMode.roundUp)
        'late_check_out_billing_mode': lateCheckOutBillingMode,
      if (lateCheckOutCustomAmount != null)
        'late_check_out_custom_amount': lateCheckOutCustomAmount,
    };
  }

  BookingRecord copyWith({
    String? roomUuid,
    String? roomName,
    String? customerUuid,
    String? customerName,
    DateTime? start,
    DateTime? end,
    int? bookingType,
    int? billedHours,
    int? rateUnit,
    String? ratePriceUuid,
    String? rateName,
    double? rateValue,
    bool? isCustomRate,
    double? subtotal,
    double? discount,
    bool? isCustomAmount,
    double? amount,
    int? status,
    DateTime? cancelledAt,
    String? cancelReason,
    String? comment,
    String? departmentUuid,
    String? departmentName,
    DateTime? updatedAt,
    double? amountPaid,
    int? discountType,
    List<BookingRoomService>? roomServices,
    DateTime? checkedInAt,
    String? sessionUuid,
    DateTime? checkedOutAt,
    int? overstayMinutes,
    double? overstayAmount,
    int? billingMode,
    String? customerPhone,
    String? customerIdNumber,
    String? customerAdditionalInfo,
    double? extraHoursCustomAmount,
    int? lateCheckOutBillingMode,
    double? lateCheckOutCustomAmount,
    // Removes the customer (both fields), which the ?? fallbacks can't.
    bool clearCustomer = false,
  }) {
    return BookingRecord(
      uuid: uuid,
      shopId: shopId,
      roomUuid: roomUuid ?? this.roomUuid,
      roomName: roomName ?? this.roomName,
      customerUuid: clearCustomer ? null : (customerUuid ?? this.customerUuid),
      customerName: clearCustomer ? null : (customerName ?? this.customerName),
      start: start ?? this.start,
      end: end ?? this.end,
      bookingType: bookingType ?? this.bookingType,
      billedHours: billedHours ?? this.billedHours,
      rateUnit: rateUnit ?? this.rateUnit,
      ratePriceUuid: ratePriceUuid ?? this.ratePriceUuid,
      rateName: rateName ?? this.rateName,
      rateValue: rateValue ?? this.rateValue,
      isCustomRate: isCustomRate ?? this.isCustomRate,
      subtotal: subtotal ?? this.subtotal,
      discount: discount ?? this.discount,
      isCustomAmount: isCustomAmount ?? this.isCustomAmount,
      amount: amount ?? this.amount,
      status: status ?? this.status,
      cancelledAt: cancelledAt ?? this.cancelledAt,
      cancelReason: cancelReason ?? this.cancelReason,
      comment: comment ?? this.comment,
      staffId: staffId,
      staffName: staffName,
      departmentUuid: departmentUuid ?? this.departmentUuid,
      departmentName: departmentName ?? this.departmentName,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      amountPaid: amountPaid ?? this.amountPaid,
      discountType: discountType ?? this.discountType,
      roomServices: roomServices ?? this.roomServices,
      checkedInAt: checkedInAt ?? this.checkedInAt,
      sessionUuid: sessionUuid ?? this.sessionUuid,
      checkedOutAt: checkedOutAt ?? this.checkedOutAt,
      overstayMinutes: overstayMinutes ?? this.overstayMinutes,
      overstayAmount: overstayAmount ?? this.overstayAmount,
      billingMode: billingMode ?? this.billingMode,
      customerPhone:
          clearCustomer ? null : (customerPhone ?? this.customerPhone),
      customerIdNumber:
          clearCustomer ? null : (customerIdNumber ?? this.customerIdNumber),
      customerAdditionalInfo:
          clearCustomer
              ? null
              : (customerAdditionalInfo ?? this.customerAdditionalInfo),
      extraHoursCustomAmount:
          extraHoursCustomAmount ?? this.extraHoursCustomAmount,
      lateCheckOutBillingMode:
          lateCheckOutBillingMode ?? this.lateCheckOutBillingMode,
      lateCheckOutCustomAmount:
          lateCheckOutCustomAmount ?? this.lateCheckOutCustomAmount,
    );
  }
}
