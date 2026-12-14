import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_details.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/main.dart';

part 'temp_invoices.g.dart';

@HiveType(typeId: 43)
class TempInvoice extends HiveObject {
  @HiveField(0)
  int? id;

  @HiveField(1)
  String? barcode;

  @HiveField(2)
  DateTime createdAt;

  @HiveField(3)
  int shopId;

  @HiveField(4)
  String staffId;

  @HiveField(5)
  String staffName;

  @HiveField(6)
  String? customerName;

  @HiveField(7)
  String paymentMethod;

  @HiveField(8)
  double cashAlt;

  @HiveField(9)
  double bank;

  @HiveField(10)
  String? departmentName;

  @HiveField(11)
  int? departmentUuid;

  @HiveField(12)
  String? uuid;

  @HiveField(13)
  String? customerUuid;

  @HiveField(14)
  double? generalDiscount;

  @HiveField(15)
  double? fixedDiscount;

  @HiveField(16)
  double? vat;

  @HiveField(17)
  double? originalCost;

  // @HiveField(18)
  // int status;

  // @HiveField(19)
  // double? balance;

  @HiveField(20)
  DateTime? updatedAt;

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

  // Lines on this invoice, also written to product_sales.
  // Null or empty on invoices saved before this field existed.
  @HiveField(27)
  List<TempProductSaleRecord>? items;

  @HiveField(28)
  List<TempProductSaleRecord>? tempItems;

  @HiveField(29)
  List<PaymentEntry>? paymentEntries;

  @HiveField(30)
  PaymentMethod? selectedBank;

  // The room booking this invoice was made for (Booking Details' New
  // Order), else null. (Fields 18, 19 and 21 are retired.)
  @HiveField(31)
  String? bookingUuid;

  @HiveField(32)
  String? sessionUuid;

  @HiveField(33)
  String? checkoutStaffUuid;

  @HiveField(34)
  String? checkoutStaffName;

  @HiveField(35)
  double? serviceCharge;

  TempInvoice({
    this.id,
    this.barcode,
    required this.createdAt,
    required this.shopId,
    required this.staffId,
    required String staffName,
    this.customerName,
    required this.paymentMethod,
    required this.bank,
    required this.cashAlt,
    required this.departmentName,
    this.departmentUuid,
    // required this.status,
    this.uuid,
    this.customerUuid,
    this.generalDiscount,
    this.fixedDiscount,
    this.vat,
    this.originalCost,
    // this.balance,
    this.updatedAt,
    this.subStaffUuid,
    required this.departmentUuidNew,
    required this.cartName,
    required this.subStaffName,
    required this.comment,
    this.items,
    this.tempItems,
    this.paymentEntries,
    this.selectedBank,
    this.bookingUuid,
    this.sessionUuid,
    this.checkoutStaffUuid,
    String? checkoutStaffName,
    this.serviceCharge,
  }) : staffName = cleanCashierName(staffName)!,
       checkoutStaffName = cleanCashierName(checkoutStaffName);

