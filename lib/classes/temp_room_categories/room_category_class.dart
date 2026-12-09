import 'package:hive/hive.dart';

part 'room_category_class.g.dart';

// Room categories (e.g. Top Floor, Left Wing), kept apart from item
// categories. Mirrors CategoryClass.
@HiveType(typeId: 176)
class RoomCategoryClass extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  DateTime? createdAt;

  @HiveField(2)
  int shopId;

  @HiveField(3)
  String name;

  @HiveField(4)
  DateTime? updatedAt;

  @HiveField(5)
  String? departmentId;

  @HiveField(6)
  String? departmentName;

  RoomCategoryClass({
    required this.uuid,
    required this.shopId,
    required this.name,
    this.createdAt,
    this.updatedAt,
    this.departmentId,
    this.departmentName,
  });

  factory RoomCategoryClass.fromJson(Map<String, dynamic> json) {
    return RoomCategoryClass(
      uuid: json['uuid'] as String,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : null,
      shopId: json['shop_id'] as int,
      name: json['name'] as String? ?? '',
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at']).toLocal()
              : null,
      departmentId: json['department_id'] as String?,
      departmentName: json['department_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'shop_id': shopId,
      'name': name,
      'updated_at': updatedAt?.toUtc().toIso8601String(),
      'department_id': departmentId,
      'department_name': departmentName,
    };
  }
}
