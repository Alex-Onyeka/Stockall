import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

part 'temp_cart.g.dart';

@HiveType(typeId: 71)
class TempCart extends HiveObject {
  @HiveField(0)
  List<TempCartItem> cartItems;

  @HiveField(1)
  String? id;

  @HiveField(2)
  bool isInvoice;

  @HiveField(3)
  String? selectedCustomer;

  @HiveField(4)
  String? selectedCustomerName;

  @HiveField(5)
  int paymentMethod;

  @HiveField(6)
  double? discount;

  @HiveField(7)
  bool isReceiptEdit;

  @HiveField(8)
  String? receiptUuidEdit;

  @HiveField(9)
  String? invoiceUuidEdit;

  @HiveField(10)
  DateTime? createdDate;

  @HiveField(11)
  bool setCustomPrice;

  @HiveField(12)
  double? fixedDiscount;

  @HiveField(13)
  bool isSettingDiscountOpen;

  @HiveField(14)
  String? cartName;

  @HiveField(15)
  String? subStaffUuid;

  @HiveField(16)
  String? staffName;

  @HiveField(17)
  String? staffId;

  @HiveField(18)
  String? departmentUuid;

  @HiveField(19)
  String? departmentName;

  @HiveField(20)
  DateTime? customDate;

  @HiveField(21)
  bool? hasPrintedDocket;

  @HiveField(22)
  String? subStaffName;

  @HiveField(23)
  TimeOfDay? timeOfDay;

  @HiveField(24)
  String? comment;

  @HiveField(25)
  int? cartItemTypeIndex;

  @HiveField(26)
  String? orderUuidEdit;

  @HiveField(27)
  String? orderUuid;

  @HiveField(29)
  List<PaymentEntry>? splitPayments;

  @HiveField(28)
  String? draftUuid;

  @HiveField(30)
  List<TempCartItem>? tempCartItems;

  @HiveField(31)
  String? selectedBankName;

  @HiveField(32)
  PaymentMethod? selectedBank;

  // Set on a booking's cart (Booking Details' New Order) and on the cart
  // of an edit of a sale, invoice or order made from a booking, so
  // checkout links what it saves to the booking.
  @HiveField(33)
  String? bookingUuid;

  @HiveField(34)
  List<PaymentEntry>? draftPayments;

  @HiveField(35)
  List<String>? editedByJson;

  @HiveField(36)
  String? selectedCustomerPhone;

  @HiveField(37)
  String? selectedCustomerIdNumber;

  TempCart({
    required this.cartItems,
    this.isInvoice = false,
    this.id,
    this.selectedCustomer,
    this.selectedCustomerName,
    this.selectedCustomerPhone,
    this.selectedCustomerIdNumber,
    this.paymentMethod = 0,
    this.discount,
    this.isSettingDiscountOpen = false,
    this.isReceiptEdit = false,
    this.receiptUuidEdit,
    this.invoiceUuidEdit,
    this.setCustomPrice = false,
    this.createdDate,
    this.fixedDiscount,
    this.cartName,
    this.subStaffUuid,
    required this.staffName,
    required this.staffId,
    required this.departmentName,
    required this.departmentUuid,
    required this.customDate,
    required this.hasPrintedDocket,
    required this.subStaffName,
    required this.timeOfDay,
    required this.comment,
    required this.cartItemTypeIndex,
    required this.orderUuidEdit,
    this.orderUuid,
    this.splitPayments,
    this.draftUuid,
    required this.tempCartItems,
    this.selectedBankName,
    this.selectedBank,
    this.bookingUuid,
    this.draftPayments,
    this.editedByJson,
  });

  List<Map<String, dynamic>> get editedByList {
    if (editedByJson == null || editedByJson!.isEmpty) return const [];
    final out = <Map<String, dynamic>>[];
    for (final raw in editedByJson!) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          out.add(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {}
    }
    return out;
  }

  void recordEditor({
    required String staffUuid,
    required String staffName,
    DateTime? editedAt,
  }) {
    final trimmedName = staffName.trim().isEmpty ? 'Staff' : staffName.trim();
    final when = (editedAt ?? DateTime.now()).toUtc().toIso8601String();
    final entries = editedByList.toList();
    final idx = entries.indexWhere((e) => e['staff_uuid'] == staffUuid);
    final updated = {
      'staff_uuid': staffUuid,
      'staff_name': trimmedName,
      'edited_at': when,
    };
    if (idx != -1) {
      entries.removeAt(idx);
    }
    entries.add(updated);
    editedByJson = entries.map((e) => jsonEncode(e)).toList();
  }

  double get totalDraftPayments => (draftPayments ?? []).fold<double>(
    0.0,
    (sum, entry) => sum + entry.amount,
  );

  List<TempCartItem> getCartItemsAll() {
    return cartItems.toList();
  }

  List<TempCartItem> getCartItems() {
    return cartItems
        .where((item) => item.isVoid != true)
        .toList();
  }

