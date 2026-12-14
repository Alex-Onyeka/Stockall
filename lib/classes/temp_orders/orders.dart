import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/main.dart';

part 'orders.g.dart';

@HiveType(typeId: 134)
class Orders extends HiveObject {
  @HiveField(0)
  String? uuid;

  @HiveField(1)
  DateTime createdAt;

  @HiveField(2)
  int shopId;

  @HiveField(3)
  String? staffId;

  @HiveField(4)
  String? staffName;

  @HiveField(5)
  String? customerId;

  @HiveField(6)
  String? customerName;

  @HiveField(7)
  String? departmentUuid;

  @HiveField(8)
  String? departmentName;

  @HiveField(9)
  double? total;

  @HiveField(10)
  List<OrderItems> orderItems;

  @HiveField(11)
  DateTime? updatedAt;

  @HiveField(12)
  String? barcode;

  @HiveField(13)
  double? vat;

  @HiveField(14)
  String? comment;

  @HiveField(15)
  double? originalCost;

  @HiveField(16)
  double? balance;

  @HiveField(17)
  double? generalDiscount;

  @HiveField(18)
  double? fixedDiscount;

  @HiveField(19)
  String? cartName;

  @HiveField(20)
  String? subStaffName;

  @HiveField(21)
  String? subStaffUuid;

  // The room booking this order was made for (Booking Details' New
  // Order), else null.
  @HiveField(22)
  String? bookingUuid;

  @HiveField(23)
  String? sessionUuid;

  @HiveField(24)
  String? checkoutStaffUuid;

  @HiveField(25)
  String? checkoutStaffName;

  Orders({
    required this.createdAt,
    required this.shopId,
    this.staffId,
    String? staffName,
    this.departmentName,
    this.departmentUuid,
    this.uuid,
    this.total,
    this.customerId,
    required this.customerName,
    required this.orderItems,
    required this.updatedAt,
    required this.barcode,
    required this.vat,
    required this.comment,
    required this.originalCost,
    required this.balance,
    required this.cartName,
    required this.fixedDiscount,
    required this.generalDiscount,
    required this.subStaffName,
    required this.subStaffUuid,
    this.bookingUuid,
    this.sessionUuid,
    this.checkoutStaffUuid,
    String? checkoutStaffName,
  }) : staffName = cleanCashierName(staffName),
       checkoutStaffName = cleanCashierName(checkoutStaffName);

