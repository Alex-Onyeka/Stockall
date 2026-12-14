import 'package:hive/hive.dart';

part 'service_category_class.g.dart';

/// Service categories (separate from item categories, mirroring RoomCategoryClass).
@HiveType(typeId: 199)
class ServiceCategoryClass extends HiveObject {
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

  ServiceCategoryClass({
    required this.uuid,
    required this.shopId,
    required this.name,
    this.createdAt,
    this.updatedAt,
    this.departmentId,
    this.departmentName,
  });

  factory ServiceCategoryClass.fromJson(Map<String, dynamic> json) {
    return ServiceCategoryClass(
      uuid: json['uuid']?.toString() ?? '',
      createdAt:
          json['created_at'] != null
              ? DateTime.tryParse(json['created_at'].toString())?.toLocal()
              : null,
      shopId:
          json['shop_id'] is int
              ? json['shop_id'] as int
              : int.tryParse(json['shop_id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      updatedAt:
          json['updated_at'] != null
              ? DateTime.tryParse(json['updated_at'].toString())?.toLocal()
              : null,
      departmentId: json['department_id']?.toString(),
      departmentName: json['department_name']?.toString(),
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
