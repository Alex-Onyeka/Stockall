import 'package:stockall/classes/temp_cart/temp_cart.dart';

class OnlineCart {
  final String uuid;
  final int shopId;
  final String? departmentUuid;
  final String? departmentName;
  final String? staffId;
  final String? staffName;
  final String? cartName;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final DateTime updatedAt;

  const OnlineCart({
    required this.uuid,
    required this.shopId,
    this.departmentUuid,
    this.departmentName,
    this.staffId,
    this.staffName,
    this.cartName,
    required this.payload,
    required this.createdAt,
    required this.updatedAt,
  });

  TempCart toTempCart() => TempCart.fromJson(payload);

  factory OnlineCart.fromTempCart(
    TempCart cart, {
    required int shopId,
  }) {
    final now = DateTime.now();
    return OnlineCart(
      uuid: cart.id!,
      shopId: shopId,
      departmentUuid: cart.departmentUuid,
      departmentName: cart.departmentName,
      staffId: cart.staffId,
      staffName: cart.staffName,
      cartName: cart.cartName,
      payload: cart.toJson(),
      createdAt: cart.createdDate ?? now,
      updatedAt: now,
    );
  }

  factory OnlineCart.fromJson(Map<String, dynamic> json) {
    return OnlineCart(
      uuid: json['uuid'] as String,
      shopId: (json['shop_id'] as num).toInt(),
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      cartName: json['cart_name'] as String?,
      payload:
          json['payload'] is Map
              ? Map<String, dynamic>.from(json['payload'] as Map)
              : <String, dynamic>{},
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at'] as String).toLocal()
              : DateTime.now(),
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at'] as String).toLocal()
              : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'staff_id': staffId,
      'staff_name': staffName,
      'cart_name': cartName,
      'payload': payload,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }
}