  List<TempCartItem> getCartItemsVoid() {
    return cartItems
        .where((item) => item.isVoid == true)
        .toList();
  }

  DateTime returnDate() {
    final now = DateTime.now();

    // The stored createdDate is only the original date of a record
    // that is being edited. If an invoice/order was loaded into the
    // cart and then converted to a receipt (or any other type
    // change), that old date must NOT be reused: the new record is
    // created now.
    final isEditingSameType =
        (cartItemTypeIndex == 1 &&
            receiptUuidEdit != null) ||
        (cartItemTypeIndex == 2 &&
            invoiceUuidEdit != null) ||
        (cartItemTypeIndex == 3 && orderUuidEdit != null);
    final base = isEditingSameType ? createdDate : null;

    // Nothing custom set: exactly the moment of creation.
    if (customDate == null &&
        timeOfDay == null &&
        base == null) {
      return now;
    }

    return DateTime(
      customDate?.year ?? base?.year ?? now.year,
      customDate?.month ?? base?.month ?? now.month,
      customDate?.day ?? base?.day ?? now.day,
      timeOfDay?.hour ?? base?.hour ?? now.hour,
      timeOfDay?.minute ?? base?.minute ?? now.minute,
      base != null || timeOfDay != null ? 0 : now.second,
    );
  }

  TempCustomersClass? getCustomer() {
    if (selectedCustomer != null) {
      var customers = returnCustomersSingle().customers
          .where((item) => item.uuid == selectedCustomer);
      return customers.isNotEmpty ? customers.first : null;
    } else {
      return null;
    }
  }

  Color getCartColor({
    required int index,
    required ThemeProvider theme,
  }) {
    if (index == 1) {
      if (index == cartItemTypeIndex) {
        return theme.lightModeColor.prColor300;
      } else {
        return theme.lightModeColor.prColor100;
      }
    } else if (index == 2) {
      if (index == cartItemTypeIndex) {
        return theme.lightModeColor.secColor200;
      } else {
        return Color.fromRGBO(255, 226, 205, 1);
      }
    }
    if (index == 3) {
      if (index == cartItemTypeIndex) {
        return theme.lightModeColor.tertColor200;
      } else {
        return theme.lightModeColor.tertColor100;
      }
    } else if (index == 4) {
      if (index == cartItemTypeIndex) {
        return const Color.fromARGB(255, 94, 194, 124);
      } else {
        return const Color.fromARGB(255, 194, 221, 202);
      }
    } else {
      return Colors.amber;
    }
  }

  Color getCartTextColor({
    required int index,
    required ThemeProvider theme,
  }) {
    // White text is unreadable on the yellow draft colour.
    if (index == 4) {
      return Colors.black;
    } else if (index == cartItemTypeIndex) {
      return Colors.white;
    } else {
      return Colors.black;
    }
  }

  String getSpecificSalesType({required index}) {
    if (index == 1) {
      return 'Real Sales';
    } else if (index == 2) {
      return 'Credit Sales';
    } else if (index == 3) {
      return 'Order';
    } else if (index == 4) {
      return 'Draft';
    } else {
      return 'Sales';
    }
  }

  String getGeneralSalesType() {
    if (cartItemTypeIndex == 1) {
      return 'Real Sales';
    } else if (cartItemTypeIndex == 2) {
      return 'Credit Sales';
    } else if (cartItemTypeIndex == 3) {
      return 'Create Order';
    } else if (cartItemTypeIndex == 4) {
      return 'Draft Sale';
    } else {
      return 'Sales';
    }
  }

  // Drafts are only for new sales, never for edits of an
  // existing receipt, invoice or order.
  bool canUseDraft() {
    // Never a booking's cart: its types are Real Sale, Invoice and Order.
    return !isReceiptEdit && orderUuidEdit == null && bookingUuid == null;
  }

