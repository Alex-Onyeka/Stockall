import 'dart:convert';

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
  final List<Map<String, dynamic>> editedBy;
  final String? lastEditedByUuid;
  final String? lastEditedByName;
  final DateTime? lastEditedAt;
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
    this.editedBy = const [],
    this.lastEditedByUuid,
    this.lastEditedByName,
    this.lastEditedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  TempCart toTempCart() {
    final cart = TempCart.fromJson(payload);
    if (cart.editedByList.isEmpty && editedBy.isNotEmpty) {
      cart.editedByJson = editedBy.map((e) => jsonEncode(e)).toList();
    }
    return cart;
  }

  factory OnlineCart.fromTempCart(
    TempCart cart, {
    required int shopId,
  }) {
    final now = DateTime.now();
    final editors = cart.editedByList;
    final last = editors.isNotEmpty ? editors.last : null;
    return OnlineCart(
      uuid: cart.id!,
      shopId: shopId,
      departmentUuid: cart.departmentUuid,
      departmentName: cart.departmentName,
      staffId: cart.staffId,
      staffName: cart.staffName,
      cartName: cart.cartName,
      payload: cart.toJson(),
      editedBy: editors,
      lastEditedByUuid: last?['staff_uuid'] as String?,
      lastEditedByName: last?['staff_name'] as String?,
      lastEditedAt:
          last?['edited_at'] != null
              ? DateTime.tryParse(last!['edited_at'] as String)?.toLocal()
              : null,
      createdAt: cart.createdDate ?? now,
      updatedAt: now,
    );
  }

  factory OnlineCart.fromJson(Map<String, dynamic> json) {
    final rawPayload =
        json['payload'] is Map
            ? Map<String, dynamic>.from(json['payload'] as Map)
            : <String, dynamic>{};
    final rawEditors =
        (json['edited_by'] is List
            ? json['edited_by'] as List
            : (rawPayload['edited_by'] is List
                ? rawPayload['edited_by'] as List
                : const []))
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
    final last = rawEditors.isNotEmpty ? rawEditors.last : null;
    return OnlineCart(
      uuid: json['uuid'] as String,
      shopId: (json['shop_id'] as num).toInt(),
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      cartName: json['cart_name'] as String?,
      payload: rawPayload,
      editedBy: rawEditors,
      lastEditedByUuid:
          json['last_edited_by_uuid'] as String? ??
          last?['staff_uuid'] as String?,
      lastEditedByName:
          json['last_edited_by_name'] as String? ??
          last?['staff_name'] as String?,
      lastEditedAt:
          json['last_edited_at'] != null
              ? DateTime.tryParse(json['last_edited_at'] as String)?.toLocal()
              : (last?['edited_at'] != null
                  ? DateTime.tryParse(last!['edited_at'] as String)?.toLocal()
                  : null),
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
      'edited_by': editedBy,
      'last_edited_by_uuid': lastEditedByUuid,
      'last_edited_by_name': lastEditedByName,
      'last_edited_at': lastEditedAt?.toUtc().toIso8601String(),
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }
}
