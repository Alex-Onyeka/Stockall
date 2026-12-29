import 'package:hive/hive.dart';

part 'temp_sub_staff.g.dart';

@HiveType(typeId: 56)
class TempSubStaff extends HiveObject {
  @HiveField(0)
  String? uuid;

  @HiveField(1)
  DateTime createdAt;

  @HiveField(2)
  int shopId;

  @HiveField(3)
  String? staffName;

  @HiveField(4)
  String? phone;

  @HiveField(5)
  String? departmentName;

  @HiveField(6)
  String? departmentUuid;

  @HiveField(7)
  DateTime? updatedAt;

  @HiveField(8)
  bool? turnOnSales;

  @HiveField(9)
  bool? turnOnStorage;

  @HiveField(10)
  List<String>? departmentUuids;

  @HiveField(11)
  bool? turnOnRoomAttendant;

  @HiveField(12)
  String? email;

  @HiveField(13)
  bool? turnOnServiceAttendant;

  bool get isSalesEnabled => turnOnSales ?? true;
  bool get isStorageEnabled => turnOnStorage ?? false;
  bool get isRoomAttendantEnabled => turnOnRoomAttendant ?? false;
  bool get isServiceAttendantEnabled => turnOnServiceAttendant ?? false;

  List<String> get effectiveDepartmentUuids {
    if (departmentUuids != null && departmentUuids!.isNotEmpty) {
      return departmentUuids!;
    }
    if (departmentUuid != null && departmentUuid!.isNotEmpty) {
      return [departmentUuid!];
    }
    return [];
  }

  TempSubStaff({
    this.uuid,
    required this.phone,
    required this.createdAt,
    required this.shopId,
    this.staffName,
    required this.departmentName,
    required this.departmentUuid,
    this.updatedAt,
    this.turnOnSales = true,
    this.turnOnStorage = false,
    this.departmentUuids,
    this.turnOnRoomAttendant = false,
    this.email,
    this.turnOnServiceAttendant = false,
  });

  factory TempSubStaff.fromJson(Map<String, dynamic> json) {
    final parsedDeptUuids =
        (json['department_uuids'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList();
    return TempSubStaff(
      uuid: json['uuid'] as String?,
      createdAt: DateTime.parse(json['created_at']),
      shopId: json['shop_id'] as int,
      staffName: json['staff_name'] as String?,
      phone: json['phone'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at'])
              : null,
      turnOnSales: json['turn_on_sales'] as bool? ?? true,
      turnOnStorage: json['turn_on_storage'] as bool? ?? false,
      departmentUuids: parsedDeptUuids,
      turnOnRoomAttendant: json['turn_on_room_attendant'] as bool? ?? false,
      email: json['email'] as String?,
      turnOnServiceAttendant:
          json['turn_on_service_attendant'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
      'created_at': createdAt.toIso8601String(),
      'shop_id': shopId,
      'staff_name': staffName,
      'phone': phone,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'department_uuids': effectiveDepartmentUuids,
      'uuid': uuid,
      'updated_at': updatedAt?.toIso8601String(),
      'turn_on_sales': isSalesEnabled,
      'turn_on_storage': isStorageEnabled,
      'turn_on_room_attendant': isRoomAttendantEnabled,
      'email': email,
      'turn_on_service_attendant': isServiceAttendantEnabled,
    };
  }
}