  factory TempInvoice.fromJson(Map<String, dynamic> json) {
    return TempInvoice(
      id: json['id'] as int?,
      barcode: json['barcode'] as String?,
      createdAt:
          DateTime.parse(json['created_at']).toLocal(),
      shopId: json['shop_id'],
      staffId: json['staff_id'],
      staffName: json['staff_name'],
      customerName: json['customer_name'] as String?,
      paymentMethod: json['payment_method'],
      cashAlt: (json['cash_alt'] as num).toDouble(),
      bank: (json['bank'] as num).toDouble(),
      originalCost:
          (json['original_cost'] as num?)?.toDouble(),
      departmentUuid: json['department_uuid'],
      departmentName: json['department_name'],
      uuid: json['invoice_uuid'] as String?,
      customerUuid: json['customer_uuid'] as String?,
      generalDiscount:
          (json['general_discount'] as num?)?.toDouble(),
      fixedDiscount:
          (json['fixed_discount'] as num?)?.toDouble(),
      vat: (json['vat'] as num?)?.toDouble(),
      // status: (json['status'] as num).toInt(),
      // balance: (json['balance'] as num?)?.toDouble(),
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at'] as String)
              : null,
      subStaffUuid: json['sub_staff_uuid'] as String?,
      departmentUuidNew:
          json['department_uuid_new'] as String?,
      cartName: json['cart_name'] as String?,
      subStaffName: json['sub_staff_name'] as String?,
      comment: json['comment'] as String?,
      items: TempProductSaleRecord.itemsFromJson(
        json['items'],
      ),
      paymentEntries: json['payment_entries'] != null
          ? (json['payment_entries'] as List)
              .map(
                (item) => PaymentEntry.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
              )
              .toList()
          : null,
      selectedBank: json['selected_bank'] != null
          ? PaymentMethod.fromJson(json['selected_bank'])
          : null,
      bookingUuid: json['booking_uuid'] as String?,
      sessionUuid: json['session_uuid'] as String?,
      checkoutStaffUuid: json['checkout_staff_uuid'] as String?,
      checkoutStaffName: json['checkout_staff_name'] as String?,
      serviceCharge:
          json['service_charge'] != null
              ? (json['service_charge'] as num).toDouble()
              : null,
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
      'customer_name': customerName,
      'payment_method': paymentMethod,
      'cash_alt': cashAlt,
      'bank': bank,
      'original_cost': originalCost,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'invoice_uuid': uuid,
      'customer_uuid': customerUuid,
      'general_discount': generalDiscount,
      'fixed_discount': fixedDiscount,
      'vat': vat,
      // 'status': status,
      // 'balance': balance,
      'updated_at': updatedAt?.toIso8601String(),
      'sub_staff_uuid': subStaffUuid,
      'department_uuid_new': departmentUuidNew,
      'cart_name': cartName,
      'sub_staff_name': subStaffName,
      'comment': comment,
      // Left out when empty so an update never clears stored items.
      if (items?.isNotEmpty == true)
        'items': TempProductSaleRecord.itemsToJson(items!),
      ...appointmentDatesJson(
        (items ?? []).where((item) => item.isVoid != true),
      ),
      if (paymentEntries?.isNotEmpty == true)
        'payment_entries': paymentEntries!.map((e) => e.toJson()).toList(),
      if (selectedBank != null)
        'selected_bank': selectedBank!.toJson(),
      // Only on invoices made from a booking, so other invoices don't
      // depend on the booking_uuid column.
      if (bookingUuid != null) 'booking_uuid': bookingUuid,
      if (sessionUuid != null) 'session_uuid': sessionUuid,
      if (checkoutStaffUuid != null) 'checkout_staff_uuid': checkoutStaffUuid,
      if (checkoutStaffName != null) 'checkout_staff_name': checkoutStaffName,
      if (serviceCharge != null) 'service_charge': serviceCharge,
    };
  }

  List<TempProductSaleRecord> getItems({
    BuildContext? context,
  }) {
    if (items == null || items!.isEmpty) {
      if (context == null) {
        return returnReceiptProviderSingle().mainSales
            .where((item) => item.invoiceUuid == uuid)
            .toList();
      } else {
        return returnReceiptProvider(context, listen: true)
            .mainSales
            .where((item) => item.invoiceUuid == uuid)
            .toList();
      }
    } else {
      return items ?? [];
    }
  }

  List<TempProductSaleRecord>? getItemsNoVoid() {
    return getItems()
        .where((item) => item.isVoid != true)
        .toList();
  }

  List<TempProductSaleRecord>? getItemsVoid() {
    return getItems()
        .where((item) => item.isVoid == true)
        .toList();
  }

  double getCustomerReward() {
    return 0.0;
  }

  double getTotalMainRevenueInvoice() {
    var total = ((bank + cashAlt));

    return total;
  }

  double getBalance() {
    double tempValue = 0;
    List<TempMainReceipt> receiptsTemp =
        returnReceiptProviderSingle().receipts
            .where((rec) => rec.invoiceUuid == uuid)
            .toList();
    for (var val in receiptsTemp) {
      tempValue +=
          (val.bank +
              val.cashAlt +
              (val.customerAccount ?? 0));
    }
    return getTotalMainRevenueInvoice() - tempValue;
  }

  int getInvoiceStatus() {
    const eps = 0.01;
    final bal = getBalance();
    final total = getTotalMainRevenueInvoice();
    if (bal <= eps) {
      return 2;
    } else if ((total - bal).abs() <= eps) {
      return 0;
    } else {
      return 1;
    }
  }

