import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';

part 'room_service_record.g.dart';

// A room service done while no guest was in the room (e.g. cleaning
// between stays). One done for a guest is kept on their booking instead
// (BookingRecord.roomServices). Not paid for.
@HiveType(typeId: 203)
class RoomServiceRecord extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  int shopId;

  @HiveField(2)
  String roomUuid;

  // Snapshot, like the names below.
  @HiveField(3)
  String? roomName;

  // When the service was done.
  @HiveField(4)
  DateTime serviceTime;

  @HiveField(5)
  String? note;

  // Room attendant uuid; null when no one is assigned.
  @HiveField(6)
  String? subStaffUuid;

  @HiveField(7)
  String? subStaffName;

  // The staff member who saved the record.
  @HiveField(8)
  String? staffId;

  @HiveField(9)
  String? staffName;

  @HiveField(10)
  String? departmentUuid;

  @HiveField(11)
  String? departmentName;

  @HiveField(12)
  DateTime createdAt;

  @HiveField(13)
  DateTime? updatedAt;

  RoomServiceRecord({
    required this.uuid,
    required this.shopId,
    required this.roomUuid,
    this.roomName,
    required this.serviceTime,
    this.note,
    this.subStaffUuid,
    this.subStaffName,
    this.staffId,
    this.staffName,
    this.departmentUuid,
    this.departmentName,
    required this.createdAt,
    this.updatedAt,
  });

  // The same details as a booking's room service, so both kinds share one
  // dialog and one list.
  BookingRoomService toService() => BookingRoomService(
    uuid: uuid,
    time: serviceTime,
    note: note,
    subStaffUuid: subStaffUuid,
    subStaffName: subStaffName,
    createdAt: createdAt,
    staffId: staffId,
    staffName: staffName,
  );

  factory RoomServiceRecord.fromJson(Map<String, dynamic> json) {
    return RoomServiceRecord(
      uuid: json['uuid'] as String,
      shopId: json['shop_id'] as int,
      roomUuid: json['room_uuid'] as String,
      roomName: json['room_name'] as String?,
      serviceTime: DateTime.parse(json['service_time']).toLocal(),
      note: json['note'] as String?,
      subStaffUuid: json['sub_staff_uuid'] as String?,
      subStaffName: json['sub_staff_name'] as String?,
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : DateTime.now(),
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at']).toLocal()
              : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'room_uuid': roomUuid,
      'room_name': roomName,
      'service_time': serviceTime.toUtc().toIso8601String(),
      'note': note,
      'sub_staff_uuid': subStaffUuid,
      'sub_staff_name': subStaffName,
      'staff_id': staffId,
      'staff_name': staffName,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'created_at': createdAt.toUtc().toIso8601String(),
      if (updatedAt != null)
        'updated_at': updatedAt!.toUtc().toIso8601String(),
    };
  }
}
