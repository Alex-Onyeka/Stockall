import 'dart:convert';
import 'package:hive/hive.dart';

part 'service_record.g.dart';

@HiveType(typeId: 156)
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
  int serviceStatus; // 0: Pending, 1: Scheduled, 2: Ongoing, 3: Completed, 4: Cancelled

  @HiveField(23)
  int itemCount;

  @HiveField(24)
  String? comment;

  @HiveField(25)
  List<dynamic>? paymentRecordsRaw;

  @HiveField(26)
  List<dynamic>? itemsRaw;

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
    this.serviceStatus = 0,
    this.itemCount = 0,
    this.comment,
    this.paymentRecordsRaw,
    this.itemsRaw,
  });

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
      serviceStatus: (json['service_status'] as num?)?.toInt() ?? 0,
      itemCount: (json['item_count'] as num?)?.toInt() ?? 0,
      comment: json['comment']?.toString(),
      paymentRecordsRaw: rawPayments,
      itemsRaw: rawItems,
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
      'item_count': itemCount,
      'comment': comment,
      'payment_records': paymentRecords,
      'items': items,
    };
  }
}

