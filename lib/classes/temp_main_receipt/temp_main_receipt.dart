import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/main.dart';

part 'temp_main_receipt.g.dart';

@HiveType(typeId: 3)
class TempMainReceipt extends HiveObject {
  @HiveField(0)
  int? id;

  @HiveField(1)
  String? barcode;

  @HiveField(2)
  DateTime createdAt;

  @HiveField(3)
  int shopId;

  @HiveField(4)
  String? staffId;

  @HiveField(5)
  String? staffName;

  @HiveField(6)
  int? customerId;

  @HiveField(7)
  String? customerName;

  @HiveField(8)
  String paymentMethod;

  @HiveField(9)
  double cashAlt;

  @HiveField(10)
  double bank;

  @HiveField(11)
  String? departmentName;

  @HiveField(12)
  int? departmentUuid;

  @HiveField(13)
  bool isInvoice;

  @HiveField(14)
  String? uuid;

  @HiveField(15)
  String? customerUuid;

  @HiveField(16)
  double? generalDiscount;

  @HiveField(17)
  double? fixedDiscount;

  @HiveField(18)
  double? vat;

  @HiveField(19)
  double? originalCost;

  @HiveField(20)
  String? invoiceUuid;

  @HiveField(21)
  double? balance;

  @HiveField(22)
  String? subStaffUuid;

  @HiveField(23)
  String? departmentUuidNew;

  @HiveField(24)
  String? cartName;

  @HiveField(25)
  String? subStaffName;

  @HiveField(26)
  String? comment;

  @HiveField(27)
  double? customerAccount;

  @HiveField(28)
  String? orderUuid;

  @HiveField(29)
  int? salesTypeIndex;

  // Lines sold on this receipt, also written to product_sales.
  // Null or empty on receipts saved before this field existed.
  @HiveField(30)
  List<TempProductSaleRecord>? items;

  @HiveField(31)
  List<TempProductSaleRecord>? tempItems;

  @HiveField(32)
  List<PaymentEntry>? paymentEntries;

  @HiveField(33)
  PaymentMethod? selectedBank;

  // Hotel bookings. Set on booking payment (salesTypeIndex 4) and
  // booking refund (salesTypeIndex 5) receipts, null on all others.
  @HiveField(34)
  String? bookingUuid;

  @HiveField(35)
  String? roomUuid;

  @HiveField(36)
  String? roomName;

  @HiveField(37)
  DateTime? bookingStart;

  @HiveField(38)
  DateTime? bookingEnd;

  @HiveField(39)
  String? sessionUuid;

  @HiveField(40)
  double? serviceCharge;

  @HiveField(41)
  String? checkoutStaffUuid;

  @HiveField(42)
  String? checkoutStaffName;

  // Service records (mirrors hotel bookings). Set on service record payment
  // (salesTypeIndex 6), refund (7), and linked item receipts (1).
  @HiveField(43)
  String? serviceRecordUuid;

  @HiveField(44)
  String? serviceRecordServiceUuid;

  @HiveField(45)
  String? serviceRecordServiceName;

  @HiveField(46)
  DateTime? serviceRecordStart;

  @HiveField(47)
  DateTime? serviceRecordEnd;

  @HiveField(48)
  String? customerPhone;

  @HiveField(49)
  String? customerIdNumber;

  @HiveField(50)
  String? serviceRecordAttendantName;

  TempMainReceipt({
    this.id,
    this.barcode,
    required this.createdAt,
    required this.shopId,
    required this.staffId,
    required this.staffName,
    this.customerId,
    this.customerName,
    this.customerPhone,
    this.customerIdNumber,
    required this.paymentMethod,
    required this.bank,
    required this.cashAlt,
    required this.departmentName,
    this.departmentUuid,
    required this.isInvoice,
    this.uuid,
    this.customerUuid,
    this.generalDiscount,
    this.fixedDiscount,
    this.vat,
    this.originalCost,
    this.invoiceUuid,
    this.balance,
    this.subStaffUuid,
    required this.departmentUuidNew,
    required this.cartName,
    required this.subStaffName,
    required this.comment,
    required this.customerAccount,
    this.orderUuid,
    required this.salesTypeIndex,
    this.items,
    this.tempItems,
    this.paymentEntries,
    this.selectedBank,
    this.bookingUuid,
    this.roomUuid,
    this.roomName,
    this.bookingStart,
    this.bookingEnd,
    this.sessionUuid,
    this.serviceCharge,
    this.checkoutStaffUuid,
    this.checkoutStaffName,
    this.serviceRecordUuid,
    this.serviceRecordServiceUuid,
    this.serviceRecordServiceName,
    this.serviceRecordStart,
    this.serviceRecordEnd,
    this.serviceRecordAttendantName,
  });

