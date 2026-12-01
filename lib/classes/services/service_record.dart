import 'dart:convert';
import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_constants.dart';

part 'service_record.g.dart';

@HiveType(typeId: 162)
class ServiceRecordModel extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  int shopId;

  @HiveField(2)
  DateTime createdAt;

  @HiveField(3)
  DateTime updatedAt;

  @HiveField(4)
  String? userId;

  @HiveField(5)
  String? userName;

  @HiveField(6)
  String? departmentId;

  @HiveField(7)
  String? departmentName;

  @HiveField(8)
  String? customerId;

  @HiveField(9)
  String? customerName;

  @HiveField(10)
  double subtotal;

  @HiveField(11)
  double discount;

  @HiveField(12)
  double discountedAmount;

  @HiveField(13)
  double vat;

  @HiveField(14)
  double totalAmount;

  @HiveField(15)
  double totalCost;

  @HiveField(16)
  double profit;

  @HiveField(17)
  double margin;

  @HiveField(18)
  double amountPaid;

  @HiveField(19)
  double balance;

  @HiveField(20)
  int paymentMethod;

  @HiveField(21)
  int paymentStatus; // 0: Unpaid, 1: Partially paid, 2: Fully paid

  @HiveField(22)
  int serviceStatus; // Legacy: 0: Pending, 1: Scheduled, 2: Ongoing, 3: Completed, 4: Cancelled

  @HiveField(23)
  int itemCount;

  @HiveField(24)
  String? comment;

  @HiveField(25)
  List<dynamic>? paymentRecordsRaw;

  @HiveField(26)
  List<dynamic>? itemsRaw;

  // Generic Services transaction-level fields
  @HiveField(27)
  String transactionStatus; // 'booked' | 'in_progress' | 'completed' | 'cancelled'

  @HiveField(28)
  DateTime? scheduledStart;

  @HiveField(29)
  DateTime? scheduledEnd;

  @HiveField(30)
  String? assignedStaffType; // 'real_user' | 'sub_staff'

  @HiveField(31)
  String? assignedUserId;

  @HiveField(32)
  String? assignedSubStaffUuid;

  @HiveField(33)
  String? assignedStaffName;

  ServiceRecordModel({
    required this.uuid,
    required this.shopId,
    required this.createdAt,
    required this.updatedAt,
    this.userId,
    this.userName,
    this.departmentId,
    this.departmentName,
    this.customerId,
    this.customerName,
    this.subtotal = 0.0,
    this.discount = 0.0,
    this.discountedAmount = 0.0,
    this.vat = 0.0,
    this.totalAmount = 0.0,
    this.totalCost = 0.0,
    this.profit = 0.0,
    this.margin = 0.0,
    this.amountPaid = 0.0,
    this.balance = 0.0,
    this.paymentMethod = 0,
    this.paymentStatus = 0,
    int? serviceStatus,
    this.itemCount = 0,
    this.comment,
    this.paymentRecordsRaw,
    this.itemsRaw,
    String? transactionStatus,
    this.scheduledStart,
    this.scheduledEnd,
    this.assignedStaffType,
    this.assignedUserId,
    this.assignedSubStaffUuid,
    this.assignedStaffName,
  })  : transactionStatus = _normalizeTransactionStatus(
          transactionStatus ??
              ServiceStatus.fromLegacyServiceStatus(serviceStatus).value,
        ),
        serviceStatus = serviceStatus ??
            ServiceStatus.fromString(
              transactionStatus,
              fallback: ServiceStatus.booked,
            ).toLegacyServiceStatus();

  static String _normalizeTransactionStatus(String raw) {
    final key = ServiceStatusDefinition.normalizeKey(raw);
    if (key.isEmpty || key == 'available' || key == 'unavailable') {
      return ServiceStatus.booked.value;
    }
    return key;
  }

  ServiceStatus get transactionStatusEnum {
    final parsed = ServiceStatus.fromString(
      transactionStatus,
      fallback: ServiceStatus.fromLegacyServiceStatus(serviceStatus),
    );
    return parsed.isTransactionStatus ? parsed : ServiceStatus.booked;
  }

  set transactionStatusEnum(ServiceStatus status) {
    final normalized =
        status.isTransactionStatus ? status : ServiceStatus.booked;
    transactionStatus = normalized.value;
    serviceStatus = normalized.toLegacyServiceStatus();
  }

  /// Sets any transaction/workflow status key (e.g. 'booked', 'processing',
  /// 'en_route', 'delivered', 'completed', 'cancelled', or custom keys),
  /// while rejecting catalogue-only statuses ('available', 'unavailable').
  bool setTransactionStatusKey(String rawKey) {
    final key = ServiceStatusDefinition.normalizeKey(rawKey);
    if (key.isEmpty || key == 'available' || key == 'unavailable') {
      return false;
    }
    transactionStatus = key;
    serviceStatus = ServiceStatus.fromString(
      key,
      fallback: ServiceStatus.booked,
    ).toLegacyServiceStatus();
    return true;
  }

  ServiceStatusDefinition get transactionStatusDefinition {
    return ServiceStatusCatalog.findByKey(transactionStatus) ??
        ServiceStatusDefinition(
          key: transactionStatus,
          label: transactionStatus,
          colorValue: 0xFF607D8B,
          scope: ServiceStatusScope.transaction,
          isCustom: true,
        );
  }

  bool get hasSchedule => scheduledStart != null || scheduledEnd != null;

  ServiceStaffAssignment? get staffAssignment {
    final type = ServiceStaffType.fromString(assignedStaffType);
    if (type == ServiceStaffType.subStaff &&
        assignedSubStaffUuid != null &&
        assignedSubStaffUuid!.isNotEmpty) {
      return ServiceStaffAssignment.subStaff(
        subStaffUuid: assignedSubStaffUuid!,
        staffName: assignedStaffName ?? userName,
      );
    }
    if (type == ServiceStaffType.realUser &&
        assignedUserId != null &&
        assignedUserId!.isNotEmpty) {
      return ServiceStaffAssignment.realUser(
        userId: assignedUserId!,
        staffName: assignedStaffName ?? userName,
      );
    }
    if (assignedSubStaffUuid != null && assignedSubStaffUuid!.isNotEmpty) {
      return ServiceStaffAssignment.subStaff(
        subStaffUuid: assignedSubStaffUuid!,
        staffName: assignedStaffName ?? userName,
      );
    }
    if (assignedUserId != null && assignedUserId!.isNotEmpty) {
      return ServiceStaffAssignment.realUser(
        userId: assignedUserId!,
        staffName: assignedStaffName ?? userName,
      );
    }
    return null;
  }

  void applyStaffAssignment(ServiceStaffAssignment assignment) {
    assignedStaffType = assignment.staffType.value;
    assignedUserId = assignment.userId;
    assignedSubStaffUuid = assignment.subStaffUuid;
    if (assignment.staffName != null) {
      assignedStaffName = assignment.staffName;
    }
  }

  List<Map<String, dynamic>> get paymentRecords {
    if (paymentRecordsRaw == null) return [];
    return paymentRecordsRaw!.map((e) {
      if (e is Map) {
        return Map<String, dynamic>.from(e);
      }
      return <String, dynamic>{};
    }).toList();
  }

  set paymentRecords(List<Map<String, dynamic>> records) {
    paymentRecordsRaw = records;
  }

  List<Map<String, dynamic>> get items {
    if (itemsRaw == null) return [];
    return itemsRaw!.map((e) {
      if (e is Map) {
        return Map<String, dynamic>.from(e);
      }
      return <String, dynamic>{};
    }).toList();
  }

  set items(List<Map<String, dynamic>> itemsList) {
    itemsRaw = itemsList;
  }

  factory ServiceRecordModel.fromJson(Map<String, dynamic> json) {
    List<dynamic>? rawItems;
    if (json['items'] is List) {
      rawItems = json['items'];
    } else if (json['items'] is String) {
      try {
        rawItems = jsonDecode(json['items']);
      } catch (_) {}
    }

    List<dynamic>? rawPayments;
    if (json['payment_records'] is List) {
      rawPayments = json['payment_records'];
    } else if (json['payment_records'] is String) {
      try {
        rawPayments = jsonDecode(json['payment_records']);
      } catch (_) {}
    }

    final int? legacyServiceStatus =
        (json['service_status'] as num?)?.toInt();
    final String resolvedTxStatus = json['transaction_status'] != null
        ? _normalizeTransactionStatus(json['transaction_status'].toString())
        : ServiceStatus.fromLegacyServiceStatus(legacyServiceStatus).value;

    final assignment = ServiceStaffAssignment.fromJson(json);

    return ServiceRecordModel(
      uuid: json['uuid']?.toString() ?? '',
      shopId: json['shop_id'] is int
          ? json['shop_id']
          : int.tryParse(json['shop_id']?.toString() ?? '0') ?? 0,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      userId: json['user_id']?.toString(),
      userName: json['user_name']?.toString(),
      departmentId: json['department_id']?.toString(),
      departmentName: json['department_name']?.toString(),
      customerId: json['customer_id']?.toString(),
      customerName: json['customer_name']?.toString(),
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      discount: (json['discount'] as num?)?.toDouble() ?? 0.0,
      discountedAmount: (json['discounted_amount'] as num?)?.toDouble() ?? 0.0,
      vat: (json['vat'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      totalCost: (json['total_cost'] as num?)?.toDouble() ?? 0.0,
      profit: (json['profit'] as num?)?.toDouble() ?? 0.0,
      margin: (json['margin'] as num?)?.toDouble() ?? 0.0,
      amountPaid: (json['amount_paid'] as num?)?.toDouble() ?? 0.0,
      balance: (json['balance'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: (json['payment_method'] as num?)?.toInt() ?? 0,
      paymentStatus: (json['payment_status'] as num?)?.toInt() ?? 0,
      serviceStatus: legacyServiceStatus ??
          ServiceStatus.fromString(resolvedTxStatus).toLegacyServiceStatus(),
      itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
      comment: json['comment']?.toString(),
      paymentRecordsRaw: rawPayments,
      itemsRaw: rawItems,
      transactionStatus: resolvedTxStatus,
      scheduledStart: json['scheduled_start'] != null
          ? DateTime.tryParse(json['scheduled_start'].toString())
          : null,
      scheduledEnd: json['scheduled_end'] != null
          ? DateTime.tryParse(json['scheduled_end'].toString())
          : null,
      assignedStaffType: assignment?.staffType.value ??
          json['assigned_staff_type']?.toString(),
      assignedUserId:
          assignment?.userId ?? json['assigned_user_id']?.toString(),
      assignedSubStaffUuid: assignment?.subStaffUuid ??
          json['assigned_sub_staff_uuid']?.toString(),
      assignedStaffName:
          json['assigned_staff_name']?.toString() ?? assignment?.staffName,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'user_id': userId,
      'user_name': userName,
      'department_id': departmentId,
      'department_name': departmentName,
      'customer_id': customerId,
      'customer_name': customerName,
      'subtotal': subtotal,
      'discount': discount,
      'discounted_amount': discountedAmount,
      'vat': vat,
      'total_amount': totalAmount,
      'total_cost': totalCost,
      'profit': profit,
      'margin': margin,
      'amount_paid': amountPaid,
      'balance': balance,
      'payment_method': paymentMethod,
      'payment_status': paymentStatus,
      'service_status': serviceStatus,
      'transaction_status': transactionStatusEnum.value,
      'scheduled_start': scheduledStart?.toIso8601String(),
      'scheduled_end': scheduledEnd?.toIso8601String(),
      'assigned_staff_type': assignedStaffType,
      'assigned_user_id': assignedUserId,
      'assigned_sub_staff_uuid': assignedSubStaffUuid,
      'assigned_staff_name': assignedStaffName,
      'item_count': itemCount,
      'comment': comment,
      'payment_records': paymentRecords,
      'items': items,
    };
  }
}
