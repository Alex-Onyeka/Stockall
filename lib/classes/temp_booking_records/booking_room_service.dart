import 'package:hive/hive.dart';

part 'booking_room_service.g.dart';

// A room service on a booking (e.g. cleaning): when, a short note and
// the sub-staff who did it. Not paid for. Stored inside the booking
// (booking_records.room_services), like a room's unavailable periods.
@HiveType(typeId: 184)
class BookingRoomService extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  DateTime time;

  @HiveField(2)
  String? note;

  // TempSubStaff uuid; null when no one is assigned.
  @HiveField(3)
  String? subStaffUuid;

  // Snapshot, so the record still reads well if the sub-staff is renamed
  // or deleted.
  @HiveField(4)
  String? subStaffName;

  @HiveField(5)
  DateTime createdAt;

  // The staff member who saved the record.
  @HiveField(6)
  String? staffId;

  @HiveField(7)
  String? staffName;

  // Non-null / > 0 for paid Extra Services (e.g. Drycleaning, Hair Cut).
  @HiveField(8)
  double? amount;

  @HiveField(9)
  bool isExtra;

  @HiveField(10)
  String? receiptUuid;

  BookingRoomService({
    required this.uuid,
    required this.time,
    this.note,
    this.subStaffUuid,
    this.subStaffName,
    required this.createdAt,
    this.staffId,
    this.staffName,
    this.amount,
    this.isExtra = false,
    this.receiptUuid,
  });

  factory BookingRoomService.fromJson(Map<String, dynamic> json) {
    return BookingRoomService(
      uuid: json['uuid'] as String,
      time: DateTime.parse(json['time']).toLocal(),
      note: json['note'] as String?,
      subStaffUuid: json['sub_staff_uuid'] as String?,
      subStaffName: json['sub_staff_name'] as String?,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : DateTime.now(),
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      amount: (json['amount'] as num?)?.toDouble(),
      isExtra: json['is_extra'] as bool? ?? false,
      receiptUuid: json['receipt_uuid'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'time': time.toUtc().toIso8601String(),
      'note': note,
      'sub_staff_uuid': subStaffUuid,
      'sub_staff_name': subStaffName,
      'created_at': createdAt.toUtc().toIso8601String(),
      'staff_id': staffId,
      'staff_name': staffName,
      if (amount != null) 'amount': amount,
      if (isExtra) 'is_extra': isExtra,
      if (receiptUuid != null) 'receipt_uuid': receiptUuid,
    };
  }

  static List<BookingRoomService> listFromJson(dynamic json) {
    if (json is! List) return [];
    return json
        .map(
          (e) =>
              BookingRoomService.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }
}
