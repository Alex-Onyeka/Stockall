import 'package:hive/hive.dart';

part 'business_session.g.dart';

/// Canonical keys for record types that can be governed by Business Sessions.
class BusinessSessionRecordTypes {
  static const String receipts = 'receipts';
  static const String invoices = 'invoices';
  static const String orders = 'orders';
  static const String bookingOrders = 'booking_orders';
  static const String extraServiceOrders = 'extra_service_orders';
  static const String services = 'services';
  static const String drafts = 'drafts';
  static const String expenses = 'expenses';
  static const String purchases = 'purchases';
  static const String customerAccountReceipts = 'customer_account_receipts';
  static const String bookings = 'bookings';
  static const String inventoryUpdates = 'inventory_updates';
  static const String storageRecords = 'storage_records';
  static const String productions = 'productions';
  static const String materialUsages = 'material_usages';
  static const String materialQuantityUpdates = 'material_quantity_updates';
  static const String productionItemQuantityUpdates =
      'production_item_quantity_updates';

  static const List<String> all = [
    receipts,
    invoices,
    orders,
    bookingOrders,
    extraServiceOrders,
    services,
    drafts,
    expenses,
    purchases,
    customerAccountReceipts,
    bookings,
    inventoryUpdates,
    storageRecords,
    productions,
    materialUsages,
    materialQuantityUpdates,
    productionItemQuantityUpdates,
  ];

  static const Set<String> _legacyDefaultKeys = {
    receipts,
    expenses,
    purchases,
    customerAccountReceipts,
    bookings,
    inventoryUpdates,
  };

  /// True when [saved] equals the legacy 6-item "all selected" list saved
  /// before the remaining record types were added, so newly added types
  /// default to selected as well.
  static bool isLegacyAllSelected(List<String>? saved) {
    return saved != null &&
        saved.length == _legacyDefaultKeys.length &&
        saved.toSet().containsAll(_legacyDefaultKeys);
  }

  // The keys there were before extraServiceOrders was added. A shop that
  // saved all of them had ticked every box, so the new type is controlled
  // for it too; a shop that left any of them off keeps it off until it is
  // ticked.
  static const Set<String> _keysBeforeExtraServiceOrders = {
    receipts,
    invoices,
    orders,
    bookingOrders,
    drafts,
    expenses,
    purchases,
    customerAccountReceipts,
    bookings,
    inventoryUpdates,
    storageRecords,
    productions,
    materialUsages,
    materialQuantityUpdates,
    productionItemQuantityUpdates,
  };

  // The keys there were before services was added. A shop that saved all of
  // them had ticked every box, so Services is controlled for it too.
  static const Set<String> _keysBeforeServices = {
    receipts,
    invoices,
    orders,
    bookingOrders,
    extraServiceOrders,
    drafts,
    expenses,
    purchases,
    customerAccountReceipts,
    bookings,
    inventoryUpdates,
    storageRecords,
    productions,
    materialUsages,
    materialQuantityUpdates,
    productionItemQuantityUpdates,
  };

  // The keys there were before storageRecords was added. A shop that saved
  // all of them had ticked every box, so Storage Records is controlled too.
  static const Set<String> _keysBeforeStorageRecords = {
    receipts,
    invoices,
    orders,
    bookingOrders,
    extraServiceOrders,
    services,
    drafts,
    expenses,
    purchases,
    customerAccountReceipts,
    bookings,
    inventoryUpdates,
    productions,
    materialUsages,
    materialQuantityUpdates,
    productionItemQuantityUpdates,
  };

  /// The record types [saved] controls, with the types added since it was
  /// saved filled in as described above. Null when [saved] is null (every
  /// type is controlled); the legacy 6-item list reads as every type.
  static Set<String>? controlledKeys(List<String>? saved) {
    if (saved == null) return null;
    if (isLegacyAllSelected(saved)) return all.toSet();
    final keys = saved.toSet();
    if (keys.containsAll(_keysBeforeExtraServiceOrders)) {
      keys.add(extraServiceOrders);
    }
    if (keys.containsAll(_keysBeforeServices)) {
      keys.add(services);
    }
    if (keys.containsAll(_keysBeforeStorageRecords)) {
      keys.add(storageRecords);
    }
    return keys;
  }

  static String labelFor(String key) {
    switch (key) {
      case receipts:
        return 'Sales & Receipts';
      case invoices:
        return 'Invoices';
      case orders:
        return 'Orders';
      case bookingOrders:
        return 'Room Booking Orders';
      case extraServiceOrders:
        return 'Extra Service Orders';
      case services:
        return 'Services';
      case drafts:
        return 'Drafts';
      case expenses:
        return 'Expenses';
      case purchases:
        return 'Purchases';
      case customerAccountReceipts:
        return 'Customer Account Receipts';
      case bookings:
        return 'Room Bookings';
      case inventoryUpdates:
        return 'Inventory / Quantity Updates';
      case storageRecords:
        return 'Storage Records';
      case productions:
        return 'Production Records';
      case materialUsages:
        return 'Material Usage Records';
      case materialQuantityUpdates:
        return 'Material Quantity Updates';
      case productionItemQuantityUpdates:
        return 'Production Item Quantity Updates';
      default:
        return key;
    }
  }
}

class BusinessOpenRule {
  static const String manual = 'manual';
  static const String autoImmediate = 'autoImmediate';
  static const String autoScheduled = 'autoScheduled';
}

