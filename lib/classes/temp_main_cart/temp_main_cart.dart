import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';

part 'temp_main_cart.g.dart';

@HiveType(typeId: 70)
class TempMainCart extends HiveObject {
  @HiveField(0)
  List<TempCart> cartQueue;

  @HiveField(1)
  TempSubStaff? subStaff;

  @HiveField(2)
  String? mainCartId;

  // Set on a room booking's cart (Booking Details' New Order). Such carts
  // are kept apart from Make Sales' carts (SalesProvider.bookingMainCarts)
  // and never shown as its tabs.
  @HiveField(3)
  String? bookingUuid;

  // On a booking's cart: what it orders (BookingCartKind). A booking has
  // one items cart (New Order) and one services cart (Order Service).
  // Null on carts saved before service orders, which are items carts.
  @HiveField(4)
  int? bookingCartKind;

  // Set on a service record's cart (Service Record Details -> Add Items).
  // Kept apart from Make Sales' carts just like booking carts.
  @HiveField(5)
  String? serviceRecordUuid;

  TempMainCart({
    required this.cartQueue,
    required this.mainCartId,
    this.subStaff,
    this.bookingUuid,
    this.bookingCartKind,
    this.serviceRecordUuid,
  });

  bool get isBookingCart => bookingUuid != null;

  bool get isServiceRecordCart => serviceRecordUuid != null;

  bool get isLinkedCart => isBookingCart || isServiceRecordCart;

  bool get isServiceBookingCart =>
      isBookingCart && bookingCartKind == BookingCartKind.services;

  String? cartName() {
    return subStaff?.staffName;
  }
}

// TempMainCart.bookingCartKind values.
class BookingCartKind {
  static const int items = 0;
  static const int services = 1;

  // Null (a cart saved before service orders) reads as items.
  static int of(int? kind) => kind == services ? services : items;
}
