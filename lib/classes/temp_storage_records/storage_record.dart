import 'package:hive/hive.dart';

class StorageRecordType {
  static const int stockOut = 0;
  static const int stockIn = 1;
  static const int returnItem = 2;

  static String label(int type) {
    switch (type) {
      case stockIn:
        return 'Stock-In';
      case returnItem:
        return 'Return';
      default:
        return 'Stock-Out';
    }
  }

  static String verb(int type) {
    switch (type) {
      case stockIn:
        return 'Restocked';
      case returnItem:
        return 'Returned';
      default:
        return 'Issued';
    }
  }
}

class StorageRecordItem {
  String storageProductUuid;
  String storageProductName;
  double quantity;
  double actualQuantity;
  String unitName;
  String? primaryUnit;
  String? unitUuid;
  double oldQuantity;
  double newQuantity;
  String? destinationProductUuid;
  String? destinationProductName;
  double? destinationOldQuantity;
  double? destinationNewQuantity;
  String? destinationUnit;
  String? destinationDepartmentUuid;
  String? destinationDepartmentName;

  StorageRecordItem({
    required this.storageProductUuid,
    required this.storageProductName,
    required this.quantity,
    required this.actualQuantity,
    required this.unitName,
    this.primaryUnit,
    this.unitUuid,
    this.oldQuantity = 0,
    this.newQuantity = 0,
    this.destinationProductUuid,
    this.destinationProductName,
    this.destinationOldQuantity,
    this.destinationNewQuantity,
    this.destinationUnit,
    this.destinationDepartmentUuid,
    this.destinationDepartmentName,
  });

  factory StorageRecordItem.fromJson(Map<String, dynamic> json) {
    return StorageRecordItem(
      storageProductUuid: json['storage_product_uuid'] as String? ?? '',
      storageProductName: json['storage_product_name'] as String? ?? '',
      quantity: (json['quantity'] as num?)?.toDouble() ?? 0,
      actualQuantity: (json['actual_quantity'] as num?)?.toDouble() ?? 0,
      unitName: json['unit_name'] as String? ?? '',
      primaryUnit: json['primary_unit'] as String?,
      unitUuid: json['unit_uuid'] as String?,
      oldQuantity: (json['old_quantity'] as num?)?.toDouble() ?? 0,
      newQuantity: (json['new_quantity'] as num?)?.toDouble() ?? 0,
      destinationProductUuid: json['destination_product_uuid'] as String?,
      destinationProductName: json['destination_product_name'] as String?,
      destinationOldQuantity:
          (json['destination_old_quantity'] as num?)?.toDouble(),
      destinationNewQuantity:
          (json['destination_new_quantity'] as num?)?.toDouble(),
      destinationUnit: json['destination_unit'] as String?,
      destinationDepartmentUuid: json['destination_department_uuid'] as String?,
      destinationDepartmentName: json['destination_department_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'storage_product_uuid': storageProductUuid,
      'storage_product_name': storageProductName,
      'quantity': quantity,
      'actual_quantity': actualQuantity,
      'unit_name': unitName,
      if (primaryUnit != null) 'primary_unit': primaryUnit,
      if (unitUuid != null) 'unit_uuid': unitUuid,
      'old_quantity': oldQuantity,
      'new_quantity': newQuantity,
      if (destinationProductUuid != null)
        'destination_product_uuid': destinationProductUuid,
      if (destinationProductName != null)
        'destination_product_name': destinationProductName,
      if (destinationOldQuantity != null)
        'destination_old_quantity': destinationOldQuantity,
      if (destinationNewQuantity != null)
        'destination_new_quantity': destinationNewQuantity,
      if (destinationUnit != null) 'destination_unit': destinationUnit,
      if (destinationDepartmentUuid != null)
        'destination_department_uuid': destinationDepartmentUuid,
      if (destinationDepartmentName != null)
        'destination_department_name': destinationDepartmentName,
    };
  }
}

class StorageRecord extends HiveObject {
  String uuid;
  int shopId;
  int recordType;
  List<StorageRecordItem> items;
  DateTime createdAt;
  DateTime? updatedAt;
  String? staffId;
  String? staffName;
  String? collectorUuid;
  String? collectorName;
  bool isCollectorSubStaff;
  String? departmentUuid;
  String? departmentName;
  String? comment;
  String? sessionUuid;