  factory TempMainReceipt.fromJson(
    Map<String, dynamic> json,
  ) {
    return TempMainReceipt(
      id: json['id'] as int?,
      barcode: json['barcode'] as String?,
      createdAt:
          DateTime.parse(json['created_at']).toLocal(),
      shopId: json['shop_id'],
      staffId: json['staff_id'] as String?,
      staffName: json['staff_name'] as String?,
      customerId: json['customer_id'],
      customerName: json['customer_name'] as String?,
      paymentMethod: json['payment_method'],
      cashAlt: (json['cash_alt'] as num).toDouble(),
      bank: (json['bank'] as num).toDouble(),
      originalCost:
          (json['original_cost'] as num?)?.toDouble(),
      departmentUuid: json['department_uuid'],
      departmentName: json['department_name'],
      isInvoice: json['is_invoice'],
      uuid: json['uuid'] as String?,
      customerUuid: json['customer_uuid'] as String?,
      generalDiscount:
          (json['general_discount'] as num?)?.toDouble(),
      fixedDiscount:
          (json['fixed_discount'] as num?)?.toDouble(),
      vat: (json['vat'] as num?)?.toDouble(),
      invoiceUuid: json['invoice_uuid'] as String?,
      balance: (json['balance'] as num?)?.toDouble(),
      subStaffUuid: json['sub_staff_uuid'] as String?,
      departmentUuidNew:
          json['department_uuid_new'] as String?,
      cartName: json['cart_name'] as String?,
      subStaffName: json['sub_staff_name'] as String?,
      comment: json['comment'] as String?,
      customerAccount:
          (json['customer_account'] as num?)?.toDouble(),
      orderUuid: json['order_uuid'] as String?,
      salesTypeIndex: json['sale_type_index'] as int?,
      items: TempProductSaleRecord.itemsFromJson(
        json['items'],
      ),
      paymentEntries:
          json['payment_entries'] != null
              ? (json['payment_entries'] as List)
                  .map(
                    (e) => PaymentEntry.fromJson(
                      e as Map<String, dynamic>,
                    ),
                  )
                  .toList()
              : null,
      selectedBank:
          json['selected_bank'] != null
              ? PaymentMethod.fromJson(
                json['selected_bank'],
              )
              : null,
      bookingUuid: json['booking_uuid'] as String?,
      roomUuid: json['room_uuid'] as String?,
      roomName: json['room_name'] as String?,
      bookingStart:
          json['booking_start'] != null
              ? DateTime.parse(
                json['booking_start'],
              ).toLocal()
              : null,
      bookingEnd:
          json['booking_end'] != null
              ? DateTime.parse(json['booking_end']).toLocal()
              : null,
      sessionUuid: json['session_uuid'] as String?,
      serviceCharge: (json['service_charge'] as num?)?.toDouble(),
      checkoutStaffUuid: json['checkout_staff_uuid'] as String?,
      checkoutStaffName: json['checkout_staff_name'] as String?,
      serviceRecordUuid: json['service_record_uuid'] as String?,
      serviceRecordServiceUuid: json['service_record_service_uuid'] as String?,
      serviceRecordServiceName: json['service_record_service_name'] as String?,
      serviceRecordStart:
          json['service_record_start'] != null
              ? DateTime.parse(json['service_record_start']).toLocal()
              : null,
      serviceRecordEnd:
          json['service_record_end'] != null
              ? DateTime.parse(json['service_record_end']).toLocal()
              : null,
      customerPhone: json['customer_phone'] as String?,
      customerIdNumber: json['customer_id_number'] as String?,
      serviceRecordAttendantName:
          json['service_record_attendant_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      // 'id': id,
      'barcode': barcode,
      'created_at': createdAt.toUtc().toIso8601String(),
      'shop_id': shopId,
      'staff_id': staffId,
      'staff_name': staffName,
      'customer_id': customerId,
      'customer_name': customerName,
      'payment_method': paymentMethod,
      'cash_alt': cashAlt,
      'bank': bank,
      'original_cost': originalCost,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'is_invoice': isInvoice,
      'uuid': uuid,
      'customer_uuid': customerUuid,
      'general_discount': generalDiscount,
      'fixed_discount': fixedDiscount,
      'vat': vat,
      'invoice_uuid': invoiceUuid,
      'balance': balance,
      'sub_staff_uuid': subStaffUuid,
      'department_uuid_new': departmentUuidNew,
      'cart_name': cartName,
      'sub_staff_name': subStaffName,
      'comment': comment,
      'customer_account': customerAccount,
      'order_uuid': orderUuid,
      'sale_type_index': salesTypeIndex,
      // Left out when empty so an update never clears stored items.
      if (items?.isNotEmpty == true)
        'items': TempProductSaleRecord.itemsToJson(items!),
      if (paymentEntries?.isNotEmpty == true)
        'payment_entries':
            paymentEntries!.map((e) => e.toJson()).toList(),
      if (selectedBank != null)
        'selected_bank': selectedBank!.toJson(),
      // Booking keys only when set, so receipts keep syncing on a
      // database that doesn't have the booking columns yet.
      if (bookingUuid != null) 'booking_uuid': bookingUuid,
      if (roomUuid != null) 'room_uuid': roomUuid,
      if (roomName != null) 'room_name': roomName,
      if (bookingStart != null)
        'booking_start':
            bookingStart!.toUtc().toIso8601String(),
      if (bookingEnd != null)
        'booking_end': bookingEnd!.toUtc().toIso8601String(),
      if (sessionUuid != null) 'session_uuid': sessionUuid,
      if (serviceCharge != null) 'service_charge': serviceCharge,
      if (checkoutStaffUuid != null) 'checkout_staff_uuid': checkoutStaffUuid,
      if (checkoutStaffName != null) 'checkout_staff_name': checkoutStaffName,
      if (serviceRecordUuid != null) 'service_record_uuid': serviceRecordUuid,
      if (serviceRecordServiceUuid != null)
        'service_record_service_uuid': serviceRecordServiceUuid,
      if (customerPhone != null && customerPhone!.trim().isNotEmpty)
        'customer_phone': customerPhone!.trim(),
      if (customerIdNumber != null && customerIdNumber!.trim().isNotEmpty)
        'customer_id_number': customerIdNumber!.trim(),
      if (serviceRecordServiceName != null)
        'service_record_service_name': serviceRecordServiceName,
      if (serviceRecordStart != null)
        'service_record_start': serviceRecordStart!.toUtc().toIso8601String(),
      if (serviceRecordEnd != null)
        'service_record_end': serviceRecordEnd!.toUtc().toIso8601String(),
      if (customerPhone != null) 'customer_phone': customerPhone,
      if (customerIdNumber != null) 'customer_id_number': customerIdNumber,
      if (serviceRecordAttendantName != null)
        'service_record_attendant_name': serviceRecordAttendantName,
    };
  }

  TempMainReceipt copyWith({
    int? id,
    String? barcode,
    DateTime? createdAt,
    int? shopId,
    String? staffId,
    String? staffName,
    int? customerId,
    String? customerName,
    String? paymentMethod,
    double? cashAlt,
    double? bank,
    String? departmentName,
    int? departmentUuid,
    bool? isInvoice,
    String? uuid,
    String? customerUuid,
    double? generalDiscount,
    double? fixedDiscount,
    double? vat,
    double? originalCost,
    String? invoiceUuid,
    double? balance,
    String? subStaffUuid,
    String? departmentUuidNew,
    String? cartName,
    String? subStaffName,
    String? comment,
    double? customerAccount,
    String? orderUuid,
    int? salesTypeIndex,
    List<TempProductSaleRecord>? items,
    List<TempProductSaleRecord>? tempItems,
    List<PaymentEntry>? paymentEntries,
    PaymentMethod? selectedBank,
    String? bookingUuid,
    String? roomUuid,
    String? roomName,
    DateTime? bookingStart,
    DateTime? bookingEnd,
    String? sessionUuid,
    double? serviceCharge,
    String? serviceRecordUuid,
    String? serviceRecordServiceUuid,
    String? serviceRecordServiceName,
    DateTime? serviceRecordStart,
    DateTime? serviceRecordEnd,
    String? customerPhone,
    String? customerIdNumber,
    String? serviceRecordAttendantName,
  }) {
    return TempMainReceipt(
      id: id ?? this.id,
      barcode: barcode ?? this.barcode,
      createdAt: createdAt ?? this.createdAt,
      shopId: shopId ?? this.shopId,
      staffId: staffId ?? this.staffId,
      staffName: staffName ?? this.staffName,
      customerId: customerId ?? this.customerId,
      customerName: customerName ?? this.customerName,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      cashAlt: cashAlt ?? this.cashAlt,
      bank: bank ?? this.bank,
      departmentName: departmentName ?? this.departmentName,
      departmentUuid: departmentUuid ?? this.departmentUuid,
      isInvoice: isInvoice ?? this.isInvoice,
      uuid: uuid ?? this.uuid,
      customerUuid: customerUuid ?? this.customerUuid,
      generalDiscount:
          generalDiscount ?? this.generalDiscount,
      fixedDiscount: fixedDiscount ?? this.fixedDiscount,
      vat: vat ?? this.vat,
      originalCost: originalCost ?? this.originalCost,
      invoiceUuid: invoiceUuid ?? this.invoiceUuid,
      balance: balance ?? this.balance,
      subStaffUuid: subStaffUuid ?? this.subStaffUuid,
      departmentUuidNew:
          departmentUuidNew ?? this.departmentUuidNew,
      cartName: cartName ?? this.cartName,
      subStaffName: subStaffName ?? this.subStaffName,
      comment: comment ?? this.comment,
      customerAccount:
          customerAccount ?? this.customerAccount,
      orderUuid: orderUuid ?? this.orderUuid,
      salesTypeIndex: salesTypeIndex ?? this.salesTypeIndex,
      items: items ?? this.items,
      tempItems: tempItems ?? this.tempItems,
      paymentEntries: paymentEntries ?? this.paymentEntries,
      selectedBank: selectedBank ?? this.selectedBank,
      bookingUuid: bookingUuid ?? this.bookingUuid,
      roomUuid: roomUuid ?? this.roomUuid,
      roomName: roomName ?? this.roomName,
      bookingStart: bookingStart ?? this.bookingStart,
      bookingEnd: bookingEnd ?? this.bookingEnd,
      sessionUuid: sessionUuid ?? this.sessionUuid,
      serviceCharge: serviceCharge ?? this.serviceCharge,
      serviceRecordUuid: serviceRecordUuid ?? this.serviceRecordUuid,
      serviceRecordServiceUuid:
          serviceRecordServiceUuid ?? this.serviceRecordServiceUuid,
      serviceRecordServiceName:
          serviceRecordServiceName ?? this.serviceRecordServiceName,
      serviceRecordStart: serviceRecordStart ?? this.serviceRecordStart,
      serviceRecordEnd: serviceRecordEnd ?? this.serviceRecordEnd,
      customerPhone: customerPhone ?? this.customerPhone,
      customerIdNumber: customerIdNumber ?? this.customerIdNumber,
      serviceRecordAttendantName:
          serviceRecordAttendantName ?? this.serviceRecordAttendantName,
    );
  }

  List<TempProductSaleRecord> getItems({
    BuildContext? context,
  }) {
    if (items == null || items!.isEmpty) {
      if (context == null) {
        return returnReceiptProviderSingle().mainSales
            .where((item) => item.receiptUuid == uuid)
            .toList();
      } else {
        return returnReceiptProvider(context, listen: true)
            .mainSales
            .where((item) => item.receiptUuid == uuid)
            .toList();
      }
    } else {
      return items ?? [];
    }
  }

  List<TempProductSaleRecord> getItemsNoVoid() {
    return getItems()
        .where((item) => item.isVoid != true)
        .toList();
  }

  List<TempProductSaleRecord> getItemsVoid() {
    return getItems()
        .where((item) => item.isVoid == true)
        .toList();
  }

  double getTotalRevenue() {
    return bank + cashAlt + (customerAccount ?? 0);
  }

  // Hotel booking payment (salesTypeIndex 4) or refund (5) with its
  // booking, as receiptKindOf decides.
  bool get isBookingReceipt =>
      bookingUuid != null && (salesTypeIndex == 4 || salesTypeIndex == 5);

  // Money paid back on a booking (salesTypeIndex 5): listed with the
  // receipts and netted in revenue, but not counted as a sale.
  bool get isBookingRefund => salesTypeIndex == 5;

  // Service record payment (salesTypeIndex 6) or refund (7).
  bool get isServiceRecordReceipt =>
      serviceRecordUuid != null &&
      (salesTypeIndex == 6 || salesTypeIndex == 7);

  bool get isServiceRecordRefund => salesTypeIndex == 7;

  double getCustomerReward() {
    // Customer rewards are off for invoices and booking/service-record receipts,
    // but enabled for regular sales and order deliveries.
    if (invoiceUuid != null ||
        (isInvoice && orderUuid == null) ||
        isBookingReceipt ||
        isServiceRecordReceipt) {
      return 0.0;
    }
    double value =
        returnShopProvider()
            .userShop()
            ?.customerPercentageReward ??
        0;
    return (getTotalRevenue() * (value / 100));
  }

  int getSalesTypeIndex() {
    return salesTypeIndex ?? 1;
  }

  // Built from the explicit per-method amounts or granular paymentEntries,
  // preserving custom bank names and selected bank accounts.
  PaymentBreakdown paymentBreakdown() {
    if (paymentEntries != null &&
        paymentEntries!.isNotEmpty) {
      return PaymentBreakdown(paymentEntries!);
    }
    final bankName =
        selectedBank?.displayName ??
        (PaymentMethods.isBankMethod(paymentMethod)
            ? paymentMethod
            : PaymentMethods.bank);
    return PaymentBreakdown([
      if (cashAlt > 0)
        PaymentEntry(
          method: PaymentMethods.cash,
          amount: cashAlt,
        ),
      if (bank > 0)
        PaymentEntry(method: bankName, amount: bank),
      if ((customerAccount ?? 0) > 0)
        PaymentEntry(
          method: PaymentMethods.account,
          amount: customerAccount!,
        ),
    ]);
  }

  List<PaymentEntry> payments() {
    if (paymentEntries != null &&
        paymentEntries!.isNotEmpty) {
      return paymentEntries!;
    }
    return paymentBreakdown().compact;
  }

  // For receipts and PDFs: never empty, so a zero-total receipt still shows
  // its saved method.
  List<PaymentEntry> displayPayments() {
    if (paymentEntries != null &&
        paymentEntries!.isNotEmpty) {
      return paymentEntries!;
    }
    var entries = payments();
    if (entries.isEmpty) {
      final defaultMethod =
          selectedBank?.displayName ??
          (paymentMethod == PaymentMethods.split
              ? PaymentMethods.cash
              : paymentMethod);
      return [
        PaymentEntry(method: defaultMethod, amount: 0),
      ];
    }
    return entries;
  }

  bool showsPaymentMethod(String method) {
    if (method == PaymentMethods.bank) {
      return bank > 0 ||
          selectedBank != null ||
          displayPayments().any(
            (p) => PaymentMethods.isBankMethod(p.method),
          );
    }
    return displayPayments().any(
      (payment) => payment.method == method,
    );
  }
}

// For "Sales Number" style counts: every receipt except a booking
// or service record refund. Usable as a tear-off: `receipts.where(countsAsSale)`.
bool countsAsSale(TempMainReceipt receipt) =>
    !receipt.isBookingRefund && !receipt.isServiceRecordRefund;

class StaffGroupReceipts {
  final String? staffUuid;
  final String? staffName;
  int number;
  double totalBalance;
  double totalOriginalCost;
  double totalRevenue;

