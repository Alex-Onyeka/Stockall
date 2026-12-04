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

  TempCart({
    required this.cartItems,
    this.isInvoice = false,
    this.id,
    this.selectedCustomer,
    this.selectedCustomerName,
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
  });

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
}