  StorageRecord({
    required this.uuid,
    required this.shopId,
    required this.recordType,
    required this.items,
    required this.createdAt,
    this.updatedAt,
    this.staffId,
    this.staffName,
    this.collectorUuid,
    this.collectorName,
    this.isCollectorSubStaff = false,
    this.departmentUuid,
    this.departmentName,
    this.comment,
    this.sessionUuid,
  });

  String get shortRef {
    final head = uuid.split('-').first;
    return (head.length > 6 ? head.substring(0, 6) : head).toUpperCase();
  }

  double get totalQuantity =>
      items.fold<double>(0.0, (sum, item) => sum + item.quantity);

  factory StorageRecord.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final parsedItems = <StorageRecordItem>[];
    if (rawItems is List) {
      for (final entry in rawItems) {
        if (entry is Map) {
          parsedItems.add(
            StorageRecordItem.fromJson(Map<String, dynamic>.from(entry)),
          );
        }
      }
    }
    return StorageRecord(
      uuid: json['uuid'] as String,
      shopId: json['shop_id'] as int,
      recordType:
          (json['record_type'] as num?)?.toInt() ?? StorageRecordType.stockOut,
      items: parsedItems,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : DateTime.now(),
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at']).toLocal()
              : null,
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      collectorUuid: json['collector_uuid'] as String?,
      collectorName: json['collector_name'] as String?,
      isCollectorSubStaff: json['is_collector_sub_staff'] as bool? ?? false,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      comment: json['comment'] as String?,
      sessionUuid: json['session_uuid'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'record_type': recordType,
      'items': items.map((e) => e.toJson()).toList(),
      'created_at': createdAt.toUtc().toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toUtc().toIso8601String(),
      if (staffId != null) 'staff_id': staffId,
      if (staffName != null) 'staff_name': staffName,
      if (collectorUuid != null) 'collector_uuid': collectorUuid,
      if (collectorName != null) 'collector_name': collectorName,
      'is_collector_sub_staff': isCollectorSubStaff,
      if (departmentUuid != null) 'department_uuid': departmentUuid,
      if (departmentName != null) 'department_name': departmentName,
      if (comment != null) 'comment': comment,
      if (sessionUuid != null) 'session_uuid': sessionUuid,
    };
  }
}

class CreatedStorageRecord extends HiveObject {
  StorageRecord record;
  CreatedStorageRecord({required this.record});
}

class UpdatedStorageRecord extends HiveObject {
  StorageRecord record;
  UpdatedStorageRecord({required this.record});
}

class DeletedStorageRecord extends HiveObject {
  String recordUuid;
  int shopId;
  DeletedStorageRecord({required this.recordUuid, required this.shopId});
}

//
// Hive TypeAdapters (typeIds 211–215)
//

class StorageRecordItemAdapter extends TypeAdapter<StorageRecordItem> {
  @override
  final int typeId = 211;

  @override
  StorageRecordItem read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return StorageRecordItem(
      storageProductUuid: fields[0] as String? ?? '',
      storageProductName: fields[1] as String? ?? '',
      quantity: (fields[2] as num?)?.toDouble() ?? 0,
      actualQuantity: (fields[3] as num?)?.toDouble() ?? 0,
      unitName: fields[4] as String? ?? '',
      primaryUnit: fields[5] as String?,
      unitUuid: fields[6] as String?,
      oldQuantity: (fields[7] as num?)?.toDouble() ?? 0,
      newQuantity: (fields[8] as num?)?.toDouble() ?? 0,
      destinationProductUuid: fields[9] as String?,
      destinationProductName: fields[10] as String?,
      destinationOldQuantity: (fields[11] as num?)?.toDouble(),
      destinationNewQuantity: (fields[12] as num?)?.toDouble(),
      destinationUnit: fields[13] as String?,
      destinationDepartmentUuid: fields[14] as String?,
      destinationDepartmentName: fields[15] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, StorageRecordItem obj) {
    writer
      ..writeByte(16)
      ..writeByte(0)
      ..write(obj.storageProductUuid)
      ..writeByte(1)
      ..write(obj.storageProductName)
      ..writeByte(2)
      ..write(obj.quantity)
      ..writeByte(3)
      ..write(obj.actualQuantity)
      ..writeByte(4)
      ..write(obj.unitName)
      ..writeByte(5)
      ..write(obj.primaryUnit)
      ..writeByte(6)
      ..write(obj.unitUuid)
      ..writeByte(7)
      ..write(obj.oldQuantity)
      ..writeByte(8)
      ..write(obj.newQuantity)
      ..writeByte(9)
      ..write(obj.destinationProductUuid)
      ..writeByte(10)
      ..write(obj.destinationProductName)
      ..writeByte(11)
      ..write(obj.destinationOldQuantity)
      ..writeByte(12)
      ..write(obj.destinationNewQuantity)
      ..writeByte(13)
      ..write(obj.destinationUnit)
      ..writeByte(14)
      ..write(obj.destinationDepartmentUuid)
      ..writeByte(15)
      ..write(obj.destinationDepartmentName);
  }
}

class StorageRecordAdapter extends TypeAdapter<StorageRecord> {
  @override
  final int typeId = 212;