  factory Orders.fromJson(Map<String, dynamic> json) {
    return Orders(
      createdAt:
          DateTime.parse(json['created_at']).toLocal(),
      shopId: json['shop_id'],
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      uuid: json['uuid'] as String?,
      total: (json['total'] as num?)?.toDouble(),
      customerId: json['customer_uuid'] as String?,
      customerName: json['customer_name'] as String?,
      orderItems:
          (json['items'] as List<dynamic>? ?? [])
              .map(
                (e) => OrderItems.fromJson(
                  e as Map<String, dynamic>,
                ),
              )
              .toList(),
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at'] as String)
              : null,
      barcode: json['barcode'] as String?,
      vat: (json['vat'] as num?)?.toDouble(),
      comment: json['comment'] as String?,
      originalCost:
          (json['original_cost'] as num?)?.toDouble(),
      balance: (json['balance'] as num?)?.toDouble(),
      cartName: json['cart_name'] as String?,
      fixedDiscount:
          (json['fixed_discount'] as num?)?.toDouble(),
      generalDiscount:
          (json['general_discount'] as num?)?.toDouble(),
      subStaffName: json['sub_staff_name'] as String?,
      subStaffUuid: json['sub_staff_uuid'] as String?,
      bookingUuid: json['booking_uuid'] as String?,
      sessionUuid: json['session_uuid'] as String?,
      checkoutStaffUuid: json['checkout_staff_uuid'] as String?,
      checkoutStaffName: json['checkout_staff_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
      'created_at': createdAt.toUtc().toIso8601String(),
      'shop_id': shopId,
      'staff_id': staffId,
      'staff_name': staffName,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'uuid': uuid,
      'customer_uuid': customerId,
      'customer_name': customerName,
      'total': total,
      'items': orderItems.map((e) => e.toJson()).toList(),
      ...appointmentDatesJson(orderItems),
      'updated_at': updatedAt?.toIso8601String(),
      'barcode': barcode,
      'vat': vat,
      'comment': comment,
      'original_cost': originalCost,
      'balance': balance,
      'general_discount': generalDiscount,
      'fixed_discount': fixedDiscount,
      'cart_name': cartName,
      'sub_staff_name': subStaffName,
      'sub_staff_uuid': subStaffUuid,
      // Only on orders made from a booking, so other orders don't depend
      // on the booking_uuid column.
      if (bookingUuid != null) 'booking_uuid': bookingUuid,
      if (sessionUuid != null) 'session_uuid': sessionUuid,
      if (checkoutStaffUuid != null) 'checkout_staff_uuid': checkoutStaffUuid,
      if (checkoutStaffName != null) 'checkout_staff_name': checkoutStaffName,
    };
  }

  Orders copyWith({
    String? uuid,
    DateTime? createdAt,
    int? shopId,
    String? staffId,
    String? staffName,
    String? departmentName,
    String? departmentUuid,
    double? total,
    String? customerId,
    String? customerName,
    bool? isCustomPriceSet,
    List<OrderItems>? orderItems,
    DateTime? updatedAt,
    String? barcode,
    double? vat,
    String? comment,
    double? originalCost,
    double? balance,
    double? generalDiscount,
    double? fixedDiscount,
    String? cartName,
    String? subStaffName,
    String? subStaffUuid,
    String? bookingUuid,
    String? sessionUuid,
    String? checkoutStaffUuid,
    String? checkoutStaffName,
  }) {
    return Orders(
      uuid: uuid ?? this.uuid,
      createdAt: createdAt ?? this.createdAt,
      orderItems: orderItems ?? this.orderItems,
      shopId: shopId ?? this.shopId,
      customerName: customerName ?? this.customerName,
      departmentName: departmentName ?? this.departmentName,
      departmentUuid: departmentUuid ?? this.departmentUuid,
      staffId: staffId ?? this.staffId,
      staffName: staffName ?? this.staffName,
      customerId: customerId ?? this.customerId,
      total: total ?? this.total,
      updatedAt: updatedAt ?? this.updatedAt,
      barcode: barcode ?? this.barcode,
      vat: vat ?? this.vat,
      comment: comment ?? this.comment,
      originalCost: originalCost ?? this.originalCost,
      balance: balance ?? this.balance,
      cartName: cartName ?? this.cartName,
      fixedDiscount: fixedDiscount ?? this.fixedDiscount,
      generalDiscount:
          generalDiscount ?? this.generalDiscount,
      subStaffName: subStaffName ?? this.subStaffName,
      subStaffUuid: subStaffUuid ?? this.subStaffUuid,
      bookingUuid: bookingUuid ?? this.bookingUuid,
      sessionUuid: sessionUuid ?? this.sessionUuid,
      checkoutStaffUuid:
          checkoutStaffUuid ?? this.checkoutStaffUuid,
      checkoutStaffName:
          checkoutStaffName ?? this.checkoutStaffName,
    );
  }

  OrderItems? getOrderItem({required OrderItems newItem}) {
    return orderItems
            .where((item) => item.uuid == newItem.uuid)
            .isNotEmpty
        ? orderItems
            .where((item) => item.uuid == newItem.uuid)
            .first
        : null;
  }

  double getTotalPayment() {
    var receipts = returnReceiptProviderSingle().receipts
        .where((item) => item.orderUuid == uuid);
    return receipts
        .map((item) => item.getTotalRevenue())
        .fold(0, (a, b) => a + b);
  }

  double getCalculatedRemainingBalance() {
    // return orderItems
    //     .where((item) => item.remainingQuantity != 0)
    //     .map((item) => item.getRemainingBalance())
    //     .fold(0, (a, b) => a + b);
    var value =
        getTotalMainRevenueOrder() - getTotalPayment();
    return value < 0 ? 0 : value;
  }

  int getOrderStatus() {
    if (getCalculatedRemainingBalance() ==
        getTotalMainRevenueOrder()) {
      return 0;
    } else if (getCalculatedRemainingBalance() <
            getTotalMainRevenueOrder() &&
        getCalculatedRemainingBalance() > 0) {
      return 1;
    } else {
      return 2;
    }
  }

  double getTotalMainRevenueOrder() {
    return total ?? 0;
  }

  // Holds appointments and nothing else (not on a room booking).
  bool get isAppointmentsOnly =>
      bookingUuid == null && holdsOnlyAppointments(orderItems);

  // The number the order pages show.
  String get number => barcode ?? returnOnlyDigits(uuid ?? '');

  // Every line was called off and nothing was delivered.
  bool get isCancelled =>
      orderItems.isNotEmpty &&
      orderItems.every((item) => item.chargedShare == 0);

  // The order's fixed discount without the part of it on lines that
  // were called off: that part left with them.
  double? get chargedFixedDiscount {
    final fixed = fixedDiscount;
    if (fixed == null) return null;
    final calledOff = orderItems.fold<double>(
      0,
      (total, item) =>
          total + (item.discountedAmount ?? 0) * (1 - item.chargedShare),
    );
    return (fixed - calledOff).clamp(0.0, double.infinity);
  }

  // The total, subtotal and balance for the lines charged now, after
  // an appointment is called off or booked again. [before]: the lines
  // [total] was worked out for. The discount is already in each line's
  // revenue, and VAT and service charge are percentages, so they stay
  // in proportion.
  void recountTotal({required List<OrderItems> before}) {
    double sum(
      List<OrderItems> items,
      double Function(OrderItems item) amount,
    ) => items.fold(0, (total, item) => total + amount(item));
    double charged(OrderItems item) =>
        item.getTotalRevenue() * item.chargedShare;

    final oldNet = sum(before, charged);
    final newNet = sum(orderItems, charged);
    if ((oldNet - newNet).abs() < 0.001) return;
    final oldTotal = total ?? 0;
    final rate =
        oldNet > 0.001
            ? oldTotal / oldNet
            : 1 +
                (vat ?? 0) / 100 +
                returnShopProvider().getServiceChargePercent() / 100;
    final newTotal = newNet * rate;
    balance = ((balance ?? oldTotal) + newTotal - oldTotal).clamp(
      0.0,
      double.infinity,
    );
    total = newTotal;
    originalCost = sum(
      orderItems,
      (item) => item.getTotalOriginalSellingPrice() * item.chargedShare,
    );
  }
}