  String getEditText() {
    if (draftUuid != null && !isReceiptEdit) {
      return 'Continue Draft';
    } else if (isReceiptEdit) {
      if (cartItemTypeIndex == 1) {
        return 'Edit Sales';
      } else if (cartItemTypeIndex == 2) {
        return 'Edit Invoice';
      } else if (cartItemTypeIndex == 3) {
        return 'Edit Order';
      } else {
        return 'Sales';
      }
    } else {
      return getGeneralSalesType();
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'is_invoice': isInvoice,
      'selected_customer': selectedCustomer,
      'selected_customer_name': selectedCustomerName,
      if (selectedCustomerPhone != null &&
          selectedCustomerPhone!.trim().isNotEmpty)
        'selected_customer_phone': selectedCustomerPhone!.trim(),
      if (selectedCustomerIdNumber != null &&
          selectedCustomerIdNumber!.trim().isNotEmpty)
        'selected_customer_id_number': selectedCustomerIdNumber!.trim(),
      'payment_method': paymentMethod,
      'discount': discount,
      'is_receipt_edit': isReceiptEdit,
      'receipt_uuid_edit': receiptUuidEdit,
      'invoice_uuid_edit': invoiceUuidEdit,
      'created_date': createdDate?.toIso8601String(),
      'set_custom_price': setCustomPrice,
      'fixed_discount': fixedDiscount,
      'is_setting_discount_open': isSettingDiscountOpen,
      'cart_name': cartName,
      'sub_staff_uuid': subStaffUuid,
      'staff_name': staffName,
      'staff_id': staffId,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'custom_date': customDate?.toIso8601String(),
      'has_printed_docket': hasPrintedDocket,
      'sub_staff_name': subStaffName,
      'time_of_day':
          timeOfDay != null
              ? {'hour': timeOfDay!.hour, 'minute': timeOfDay!.minute}
              : null,
      'comment': comment,
      'cart_item_type_index': cartItemTypeIndex,
      'order_uuid_edit': orderUuidEdit,
      'order_uuid': orderUuid,
      'draft_uuid': draftUuid,
      'selected_bank_name': selectedBankName,
      'selected_bank': selectedBank?.toJson(),
      'booking_uuid': bookingUuid,
      'cart_items': cartItems.map((e) => e.toJson()).toList(),
      'temp_cart_items': tempCartItems?.map((e) => e.toJson()).toList(),
      'split_payments': splitPayments?.map((e) => e.toJson()).toList(),
      'draft_payments': draftPayments?.map((e) => e.toJson()).toList(),
      'edited_by': editedByList,
    };
  }

  factory TempCart.fromJson(Map<String, dynamic> json) {
    TimeOfDay? tod;
    if (json['time_of_day'] is Map) {
      final m = Map<String, dynamic>.from(json['time_of_day'] as Map);
      final h = (m['hour'] as num?)?.toInt();
      final min = (m['minute'] as num?)?.toInt();
      if (h != null && min != null) {
        tod = TimeOfDay(hour: h, minute: min);
      }
    }
    return TempCart(
      id: json['id'] as String?,
      isInvoice: json['is_invoice'] as bool? ?? false,
      selectedCustomer: json['selected_customer'] as String?,
      selectedCustomerName: json['selected_customer_name'] as String?,
      selectedCustomerPhone: json['selected_customer_phone'] as String?,
      selectedCustomerIdNumber:
          json['selected_customer_id_number'] as String?,
      paymentMethod: (json['payment_method'] as num?)?.toInt() ?? 0,
      discount: (json['discount'] as num?)?.toDouble(),
      isReceiptEdit: json['is_receipt_edit'] as bool? ?? false,
      receiptUuidEdit: json['receipt_uuid_edit'] as String?,
      invoiceUuidEdit: json['invoice_uuid_edit'] as String?,
      createdDate:
          json['created_date'] != null
              ? DateTime.tryParse(json['created_date'] as String)
              : null,
      setCustomPrice: json['set_custom_price'] as bool? ?? false,
      fixedDiscount: (json['fixed_discount'] as num?)?.toDouble(),
      isSettingDiscountOpen:
          json['is_setting_discount_open'] as bool? ?? false,
      cartName: json['cart_name'] as String?,
      subStaffUuid: json['sub_staff_uuid'] as String?,
      staffName: json['staff_name'] as String?,
      staffId: json['staff_id'] as String?,
      departmentUuid: json['department_uuid'] as String?,
      departmentName: json['department_name'] as String?,
      customDate:
          json['custom_date'] != null
              ? DateTime.tryParse(json['custom_date'] as String)
              : null,
      hasPrintedDocket: json['has_printed_docket'] as bool?,
      subStaffName: json['sub_staff_name'] as String?,
      timeOfDay: tod,
      comment: json['comment'] as String?,
      cartItemTypeIndex: (json['cart_item_type_index'] as num?)?.toInt(),
      orderUuidEdit: json['order_uuid_edit'] as String?,
      orderUuid: json['order_uuid'] as String?,
      draftUuid: json['draft_uuid'] as String?,
      selectedBankName: json['selected_bank_name'] as String?,
      selectedBank:
          json['selected_bank'] is Map
              ? PaymentMethod.fromJson(
                Map<String, dynamic>.from(json['selected_bank'] as Map),
              )
              : null,
      bookingUuid: json['booking_uuid'] as String?,
      cartItems:
          (json['cart_items'] as List? ?? [])
              .map(
                (e) => TempCartItem.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList(),
      tempCartItems:
          (json['temp_cart_items'] as List?)
              ?.map(
                (e) => TempCartItem.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList(),
      splitPayments:
          (json['split_payments'] as List?)
              ?.map(
                (e) => PaymentEntry.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList(),
      draftPayments:
          (json['draft_payments'] as List?)
              ?.map(
                (e) => PaymentEntry.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList(),
      editedByJson:
          (json['edited_by'] as List?)
              ?.whereType<Map>()
              .map((e) => jsonEncode(Map<String, dynamic>.from(e)))
              .toList(),
    );
  }
}