  @override
  StorageRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return StorageRecord(
      uuid: fields[0] as String,
      shopId: fields[1] as int,
      recordType: fields[2] as int? ?? StorageRecordType.stockOut,
      items: (fields[3] as List?)?.cast<StorageRecordItem>() ?? [],
      createdAt: fields[4] as DateTime,
      updatedAt: fields[5] as DateTime?,
      staffId: fields[6] as String?,
      staffName: fields[7] as String?,
      collectorUuid: fields[8] as String?,
      collectorName: fields[9] as String?,
      isCollectorSubStaff: fields[10] as bool? ?? false,
      departmentUuid: fields[11] as String?,
      departmentName: fields[12] as String?,
      comment: fields[13] as String?,
      sessionUuid: fields[14] as String?,
    );
  }

  @override
  void write(BinaryWriter writer, StorageRecord obj) {
    writer
      ..writeByte(15)
      ..writeByte(0)
      ..write(obj.uuid)
      ..writeByte(1)
      ..write(obj.shopId)
      ..writeByte(2)
      ..write(obj.recordType)
      ..writeByte(3)
      ..write(obj.items)
      ..writeByte(4)
      ..write(obj.createdAt)
      ..writeByte(5)
      ..write(obj.updatedAt)
      ..writeByte(6)
      ..write(obj.staffId)
      ..writeByte(7)
      ..write(obj.staffName)
      ..writeByte(8)
      ..write(obj.collectorUuid)
      ..writeByte(9)
      ..write(obj.collectorName)
      ..writeByte(10)
      ..write(obj.isCollectorSubStaff)
      ..writeByte(11)
      ..write(obj.departmentUuid)
      ..writeByte(12)
      ..write(obj.departmentName)
      ..writeByte(13)
      ..write(obj.comment)
      ..writeByte(14)
      ..write(obj.sessionUuid);
  }
}

class CreatedStorageRecordAdapter extends TypeAdapter<CreatedStorageRecord> {
  @override
  final int typeId = 213;

  @override
  CreatedStorageRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return CreatedStorageRecord(record: fields[0] as StorageRecord);
  }

  @override
  void write(BinaryWriter writer, CreatedStorageRecord obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.record);
  }
}

class UpdatedStorageRecordAdapter extends TypeAdapter<UpdatedStorageRecord> {
  @override
  final int typeId = 214;

  @override
  UpdatedStorageRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return UpdatedStorageRecord(record: fields[0] as StorageRecord);
  }

  @override
  void write(BinaryWriter writer, UpdatedStorageRecord obj) {
    writer
      ..writeByte(1)
      ..writeByte(0)
      ..write(obj.record);
  }
}

class DeletedStorageRecordAdapter extends TypeAdapter<DeletedStorageRecord> {
  @override
  final int typeId = 215;

  @override
  DeletedStorageRecord read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return DeletedStorageRecord(
      recordUuid: fields[0] as String,
      shopId: fields[1] as int,
    );
  }

  @override
  void write(BinaryWriter writer, DeletedStorageRecord obj) {
    writer
      ..writeByte(2)
      ..writeByte(0)
      ..write(obj.recordUuid)
      ..writeByte(1)
      ..write(obj.shopId);
  }
}