  double getDiscountAmountForInvoice() {
    final sub = getOriginalCostInvoice();
    if (sub <= 0) return 0;
    double raw;
    if (fixedDiscount != null) {
      raw = chargedInvoiceDiscount(this) ?? 0;
    } else if (generalDiscount != null) {
      final pct = (generalDiscount ?? 0).clamp(0.0, 100.0);
      raw = sub * (pct / 100);
    } else {
      raw = 0;
    }
    return raw.clamp(0.0, sub);
  }

  double getAmountPaid() {
    return getTotalMainRevenueInvoice() - getBalance();
  }

  double getVATInvoice({TempInvoice? invoice}) {
    final inv = invoice ?? this;
    final discountAmount = inv.getDiscountAmountForInvoice();
    final discountedSubtotal = ((inv.originalCost ?? 0.0) -
            discountAmount)
        .clamp(0.0, double.infinity);
    return discountedSubtotal * ((inv.vat ?? 0.0) / 100.0);
  }

  double getOriginalCostInvoice() {
    return originalCost ?? 0;
  }
}

class StaffGroupInvoices {
  final String? staffUuid;
  final String? staffName;
  int number;
  double totalBalance;
  double totalPaid;
  double totalOriginalCost;
  double totalRevenue;

  StaffGroupInvoices({
    required this.staffUuid,
    required this.staffName,
    required this.number,
    required this.totalBalance,
    required this.totalPaid,
    required this.totalOriginalCost,
    required this.totalRevenue,
  });
}

class CustomerGroupInvoices {
  final String? customerUuid;
  final String? customerName;
  int number;
  double totalBalance;
  double totalPaid;
  double totalOriginalCost;
  double totalRevenue;

  CustomerGroupInvoices({
    required this.customerUuid,
    required this.customerName,
    required this.number,
    required this.totalBalance,
    required this.totalPaid,
    required this.totalOriginalCost,
    required this.totalRevenue,
  });
}

class ChannelGroupInvoices {
  final String paymentMethod;
  int number;
  double totalBalance;
  double totalPaid;
  double totalOriginalCost;
  double totalRevenue;

  ChannelGroupInvoices({
    required this.paymentMethod,
    required this.number,
    required this.totalBalance,
    required this.totalPaid,
    required this.totalOriginalCost,
    required this.totalRevenue,
  });
}

class DepartmentGroupInvoices {
  final String departmentUuid;
  final String? departmentName;
  int number;
  double totalBalance;
  double totalPaid;
  double totalOriginalCost;
  double totalRevenue;

  DepartmentGroupInvoices({
    required this.departmentUuid,
    required this.departmentName,
    required this.number,
    required this.totalBalance,
    required this.totalPaid,
    required this.totalOriginalCost,
    required this.totalRevenue,
  });
}

// The invoice as the invoice page saves it when a payment is added:
// every field of [invoice], so paying never clears one (its session,
// barcode, booking, items...).
TempInvoice invoiceForPayment(TempInvoice invoice) {
  return TempInvoice(
    id: invoice.id,
    barcode: invoice.barcode,
    createdAt: invoice.createdAt,
    shopId: invoice.shopId,
    staffId: invoice.staffId,
    staffName: invoice.staffName,
    customerName: invoice.customerName,
    paymentMethod:
        invoice.selectedBank?.displayName ??
        invoice.paymentMethod,
    bank: invoice.bank,
    cashAlt: invoice.cashAlt,
    departmentName: invoice.departmentName,
    departmentUuid: invoice.departmentUuid,
    uuid: invoice.uuid,
    customerUuid: invoice.customerUuid,
    generalDiscount: invoice.generalDiscount,
    fixedDiscount: invoice.fixedDiscount,
    vat: invoice.vat,
    originalCost: invoice.originalCost,
    updatedAt: invoice.updatedAt,
    subStaffUuid: invoice.subStaffUuid,
    departmentUuidNew: invoice.departmentUuidNew,
    cartName: invoice.cartName,
    subStaffName: invoice.subStaffName,
    comment: invoice.comment,
    items: invoice.items,
    tempItems: invoice.tempItems,
    paymentEntries: invoice.paymentEntries,
    selectedBank: invoice.selectedBank,
    bookingUuid: invoice.bookingUuid,
    sessionUuid: invoice.sessionUuid,
    checkoutStaffUuid: invoice.checkoutStaffUuid,
    checkoutStaffName: invoice.checkoutStaffName,
    serviceCharge: invoice.serviceCharge,
  );
}
