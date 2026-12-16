import 'package:hive/hive.dart';

part 'service_attendant.g.dart';

// Someone who carries out services (a barber, a stylist, a therapist).
// A list of its own: attendants don't sign in and aren't staff or
// sub-staff.
@HiveType(typeId: 207)
class ServiceAttendant extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  int shopId;

  @HiveField(2)
  String name;

  @HiveField(3)
  String? phone;

  @HiveField(4)
  String? departmentUuid;

  @HiveField(5)
  String? departmentName;

  // Switched off: no new bookings, and not counted as free.
  @HiveField(6, defaultValue: true)
  bool isActive;

  @HiveField(7)
  DateTime? createdAt;

  @HiveField(8)
  DateTime? updatedAt;

  ServiceAttendant({
    required this.uuid,
    required this.shopId,
    required this.name,
    this.phone,
    this.departmentUuid,
    this.departmentName,
    this.isActive = true,
    this.createdAt,
    this.updatedAt,
  });

  factory ServiceAttendant.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) =>
        json[key] == null
            ? null
            : DateTime.tryParse(json[key].toString())?.toLocal();

    return ServiceAttendant(
      uuid: json['uuid'] as String,
      shopId: json['shop_id'] as int,
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: date('created_at'),
      updatedAt: date('updated_at'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'name': name,
      'phone': phone,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'is_active': isActive,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }

  ServiceAttendant copyWith({
    String? name,
    String? phone,
    bool clearPhone = false,
    bool? isActive,
  }) {
    return ServiceAttendant(
      uuid: uuid,
      shopId: shopId,
      name: name ?? this.name,
      phone: clearPhone ? null : (phone ?? this.phone),
      departmentUuid: departmentUuid,
      departmentName: departmentName,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
