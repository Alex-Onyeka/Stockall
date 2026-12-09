import 'package:hive/hive.dart';

part 'room_attendant_class.g.dart';

@HiveType(typeId: 185)
class RoomAttendantClass extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  DateTime? createdAt;

  @HiveField(2)
  int shopId;

  @HiveField(3)
  String name;

  @HiveField(4)
  String? phone;

  @HiveField(5)
  String? email;

  @HiveField(6)
  String? departmentUuid;

  @HiveField(7)
  String? departmentName;

  @HiveField(8)
  DateTime? updatedAt;

  RoomAttendantClass({
    required this.uuid,
    required this.shopId,
    required this.name,
    this.phone,
    this.email,
    this.departmentUuid,
    this.departmentName,
    this.createdAt,
    this.updatedAt,
  });

  factory RoomAttendantClass.fromJson(Map<String, dynamic> json) {
    return RoomAttendantClass(
      uuid: json['uuid'] as String,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : null,
      shopId: json['shop_id'] as int,
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at']).toLocal()
              : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'shop_id': shopId,
      'name': name,
      'phone': phone,
      'email': email,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }
}