  StaffGroupReceipts({
    required this.staffUuid,
    required this.staffName,
    required this.number,
    required this.totalBalance,
    required this.totalOriginalCost,
    required this.totalRevenue,
  });
}

class CustomerGroupReceipts {
  final String? customerUuid;
  final String? customerName;
  int number;
  double totalBalance;
  double totalOriginalCost;
  double totalRevenue;

  CustomerGroupReceipts({
    required this.customerUuid,
    required this.customerName,
    required this.number,
    required this.totalBalance,
    required this.totalOriginalCost,
    required this.totalRevenue,
  });
}

class ChannelGroupReceipts {
  final String paymentMethod;
  int number;
  double totalBalance;
  double totalOriginalCost;
  double totalRevenue;

  ChannelGroupReceipts({
    required this.paymentMethod,
    required this.number,
    required this.totalBalance,
    required this.totalOriginalCost,
    required this.totalRevenue,
  });
}

class DepartmentGroupReceipts {
  final String departmentUuid;
  final String? departmentName;
  int number;
  double totalBalance;
  double totalOriginalCost;
  double totalRevenue;

  DepartmentGroupReceipts({
    required this.departmentUuid,
    required this.departmentName,
    required this.number,
    required this.totalBalance,
    required this.totalOriginalCost,
    required this.totalRevenue,
  });
}
