import 'package:hive/hive.dart';

part 'item_history.g.dart';

@HiveType(typeId: 97)
class ItemHistory {
  @HiveField(0)
  String? uuid;

  @HiveField(1)
  DateTime? createdAt;

  @HiveField(2)
  int shopId;

  @HiveField(3)
  String title;

  @HiveField(4)
  String? itemName;

  @HiveField(5)
  String? itemUuid;

  @HiveField(6)
  String? newValue;

  @HiveField(7)
  String? oldValue;

  @HiveField(8)
  String? staffId;

  @HiveField(9)
  String? staffName;

  @HiveField(10)
  String? departmentName;

  @HiveField(11)
  String? departmentUuid;

  @HiveField(12)
  double? quantityChange;

  @HiveField(13)
  String? desc;

  @HiveField(14)
  bool? isIncreased;

  @HiveField(15)
  String? unit;

  @HiveField(16)
  String? primaryUnit;

  @HiveField(17)
  String? event;

  @HiveField(18)
  bool? isManaged;

  @HiveField(19)
  String? source;

  @HiveField(20)
  String? destination;

  @HiveField(21)
  String? supplierUuid;

  @HiveField(22)
  String? supplierName;

  @HiveField(23)
  String? trackingNumber;

  @HiveField(24)
  String? sessionUuid;

  String? get supplier => supplierName;

  ItemHistory({
    this.uuid,
    this.createdAt,
    required this.shopId,
    required this.title,
    this.itemName,
    this.departmentName,
    this.departmentUuid,
    this.staffId,
    this.staffName,
    required this.newValue,
    required this.oldValue,
    this.itemUuid,
    required this.quantityChange,
    required this.desc,
    required this.isIncreased,
    this.unit,
    this.primaryUnit,
    required this.event,
    required this.isManaged,
    required this.source,
    this.destination,
    this.supplierUuid,
    this.supplierName,
    this.trackingNumber,
    this.sessionUuid,
  });

  factory ItemHistory.fromJson(Map<String, dynamic> json) {
    return ItemHistory(
      uuid: json['uuid'] as String?,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : null,
      shopId: json['shop_id'] as int,
      title: json['title'] as String,
      newValue: json['new_value'] as String?,
      itemName: json['item_name'] as String?,
      itemUuid: json['item_uuid'] as String?,
      oldValue: json['old_value'] as String?,
      staffName: json['staff_name'] as String?,
      staffId: json['staff_id'] as String?,
      departmentName: json['department_name'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      quantityChange:
          (json["quantity_change"] as num?)?.toDouble(),
      desc: json['desc'] as String?,
      isIncreased: json['is_increased'] as bool?,
      unit: json['unit'] as String?,
      primaryUnit: json['primary_unit'] as String?,
      event: json['event'] as String?,
      isManaged: json['is_managed'] as bool?,
      source: json['source'] as String?,
      destination: json['destination'] as String?,
      supplierUuid: json['supplier_uuid'] as String?,
      supplierName: (json['supplier_name'] ?? json['supplier']) as String?,
      trackingNumber:
          (json['tracking_number'] ??
                  json['tracking_number'])
              as String?,
      sessionUuid: json['session_uuid'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'created_at': createdAt?.toUtc().toIso8601String(),
      'shop_id': shopId,
      'old_value': oldValue,
      'new_value': newValue,
      'title': title,
      'item_name': itemName,
      'item_uuid': itemUuid,
      'staff_name': staffName,
      'staff_id': staffId,
      'department_name': departmentName,
      'department_uuid': departmentUuid,
      'quantity_change': quantityChange,
      'desc': desc,
      'is_increased': isIncreased,
      'unit': unit,
      'primary_unit': primaryUnit,
      'event': event,
      'is_managed': isManaged,
      'source': source,
      'destination': destination,
      'supplier_uuid': supplierUuid,
      'supplier_name': supplierName,
      'tracking_number': trackingNumber,
      if (sessionUuid != null) 'session_uuid': sessionUuid,
    };
  }
}
