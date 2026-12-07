import 'package:hive/hive.dart';

part 'group_product_item.g.dart';

// One item inside a Group Product ("Food Basket" = 2 Bread +
// 1 Milk). "Group" here is the bundle, not the pack/carton unit
// (groupUnit, qttyPerGroup).
//
// On the group itself only the first six fields are set. On a
// sale, order or draft line the list is a snapshot of what the
// line used, with costPrice and isManaged filled in, so later
// edits to the group never change what an old sale restores.
@HiveType(typeId: 191)
class GroupProductItem {
  @HiveField(0)
  String productUuid;

  @HiveField(1)
  String productName;

  // Quantity in one group, in the unit below.
  @HiveField(2)
  double quantity;

  @HiveField(3)
  String? unitUuid;

  @HiveField(4)
  String? unitName;

  // Base units in one of the unit above. Kept so the base
  // quantity stays right if the unit is later removed.
  @HiveField(5)
  double? unitConversion;

  // Line snapshots only: the item's cost per base unit.
  @HiveField(6)
  double? costPrice;

  // Line snapshots only: whether the item managed stock.
  @HiveField(7)
  bool? isManaged;

  GroupProductItem({
    required this.productUuid,
    required this.productName,
    required this.quantity,
    this.unitUuid,
    this.unitName,
    this.unitConversion,
    this.costPrice,
    this.isManaged,
  });

  factory GroupProductItem.fromJson(
    Map<String, dynamic> json,
  ) {
    return GroupProductItem(
      productUuid: json['product_uuid'] as String,
      productName: json['product_name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
      unitUuid: json['unit_uuid'] as String?,
      unitName: json['unit_name'] as String?,
      unitConversion:
          (json['unit_conversion'] as num?)?.toDouble(),
      costPrice: (json['cost_price'] as num?)?.toDouble(),
      isManaged: json['is_managed'] as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'product_uuid': productUuid,
      'product_name': productName,
      'quantity': quantity,
      'unit_uuid': unitUuid,
      'unit_name': unitName,
      'unit_conversion': unitConversion,
      'cost_price': costPrice,
      'is_managed': isManaged,
    };
  }

  GroupProductItem copyWith({
    String? productUuid,
    String? productName,
    double? quantity,
    String? unitUuid,
    String? unitName,
    double? unitConversion,
    double? costPrice,
    bool? isManaged,
  }) {
    return GroupProductItem(
      productUuid: productUuid ?? this.productUuid,
      productName: productName ?? this.productName,
      quantity: quantity ?? this.quantity,
      unitUuid: unitUuid ?? this.unitUuid,
      unitName: unitName ?? this.unitName,
      unitConversion: unitConversion ?? this.unitConversion,
      costPrice: costPrice ?? this.costPrice,
      isManaged: isManaged ?? this.isManaged,
    );
  }

  // Null when missing or empty, so a line without a snapshot
  // stays without one. Unreadable entries are left out.
  static List<GroupProductItem>? listFromJson(dynamic json) {
    if (json is! List || json.isEmpty) {
      return null;
    }
    final items = <GroupProductItem>[];
    for (final item in json) {
      if (item is GroupProductItem) {
        items.add(item);
      } else if (item is Map) {
        try {
          items.add(
            GroupProductItem.fromJson(
              Map<String, dynamic>.from(item),
            ),
          );
        } catch (_) {
          continue;
        }
      }
    }
    return items.isEmpty ? null : items;
  }

  static List<Map<String, dynamic>> listToJson(
    List<GroupProductItem>? items,
  ) {
    return (items ?? [])
        .map((item) => item.toJson())
        .toList();
  }
}
