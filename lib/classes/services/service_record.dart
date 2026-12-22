import 'package:hive/hive.dart';

part 'service_record.g.dart';

// How ServiceRecord.discount is read.
class ServiceRecordDiscountType {
  static const int percentage = 0;
  // A fixed amount off the subtotal (never more than it).
  static const int fixed = 1;

  static bool isFixed(int? type) => type == fixed;
}

/// An additional service bundled onto a single ServiceRecord visit/bill
/// (e.g. Beard Trim added to a Haircut, or Ironing added to Laundry).
class ServiceRecordExtraService {
  final String uuid;
  final String serviceUuid;
  final String serviceName;
  final double quantity;
  final String? unitName;
  final double unitPrice;
  final double cost;
  final String? rateName;
  final double? discount;
  final int? discountType;
  final double amount;
  final DateTime? start;
  final DateTime? end;
  final String? attendantUuid;
  final String? attendantUserId;
  final String? attendantName;
  final String? serviceStatus;
  final String? tagNumber;
  final String? intakeNotes;
  final String? note;

  const ServiceRecordExtraService({
    required this.uuid,
    required this.serviceUuid,
    required this.serviceName,
    this.quantity = 1.0,
    this.unitName,
    required this.unitPrice,
    this.cost = 0.0,
    this.rateName,
    this.discount,
    this.discountType,
    required this.amount,
    this.start,
    this.end,
    this.attendantUuid,
    this.attendantUserId,
    this.attendantName,
    this.serviceStatus,
    this.tagNumber,
    this.intakeNotes,
    this.note,
  });

  factory ServiceRecordExtraService.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(String key) {
      final raw = json[key];
      if (raw == null) return null;
      return DateTime.tryParse(raw.toString())?.toLocal();
    }

    final qty = (json['quantity'] as num?)?.toDouble() ?? 1.0;
    final unitPrice = (json['unit_price'] as num?)?.toDouble() ?? 0.0;
    final amount =
        (json['amount'] as num?)?.toDouble() ?? (qty * unitPrice);
    return ServiceRecordExtraService(
      uuid: json['uuid']?.toString() ?? '',
      serviceUuid: json['service_uuid']?.toString() ?? '',
      serviceName: json['service_name']?.toString() ?? '',
      quantity: qty,
      unitName: json['unit_name']?.toString(),
      unitPrice: unitPrice,
      cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
      rateName: json['rate_name']?.toString(),
      discount: (json['discount'] as num?)?.toDouble(),
      discountType: (json['discount_type'] as num?)?.toInt(),
      amount: amount,
      start: parseDate('start'),
      end: parseDate('end'),
      attendantUuid: json['attendant_uuid']?.toString(),
      attendantUserId: json['attendant_user_id']?.toString(),
      attendantName: json['attendant_name']?.toString(),
      serviceStatus: json['service_status']?.toString(),
      tagNumber: json['tag_number']?.toString(),
      intakeNotes: json['intake_notes']?.toString(),
      note: json['note']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'uuid': uuid,
    'service_uuid': serviceUuid,
    'service_name': serviceName,
    'quantity': quantity,
    if (unitName != null && unitName!.trim().isNotEmpty) 'unit_name': unitName,
    'unit_price': unitPrice,
    if (cost > 0) 'cost': cost,
    if (rateName != null && rateName!.trim().isNotEmpty) 'rate_name': rateName,
    if (discount != null && discount! > 0) 'discount': discount,
    if (discountType != null) 'discount_type': discountType,
    'amount': amount,
    if (start != null) 'start': start!.toUtc().toIso8601String(),
    if (end != null) 'end': end!.toUtc().toIso8601String(),
    if (attendantUuid != null && attendantUuid!.trim().isNotEmpty)
      'attendant_uuid': attendantUuid,
    if (attendantUserId != null && attendantUserId!.trim().isNotEmpty)
      'attendant_user_id': attendantUserId,
    if (attendantName != null && attendantName!.trim().isNotEmpty)
      'attendant_name': attendantName,
    if (serviceStatus != null && serviceStatus!.trim().isNotEmpty)
      'service_status': serviceStatus,
    if (tagNumber != null && tagNumber!.trim().isNotEmpty)
      'tag_number': tagNumber!.trim(),
    if (intakeNotes != null && intakeNotes!.trim().isNotEmpty)
      'intake_notes': intakeNotes!.trim(),
    if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
  };
}