class BusinessCloseRule {
  static const String manual = 'manual';
  static const String autoScheduled = 'autoScheduled';
}

class BusinessSessionStatus {
  static const String open = 'open';
  static const String closed = 'closed';
}

/// Optional per-department override for Business Open & Close scheduling.
class DepartmentSessionSchedule {
  final String? openRule;
  final String? closeRule;
  final String? autoOpenTimeString;
  final String? autoCloseTimeString;

  const DepartmentSessionSchedule({
    this.openRule,
    this.closeRule,
    this.autoOpenTimeString,
    this.autoCloseTimeString,
  });

  factory DepartmentSessionSchedule.fromJson(Map<String, dynamic> json) {
    return DepartmentSessionSchedule(
      openRule: json['open_rule'] as String?,
      closeRule: json['close_rule'] as String?,
      autoOpenTimeString: json['auto_open_time'] as String?,
      autoCloseTimeString: json['auto_close_time'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (openRule != null) 'open_rule': openRule,
      if (closeRule != null) 'close_rule': closeRule,
      if (autoOpenTimeString != null) 'auto_open_time': autoOpenTimeString,
      if (autoCloseTimeString != null) 'auto_close_time': autoCloseTimeString,
    };
  }

  DepartmentSessionSchedule copyWith({
    String? openRule,
    String? closeRule,
    String? autoOpenTimeString,
    String? autoCloseTimeString,
  }) {
    return DepartmentSessionSchedule(
      openRule: openRule ?? this.openRule,
      closeRule: closeRule ?? this.closeRule,
      autoOpenTimeString: autoOpenTimeString ?? this.autoOpenTimeString,
      autoCloseTimeString: autoCloseTimeString ?? this.autoCloseTimeString,
    );
  }
}

@HiveType(typeId: 191)
class BusinessSession {
  @HiveField(0)
  final String uuid;

  @HiveField(1)
  final int shopId;

  @HiveField(2)
  final String? departmentUuid;

  @HiveField(3)
  final String? departmentName;

  @HiveField(4)
  final DateTime openedAt;

  @HiveField(5)
  final String? openedByUserId;

  @HiveField(6)
  final String? openedByName;

  @HiveField(7)
  final DateTime? closedAt;

  @HiveField(8)
  final String? closedByUserId;

  @HiveField(9)
  final String? closedByName;

  @HiveField(10)
  final String status;

  @HiveField(11)
  final String? openMode;

  @HiveField(12)
  final String? closeMode;

  @HiveField(13)
  final DateTime? updatedAt;

  BusinessSession({
    required this.uuid,
    required this.shopId,
    this.departmentUuid,
    this.departmentName,
    required this.openedAt,
    this.openedByUserId,
    this.openedByName,
    this.closedAt,
    this.closedByUserId,
    this.closedByName,
    this.status = BusinessSessionStatus.open,
    this.openMode = BusinessOpenRule.manual,
    this.closeMode,
    this.updatedAt,
  });

  bool get isOpen => status == BusinessSessionStatus.open && closedAt == null;

  bool get isClosed => !isOpen;

  factory BusinessSession.fromJson(Map<String, dynamic> json) {
    return BusinessSession(
      uuid: json['uuid'] as String,
      shopId: (json['shop_id'] as num).toInt(),
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      openedAt: DateTime.parse(json['opened_at'] as String).toLocal(),
      openedByUserId: json['opened_by_user_id'] as String?,
      openedByName: json['opened_by_name'] as String?,
      closedAt:
          json['closed_at'] != null
              ? DateTime.parse(json['closed_at'] as String).toLocal()
              : null,
      closedByUserId: json['closed_by_user_id'] as String?,
      closedByName: json['closed_by_name'] as String?,
      status: (json['status'] as String?) ?? BusinessSessionStatus.open,
      openMode: json['open_mode'] as String?,
      closeMode: json['close_mode'] as String?,
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at'] as String).toLocal()
              : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'opened_at': openedAt.toUtc().toIso8601String(),
      'opened_by_user_id': openedByUserId,
      'opened_by_name': openedByName,
      'closed_at': closedAt?.toUtc().toIso8601String(),
      'closed_by_user_id': closedByUserId,
      'closed_by_name': closedByName,
      'status': status,
      'open_mode': openMode,
      'close_mode': closeMode,
      'updated_at': (updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
    };
  }

  BusinessSession copyWith({
    String? uuid,
    int? shopId,
    String? departmentUuid,
    String? departmentName,
    DateTime? openedAt,
    String? openedByUserId,
    String? openedByName,
    DateTime? closedAt,
    String? closedByUserId,
    String? closedByName,
    String? status,
    String? openMode,
    String? closeMode,
    DateTime? updatedAt,
  }) {
    return BusinessSession(
      uuid: uuid ?? this.uuid,
      shopId: shopId ?? this.shopId,
      departmentUuid: departmentUuid ?? this.departmentUuid,
      departmentName: departmentName ?? this.departmentName,
      openedAt: openedAt ?? this.openedAt,
      openedByUserId: openedByUserId ?? this.openedByUserId,
      openedByName: openedByName ?? this.openedByName,
      closedAt: closedAt ?? this.closedAt,
      closedByUserId: closedByUserId ?? this.closedByUserId,
      closedByName: closedByName ?? this.closedByName,
      status: status ?? this.status,
      openMode: openMode ?? this.openMode,
      closeMode: closeMode ?? this.closeMode,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