// A booked / recorded service instance, modeled like a room BookingRecord.
// Payments and refunds are receipts linked by serviceRecordUuid with
// salesTypeIndex 6 (payment) and 7 (refund). Added items are linked via
// serviceRecordUuid on receipts (Pay Now) or invoices (Add to Record).
@HiveType(typeId: 195)
class ServiceRecord extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  int shopId;

  @HiveField(2)
  String serviceUuid;

  // Snapshot so the record still reads well if the service is renamed/deleted.
  @HiveField(3)
  String serviceName;

  @HiveField(4)
  String? customerUuid;

  @HiveField(5)
  String? customerName;

  // When the service starts. Defaults to DateTime.now() if not explicitly picked.
  @HiveField(6)
  DateTime start;

  // Optional scheduled end time. Null means open-ended until manually ended.
  @HiveField(7)
  DateTime? end;

  // Set when staff manually end the service (before end time or when open-ended).
  @HiveField(8)
  DateTime? endedAt;

  // Quantity billed (1 for fixed/custom, N units for unit-based services).
  @HiveField(9)
  double quantity;

  // Unit label snapshot (e.g. "Hour", "Session", "kg").
  @HiveField(10)
  String? unitName;

  // Selected multiple-price UUID & label, if applicable.
  @HiveField(11)
  String? ratePriceUuid;

  @HiveField(12)
  String? rateName;

  // Unit price applied.
  @HiveField(13)
  double unitPrice;

  // True when staff entered a custom price.
  @HiveField(14)
  bool isCustomPrice;

  // Amount before discount (quantity * unitPrice).
  @HiveField(15)
  double subtotal;

  // Discount value (percentage or fixed depending on discountType).
  @HiveField(16)
  double? discount;

  // ServiceRecordDiscountType: null or 0 = percentage, 1 = fixed.
  @HiveField(17)
  int? discountType;

  // Final service charge due (subtotal - discount).
  @HiveField(18)
  double amount;

  // Cached net paid for the service charge (payment receipts type 6 minus refund type 7).
  @HiveField(19)
  double? amountPaid;

  // Customizable service status key (from ServiceModel.saleStatuses, e.g. 'pending',
  // 'booked', 'in_progress', 'completed', 'cancelled'), or null if service has none.
  @HiveField(20)
  String? serviceStatus;

  @HiveField(21)
  DateTime? cancelledAt;

  @HiveField(22)
  String? cancelReason;

  @HiveField(23)
  String? comment;

  @HiveField(24)
  String? staffId;

  @HiveField(25)
  String? staffName;

  @HiveField(26)
  String? subStaffUuid;

  @HiveField(27)
  String? subStaffName;

  @HiveField(28)
  String? departmentUuid;

  @HiveField(29)
  String? departmentName;

  @HiveField(30)
  String? sessionUuid;

  @HiveField(31)
  DateTime createdAt;

  @HiveField(32)
  DateTime? updatedAt;

  // 33 was used on an old branch: never use it.

  // Who does the service: one or more ServiceAttendants (comma-separated
  // UUIDs in attendantUuid) and/or ("Myself") a signed-in user by
  // attendantUserId. The display names are stored in attendantName.
  @HiveField(34)
  String? attendantUuid;

  @HiveField(35)
  String? attendantUserId;

  @HiveField(36)
  String? attendantName;

  // When it really started (Start, or the In Progress status). Never before
  // [start]: starting early moves the booking. Null: not marked as started.
  @HiveField(37)
  DateTime? startedAt;

  // The customer didn't come.
  @HiveField(38)
  DateTime? noShowAt;

  // Kept free after this booking: the service's buffer when it was made.
  @HiveField(39)
  int? bufferMinutes;

  @HiveField(40)
  String? customerAdditionalInfo;

  // Claim Ticket / Tag # for drop-off services (e.g. "#042").
  @HiveField(41)
  String? tagNumber;

  // Item / garment intake details for drop-off services (e.g. "3 shirts, 2 trousers").
  @HiveField(42)
  String? intakeNotes;

  // Additional services bundled into this single visit/bill.
  @HiveField(43)
  List<dynamic>? extraServicesRaw;

  ServiceRecord({
    required this.uuid,
    required this.shopId,
    required this.serviceUuid,
    required this.serviceName,
    this.customerUuid,
    this.customerName,
    required this.start,
    this.end,
    this.endedAt,
    this.quantity = 1.0,
    this.unitName,
    this.ratePriceUuid,
    this.rateName,
    this.unitPrice = 0.0,
    this.isCustomPrice = false,
    required this.subtotal,
    this.discount,
    this.discountType,
    required this.amount,
    this.amountPaid,
    this.serviceStatus,
    this.cancelledAt,
    this.cancelReason,
    this.comment,
    this.staffId,
    this.staffName,
    this.subStaffUuid,
    this.subStaffName,
    this.departmentUuid,
    this.departmentName,
    this.sessionUuid,
    required this.createdAt,
    this.updatedAt,
    this.attendantUuid,
    this.attendantUserId,
    this.attendantName,
    this.startedAt,
    this.noShowAt,
    this.bufferMinutes,
    this.customerAdditionalInfo,
    this.tagNumber,
    this.intakeNotes,
    this.extraServicesRaw,
  });

  double get paid => amountPaid ?? 0;

  List<ServiceRecordExtraService> get extraServices {
    if (extraServicesRaw == null || extraServicesRaw!.isEmpty) {
      return const [];
    }
    return extraServicesRaw!
        .whereType<Map>()
        .map(
          (m) => ServiceRecordExtraService.fromJson(
            Map<String, dynamic>.from(m),
          ),
        )
        .toList();
  }

  double get extraServicesTotal =>
      extraServices.fold<double>(0.0, (sum, e) => sum + e.amount);

  bool get isNoShow => noShowAt != null && !isCancelled;

  /// Cancelled or a no-show: the service wasn't given, so nothing more is
  /// owed and no time is held.
  bool get isCalledOff => isCancelled || isNoShow;

  /// Encodes one or more attendant UUIDs into the stored [attendantUuid]
  /// string (single UUID stays unchanged for backwards compatibility).
  static String? encodeAttendantUuids(Iterable<String> uuids) {
    final seen = <String>{};
    final clean = <String>[];
    for (final raw in uuids) {
      final trimmed = raw.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        clean.add(trimmed);
      }
    }
    return clean.isEmpty ? null : clean.join(',');
  }

  /// All attendant UUIDs assigned to this booking.
  List<String> get attendantUuidList {
    final raw = attendantUuid;
    if (raw == null || raw.trim().isEmpty) return const [];
    return raw
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  /// Whether [uuid] is among the attendants assigned to this booking.
  bool hasAttendantUuid(String uuid) => attendantUuidList.contains(uuid);

  /// Keys identifying every person assigned to this booking (attendant UUIDs
  /// and/or `user:<id>` for "Myself").
  List<String> get attendantKeys => [
    ...attendantUuidList,
    if (attendantUserId != null && attendantUserId!.trim().isNotEmpty)
      'user:${attendantUserId!.trim()}',
  ];

  /// One or more attendants, or "Myself", were picked.
  bool get hasAttendant =>
      attendantUuidList.isNotEmpty ||
      (attendantUserId != null && attendantUserId!.trim().isNotEmpty);

  /// The name to show: the attendant's, or on older bookings the sub-staff
  /// picked as attendant.
  String? get attendantLabel {
    final name = attendantName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    final old = subStaffName?.trim() ?? '';
    return old.isEmpty ? null : old;
  }

  bool get isCancelled =>
      cancelledAt != null ||
      (serviceStatus?.toLowerCase().trim() == 'cancelled');

  bool get isManuallyEnded => endedAt != null;

  /// Effective end moment if the record has ended or has a scheduled end.
  /// Null means open-ended and still running.
  DateTime? get effectiveEnd => endedAt ?? end;

  factory ServiceRecord.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) {
      final raw = json[key];
      if (raw == null) return null;
      return DateTime.tryParse(raw.toString())?.toLocal();
    }

    return ServiceRecord(
      uuid: json['uuid']?.toString() ?? '',
      shopId:
          json['shop_id'] is int
              ? json['shop_id'] as int
              : int.tryParse(json['shop_id']?.toString() ?? '0') ?? 0,
      serviceUuid: json['service_uuid']?.toString() ?? '',
      serviceName: json['service_name']?.toString() ?? '',
      customerUuid: json['customer_uuid']?.toString(),
      customerName: json['customer_name']?.toString(),
      start: date('record_start') ?? date('created_at') ?? DateTime.now(),
      end: date('record_end'),
      endedAt: date('ended_at'),
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1.0,
      unitName: json['unit_name']?.toString(),
      ratePriceUuid: json['rate_price_uuid']?.toString(),
      rateName: json['rate_name']?.toString(),
      unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0.0,
      isCustomPrice: json['is_custom_price'] == true,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      discount: (json['discount'] as num?)?.toDouble(),
      discountType: (json['discount_type'] as num?)?.toInt(),
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      amountPaid: (json['amount_paid'] as num?)?.toDouble(),
      serviceStatus: json['service_status']?.toString(),
      cancelledAt: date('cancelled_at'),
      cancelReason: json['cancel_reason']?.toString(),
      comment: json['comment']?.toString(),
      staffId: json['staff_id']?.toString(),
      staffName: json['staff_name']?.toString(),
      subStaffUuid: json['sub_staff_uuid']?.toString(),
      subStaffName: json['sub_staff_name']?.toString(),
      departmentUuid: json['department_uuid']?.toString(),
      departmentName: json['department_name']?.toString(),
      sessionUuid: json['session_uuid']?.toString(),
      createdAt: date('created_at') ?? DateTime.now(),
      updatedAt: date('updated_at'),
      attendantUuid: json['attendant_uuid']?.toString(),
      attendantUserId: json['attendant_user_id']?.toString(),
      attendantName: json['attendant_name']?.toString(),
      startedAt: date('started_at'),
      noShowAt: date('no_show_at'),
      bufferMinutes: (json['buffer_minutes'] as num?)?.toInt(),
      customerAdditionalInfo: json['customer_additional_info']?.toString(),
      tagNumber: json['tag_number']?.toString(),
      intakeNotes: json['intake_notes']?.toString(),
      extraServicesRaw:
          json['extra_services'] is List
              ? List<dynamic>.from(json['extra_services'] as List)
              : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'service_uuid': serviceUuid,
      'service_name': serviceName,
      'customer_uuid': customerUuid,
      'customer_name': customerName,
      'record_start': start.toUtc().toIso8601String(),
      'record_end': end?.toUtc().toIso8601String(),
      'ended_at': endedAt?.toUtc().toIso8601String(),
      'quantity': quantity,
      'unit_name': unitName,
      'rate_price_uuid': ratePriceUuid,
      'rate_name': rateName,
      'unit_price': unitPrice,
      'is_custom_price': isCustomPrice,
      'subtotal': subtotal,
      'discount': discount,
      'discount_type': discountType,
      'amount': amount,
      'amount_paid': paid,
      'service_status': serviceStatus,
      'cancelled_at': cancelledAt?.toUtc().toIso8601String(),
      'cancel_reason': cancelReason,
      'comment': comment,
      'staff_id': staffId,
      'staff_name': staffName,
      'sub_staff_uuid': subStaffUuid,
      'sub_staff_name': subStaffName,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      if (sessionUuid != null) 'session_uuid': sessionUuid,
      'attendant_uuid': attendantUuid,
      'attendant_user_id': attendantUserId,
      'attendant_name': attendantName,
      'started_at': startedAt?.toUtc().toIso8601String(),
      'no_show_at': noShowAt?.toUtc().toIso8601String(),
      'buffer_minutes': bufferMinutes,
      'customer_additional_info':
          customerAdditionalInfo?.trim().isNotEmpty == true
              ? customerAdditionalInfo!.trim()
              : null,
      'tag_number':
          tagNumber?.trim().isNotEmpty == true ? tagNumber!.trim() : null,
      'intake_notes':
          intakeNotes?.trim().isNotEmpty == true ? intakeNotes!.trim() : null,
      'extra_services': extraServices.map((e) => e.toJson()).toList(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }

  ServiceRecord copyWith({
    String? serviceUuid,
    String? serviceName,
    String? customerUuid,
    String? customerName,
    DateTime? start,
    DateTime? end,
    bool clearEnd = false,
    DateTime? endedAt,
    bool clearEndedAt = false,
    double? quantity,
    String? unitName,
    String? ratePriceUuid,
    String? rateName,
    double? unitPrice,
    bool? isCustomPrice,
    double? subtotal,
    double? discount,
    int? discountType,
    double? amount,
    double? amountPaid,
    String? serviceStatus,
    bool clearServiceStatus = false,
    DateTime? cancelledAt,
    String? cancelReason,
    String? comment,
    String? subStaffUuid,
    String? subStaffName,
    bool clearSubStaff = false,
    String? departmentUuid,
    String? departmentName,
    String? sessionUuid,
    DateTime? updatedAt,
    bool clearCustomer = false,
    bool clearCancelledAt = false,
    bool clearComment = false,
    String? attendantUuid,
    String? attendantUserId,
    String? attendantName,
    // Drops the saved attendant, so the ones given here replace it.
    bool clearAttendant = false,
    DateTime? startedAt,
    bool clearStartedAt = false,
    DateTime? noShowAt,
    bool clearNoShowAt = false,
    int? bufferMinutes,
    String? customerAdditionalInfo,
    String? tagNumber,
    bool clearTagNumber = false,
    String? intakeNotes,
    bool clearIntakeNotes = false,
    List<dynamic>? extraServicesRaw,
  }) {
    return ServiceRecord(
      uuid: uuid,
      shopId: shopId,
      serviceUuid: serviceUuid ?? this.serviceUuid,
      serviceName: serviceName ?? this.serviceName,
      customerUuid: clearCustomer ? null : (customerUuid ?? this.customerUuid),
      customerName: clearCustomer ? null : (customerName ?? this.customerName),
      start: start ?? this.start,
      end: clearEnd ? null : (end ?? this.end),
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
      quantity: quantity ?? this.quantity,
      unitName: unitName ?? this.unitName,
      ratePriceUuid: ratePriceUuid ?? this.ratePriceUuid,
      rateName: rateName ?? this.rateName,
      unitPrice: unitPrice ?? this.unitPrice,
      isCustomPrice: isCustomPrice ?? this.isCustomPrice,
      subtotal: subtotal ?? this.subtotal,
      discount: discount ?? this.discount,
      discountType: discountType ?? this.discountType,
      amount: amount ?? this.amount,
      amountPaid: amountPaid ?? this.amountPaid,
      serviceStatus:
          clearServiceStatus ? null : (serviceStatus ?? this.serviceStatus),
      cancelledAt: clearCancelledAt ? null : (cancelledAt ?? this.cancelledAt),
      cancelReason:
          clearCancelledAt ? null : (cancelReason ?? this.cancelReason),
      comment: clearComment ? null : (comment ?? this.comment),
      staffId: staffId,
      staffName: staffName,
      subStaffUuid: clearSubStaff ? null : (subStaffUuid ?? this.subStaffUuid),
      subStaffName: clearSubStaff ? null : (subStaffName ?? this.subStaffName),
      departmentUuid: departmentUuid ?? this.departmentUuid,
      departmentName: departmentName ?? this.departmentName,
      sessionUuid: sessionUuid ?? this.sessionUuid,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      attendantUuid:
          clearAttendant ? attendantUuid : (attendantUuid ?? this.attendantUuid),
      attendantUserId:
          clearAttendant
              ? attendantUserId
              : (attendantUserId ?? this.attendantUserId),
      attendantName:
          clearAttendant ? attendantName : (attendantName ?? this.attendantName),
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      noShowAt: clearNoShowAt ? null : (noShowAt ?? this.noShowAt),
      bufferMinutes: bufferMinutes ?? this.bufferMinutes,
      customerAdditionalInfo:
          clearCustomer
              ? null
              : (customerAdditionalInfo ?? this.customerAdditionalInfo),
      tagNumber: clearTagNumber ? null : (tagNumber ?? this.tagNumber),
      intakeNotes: clearIntakeNotes ? null : (intakeNotes ?? this.intakeNotes),
      extraServicesRaw: extraServicesRaw ?? this.extraServicesRaw,
    );
  }
}
