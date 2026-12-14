import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/online_cart/online_cart.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_customer_account_receipts/customer_account_receipts.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_drafts/drafts.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_item_history/item_history.dart';
import 'package:stockall/classes/temp_item_history/item_history_event_class.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/duplicate_cart_item_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/local_database/cart_func/cart_func.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/local_database/product_record_func.dart/product_record_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/alt_display/alt_display.dart';
import 'package:stockall/pages/sales/make_sales/page1/make_sales_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SalesProvider extends ChangeNotifier {
  static final SalesProvider _instance =
      SalesProvider._internal();
  factory SalesProvider() => _instance;
  SalesProvider._internal();
  bool isLoading = false;
  void toggleIsLoading(bool value) {
    isLoading = value;
    notifyListeners();
  }

  bool setTotalPrice = false;
  void toggleSetTotalPrice(bool value) {
    setTotalPrice = value;
    notifyListeners();
  }

  bool openCategory = false;
  void toggleCategory() {
    openCategory = !openCategory;
    notifyListeners();
  }

  // List<TempCart> cartQueue = [];

  bool checkIfCartExists(String cartId) {
    for (var cart in mainCartQueue) {
      for (var ca in cart.cartQueue) {
        if (ca.id == cartId) {
          return true;
        }
      }
    }
    return false;
  }

  // Make Sales' carts (its tabs). Booking carts are never in it.
  List<TempMainCart> mainCartQueue = [];

  // Room bookings' carts, kept in the same Hive box but apart from Make
  // Sales' carts: per booking, one for New Order (items) and one for
  // Order Service (services), by TempMainCart.bookingCartKind. They count
  // in the stock-across-carts checks.
  List<TempMainCart> bookingMainCarts = [];

  // Every cart, for the stock-across-carts checks.
  Iterable<TempMainCart> get _allMainCarts => [
    ...mainCartQueue,
    ...bookingMainCarts,
  ];

  Future<String> fetchMainCart() async {
    try {
      final stored = CartFunc().getMainCart();
      mainCartQueue = stored.where((c) => !c.isBookingCart).toList();
      bookingMainCarts = stored.where((c) => c.isBookingCart).toList();
      // A booking's cart is current while its dialog is open; Make Sales'
      // current cart comes back when it closes (endBookingCart).
      if (isBookingCartActive) {
        notifyListeners();
        return cartIdCache;
      }
      await mainLocalLog(
        'Main Carts Gotten: ${mainCartQueue.length}',
      );
      if (mainCartQueue.isNotEmpty) {
        if (mainCartIdCache.isEmpty ||
            mainCartQueue
                .where(
                  (mainC) =>
                      mainC.mainCartId == mainCartIdCache,
                )
                .isEmpty) {
          mainCartIdCache = mainCartQueue.first.mainCartId!;
        }
        if (cartIdCache.isEmpty ||
            !checkIfCartExists(cartIdCache)) {
          cartIdCache =
              mainCartQueue.first.cartQueue.first.id!;
        }
        notifyListeners();
        return cartIdCache;
        // }
      } else {
        return await initCart();
      }
    } catch (e) {
      await mainLocalLog(
        'Error Fetching Main Cart: ${e.toString()}',
      );
      // await CartFunc().clearMainCart();
      notifyListeners();
      return await initCart();
    }
  }

  Future<void> deleteAllCarts() async {
    await CartFunc().clearMainCart();
    mainCartQueue.clear();
    bookingMainCarts.clear();
    _clearBookingSession();
    mainCartIdCache = '';
    cartIdCache = '';
    notifyListeners();
  }

  //
  // Booking carts (Booking Details' New Order). While a booking's dialog
  // is open its cart is the current cart, so the Make Sales pieces (item
  // picker, add-to-cart dialog, cart lines, discount, totals, checkout)
  // work on it unchanged. Make Sales' current cart is remembered and put
  // back when the dialog closes.
  //

  // The booking whose cart is current, else null.
  String? activeBookingUuid;
  // Which of its carts is current (BookingCartKind).
  int activeBookingCartKind = BookingCartKind.items;
  String _returnMainCartId = '';
  String _returnCartId = '';

  bool get isBookingCartActive => activeBookingUuid != null;

  // Order Service's cart is current.
  bool get isServiceBookingCartActive =>
      isBookingCartActive &&
      activeBookingCartKind == BookingCartKind.services;

  // [bookingUuid]'s New Order cart, or its Order Service cart with
  // [kind] BookingCartKind.services. Carts saved before service orders
  // have no kind and are New Order's.
  TempMainCart? bookingMainCartFor(
    String bookingUuid, {
    int kind = BookingCartKind.items,
  }) {
    for (final mainCart in bookingMainCarts) {
      if (mainCart.bookingUuid == bookingUuid &&
          BookingCartKind.of(mainCart.bookingCartKind) == kind) {
        return mainCart;
      }
    }
    return null;
  }

  // Lines in [bookingUuid]'s New Order (or, with [kind], Order Service)
  // not checked out (0 without a cart).
  int bookingCartItemCount(
    String bookingUuid, {
    int kind = BookingCartKind.items,
  }) {
    final mainCart = bookingMainCartFor(bookingUuid, kind: kind);
    if (mainCart == null) return 0;
    return mainCart.cartQueue.fold<int>(
      0,
      (count, cart) => count + cart.getCartItems().length,
    );
  }

  void _clearBookingSession() {
    activeBookingUuid = null;
    activeBookingCartKind = BookingCartKind.items;
    _returnMainCartId = '';
    _returnCartId = '';
  }

  // Makes [bookingUuid]'s New Order cart (or, with [kind], its Order
  // Service cart) current, creating it (a Real Sale) the first time. Its
  // customer is set from the booking each time, so a customer changed on
  // the booking is used.
  Future<void> startBookingCart({
    required String bookingUuid,
    String? customerUuid,
    String? customerName,
    int kind = BookingCartKind.items,
  }) async {
    if (isBookingCartActive) endBookingCart();
    var mainCart = bookingMainCartFor(bookingUuid, kind: kind);
    if (mainCart == null || mainCart.cartQueue.isEmpty) {
      if (mainCart != null) bookingMainCarts.remove(mainCart);
      mainCart = TempMainCart(
        mainCartId: uuidGen(),
        bookingUuid: bookingUuid,
        bookingCartKind: kind,
        cartQueue: [
          TempCart(
            tempCartItems: null,
            comment: null,
            timeOfDay: null,
            hasPrintedDocket: false,
            subStaffName: null,
            customDate: null,
            departmentName: null,
            departmentUuid: null,
            staffId: currentUser().userId,
            staffName: serviceStaffFullName(
              currentUser().name,
              currentUser().lastName,
            ),
            cartItems: [],
            cartItemTypeIndex: 1,
            id: uuidGen(),
            orderUuidEdit: null,
            bookingUuid: bookingUuid,
          ),
        ],
      );
      bookingMainCarts.add(mainCart);
    }
    final cart = mainCart.cartQueue.first;
    if (cart.cartItemTypeIndex != 1 && cart.cartItemTypeIndex != 2) {
      cart.cartItemTypeIndex = 1;
    }
    cart.selectedCustomer = customerUuid;
    cart.selectedCustomerName = customerName;
    await CartFunc().updateMainCart(mainCart);
    _returnMainCartId = mainCartIdCache;
    _returnCartId = cartIdCache;
    activeBookingUuid = bookingUuid;
    activeBookingCartKind = kind;
    mainCartIdCache = mainCart.mainCartId!;
    cartIdCache = cart.id!;
    notifyListeners();
  }

  // Puts Make Sales' cart back as the current cart. The booking's cart
  // (and anything in it) is kept for the next New Order.
  void endBookingCart() {
    if (!isBookingCartActive) return;
    mainCartIdCache = _returnMainCartId;
    cartIdCache = _returnCartId;
    _clearBookingSession();
    notifyListeners();
  }

  // After a checkout from a booking's cart: the cart is deleted (the next
  // New Order or Order Service starts empty) and Make Sales' cart is
  // current again.
  Future<void> closeBookingCart() async {
    final bookingUuid = activeBookingUuid;
    if (bookingUuid == null) return;
    final mainCart = bookingMainCartFor(
      bookingUuid,
      kind: activeBookingCartKind,
    );
    endBookingCart();
    if (mainCart != null) {
      bookingMainCarts.remove(mainCart);
      await CartFunc().deleteMainCart(mainCart.mainCartId!);
    }
    notifyListeners();
  }

  // Delete Booking: [bookingUuid]'s carts (New Order's and Order
  // Service's) go too, so their items no longer count in stock across
  // carts. Make Sales' carts are untouched.
  Future<void> discardBookingCart(String bookingUuid) async {
    if (activeBookingUuid == bookingUuid) endBookingCart();
    final carts =
        bookingMainCarts.where((c) => c.bookingUuid == bookingUuid).toList();
    if (carts.isEmpty) return;
    for (final mainCart in carts) {
      bookingMainCarts.remove(mainCart);
      await CartFunc().deleteMainCart(mainCart.mainCartId!);
    }
    notifyListeners();
  }

  // Order Service: who did the service (a sub-staff), kept on the
  // current booking cart like Make Sales' cart sub-staff, so checkout
  // records it on the sale or invoice. Null removes it.
  Future<void> setBookingCartSubStaff(TempSubStaff? staff) async {
    if (!isBookingCartActive) return;
    final mainCart = currentMainCart();
    mainCart.subStaff = staff;
    for (final cart in mainCart.cartQueue) {
      cart.subStaffUuid = staff?.uuid;
      cart.subStaffName = staff?.staffName;
    }
    await CartFunc().updateMainCart(mainCart);
    notifyListeners();
  }

  // The Open & Close record type a checkout from the current booking cart
  // needs: Extra Service Orders for Order Service, Room Booking Orders for
  // New Order (Real Sale, Invoice and Order alike). Null for Make Sales'
  // carts.
  String? bookingCheckoutRecordType() {
    if (!isBookingCartActive) return null;
    return isServiceBookingCartActive
        ? BusinessSessionRecordTypes.extraServiceOrders
        : BusinessSessionRecordTypes.bookingOrders;
  }

  // The end of every checkout. Make Sales (as before): the cart is
  // deleted, [reload] runs, then Make Sales goes back to its first tab.
  // A booking's cart: it is closed instead (closeBookingCart), [reload]
  // runs, and nothing navigates (the booking's dialog is still open).
  @visibleForTesting
  Future<void> endCheckoutCart({
    required BuildContext context,
    required Future<void> Function() reload,
  }) async {
    if (isBookingCartActive) {
      await closeBookingCart();
      await reload();
      return;
    }
    try {
      await deleteCart(cartId: cartIdCache, context: context);
    } catch (e) {
      await mainLocalLog(
        "Error Deleting Cart Inside Checkout Function: ${e.toString()}",
      );
    }

    if (context.mounted) {
      await reload();
      if (context.mounted) {
        returnNavProvider(context, listen: false).navigate(0);
      }
    }
  }

  Future<String> initCart() async {
    try {
      var mainCartId = uuidGen();
      await mainLocalLog('Main Cart Id: $mainCartId');
      await mainLocalLog(
        'Main Cart Length: ${mainCartQueue.length}',
      );
      await CartFunc().createMainCart(
        TempMainCart(cartQueue: [], mainCartId: mainCartId),
      );
      mainCartIdCache = mainCartId;
      var cartId = uuidGen();
      await mainLocalLog('Normal Cart Id: $cartId');
      await CartFunc().updateMainCart(
        TempMainCart(
          cartQueue: [
            TempCart(
              tempCartItems: null,
              comment: null,
              timeOfDay: null,
              hasPrintedDocket: false,
              subStaffName: null,
              customDate: null,
              departmentName: null,
              departmentUuid: null,
              staffId: currentUser().userId,
              staffName: serviceStaffFullName(
                currentUser().name,
                currentUser().lastName,
              ),
              cartItems: [],
              cartItemTypeIndex: 1,
              id: cartId,
              orderUuidEdit: null,
            ),
          ],
          mainCartId: mainCartId,
        ),
      );
      cartIdCache = cartId;
      await mainLocalLog(
        'Normal Cart Id Cached: $cartIdCache',
      );
      fetchMainCart();
      notifyListeners();
      return cartId;
    } catch (e) {
      await mainLocalLog(
        'Error Initializing Cart: ${e.toString()}',
      );
      await CartFunc().clearMainCart();
      return '';
    }
  }

  bool isSubStaffSelectionMobileOpen = false;

  void toggleSubStaffSelectionMobile(bool value) {
    isSubStaffSelectionMobileOpen = value;
    notifyListeners();
  }

  void selectFistMainCart() {
    if (mainCartQueue.isNotEmpty &&
        mainCartQueue.first.mainCartId != null) {
      selectMainCart(mainCartQueue.first.mainCartId!);
    }
    toggleSubStaffSelectionMobile(false);
    notifyListeners();
  }

  String cartIdCache = '';
  String mainCartIdCache = '';

  TempMainCart currentMainCart() {
    // A booking's dialog is open: its cart is current.
    if (isBookingCartActive) {
      return bookingMainCarts.firstWhere(
        (cart) => cart.mainCartId == mainCartIdCache,
      );
    }
    return mainCartQueue.firstWhere(
      (cart) => cart.mainCartId == mainCartIdCache,
    );
  }

  TempSubStaff? selectedSubStaff;
  void selectSubStaff({TempSubStaff? staff}) {
    selectedSubStaff = staff;
    notifyListeners();
  }

  Future<void> addSubStaffToMainCart(
    String mainCartId,
  ) async {
    var res = mainCartQueue.firstWhere(
      (c) => c.mainCartId == mainCartId,
    );
    res.subStaff = selectedSubStaff;
    await CartFunc().updateMainCart(res);
    await mainLocalLog(
      'Added: ${mainCartQueue.firstWhere((c) => c.mainCartId == mainCartId).subStaff?.staffName}',
    );
    notifyListeners();
  }

  Future<void> removeStaffFromMainCart(
    String mainCartId,
  ) async {
    var res = mainCartQueue.firstWhere(
      (c) => c.mainCartId == mainCartId,
    );
    res.subStaff = null;
    for (final cart in res.cartQueue) {
      cart.subStaffUuid = null;
      cart.subStaffName = null;
    }
    await CartFunc().updateMainCart(res);
    await mainLocalLog(
      'Removed: ${mainCartQueue.firstWhere((c) => c.mainCartId == mainCartId).subStaff?.staffName}',
    );
    notifyListeners();
  }

  Future<void> clearSubStaffFromMainCarts(
    String subStaffUuid,
  ) async {
    bool changed = false;
    for (final mainCart in mainCartQueue) {
      bool cartChanged = false;
      if (mainCart.subStaff?.uuid == subStaffUuid) {
        mainCart.subStaff = null;
        cartChanged = true;
      }
      for (final cart in mainCart.cartQueue) {
        if (cart.subStaffUuid == subStaffUuid) {
          cart.subStaffUuid = null;
          cart.subStaffName = null;
          cartChanged = true;
        }
      }
      if (cartChanged) {
        await CartFunc().updateMainCart(mainCart);
        changed = true;
      }
    }
    if (selectedSubStaff?.uuid == subStaffUuid) {
      selectedSubStaff = null;
      changed = true;
    }
    if (changed) {
      notifyListeners();
    }
  }

  Future<void> addNewMainCart(BuildContext context) async {
    SalesAuthAction().numberOfMainCartsAction(
      context: context,
      action: () async {
        try {
          var mainCartId = uuidGen();

          mainCartQueue.add(
            TempMainCart(
              cartQueue: [],
              mainCartId: mainCartId,
            ),
          );

          await CartFunc().createMainCart(
            TempMainCart(
              cartQueue: [],
              mainCartId: mainCartId,
            ),
          );

          mainCartIdCache = mainCartId;

          var cartId = uuidGen();
          mainCartQueue
              .firstWhere((c) => c.mainCartId == mainCartId)
              .cartQueue
              .add(
                TempCart(
                  tempCartItems: null,
                  comment: null,
                  timeOfDay: null,
                  // createdDate: DateTime.now(),
                  hasPrintedDocket: false,
                  subStaffName: null,
                  customDate: null,
                  departmentName: null,
                  departmentUuid: null,
                  staffId: currentUser().userId,
                  staffName: serviceStaffFullName(
                    currentUser().name,
                    currentUser().lastName,
                  ),
                  cartItems: [],
                  cartItemTypeIndex: 1,
                  id: cartId,
                  orderUuidEdit: null,
                ),
              );
          await CartFunc().updateMainCart(
            mainCartQueue.firstWhere(
              (c) => c.mainCartId == mainCartId,
            ),
          );
          await selectCart(cartId);
          // await mainLocalLog(
          //   "Main Cart Length: ${mainCartQueue.length}",
          // );
          // await mainLocalLog(
          //   'Cart Queue Length: ${mainCartQueue.firstWhere((c) => c.mainCartId == mainCartId).cartQueue.length}',
          // );
        } catch (e) {
          await mainLocalLog(
            'Error Creating New Main Cart: ${e.toString()}',
          );
        }

        notifyListeners();
      },
    );
  }

  TempCart currentCart() {
    return currentMainCart().cartQueue.firstWhere(
      (cart) => cart.id == cartIdCache,
    );
  }

  void updateCurrentCart(TempCart cart) {
    currentCart().cartItems = cart.cartItems;
    currentCart().id = cart.id;
    currentCart().isInvoice = cart.isInvoice;
    currentCart().selectedCustomer = cart.selectedCustomer;
    currentCart().selectedCustomerName =
        cart.selectedCustomerName;
    currentCart().paymentMethod = cart.paymentMethod;
    currentCart().discount = cart.discount;
    currentCart().isReceiptEdit = cart.isReceiptEdit;
    currentCart().receiptUuidEdit = cart.receiptUuidEdit;
    currentCart().invoiceUuidEdit = cart.invoiceUuidEdit;
    currentCart().createdDate = cart.createdDate;
    currentCart().setCustomPrice = cart.setCustomPrice;
    currentCart().fixedDiscount = cart.fixedDiscount;
    currentCart().isSettingDiscountOpen =
        cart.isSettingDiscountOpen;
    currentCart().cartName = cart.cartName;
    currentCart().subStaffUuid = cart.subStaffUuid;
    currentCart().staffName = cart.staffName;
    currentCart().staffId = cart.staffId;
    currentCart().departmentUuid = cart.departmentUuid;
    currentCart().departmentName = cart.departmentName;
    currentCart().customDate = cart.customDate;
    currentCart().hasPrintedDocket = cart.hasPrintedDocket;
    currentCart().subStaffName = cart.subStaffName;
    currentCart().timeOfDay = cart.timeOfDay;
    currentCart().comment = cart.comment;
    currentCart().cartItemTypeIndex =
        cart.cartItemTypeIndex;
    currentCart().orderUuidEdit = cart.orderUuidEdit;
    currentCart().orderUuid = cart.orderUuid;
    currentCart().splitPayments = cart.splitPayments;
    currentCart().draftUuid = cart.draftUuid;
    currentCart().bookingUuid = cart.bookingUuid;
  }

  Future<void> updateCurrentCartItem(
    TempCartItem cartItem,
  ) async {
    final int index = currentCart().cartItems.indexWhere(
      (item) =>
          (cartItem.uuid != null &&
              item.uuid == cartItem.uuid) ||
          identical(item, cartItem),
    );
    if (index != -1) {
      var tempItem = currentCart().cartItems[index];
      tempItem.item = cartItem.item;
      tempItem.itemUuid = cartItem.itemUuid;
      tempItem.quantity = cartItem.quantity;
      tempItem.discount = cartItem.discount;
      tempItem.fixedDiscount = cartItem.fixedDiscount;
      tempItem.customPrice = cartItem.customPrice;
      tempItem.setCustomPrice = cartItem.setCustomPrice;
      tempItem.addToStock = cartItem.addToStock;
      tempItem.setTotalPrice = cartItem.setTotalPrice;
      tempItem.useWholeSalePrice =
          cartItem.useWholeSalePrice;
      tempItem.salesRecordId = cartItem.salesRecordId;
      tempItem.useGroupQuantity = cartItem.useGroupQuantity;
      tempItem.qttyPerGroup = cartItem.qttyPerGroup;
      tempItem.isVoid = cartItem.isVoid;
      tempItem.uuid = cartItem.uuid;
      tempItem.remainingQuantity =
          cartItem.remainingQuantity;
      tempItem.unitUuid = cartItem.unitUuid;
      tempItem.remainingBalance = cartItem.remainingBalance;
      tempItem.priceUuid = cartItem.priceUuid;
      tempItem.widthDimension = cartItem.widthDimension;
      tempItem.heightDimension = cartItem.heightDimension;
      tempItem.wastageAmount = cartItem.wastageAmount;
      tempItem.wastageUnitUuid = cartItem.wastageUnitUuid;
      tempItem.isPercentageWastage =
          cartItem.isPercentageWastage;
      tempItem.manageSalesWastage =
          cartItem.manageSalesWastage;
      tempItem.quantityType = cartItem.quantityType;
      tempItem.serviceUuid = cartItem.serviceUuid;
      tempItem.setServiceDetailsFrom(cartItem);
      currentCart().cartItems[index] = tempItem;
    } else {
      await mainLocalLog('Couldn\'t Find Cart Item');
    }
  }

  Future<void> updateCurrentCartName(
    String id,
    String name,
  ) async {
    var cart = currentMainCart().cartQueue.firstWhere(
      (car) => car.id == id,
    );
    cart.cartName = name.isNotEmpty ? name : null;
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  Future<void> updateCurrentCartIsPrintedDocket() async {
    var cart = currentMainCart().cartQueue.firstWhere(
      (car) => car.id == currentCart().id,
    );
    cart.hasPrintedDocket = true;
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  Future<void> updateReceiptCreatedDate({
    DateTime? createdDate,
  }) async {
    var cart = currentMainCart().cartQueue.firstWhere(
      (car) => car.id == currentCart().id,
    );
    if (createdDate != null) {
      cart.customDate = DateTime(
        createdDate.year,
        createdDate.month,
        createdDate.day,
      );
    } else {
      cart.customDate = null;
    }
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  Future<void> updateReceiptCreatedTime(
  // String id,
  {TimeOfDay? timeOfDay}) async {
    var cart = currentMainCart().cartQueue.firstWhere(
      (car) => car.id == currentCart().id,
    );
    if (timeOfDay != null) {
      cart.timeOfDay = TimeOfDay(
        hour: timeOfDay.hour,
        minute: timeOfDay.minute,
      );
    } else {
      cart.timeOfDay = null;
    }
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  // Orders preserve wastage as estimated wastage so that delivery accounts for it.
  void clearOrderWastage(TempCart cart) {}

  Future<void> addNewCart(
    BuildContext context,
    TempCart tempCart,
  ) async {
    SalesAuthAction().numberOfCartsAction(
      context: context,
      action: () async {
        var newId = uuidGen();
        tempCart.id = newId;
        currentMainCart().cartQueue.add(tempCart);
        await CartFunc().updateMainCart(currentMainCart());
        await selectCart(newId);
      },
    );
  }

  TempCart getTempCartByCartId(String cartId) {
    var cartItem =
        currentMainCart().cartQueue
            .where((cart) => cart.id == cartId)
            .first;
    return cartItem;
  }

  TempCart getTempCartByIndex(int index) {
    var cartItem = currentMainCart().cartQueue[index];
    return cartItem;
  }

  TempMainCart getTempMainCartByIndex(int index) {
    var mainCartItem = mainCartQueue[index];
    return mainCartItem;
  }

  int getIndexOfMainCartItem(String cartId) {
    var mainCartItem = mainCartQueue.indexWhere(
      (cart) => cart.mainCartId == cartId,
    );
    return mainCartItem;
  }

  int getIndexOfCartItem(String cartId) {
    var cartItem = currentMainCart().cartQueue.indexWhere(
      (cart) => cart.id == cartId,
    );
    return cartItem;
  }

  bool canDeleteMainCart({required TempMainCart cartMain}) {
    if (returnShopProvider().userShop()?.trackCart ==
        true) {
      for (var cart in cartMain.cartQueue) {
        if (cart.cartItems.isNotEmpty) {
          return false;
        }
      }
      return true;
    } else {
      return true;
    }
  }

  Future<void> deleteMainCart(String cartId) async {
    if (mainCartQueue.length <= 1) return;
    final targetIndex = getIndexOfMainCartItem(cartId);
    if (targetIndex < 0 || targetIndex >= mainCartQueue.length) {
      return;
    }
    final targetMainCart = mainCartQueue[targetIndex];

    if (targetIndex == 0) {
      var newCartId = getTempMainCartByIndex(1).mainCartId!;
      await selectMainCart(newCartId);
    } else {
      var newCartId =
          getTempMainCartByIndex(targetIndex - 1).mainCartId!;
      await selectMainCart(newCartId);
    }

    final subCartIds =
        targetMainCart.cartQueue
            .map((c) => c.id)
            .whereType<String>()
            .toList();
    mainCartQueue.removeWhere(
      (cart) => cart.mainCartId == cartId,
    );
    await CartFunc().deleteMainCart(cartId);

    for (final subCartId in subCartIds) {
      await returnMultiDisplayProvider().closeWindow(
        cartId: subCartId,
      );
    }

    notifyListeners();
  }

  // Void lines are only a record of removed items, so they never block.
  // Make Sales' carts only (the result is jumped to as a tab).
  ({TempMainCart mainCart, TempCart cart})?
  firstNonEmptyCart() {
    for (var mainCart in mainCartQueue) {
      for (var cart in mainCart.cartQueue) {
        if (cart.getCartItems().isNotEmpty) {
          return (mainCart: mainCart, cart: cart);
        }
      }
    }
    return null;
  }

  bool isEmptyCart() => firstNonEmptyCart() == null;

  // A booking's cart with items (New Order not checked out yet), for the
  // logout check. Null when every booking cart is empty.
  TempMainCart? firstNonEmptyBookingCart() {
    for (final mainCart in bookingMainCarts) {
      for (final cart in mainCart.cartQueue) {
        if (cart.getCartItems().isNotEmpty) return mainCart;
      }
    }
    return null;
  }

  String mainCartLabel(TempMainCart mainCart) {
    return mainCart.cartName() ??
        'Default ${mainCartQueue.indexOf(mainCart) + 1}';
  }

  Future<void> jumpToCart({
    required String mainCartId,
    required String cartId,
  }) async {
    mainCartIdCache = mainCartId;
    await selectCart(cartId);
  }

  Future<void> deleteCart({
    required String cartId,
    required BuildContext context,
    bool deleteFromCloud = true,
  }) async {
    if (currentMainCart().cartQueue.length > 1) {
      if (getIndexOfCartItem(cartId) == 0) {
        var newCartId = getTempCartByIndex(1).id!;
        await selectCart(newCartId);
      } else {
        var newCartId =
            getTempCartByIndex(
              getIndexOfCartItem(cartId) - 1,
            ).id!;
        await selectCart(newCartId);
      }
      currentMainCart().cartQueue.removeWhere(
        (cart) => cart.id == cartId,
      );
      await CartFunc().updateMainCart(currentMainCart());
      if (deleteFromCloud) {
        await OnlineCartsProvider().enqueueDeleteCart(cartId);
      }
      await returnMultiDisplayProvider().closeWindow(
        cartId: cartId,
      );

      notifyListeners();
    } else {
      // await CartFunc().updateMainCart(currentMainCart());
      currentMainCart().cartQueue.removeWhere(
        (cart) => cart.id == cartId,
      );
      if (deleteFromCloud) {
        await OnlineCartsProvider().enqueueDeleteCart(cartId);
      }
      await addNewCart(
        context,
        TempCart(
          tempCartItems: null,
          comment: null,
          timeOfDay: null,
          // createdDate: DateTime.now(),
          hasPrintedDocket: false,
          subStaffName: null,
          customDate: null,
          departmentName: null,
          departmentUuid: null,
          staffId: currentUser().userId,
          staffName: serviceStaffFullName(
            currentUser().name,
            currentUser().lastName,
          ),
          cartItems: [],
          cartItemTypeIndex: 1,
          id: uuidGen(),
          orderUuidEdit: null,
        ),
      );
      try {
        await returnMultiDisplayProvider().closeWindow(
          cartId: cartId,
        );
        await mainLocalLog('🙌🙌🙌💕😢Window Closed');
      } catch (e) {
        await mainLocalLog(
          '❌❌❌❌❌😂Error Closing Window: ${e.toString()}',
        );
      }
    }
  }

  Future<void> selectMainCart(String cartId) async {
    try {
      final matching =
          mainCartQueue
              .where((c) => c.mainCartId == cartId)
              .toList();
      if (matching.isEmpty || matching.first.cartQueue.isEmpty) {
        return;
      }
      mainCartIdCache = cartId;
      var id = matching.first.cartQueue.first.id;
      if (id != null) {
        await selectCart(id);
      }
      notifyListeners();
    } catch (e) {
      await mainLocalLog(
        "Error Selecting main Cart: ${e.toString()}",
      );
    }
  }

  Future<void> selectCart(String cartId) async {
    cartIdCache = cartId;
    var cartClass = AltCartClass(
      manageCustomerReward:
          returnShopProvider()
              .userShop()!
              .manageCustomerReward ??
          false,
      cashBack:
          returnShopProvider()
              .userShop()!
              .customerPercentageReward,
      cartId: currentCart().id!,
      cartItems:
          currentCart().getCartItemsAll().reversed.toList(),
      fixedDiscount: currentCart().fixedDiscount,
      percentDiscount: currentCart().discount,
      vat:
          returnShopProvider().userShop()?.applyVAT == true
              ? vat
              : 0,
      currency: returnShopProvider().userShop()!.currency,
    );
    // if (cartQueue.length > 1) {
    await returnMultiDisplayProvider().selectWindow(
      cartId: cartId,
      cartClass: cartClass,
      cartIndex: (getIndexOfCartItem(cartId) + 1),
    );
    await mainLocalLog(
      returnMultiDisplayProvider().windows.length
          .toString(),
    );
    notifyListeners();
  }

  Future<void> createWindow() async {
    try {
      await returnMultiDisplayProvider().createWindow(
        cartId: cartIdCache,
        newCartIndex: (getIndexOfCartItem(cartIdCache) + 1),
      );
      final cart = currentCart();
      if (cart.id != null &&
          returnShopProvider().userShop() != null) {
        await returnMultiDisplayProvider().updateWindow(
          cartClass: AltCartClass(
            manageCustomerReward:
                returnShopProvider()
                    .userShop()!
                    .manageCustomerReward ??
                false,
            cashBack:
                returnShopProvider()
                    .userShop()!
                    .customerPercentageReward,
            cartId: cart.id!,
            cartItems:
                cart.getCartItemsAll().reversed.toList(),
            fixedDiscount: cart.fixedDiscount,
            percentDiscount: cart.discount,
            vat:
                returnShopProvider().userShop()?.applyVAT ==
                        true
                    ? vat
                    : 0,
            currency:
                returnShopProvider().userShop()!.currency,
          ),
        );
      }
    } catch (e) {
      await mainLocalLog(
        'An Error Occured: ${e.toString()}',
      );
    }
  }

  List<TempSubStaff> createdStaffs = [];

  final FocusNode scanBarcodeCartPageNode = FocusNode();

  // void addListenerScanBarcode() {
  //   scanBarcodeCartPageNode.addListener(keepBarcodeFocused);
  // }

  // Timer? _timer;

  // void removeListenerScanBarcode() {
  //   _timer?.cancel(); // prevent duplicates

  //   _timer = Timer.periodic(
  //     const Duration(milliseconds: 200),
  //     (t) {
  //       if (scanBarcodeCartPageNode.hasFocus) {
  //         await mainLocalLog('Cart Page Node Still Has Listener');
  //         unfocusScanBarcodeCartPage();
  //         scanBarcodeCartPageNode.removeListener(
  //           keepBarcodeFocused,
  //         );
  //       } else {
  //         await mainLocalLog('Cart Page Node Listener Cancelled');
  //         t.cancel(); // cancel this timer instance
  //         _timer = null; // clear reference
  //       }
  //     },
  //   );
  // }

  void requestFocusScanBarcode() {
    scanBarcodeCartPageNode.requestFocus();
  }

  // Orders (3) and Drafts (4) don't consume stock.
  bool isStockFreeCartType(int? cartItemTypeIndex) {
    return cartItemTypeIndex == 3 || cartItemTypeIndex == 4;
  }

  TempProductClass? getStockConflictForCartSwitch() {
    final Map<String, CartItemConflictClass> cartItems = {};

    final currentCartType = currentCart().cartItemTypeIndex;

    for (final mainCart in _allMainCarts) {
      for (final cart in mainCart.cartQueue) {
        if (isStockFreeCartType(currentCartType) &&
            isStockFreeCartType(cart.cartItemTypeIndex) &&
            cart != currentCart()) {
          continue;
        }

        if (!isStockFreeCartType(currentCartType) &&
            isStockFreeCartType(cart.cartItemTypeIndex)) {
          continue;
        }

        for (final cartItem in cart.getCartItems()) {
          final itemUuid =
              cartItem.itemUuid ?? cartItem.item.uuid;

          if (itemUuid == null) {
            continue;
          }

          final quantity = cartItem.getStockQuantity();

          final existing = cartItems[itemUuid];

          cartItems[itemUuid] = CartItemConflictClass(
            uuid: itemUuid,
            quantity: (existing?.quantity ?? 0) + quantity,
            isExpired:
                (existing?.isExpired ?? false) ||
                cartItem.item.isExpiredReal(),
          );
        }
      }
    }

    for (final conflict in cartItems.values) {
      final product =
          returnData().productListMain
              .where((item) => item.uuid == conflict.uuid)
              .firstOrNull;

      // Custom item — no stock restriction.
      if (product == null) {
        continue;
      }

      // Unmanaged product — no stock restriction.
      if (!product.isManaged) {
        continue;
      }

      final availableQuantity =
          product.getActualQuantity() ?? 0;

      if (conflict.quantity > availableQuantity) {
        final existsInCurrentCart = currentCart()
            .getCartItems()
            .any(
              (item) =>
                  (item.itemUuid ?? item.item.uuid) ==
                  product.uuid,
            );

        if (existsInCurrentCart) {
          return product;
        }
      }

      // Expired item
      if (product.isExpiredReal()) {
        final existsInCurrentCart = currentCart()
            .getCartItems()
            .any(
              (item) =>
                  (item.itemUuid ?? item.item.uuid) ==
                  product.uuid,
            );

        if (existsInCurrentCart) {
          return product;
        }
      }
    }

    return null;
  }

  void switchInvoiceSale({
    required int value,
    required BuildContext context,
  }) {
    if (value == 4 && !currentCart().canUseDraft()) {
      return;
    }
    // A settled service's money belongs to the document being edited.
    if (value != currentCart().cartItemTypeIndex &&
        currentCart().getCartItems().any((line) => line.isSettled)) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: returnTheme(context, listen: false),
              title: 'Can\'t Change the Sale Type',
              message:
                  'A cancelled service here had its money settled. Undo '
                  'that settlement first.',
            ),
      );
      return;
    }

    if (isStockFreeCartType(
          currentCart().cartItemTypeIndex,
        ) &&
        (value == 1 || value == 2)) {
      final conflict = getStockConflictForCartSwitch();

      if (conflict != null) {
        if (conflict.isExpiredReal()) {
          showDialog(
            context: context,
            builder: (errorContext) {
              return InfoAlert(
                theme: returnTheme(context, listen: false),
                message:
                    'Product: [ ${conflict.name} ] is Expired '
                    'Please Remove This Item From Cart Or Proceed to '
                    'Turn off Is-Managed for this item '
                    'before switching Sale Type.',
                title: 'Item Expired',
              );
            },
          );
        } else {
          showDialog(
            context: context,
            builder: (errorContext) {
              return InfoAlert(
                theme: returnTheme(context, listen: false),
                message:
                    'Product: [ ${conflict.name} ] has a quantity '
                    'that exceeds the available stock. '
                    'Please reduce the quantity or remove this item '
                    'before switching Sale Type.',
                title: 'Insufficient Stock',
              );
            },
          );
        }

        return;
      }
    }

    void performAction() {
      currentCart().cartItemTypeIndex = value;
      CartFunc().updateMainCart(currentMainCart());
      notifyListeners();
    }

    if (value == 2) {
      SalesAuthAction().invoiceManagementAction(
        context: context,
        action: performAction,
      );
    } else if (value == 3) {
      SalesAuthAction().orderCartAction(
        context: context,
        lines: currentCart().getCartItems(),
        action: performAction,
      );
    } else {
      performAction();
    }
  }

  bool addToStock = false;
  void toggleAddToStock(bool value, BuildContext context) {
    if (value) {
      SalesAuthAction().addItemToStockAfterSaleAction(
        context: context,
        action: () {
          addToStock = value;
          notifyListeners();
        },
      );
    } else {
      addToStock = value;
      notifyListeners();
    }
  }

  void toggleGroupQuantity({
    required BuildContext context,
    required TempCartItem cartItem,
  }) {
    ItemsAuthAction().toggleSetWholeSaleAction(
      context: context,
      action: () async {
        cartItem.useGroupQuantity =
            !(cartItem.useGroupQuantity ?? false);
        await CartFunc().updateMainCart(currentMainCart());
        notifyListeners();
      },
    );
  }

  List<int> fixedDiscounts = [
    1000,
    2000,
    5000,
    10000,
    15000,
    20000,
    25000,
    30000,
    50000,
  ];

  List<int> returnSomeFixedDiscounts(
    int startAmount,
    int end,
  ) {
    return fixedDiscounts
        .getRange(startAmount, end)
        .toList();
  }

  double
  calcSalesRecalcFixedDiscountPercentageAmountcordRevenue({
    // required double receiptOriginalCost,
    required double fixedDiscountAmount,
    required double itemCost,
    required double sub,
  }) {
    if (sub <= 0) return 0;
    double itemPercent =
        ((fixedDiscountAmount * 100) / sub);
    mainLocalLog("Item Percent: $itemPercent");
    double result = ((itemPercent * itemCost) / 100);
    mainLocalLog("Result $result");
    return result;
  }

  // [sameDiscount]: the cart's own discount again, after its lines
  // changed. A line that was called off then keeps its part of it, as
  // on the saved order. A new discount is only for the other lines.
  void addFixedDiscount(double? discount, {bool sameDiscount = false}) {
    if (discount == null || discount <= 0) {
      currentCart().fixedDiscount = null;
      currentCart().discount = null;
      for (var item in currentCart().getCartItems()) {
        item.discount = null;
        item.fixedDiscount = null;
      }
    } else {
      currentCart().fixedDiscount = discount;
      currentCart().discount = null;
      final lines = currentCart().getCartItems();
      var calledOff =
          lines
              .where((item) => isCalledOffLine(currentCart(), item))
              .toList();
      if (calledOff.length == lines.length) calledOff = [];
      var toSpread = discount;
      for (var item in calledOff) {
        item.discount = null;
        item.fixedDiscount = sameDiscount ? item.fixedDiscount ?? 0 : 0;
        toSpread -= item.discountCost();
      }
      final others =
          lines.where((item) => !calledOff.contains(item)).toList();
      final sub = others.fold<double>(
        0,
        (total, item) => total + item.totalCost(),
      );
      for (var item in others) {
        item.discount = null;
        item.fixedDiscount =
            calcSalesRecalcFixedDiscountPercentageAmountcordRevenue(
              fixedDiscountAmount: toSpread.clamp(0.0, discount),
              itemCost: item.totalCost(),
              sub: sub,
            );
      }
    }
    CartFunc().updateMainCart(currentMainCart());
    returnMultiDisplayProvider().updateWindow(
      cartClass: AltCartClass(
        manageCustomerReward:
            returnShopProvider()
                .userShop()!
                .manageCustomerReward ??
            false,
        cashBack:
            returnShopProvider()
                .userShop()!
                .customerPercentageReward,
        cartId: currentCart().id!,
        currency: returnShopProvider().userShop()!.currency,
        cartItems:
            currentCart()
                .getCartItemsAll()
                .reversed
                .toList(),
        vat:
            returnShopProvider().userShop()?.applyVAT == true
                ? vat
                : 0,
        fixedDiscount: currentCart().fixedDiscount,
        percentDiscount: currentCart().discount,
      ),
    );
    notifyListeners();
  }

  void addPercentageDiscount(double? discount) {
    if (discount == null || discount <= 0) {
      currentCart().discount = null;
      currentCart().fixedDiscount = null;
      for (var item in currentCart().getCartItems()) {
        item.discount = null;
        item.fixedDiscount = null;
      }
    } else {
      currentCart().discount = discount;
      currentCart().fixedDiscount = null;
      for (var item in currentCart().getCartItems()) {
        item.discount = discount;
        item.fixedDiscount = null;
      }
    }
    CartFunc().updateMainCart(currentMainCart());
    returnMultiDisplayProvider().updateWindow(
      cartClass: AltCartClass(
        manageCustomerReward:
            returnShopProvider()
                .userShop()!
                .manageCustomerReward ??
            false,
        cashBack:
            returnShopProvider()
                .userShop()!
                .customerPercentageReward,
        cartId: currentCart().id!,
        currency: returnShopProvider().userShop()!.currency,
        cartItems:
            currentCart()
                .getCartItemsAll()
                .reversed
                .toList(),
        vat:
            returnShopProvider().userShop()?.applyVAT == true
                ? vat
                : 0,
        fixedDiscount: currentCart().fixedDiscount,
        percentDiscount: currentCart().discount,
      ),
    );
    notifyListeners();
  }

  void addAnyDiscount() {
    if (currentCart().discount != null) {
      addPercentageDiscount(currentCart().discount);
    }
    if (currentCart().fixedDiscount != null) {
      addFixedDiscount(
        currentCart().fixedDiscount,
        sameDiscount: true,
      );
    }
    CartFunc().updateMainCart(currentMainCart());
  }

  List<double> discounts = [
    1,
    2,
    5,
    10,
    15,
    20,
    25,
    30,
    50,
  ];

  List<String> returnSomeDiscounts(
    int startAmount,
    int end,
  ) {
    return discounts
        .getRange(startAmount, end)
        .map((m) => m.toStringAsFixed(0))
        .toList();
  }

  void toggleSetDiscount(bool value, BuildContext context) {
    if (value) {
      SalesAuthAction().applyDiscountAction(
        context: context,
        action: () {
          currentCart().isSettingDiscountOpen = value;
          mainLocalLog(
            currentCart().isSettingDiscountOpen.toString(),
          );
          notifyListeners();
        },
      );
    } else {
      currentCart().isSettingDiscountOpen = value;
      mainLocalLog(
        currentCart().isSettingDiscountOpen.toString(),
      );
      notifyListeners();
    }
    CartFunc().updateMainCart(currentMainCart());
  }

  final SupabaseClient supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity =
      ConnectivityProvider();

  double calcSalesRecordRevenue({
    required double invoceTotalAmount,
    required double receiptPayment,
    required double salesRecodRevenue,
  }) {
    double paymentPercent =
        ((receiptPayment * 100) / invoceTotalAmount);
    double result =
        (paymentPercent * salesRecodRevenue) / 100;
    return result;
  }

  double getTotalMainRevenueInvoice({
    TempInvoice? invoice,
  }) {
    if (invoice != null) {
      var total = ((invoice.bank + invoice.cashAlt));

      return total;
    } else {
      return 0;
    }
  }

  String staffName() {
    final name = serviceStaffFullName(
      currentUser().name,
      currentUser().lastName,
    );
    if (currentCart().invoiceUuidEdit != null) {
      return cleanServiceStaffName(currentCart().staffName) ?? name;
    } else {
      return name;
    }
  }

  String staffUuid() {
    if (currentCart().invoiceUuidEdit != null) {
      return currentCart().staffId ??
          currentUser().userId ??
          'Not Set';
    } else {
      return currentUser().userId ?? 'Not Set';
    }
  }

  String? customerName() {
    return currentCart().selectedCustomerName;
  }

  String? customerUuid() {
    return currentCart().selectedCustomer;
  }

  String? departmentName() {
    if (returnShopProvider()
            .userShop()
            ?.manageDepartments !=
        true) {
      return null;
    }
    if (currentCart().invoiceUuidEdit != null ||
        currentCart().receiptUuidEdit != null ||
        currentCart().orderUuidEdit != null ||
        currentCart().draftUuid != null ||
        currentCart().departmentName != null) {
      return currentCart().departmentName ??
          returnDepartmentProvider()
              .currentDepartment()
              ?.name;
    } else {
      return returnDepartmentProvider()
          .currentDepartment()
          ?.name;
    }
  }

  String? departmentUuid() {
    if (returnShopProvider()
            .userShop()
            ?.manageDepartments !=
        true) {
      return null;
    }
    if (currentCart().invoiceUuidEdit != null ||
        currentCart().receiptUuidEdit != null ||
        currentCart().orderUuidEdit != null ||
        currentCart().draftUuid != null ||
        currentCart().departmentUuid != null) {
      return currentCart().departmentUuid ??
          returnDepartmentProvider()
              .currentDepartment()
              ?.uuid;
    } else {
      return returnDepartmentProvider()
          .currentDepartment()
          ?.uuid;
    }
  }

  // One sale line per cart line. The same list is saved to
  // product_sales and to the receipt's or invoice's items.
  List<TempProductSaleRecord> buildSaleRecords({
    required List<TempCartItem> cartItems,
    required DateTime createdAt,
    required int shopId,
    required String staffId,
    required String staffName,
    required String? customerUuid,
    required String? customerName,
    required String? departmentName,
    required String? departmentUuid,
    int receiptId = 0,
    String? receiptUuid,
    String? invoiceUuid,
    // Lines already saved in the document being edited: a service
    // line keeps its status; new service lines start at the
    // service's starting status.
    Iterable<TempProductSaleRecord> previousLines = const [],
  }) {
    return cartItems.map((cartItem) {
      final product = cartItem.getItem();
      return TempProductSaleRecord(
        serviceUuid: cartItem.serviceUuid,
        serviceStatus: serviceLineStatus(
          serviceUuid: cartItem.serviceUuid,
          lineUuid: cartItem.uuid,
          scheduledStart: cartItem.scheduledStart,
          previousLines: previousLines,
        ),
        scheduledStart: cartItem.scheduledStart,
        scheduledEnd: cartItem.scheduledEnd,
        assignedStaffType: cartItem.assignedStaffType,
        assignedStaffId: cartItem.assignedStaffId,
        assignedStaffName: cartItem.assignedStaffName,
        serviceSettlement:
            cartItem.settlement?.onInvoice == true
                ? cartItem.settlement!
                    .withFull(settledLineFull(cartItem))
                    .toJson()
                : cartItem.serviceSettlement,
        isPercentageWastage: cartItem.isPercentageWastage,
        wastageAmount: cartItem.wastageAmount,
        wastageUnitUuid: cartItem.wastageUnitUuid,
        manageSalesWastage: cartItem.manageSalesWastage,
        heightDimension: cartItem.heightDimension,
        quantityType: cartItem.quantityType,
        widthDimension: cartItem.widthDimension,
        dimensionUnit: cartItem.item.dimensionUnit,
        dimensionUnitConversion:
            cartItem.item.dimensionUnitConversion,
        priceUuid: cartItem.priceUuid,
        pricesList: cartItem.getPriceListFinal(),
        unitUuid: cartItem.unitUuid,
        unitsList: cartItem.getUnitListFinal(),
        isVoid: cartItem.isVoid ?? false,
        voidReason: cartItem.voidReason,
        qttyPerGroup: cartItem.qttyPerGroup,
        useGroupQuantity: cartItem.useGroupQuantity,
        customPriceSet: cartItem.setCustomPrice,
        useWholeSalePrice: cartItem.useWholeSalePrice,
        createdAt: createdAt,
        productId: product?.id ?? 0,
        productUuid: product?.uuid,
        productName: product?.name ?? 'Item Name',
        shopId: product?.shopId ?? shopId,
        staffId: staffId,
        staffName: staffName,
        customerUuid: customerUuid,
        customerName: customerName,
        recepitId: receiptId,
        receiptUuid: receiptUuid,
        quantity: cartItem.quantity,
        revenue: cartItem.revenue(),
        discountedAmount: cartItem.discountCost(),
        originalCost: cartItem.totalCost(),
        discount:
            cartItem.discount ??
            cartItem.getItem()?.discount,
        fixedDiscount: cartItem.fixedDiscount,
        costPrice: cartItem.costPrice(),
        addToStock: cartItem.addToStock,
        departmentName: departmentName,
        departmentUuid: departmentUuid,
        uuid: cartItem.uuid ?? uuidGen(),
        isProductManaged: cartItem.getItem()?.isManaged,
        setTotalPrice: cartItem.setTotalPrice,
        invoiceUuid: invoiceUuid,
        unit: cartItem.getUnit(),
      );
    }).toList();
  }

  Future<void> _applyReceiptInventoryUpdate({
    required List<TempCartItem> oldCartItems,
    required List<TempCartItem> newCartItems,
    required String receiptUuid,
    required int shopId,
    required bool isInvoice,
    DateTime? createdAt,
  }) async {
    final allProductUuids = <String>{};
    // Service lines hold no stock: no change and no item history.
    oldCartItems =
        oldCartItems.where((i) => !i.isServiceLine).toList();
    newCartItems =
        newCartItems.where((i) => !i.isServiceLine).toList();
    for (final item in oldCartItems) {
      final u = item.itemUuid ?? item.item.uuid;
      if (u != null && u.isNotEmpty) {
        allProductUuids.add(u);
      }
    }
    for (final item in newCartItems) {
      final u = item.itemUuid ?? item.item.uuid;
      if (u != null && u.isNotEmpty) {
        allProductUuids.add(u);
      }
    }

    final idDigits = returnOnlyDigits(receiptUuid);

    for (final productUuid in allProductUuids) {
      final oldLines =
          oldCartItems
              .where(
                (i) =>
                    (i.itemUuid ?? i.item.uuid) ==
                        productUuid &&
                    i.isVoid != true,
              )
              .toList();
      final newLines =
          newCartItems
              .where(
                (i) =>
                    (i.itemUuid ?? i.item.uuid) ==
                        productUuid &&
                    i.isVoid != true,
              )
              .toList();

      final oldStockQty = oldLines.fold<double>(
        0.0,
        (sum, i) => sum + i.getStockQuantity(),
      );
      final newStockQty = newLines.fold<double>(
        0.0,
        (sum, i) => sum + i.getStockQuantity(),
      );
      final stockDiff = newStockQty - oldStockQty;

      // If no change in quantity, skip: no stock adjustment and no ItemHistory needed!
      if (stockDiff.abs() < 1e-6) {
        continue;
      }

      final refCartItem =
          newLines.isNotEmpty
              ? newLines.first
              : oldLines.first;
      final products = returnData().productListMain.where(
        (item) => item.uuid == productUuid,
      );
      TempProductClass mainItem =
          products.isNotEmpty
              ? products.first.copyWith()
              : refCartItem.item.copyWith();

      final oldDisplayQty = oldLines.fold<double>(
        0.0,
        (sum, i) => sum + i.historyQuantityChange(),
      );
      final newDisplayQty = newLines.fold<double>(
        0.0,
        (sum, i) => sum + i.historyQuantityChange(),
      );
      final displayDiff =
          (newDisplayQty - oldDisplayQty).abs();

      final primaryUnit = refCartItem.getPrimaryUnit();
      final double stockQtyForDisplay = stockDiff.abs();
      final double primaryQtyEquiv = primaryUnit
          .getQuantityEquivDivided(
            index: 1,
            newQuantity: stockQtyForDisplay,
            product: mainItem,
          );
      final unitName = formatHistoryUnit(
        selectedUnit: refCartItem.getSelectedUnit().name,
        primaryUnit: primaryUnit.name,
        primaryQuantity: primaryQtyEquiv,
      );
      final areaPerSheet = mainItem.dimensionArea();

      final isManaged = shouldDeductStock(
        isManaged:
            refCartItem.getItem()?.isManaged ?? false,
        inProductList: products.isNotEmpty,
        stock: mainItem.getActualQuantity() ?? 0,
      );

      final oldActualArea =
          mainItem.getActualQuantity() ?? 0;

      if (stockDiff > 0) {
        // Net SALE / DEDUCTION (more sold in updated receipt/invoice)
        final deductionArea = stockDiff;
        mainItem.quantity = mainItem.quantityAfterRemoving(
          deductionArea,
        );
        final newActualArea =
            mainItem.getActualQuantity() ?? 0;

        if (isManaged) {
          ItemHistory itemHistory = ItemHistory(
            createdAt: createdAt,
            event: ItemHistoryEventClass.sold,
            isManaged: refCartItem.item.isManaged,
            source: ItemHistoryEventClass.productSource,
            destination:
                isInvoice
                    ? ItemHistoryEventClass
                        .invoiceDestination
                    : ItemHistoryEventClass
                        .receiptDestination,
            unit: unitName,
            primaryUnit: primaryUnit.name,
            shopId: shopId,
            desc:
                isInvoice
                    ? '${formatDimension(displayDiff)} "$unitName" of This Item was Sold on Credit due to Invoice Update. Invoice Id: #$idDigits'
                    : '${formatDimension(displayDiff)} $unitName of This Item was Sold due to Receipt Update. Receipt Id: #$idDigits',
            isIncreased: false,
            title:
                isInvoice
                    ? 'Item Sold On Credit (Updated)'
                    : 'Item Sold In Receipt (Updated)',
            quantityChange: -displayDiff,
            newValue: formatLargeNumberDouble(
              primaryUnit.getQuantityEquivDivided(
                index: 1,
                newQuantity: newActualArea,
                product: mainItem,
              ),
            ),
            oldValue: formatLargeNumberDouble(
              primaryUnit.getQuantityEquivDivided(
                index: 1,
                newQuantity: oldActualArea,
                product: mainItem,
              ),
            ),
          );

          await returnData().updateProduct(
            itemHistory:
                products.isEmpty ? null : itemHistory,
            includeQuantity: false,
            product: mainItem,
            isQuantityUpdate: true,
            quantityChange: deductionArea / areaPerSheet,
            isMultipleUpdate: true,
            isIncrement: false,
          );
        } else {
          // Unmanaged item
          if (products.isNotEmpty) {
            ItemHistory itemHistory = ItemHistory(
              createdAt: createdAt,
              event: ItemHistoryEventClass.sold,
              isManaged: refCartItem.item.isManaged,
              source: ItemHistoryEventClass.productSource,
              destination:
                  isInvoice
                      ? ItemHistoryEventClass
                          .invoiceDestination
                      : ItemHistoryEventClass
                          .receiptDestination,
              unit: unitName,
              primaryUnit: primaryUnit.name,
              desc:
                  isInvoice
                      ? '${formatDimension(displayDiff)} "$unitName" of This Item was Sold on Credit, but Not Deducted Because Item is Not Managed (Invoice Updated). Invoice Id: #$idDigits'
                      : '${formatDimension(displayDiff)} $unitName of This Item was Sold, but Not Deducted Because Item is Not Managed (Receipt Updated). Receipt Id: #$idDigits',
              shopId: shopId,
              isIncreased: false,
              oldValue: formatLargeNumberDouble(
                primaryUnit.getQuantityEquivDivided(
                  index: 1,
                  product: mainItem,
                  newQuantity: oldActualArea,
                ),
              ),
              newValue: formatLargeNumberDouble(
                primaryUnit.getQuantityEquivDivided(
                  index: 1,
                  product: mainItem,
                  newQuantity: oldActualArea,
                ),
              ),
              title:
                  isInvoice
                      ? 'Item Sold On Credit (Updated)'
                      : 'Item Sold In Receipt (Updated)',
              quantityChange: 0,
            );
            itemHistory.itemName =
                refCartItem.getItem()?.name;
            itemHistory.itemUuid =
                refCartItem.getItem()?.uuid;
            await returnItemHistoryProvider()
                .createItemHistory(itemHistory);
          }
        }
      } else {
        // Net RETURN / RESTORATION (less sold in updated receipt/invoice)
        final returnArea = stockDiff.abs();
        final restoredArea = oldActualArea + returnArea;
        mainItem.quantity =
            mainItem.quantityType == 2
                ? restoredArea / areaPerSheet
                : restoredArea;
        final newActualArea =
            mainItem.getActualQuantity() ?? 0;

        if (isManaged) {
          ItemHistory itemHistory = ItemHistory(
            createdAt: createdAt,
            event: ItemHistoryEventClass.returnEvent,
            isManaged: refCartItem.item.isManaged,
            source:
                isInvoice
                    ? ItemHistoryEventClass.invoiceSource
                    : 'receipt',
            destination:
                ItemHistoryEventClass.productDestination,
            unit: unitName,
            primaryUnit: primaryUnit.name,
            shopId: shopId,
            desc:
                isInvoice
                    ? '${formatDimension(displayDiff)} "$unitName" of This Item was Returned due to Invoice Update. Invoice Id: #$idDigits'
                    : '${formatDimension(displayDiff)} $unitName of This Item was Returned due to Receipt Update. Receipt Id: #$idDigits',
            isIncreased: true,
            title:
                isInvoice
                    ? 'Item Returned (Invoice Updated)'
                    : 'Item Returned (Receipt Updated)',
            quantityChange: displayDiff,
            newValue: formatLargeNumberDouble(
              primaryUnit.getQuantityEquivDivided(
                index: 1,
                newQuantity: newActualArea,
                product: mainItem,
              ),
            ),
            oldValue: formatLargeNumberDouble(
              primaryUnit.getQuantityEquivDivided(
                index: 1,
                newQuantity: oldActualArea,
                product: mainItem,
              ),
            ),
          );

          await returnData().updateProduct(
            itemHistory:
                products.isEmpty ? null : itemHistory,
            includeQuantity: false,
            product: mainItem,
            isQuantityUpdate: true,
            quantityChange: returnArea / areaPerSheet,
            isMultipleUpdate: true,
            isIncrement: true,
          );
        } else {
          // Unmanaged item
          if (products.isNotEmpty) {
            ItemHistory itemHistory = ItemHistory(
              createdAt: createdAt,
              event: ItemHistoryEventClass.returnEvent,
              isManaged: refCartItem.item.isManaged,
              source:
                  isInvoice
                      ? ItemHistoryEventClass.invoiceSource
                      : 'receipt',
              destination:
                  ItemHistoryEventClass.productDestination,
              unit: unitName,
              primaryUnit: primaryUnit.name,
              desc:
                  isInvoice
                      ? '${formatDimension(displayDiff)} "$unitName" of This Item was Returned, but Not Added Because Item is Not Managed (Invoice Updated). Invoice Id: #$idDigits'
                      : '${formatDimension(displayDiff)} $unitName of This Item was Returned, but Not Added Because Item is Not Managed (Receipt Updated). Receipt Id: #$idDigits',
              shopId: shopId,
              isIncreased: true,
              oldValue: formatLargeNumberDouble(
                primaryUnit.getQuantityEquivDivided(
                  index: 1,
                  product: mainItem,
                  newQuantity: oldActualArea,
                ),
              ),
              newValue: formatLargeNumberDouble(
                primaryUnit.getQuantityEquivDivided(
                  index: 1,
                  product: mainItem,
                  newQuantity: oldActualArea,
                ),
              ),
              title:
                  isInvoice
                      ? 'Item Returned (Invoice Updated)'
                      : 'Item Returned (Receipt Updated)',
              quantityChange: 0,
            );
            itemHistory.itemName =
                refCartItem.getItem()?.name;
            itemHistory.itemUuid =
                refCartItem.getItem()?.uuid;
            await returnItemHistoryProvider()
                .createItemHistory(itemHistory);
          }
        }
      }
    }
  }

  // The plan rule for saving this cart as an order: the Orders plan,
  // or only appointments. An order that already held something else is
  // edited as before. Shows the plan message when it refuses.
  bool _planAllowsOrderCart(BuildContext context) {
    if (SubscriptionProvider().subscription?.plan == null) return true;
    final editUuid = currentCart().orderUuidEdit;
    if (editUuid != null) {
      final saved =
          OrdersFunc()
              .getOrders()
              .where((order) => order.uuid == editUuid)
              .firstOrNull;
      if (saved != null && !holdsOnlyAppointments(saved.orderItems)) {
        return true;
      }
    }
    return SalesAuthAction().orderCartAction(
      context: context,
      lines: currentCart().getCartItems(),
      action: () {},
    );
  }

  Future<CheckoutResponse?> checkoutMain({
    required BuildContext context,
    required TempCart salesCartItem,
    required int shopId,
    required List<PaymentEntry> payments,
    double? partPayment,
    List<PaymentEntry>? partPaymentEntries,
    bool allowOverpayment = false,
    double? creditExcessToCustomerAmount,
  }) async {
    // Drafts are saved with saveDraft(), never checked out.
    if (currentCart().cartItemTypeIndex == 4) {
      return null;
    }

    // Backstop: the checkout buttons check this first. Nothing has
    // been written yet, so blocking here leaves no partial sale.
    final stockConflict = checkoutStockConflict();
    if (stockConflict != null) {
      await mainLocalLog(
        'Checkout Blocked, Stock Conflict: $stockConflict',
      );
      return null;
    }

    if (salesCartItem.id != null &&
        await OnlineCartsProvider().isCartAlreadyCheckedOutRemotely(
          salesCartItem.id!,
        )) {
      await removeCheckedOutOnlineCarts({salesCartItem.id!});
      if (context.mounted) {
        final theme = returnTheme(context, listen: false);
        await showDialog(
          context: context,
          builder:
              (ctx) => InfoAlert(
                theme: theme,
                title: 'Cart Already Checked Out',
                message:
                    'This online cart was already checked out on another device and has been removed.',
              ),
        );
      }
      return null;
    }

    // A booking's order (New Order or Order Service) is governed by its
    // own Open & Close type only: Room Booking Orders or Extra Service
    // Orders, never also Sales & Receipts or Invoices. Checked here, where
    // every checkout starts, before anything is written.
    final bookingRecordType = bookingCheckoutRecordType();
    if (bookingRecordType != null) {
      final linesError = bookingCartCheckoutError(
        isServiceCart: isServiceBookingCartActive,
        cartType: currentCart().cartItemTypeIndex ?? 1,
        lineIsService: currentCart().getCartItems().map(
          (item) => item.isServiceLine,
        ),
      );
      if (linesError != null) {
        await mainLocalLog(
          'Checkout Blocked, Booking Cart: $linesError',
        );
        return null;
      }
      final deptUuid = departmentUuid();
      final sessions = returnBusinessSessionProviderSingle();
      var isOpen = sessions.canCreateRecord(bookingRecordType, deptUuid);
      if (!isOpen && context.mounted) {
        // Closed: the dialog can open it; checked again after it, so
        // nothing is saved while closed.
        isOpen =
            await ensureBusinessOpenForRecord(
              context,
              recordType: bookingRecordType,
              departmentUuid: deptUuid,
              departmentName: departmentName(),
            ) &&
            sessions.canCreateRecord(bookingRecordType, deptUuid);
      }
      if (!isOpen) {
        await mainLocalLog(
          'Checkout Blocked, Business Closed For $bookingRecordType',
        );
        return null;
      }
    }

    final currentActorUuid = currentUser().userId;
    final currentActorName = serviceStaffFullName(
      currentUser().name,
      currentUser().lastName,
    );

    final createdAt = currentCart().returnDate();
    final breakdown = PaymentBreakdown(payments);

    if (currentCart().cartItemTypeIndex == 1) {
      if (bookingRecordType == null &&
          currentCart().receiptUuidEdit == null) {
        final String? deptUuid = departmentUuid();
        final String? deptName = departmentName();
        final isOpen = await ensureBusinessOpenForRecord(
          context,
          recordType: BusinessSessionRecordTypes.receipts,
          departmentUuid: deptUuid,
          departmentName: deptName,
        );
        if (!isOpen) return null;
      }
      final paymentError = validatePayments(
        payments,
        allowOverpayment: allowOverpayment,
      );
      if (paymentError != null) {
        await mainLocalLog(
          'Checkout Blocked, Invalid Payments: $paymentError',
        );
        return null;
      }
      final isReceiptEdit =
          currentCart().receiptUuidEdit != null;
      TempMainReceipt? existingReceipt;
      if (isReceiptEdit) {
        existingReceipt =
            returnReceiptProviderSingle().receipts
                .where(
                  (r) =>
                      r.uuid ==
                      currentCart().receiptUuidEdit,
                )
                .firstOrNull ??
            MainReceiptFunc().getSingleReceipt(
              uuid: currentCart().receiptUuidEdit!,
            );
      }
      final uuid =
          currentCart().receiptUuidEdit ??
          currentCart().id ??
          uuidGen();
      await mainLocalLog('🌹🌹 Created Date: $createdAt');
      // What an edit doesn't change is kept from the saved receipt.
      final receiptDepartmentUuid =
          existingReceipt != null
              ? existingReceipt.departmentUuidNew
              : departmentUuid();
      final receiptDepartmentName =
          existingReceipt != null
              ? existingReceipt.departmentName
              : departmentName();
      // The exact time it was created, unless the edit sets another
      // date or time (returnDate drops the seconds).
      final receiptCreatedAt =
          existingReceipt != null &&
                  currentCart().customDate == null &&
                  currentCart().timeOfDay == null
              ? existingReceipt.createdAt
              : createdAt;
      final previousPayment = existingReceipt?.paymentBreakdown();
      final samePayment =
          previousPayment != null &&
          previousPayment.label == breakdown.label &&
          previousPayment.bank == breakdown.bank &&
          previousPayment.cash == breakdown.cash &&
          previousPayment.account == breakdown.account;
      TempMainReceipt receipt = TempMainReceipt(
        id: existingReceipt?.id,
        barcode: existingReceipt?.barcode,
        tempItems: null,
        salesTypeIndex: existingReceipt?.salesTypeIndex ?? 1,
        orderUuid:
            salesCartItem.orderUuid ?? existingReceipt?.orderUuid,
        // A sale from a booking's cart, or an edit of one.
        bookingUuid:
            currentCart().bookingUuid ??
            existingReceipt?.bookingUuid,
        roomUuid: existingReceipt?.roomUuid,
        roomName: existingReceipt?.roomName,
        bookingStart: existingReceipt?.bookingStart,
        bookingEnd: existingReceipt?.bookingEnd,
        sessionUuid: existingReceipt?.sessionUuid,
        invoiceUuid: existingReceipt?.invoiceUuid,
        comment: currentCart().comment,
        subStaffName:
            currentCart().subStaffName ??
            currentMainCart().subStaff?.staffName,
        departmentName: receiptDepartmentName,
        departmentUuidNew: receiptDepartmentUuid,
        departmentUuid: existingReceipt?.departmentUuid,
        createdAt: receiptCreatedAt,
        shopId: shopId,
        staffId: salesCartItem.staffId ?? staffUuid(), // staffId,
        staffName: salesCartItem.staffName ?? staffName(), // staffName,
        checkoutStaffUuid:
            existingReceipt?.checkoutStaffUuid ??
            currentActorUuid,
        checkoutStaffName:
            existingReceipt?.checkoutStaffName ??
            (currentActorName.isNotEmpty ? currentActorName : staffName()),
        paymentMethod:
            breakdown.label == PaymentMethods.bank
                ? (currentCart()
                        .selectedBank
                        ?.displayName ??
                    currentCart().selectedBankName ??
                    (samePayment
                        ? existingReceipt!.paymentMethod
                        : breakdown.label))
                : breakdown.label,
        customerAccount: breakdown.account,
        bank: breakdown.bank,
        cashAlt: breakdown.cash,
        isInvoice:
            existingReceipt?.isInvoice ??
            (salesCartItem.cartItemTypeIndex == 2),
        customerId:
            existingReceipt?.customerUuid == customerUuid()
                ? existingReceipt?.customerId
                : null,
        customerName: customerName(),
        customerUuid: customerUuid(),
        uuid: uuid,
        generalDiscount: currentCart().discount,
        fixedDiscount: currentCart().fixedDiscount,
        vat:
            returnShopProvider().userShop()?.applyVAT ==
                    true
                ? vat
                : null,
        serviceCharge:
            returnShopProvider().getServiceChargePercent() > 0
                ? returnShopProvider().getServiceChargePercent()
                : null,
        originalCost: calcSubTotal(),
        balance: existingReceipt?.balance,
        subStaffUuid:
            currentCart().subStaffUuid ??
            currentMainCart().subStaff?.uuid,
        cartName:
            currentCart().cartName ?? existingReceipt?.cartName,
        paymentEntries: payments,
        selectedBank:
            currentCart().selectedBank ??
            (currentCart().selectedBankName != null
                ? PaymentMethod(
                  bankName: currentCart().selectedBankName!,
                )
                : samePayment
                ? existingReceipt?.selectedBank
                : null),
      );
      // Built before the receipt is saved so the same lines are
      // stored in receipt.items and in product_sales.
      final productSaleRecords = buildSaleRecords(
        cartItems: salesCartItem.getCartItemsAll(),
        createdAt: receiptCreatedAt,
        shopId: shopId,
        staffId: staffUuid(), // staffId,
        staffName: staffName(), // staffName,
        customerUuid: customerUuid(),
        customerName: customerName(),
        departmentName: receiptDepartmentName,
        departmentUuid: receiptDepartmentUuid,
        receiptId: receipt.id ?? 0,
        receiptUuid: receipt.uuid,
        previousLines: existingReceipt?.getItems() ?? const [],
      );
      receipt.items = productSaleRecords;
      if (isReceiptEdit) {
        final tempProductSaleRecords = buildSaleRecords(
          cartItems:
              salesCartItem.tempCartItems?.toList() ?? [],
          createdAt: receiptCreatedAt,
          shopId: shopId,
          staffId: staffUuid(), // staffId,
          staffName: staffName(), // staffName,
          customerUuid: customerUuid(),
          customerName: customerName(),
          departmentName: departmentName(),
          departmentUuid: departmentUuid(),
          receiptId: receipt.id ?? 0,
          receiptUuid: receipt.uuid,
        );
        receipt.tempItems = tempProductSaleRecords;
        await mainLocalLog(
          'Receipt UUid is not null: ${currentCart().receiptUuidEdit}',
        );
        try {
          await ProductRecordFunc()
              .deleteRecordsInReceiptWithoutUpdatingInventory(
                receipt: receipt,
              );
          receipt.tempItems = null;
          final updatedRes =
              await returnReceiptProviderSingle()
                  .updateReceipt(receipt);
          if (updatedRes == null) {
            await mainLocalLog('Error Updating Receipt');
            return null;
          }
          await returnEventsLogProvider().createLog(
            returnEventsLogProvider().receiptAdapter(
              receipt,
              salesCartItem
                  .getCartItems()
                  .map(
                    (item) =>
                        item.getItem()?.name ?? 'Item Name',
                  )
                  .toList(),
              2,
            ),
          );
        } catch (e) {
          await mainLocalLog(
            'Error Updating Receipt: ${e.toString()}',
          );
          return null;
        }
      } else {
        await returnEventsLogProvider().createLog(
          returnEventsLogProvider().receiptAdapter(
            receipt,
            salesCartItem
                .getCartItems()
                .map(
                  (item) =>
                      item.getItem()?.name ?? 'Item Name',
                )
                .toList(),
            1,
          ),
        );
        await mainLocalLog('Receipt Uuid is null');
      }

      await mainLocalLog('Checkout Started');

      try {
        receipt.tempItems = null;
        if (!isReceiptEdit) {
          await returnReceiptProviderSingle().createReceipt(
            receipt,
          );
          await mainLocalLog('Receipt Created');
        } else {
          await mainLocalLog(
            'Receipt Updated (Skipped createReceipt)',
          );
        }

        try {
          // Step 2: Create product sale records
          for (final record in productSaleRecords) {
            mainLocalLog(
              'Sales Record about to be Created: ${record.productName}',
            );
          }

          // if (context.mounted) {
          //   await mainLocalLog(
          //     'Creating Record Sales About to Start: ${productSaleRecords.length}',
          //   );
          //   await returnReceiptProvider(
          //     context,
          //     listen: false,
          //   ).createProductSaleRecord(
          //     records: productSaleRecords,
          //     isPartPayment: false,
          //   );
          // }
          await mainLocalLog('Sales Record Inserted');

          try {
            if (isReceiptEdit) {
              var oldCartItems =
                  salesCartItem.tempCartItems?.toList() ??
                  [];
              if (oldCartItems.isEmpty &&
                  existingReceipt != null) {
                oldCartItems = convertReceiptToCartItems(
                  receipt: existingReceipt,
                  saleRecords:
                      existingReceipt
                          .getItems()
                          .map((item) => item.copy())
                          .toList(),
                  context: context,
                );
              }
              await _applyReceiptInventoryUpdate(
                oldCartItems: oldCartItems,
                newCartItems: salesCartItem.getCartItems(),
                receiptUuid: receipt.uuid ?? '',
                shopId: shopId,
                isInvoice: false,
                createdAt: createdAt,
              );
            } else {
              final groupedCartItems =
                  <String, List<TempCartItem>>{};
              for (final cartItem
                  in salesCartItem.getCartItems()) {
                // Service lines take no stock and write no item
                // history.
                if (cartItem.isServiceLine) continue;
                final key =
                    (cartItem.item.uuid != null &&
                            cartItem.item.uuid!.isNotEmpty)
                        ? cartItem.item.uuid!
                        : 'name_${cartItem.item.name}';
                groupedCartItems
                    .putIfAbsent(key, () => [])
                    .add(cartItem);
              }

              for (final lines in groupedCartItems.values) {
                final refCartItem = lines.first;
                final totalStockQuantity = lines
                    .fold<double>(
                      0.0,
                      (sum, i) =>
                          sum + i.getStockQuantity(),
                    );
                final totalDisplayQuantity = lines
                    .fold<double>(
                      0.0,
                      (sum, i) =>
                          sum + i.historyQuantityChange(),
                    );
                final totalWastage = lines.fold<double>(
                  0.0,
                  (sum, i) => sum + i.wastageInSaleUnit(),
                );

                TempProductClass? mainItem;
                var products = returnData().productListMain
                    .where(
                      (item) =>
                          item.uuid ==
                          refCartItem.item.uuid,
                    );
                if (products.isNotEmpty) {
                  mainItem = products.first.copyWith();
                } else {
                  mainItem = refCartItem.item.copyWith();
                }
                if (shouldDeductStock(
                  isManaged:
                      refCartItem.getItem()?.isManaged ??
                      false,
                  inProductList: products.isNotEmpty,
                  stock: mainItem.getActualQuantity() ?? 0,
                )) {
                  // Stock math is in area for 2D items; store the
                  // result back as a sheet count.
                  final oldStockArea =
                      mainItem.getActualQuantity() ?? 0;
                  mainItem.quantity = mainItem
                      .quantityAfterRemoving(
                        totalStockQuantity,
                      );
                  final newStockArea =
                      mainItem.getActualQuantity() ?? 0;
                  final primaryUnit =
                      refCartItem.getPrimaryUnit();
                  final primaryQtyEquiv = primaryUnit
                      .getQuantityEquivDivided(
                        index: 1,
                        newQuantity: totalStockQuantity,
                        product: mainItem,
                      );
                  final historyUnitName = formatHistoryUnit(
                    selectedUnit:
                        refCartItem.getSelectedUnit().name,
                    primaryUnit: primaryUnit.name,
                    primaryQuantity: primaryQtyEquiv,
                  );
                  final primUnitName =
                      primaryUnit.name == 'Others'
                          ? 'Unit(s)'
                          : primaryUnit.name;
                  final wastageText =
                      totalWastage > 1e-9
                          ? ' (including ${formatDimension(totalWastage)} $primUnitName wastage)'
                          : '';
                  ItemHistory itemHistory = ItemHistory(
                    createdAt: createdAt,
                    event: ItemHistoryEventClass.sold,
                    isManaged: refCartItem.item.isManaged,
                    source:
                        ItemHistoryEventClass.productSource,
                    destination:
                        ItemHistoryEventClass
                            .receiptDestination,
                    unit: historyUnitName,
                    primaryUnit: primaryUnit.name,
                    shopId: shopId,
                    desc:
                        '${formatDimension(totalDisplayQuantity)} $historyUnitName$wastageText of This Item was Sold. Receipt Id: #${returnOnlyDigits(receipt.uuid ?? '')}',
                    isIncreased: false,

                    title: 'Item Sold In Receipt',
                    quantityChange: -totalDisplayQuantity,
                    newValue: formatLargeNumberDouble(
                      primaryUnit.getQuantityEquivDivided(
                        index: 1,
                        newQuantity: newStockArea,
                        product: mainItem,
                      ),
                    ),
                    oldValue: formatLargeNumberDouble(
                      primaryUnit.getQuantityEquivDivided(
                        index: 1,
                        product: mainItem,
                        newQuantity: oldStockArea,
                      ),
                    ),
                  );
                  await returnData().updateProduct(
                    itemHistory:
                        products.isEmpty
                            ? null
                            : itemHistory,
                    includeQuantity: false,
                    product: mainItem,
                    isQuantityUpdate: true,
                    quantityChange:
                        totalStockQuantity /
                        mainItem.dimensionArea(),
                    isMultipleUpdate: true,
                    isIncrement: false,
                  );
                } else {
                  if (products.isNotEmpty) {
                    final primaryUnit =
                        refCartItem.getPrimaryUnit();
                    final primaryQtyEquiv = primaryUnit
                        .getQuantityEquivDivided(
                          index: 1,
                          newQuantity: totalStockQuantity,
                          product: mainItem,
                        );
                    final historyUnitName =
                        formatHistoryUnit(
                          selectedUnit:
                              refCartItem
                                  .getSelectedUnit()
                                  .name,
                          primaryUnit: primaryUnit.name,
                          primaryQuantity: primaryQtyEquiv,
                        );
                    final wastageText =
                        totalWastage > 1e-9
                            ? ' (including ${formatDimension(totalWastage)} wastage)'
                            : '';
                    ItemHistory itemHistory = ItemHistory(
                      createdAt: createdAt,
                      event: ItemHistoryEventClass.sold,
                      isManaged: refCartItem.item.isManaged,
                      source:
                          ItemHistoryEventClass
                              .productSource,
                      destination:
                          ItemHistoryEventClass
                              .receiptDestination,
                      unit: historyUnitName,
                      primaryUnit: primaryUnit.name,
                      desc:
                          '${formatDimension(totalDisplayQuantity)} $historyUnitName$wastageText of This Item was Sold, but Not Deducted Because Item is Not Managed. Receipt Id: #${returnOnlyDigits(receipt.uuid ?? '')}',
                      shopId: shopId,
                      isIncreased: false,
                      oldValue: formatLargeNumberDouble(
                        mainItem
                            .getPrimaryUnit()
                            .getQuantityEquivDivided(
                              index: 1,
                              newQuantity:
                                  (mainItem
                                          .getActualQuantity() ??
                                      0),
                            ),
                      ),
                      title:
                          'Item Sold In Receipt (Unmanaged)',
                      quantityChange: 0,
                      newValue: formatLargeNumberDouble(
                        mainItem
                            .getPrimaryUnit()
                            .getQuantityEquivDivided(
                              index: 1,
                              newQuantity:
                                  (mainItem
                                          .getActualQuantity() ??
                                      0),
                            ),
                      ),
                    );
                    itemHistory.itemName = mainItem.name;
                    itemHistory.itemUuid = mainItem.uuid;
                    await returnItemHistoryProvider()
                        .createItemHistory(itemHistory);
                  }
                }
              }
            }

            try {
              await mainLocalLog(
                'Products Decrementation Done',
              );

              // Step 4: Create new product for items with addToStock == true
              for (final record in productSaleRecords) {
                if (record.isVoid != true &&
                    record.serviceUuid == null &&
                    record.addToStock == true &&
                    returnData()
                        .productList()
                        .where(
                          (pro) =>
                              pro.name ==
                              record.productName,
                        )
                        .isEmpty) {
                  final double costPrice =
                      (record.costPrice == null ||
                              record.costPrice == 0)
                          ? 0
                          : record.costPrice!;

                  final double sellingPrice =
                      record.discount == null
                          ? record.revenue / record.quantity
                          : (record.originalCost ?? 0) /
                              record.quantity;

                  final double wholeSalePrice =
                      record.discount == null
                          ? record.revenue / record.quantity
                          : (record.originalCost ?? 0) /
                              record.quantity;

                  var productUuid =
                      record.productUuid ?? uuidGen();

                  TempProductClass
                  product = TempProductClass(
                    manageSalesWastage:
                        record.manageSalesWastage,
                    heightDimension: record.heightDimension,
                    quantityType: record.quantityType,
                    widthDimension: record.widthDimension,
                    pricesList: [
                      ProductPricesClass(
                        uuid: uuidGen(),
                        staffUuid: currentUser().userId,
                        createdAt: createdAt,
                        staffName: currentUser().name,
                        priceValue: 0,
                        name: 'Price',
                        isPrimary: true,
                        itemUuid: productUuid,
                        priceType: 1,
                      ),
                    ],
                    unitsList: [
                      ProductUnitsClass(
                        uuid: uuidGen(),
                        staffUuid: currentUser().userId,
                        createdAt: createdAt,
                        staffName: currentUser().name,
                        conversion: 1,
                        name: 'Unit(s)',
                        isPrimary: true,
                        productUuid: productUuid,
                      ),
                    ],
                    useGroupUnit: false,
                    categories: [],
                    storageUuid: null,
                    groupUnit: 'Group(s)',
                    qttyPerGroup: null,
                    name: record.productName,
                    unit: 'Unit(s)',
                    isRefundable: false,
                    costPrice: costPrice,
                    shopId: record.shopId,
                    setCustomPrice: true,
                    isManaged: false,
                    barcode: null,
                    brand: null,
                    // categoryUuid: null,
                    color: null,
                    createdAt: DateTime.now(),
                    departmentUuid: record.departmentUuid,
                    departmentName: record.departmentName,
                    discount: null,
                    endDate: null,
                    expiryDate: null,
                    lowQtty: 10,
                    quantity: null,
                    sellingPrice: sellingPrice,
                    wholeSalePrice: wholeSalePrice,
                    size: null,
                    sizeType: null,
                    startDate: null,
                    updatedAt: DateTime.now(),
                    uuid: productUuid,
                  );
                  if (context.mounted) {
                    ItemHistory itemHistory = ItemHistory(
                      event:
                          ItemHistoryEventClass.itemCreated,
                      isManaged: false,
                      source:
                          ItemHistoryEventClass
                              .receiptSource,
                      destination:
                          ItemHistoryEventClass
                              .productDestination,
                      shopId: shopId,
                      title: 'Item Created',
                      quantityChange: 0,
                      newValue: '0',
                      desc: 'Item Created Now',
                      isIncreased: true,
                      oldValue: '0',
                    );
                    await returnData().createProduct(
                      isMultiple: true,
                      itemHistory: itemHistory,
                      product: product,
                    );
                  } else {
                    await mainLocalLog(
                      'Context Not Mounted to Created New Product',
                    );
                  }
                }
              }
              if (creditExcessToCustomerAmount != null &&
                  creditExcessToCustomerAmount > 0 &&
                  receipt.customerUuid != null &&
                  receipt.customerName != null) {
                await returnCustomerAccountReceiptsProvider()
                    .createCustomerAccountReceipts(
                      customerAccountReceipt: CustomerAccountReceipts(
                        receiptUuid: null,
                        title: 'Draft Overpayment Credit',
                        isBalance: true,
                        isAdd: true,
                        amount: creditExcessToCustomerAmount,
                        customerName: receipt.customerName,
                        customerUuid: receipt.customerUuid,
                      ),
                    );
              }
              // Step 5: Reset state
              // resetPaymentMethod();
              await endCheckoutCart(
                // ignore: use_build_context_synchronously
                context: context,
                reload: () async {
                  await returnInvoicesProvider().loadInvoicesOffline(shopId);
                  await returnReceiptProviderSingle().loadReceiptsOffline(
                    shopId,
                  );
                },
              );
              returnData().syncData();
              notifyListeners();
              return CheckoutResponse(receipt: receipt);
            } catch (e) {
              await mainLocalLog(
                'Error Step 4: ${e.toString()}',
              );
              if (!isReceiptEdit) {
                await returnReceiptProvider(
                  // ignore: use_build_context_synchronously
                  context,
                  listen: false,
                ).deleteReceipt(
                  receipt,
                  productSaleRecords
                      .map((rec) => rec.productName)
                      .toList(),
                );
              }
              return null;
            }
          } catch (e) {
            await mainLocalLog(
              'Error Step 3: ${e.toString()}',
            );
            if (!isReceiptEdit) {
              await returnReceiptProvider(
                // ignore: use_build_context_synchronously
                context,
                listen: false,
              ).deleteReceiptWithoutUpdatingInventory(
                receipt: receipt,
              );
            }
            return null;
          }
        } catch (e) {
          await mainLocalLog(
            'Error Step 2: ${e.toString()}',
          );
          if (!isReceiptEdit) {
            await returnReceiptProvider(
              // ignore: use_build_context_synchronously
              context,
              listen: false,
            ).deleteReceipt(receipt, []);
          }
          return null;
        }
      } catch (e) {
        await mainLocalLog('Error Step 1: ${e.toString()}');
        return null;
      }
    } else if (currentCart().cartItemTypeIndex == 2) {
      await mainLocalLog('Current Sale is Invoice');
      if (bookingRecordType == null &&
          currentCart().invoiceUuidEdit == null) {
        final isOpenForInvoice = await ensureBusinessOpenForRecord(
          context,
          recordType: BusinessSessionRecordTypes.invoices,
          departmentUuid: departmentUuid(),
          departmentName: departmentName(),
        );
        if (!isOpenForInvoice) return null;
      }
      if (bookingRecordType == null &&
          partPayment != null &&
          partPayment > 0 &&
          currentCart().invoiceUuidEdit == null) {
        final isOpen = await ensureBusinessOpenForRecord(
          context,
          recordType: BusinessSessionRecordTypes.receipts,
          departmentUuid: departmentUuid(),
          departmentName: departmentName(),
        );
        if (!isOpen) return null;
      }
      final isInvoiceEdit =
          currentCart().invoiceUuidEdit != null;
      TempInvoice? existingInvoice;
      if (isInvoiceEdit) {
        existingInvoice =
            returnInvoicesProvider().invoicesMain
                .where(
                  (inv) =>
                      inv.uuid ==
                      currentCart().invoiceUuidEdit,
                )
                .firstOrNull ??
            InvoicesFunc()
                .getInvoices()
                .where(
                  (inv) =>
                      inv.uuid ==
                      currentCart().invoiceUuidEdit,
                )
                .firstOrNull;
      }
      // As for an order: what the edit doesn't change is kept from
      // the saved invoice.
      final invoiceDepartmentUuid =
          existingInvoice != null
              ? existingInvoice.departmentUuidNew
              : departmentUuid();
      final invoiceDepartmentName =
          existingInvoice != null
              ? existingInvoice.departmentName
              : departmentName();
      final samePayment =
          existingInvoice != null &&
          existingInvoice.paymentMethod == breakdown.label &&
          existingInvoice.bank == breakdown.bank &&
          existingInvoice.cashAlt == breakdown.cash;
      TempInvoice invoice = TempInvoice(
        id: existingInvoice?.id,
        barcode: existingInvoice?.barcode,
        tempItems: null,
        comment: currentCart().comment,
        subStaffName:
            currentCart().subStaffName ??
            currentMainCart().subStaff?.staffName,
        departmentName: invoiceDepartmentName,
        departmentUuidNew: invoiceDepartmentUuid,
        departmentUuid: existingInvoice?.departmentUuid,
        createdAt:
            existingInvoice != null &&
                    currentCart().customDate == null &&
                    currentCart().timeOfDay == null
                ? existingInvoice.createdAt
                : createdAt,
        shopId: shopId,
        staffId: salesCartItem.staffId ?? staffUuid(),
        staffName: salesCartItem.staffName ?? staffName(),
        checkoutStaffUuid:
            existingInvoice?.checkoutStaffUuid ??
            currentActorUuid,
        checkoutStaffName:
            existingInvoice?.checkoutStaffName ??
            (currentActorName.isNotEmpty ? currentActorName : staffName()),
        paymentMethod: breakdown.label,
        bank: breakdown.bank,
        cashAlt: breakdown.cash,
        customerName: customerName(),
        customerUuid: customerUuid(),
        uuid:
            currentCart().invoiceUuidEdit ??
            currentCart().id ??
            uuidGen(),
        generalDiscount: currentCart().discount,
        fixedDiscount: currentCart().fixedDiscount,
        vat:
            returnShopProvider().userShop()?.applyVAT ==
                    true
                ? vat
                : null,
        serviceCharge:
            returnShopProvider().getServiceChargePercent() > 0
                ? returnShopProvider().getServiceChargePercent()
                : null,
        originalCost: calcSubTotal(),
        subStaffUuid:
            currentCart().subStaffUuid ??
            currentMainCart().subStaff?.uuid,
        cartName:
            currentCart().cartName ??
            existingInvoice?.cartName ??
            'Cart ${currentMainCart().cartQueue.length + 1}',
        // An invoice from a booking's cart, or an edit of one.
        bookingUuid:
            currentCart().bookingUuid ??
            existingInvoice?.bookingUuid,
        sessionUuid: existingInvoice?.sessionUuid,
        // They describe the saved amounts, so they are kept only
        // while the edit leaves those as they were.
        paymentEntries:
            samePayment ? existingInvoice.paymentEntries : null,
        selectedBank:
            samePayment ? existingInvoice.selectedBank : null,
      );
      TempInvoice? invoiceRes;
      List<TempProductSaleRecord> invoiceSaleRecords = [];
      try {
        // Built before the invoice is saved so the same lines are
        // stored in invoice.items and in product_sales.
        invoiceSaleRecords = buildSaleRecords(
          cartItems: salesCartItem.getCartItems(),
          createdAt: invoice.createdAt,
          shopId: shopId,
          staffId: staffUuid(), // staffId,
          staffName: staffName(), // staffName,
          customerUuid: customerUuid(),
          customerName: customerName(),
          departmentName: invoiceDepartmentName,
          departmentUuid: invoiceDepartmentUuid,
          invoiceUuid: invoice.uuid,
          previousLines: existingInvoice?.getItems() ?? const [],
        );

        invoice.items = invoiceSaleRecords;

        if (isInvoiceEdit) {
          final tempProductSaleRecords = buildSaleRecords(
            cartItems:
                salesCartItem.tempCartItems?.toList() ?? [],
            createdAt: invoice.createdAt,
            shopId: shopId,
            staffId: staffUuid(), // staffId,
            staffName: staffName(), // staffName,
            customerUuid: customerUuid(),
            customerName: customerName(),
            departmentName: departmentName(),
            departmentUuid: departmentUuid(),
            invoiceUuid: invoice.uuid,
          );
          invoice.tempItems = tempProductSaleRecords;
          await mainLocalLog(
            'Invoice UUid is not null: ${currentCart().invoiceUuidEdit}',
          );
          try {
            await ProductRecordFunc()
                .deleteRecordsInInvoiceWithoutUpdatingInventory(
                  invoice: invoice,
                );
            await returnEventsLogProvider().createLog(
              returnEventsLogProvider().invoiceAdapter(
                invoice,
                salesCartItem
                    .getCartItems()
                    .map(
                      (item) =>
                          item.getItem()?.name ??
                          'Item Name',
                    )
                    .toList(),
                2,
              ),
            );
          } catch (e) {
            await mainLocalLog(
              'Error Cleaning Invoice Sale Records: ${e.toString()}',
            );
            return null;
          }
          invoice.tempItems = null;

          final updateStatus =
              await returnInvoicesProvider().updateInvoice(
                invoice: invoice,
              );
          if (updateStatus == 0) {
            await mainLocalLog('Error Updating Invoice');
            return null;
          }
          invoiceRes = invoice;
          await mainLocalLog('Invoice Updated Success');
        } else {
          await returnEventsLogProvider().createLog(
            returnEventsLogProvider().invoiceAdapter(
              invoice,
              salesCartItem
                  .getCartItems()
                  .map(
                    (item) =>
                        item.getItem()?.name ?? 'Item Name',
                  )
                  .toList(),
              1,
            ),
          );
          await mainLocalLog('Invoice Uuid is null');
          invoice.tempItems = null;

          invoiceRes = await returnInvoicesProvider()
              .createInvoices(invoice);
          await mainLocalLog('Invoice Created Success');
        }
      } catch (e) {
        await mainLocalLog(
          'Error Creating/Updating Invoice: ${e.toString()}',
        );
        return null;
      }

      try {
        String? receiptUuid;

        if (partPayment != null && partPayment != 0) {
          final productSaleRecords =
              salesCartItem.getCartItems().map((cartItem) {
                final product = cartItem.getItem();
                return TempProductSaleRecord(
                  serviceUuid: cartItem.serviceUuid,
                  // The status lives on the invoice line only.
                  serviceStatus: null,
                  scheduledStart: cartItem.scheduledStart,
                  scheduledEnd: cartItem.scheduledEnd,
                  assignedStaffType:
                      cartItem.assignedStaffType,
                  assignedStaffId: cartItem.assignedStaffId,
                  assignedStaffName:
                      cartItem.assignedStaffName,
                  isPercentageWastage:
                      cartItem.isPercentageWastage,
                  wastageAmount: cartItem.wastageAmount,
                  wastageUnitUuid: cartItem.wastageUnitUuid,
                  manageSalesWastage:
                      cartItem.manageSalesWastage,
                  heightDimension: cartItem.heightDimension,
                  quantityType: cartItem.quantityType,
                  widthDimension: cartItem.widthDimension,
                  dimensionUnit:
                      cartItem.item.dimensionUnit,
                  dimensionUnitConversion:
                      cartItem.item.dimensionUnitConversion,
                  priceUuid: cartItem.priceUuid,
                  pricesList: cartItem.getPriceListFinal(),
                  unitUuid: cartItem.unitUuid,
                  unitsList: cartItem.getUnitListFinal(),
                  isVoid: cartItem.isVoid ?? false,
        voidReason: cartItem.voidReason,
                  qttyPerGroup: cartItem.qttyPerGroup,
                  useGroupQuantity:
                      cartItem.useGroupQuantity,
                  customPriceSet: cartItem.setCustomPrice,
                  useWholeSalePrice:
                      cartItem.useWholeSalePrice,
                  createdAt: createdAt,
                  productId: product?.id ?? 0,
                  productUuid: product?.uuid,
                  productName: product?.name ?? 'Item Name',
                  shopId: product?.shopId ?? shopId,
                  staffId: staffUuid(), // staffId,
                  staffName: staffName(), // staffName,
                  customerUuid: customerUuid(),
                  customerName: customerName(),
                  recepitId: 0,
                  receiptUuid: receiptUuid,
                  quantity: cartItem.quantity,
                  revenue: cartItem.revenue(),
                  discountedAmount: cartItem.discountCost(),
                  originalCost: cartItem.totalCost(),
                  discount:
                      cartItem.discount ??
                      cartItem.getItem()?.discount,
                  fixedDiscount: cartItem.fixedDiscount,
                  costPrice: cartItem.costPrice(),
                  addToStock: cartItem.addToStock,
                  departmentName: departmentName(),
                  departmentUuid: departmentUuid(),
                  uuid: uuidGen(),
                  isProductManaged:
                      cartItem.getItem()?.isManaged,
                  setTotalPrice: cartItem.setTotalPrice,
                  unit: cartItem.getUnit(),
                  // invoiceUuid: invoiceRes?.uuid,
                );
              }).toList();

          // `breakdown` holds the cash/bank split for the full invoice
          // total (the payment method fields always sum to it), but only
          // `partPayment` was actually received. Scale the split down so
          // the receipt's recorded payment (and its Total) match the part
          // payment instead of the whole invoice.
          if (partPaymentEntries != null && partPaymentEntries.isNotEmpty) {
            final partBreakdown = PaymentBreakdown(partPaymentEntries);
            await returnInvoicesProvider().makeInvoicePayment(
              bankAmount: partBreakdown.bank,
              cashAmount: partBreakdown.cash,
              customerAmount: partBreakdown.account,
              invoice: invoice,
              salesRecords: productSaleRecords,
              currentPayment: partPayment,
              paymentDate: createdAt,
              paymentMethod: partBreakdown.label,
              entries: partBreakdown.compact,
              entriesBank: currentCart().selectedBank,
            );
          } else {
            final paymentRatio =
                breakdown.total > 0
                    ? partPayment / breakdown.total
                    : 0.0;
            final scaledBank =
                breakdown.total > 0
                    ? breakdown.bank * paymentRatio
                    : 0.0;
            final scaledCash =
                breakdown.total > 0
                    ? breakdown.cash * paymentRatio
                    : partPayment;
            final scaledAccount =
                breakdown.total > 0
                    ? breakdown.account * paymentRatio
                    : 0.0;

            await returnInvoicesProvider().makeInvoicePayment(
              bankAmount: scaledBank,
              cashAmount: scaledCash,
              customerAmount: scaledAccount,
              invoice: invoice,
              salesRecords: productSaleRecords,
              currentPayment: partPayment,
              paymentDate: createdAt,
              paymentMethod: breakdown.label,
              entriesBank: currentCart().selectedBank,
            );
          }
        }

        try {
          // Step 2: Create product sale records
          final productSaleRecords = invoiceSaleRecords;
          for (final record in productSaleRecords) {
            mainLocalLog(
              'Sales Record about to be Created: ${record.productName}',
            );
          }

          // if (context.mounted) {
          //   await mainLocalLog(
          //     'Creating Record Sales About to Start',
          //   );
          //   // await returnReceiptProvider(
          //   //   context,
          //   //   listen: false,
          //   // ).createProductSaleRecord(
          //   //   records: productSaleRecords,
          //   //   isPartPayment: false,
          //   // );
          // }
          await mainLocalLog('Sales Record Inserted');

          try {
            // Step 3: Decrement quantity via RPC
            if (isInvoiceEdit) {
              var oldCartItems =
                  salesCartItem.tempCartItems?.toList() ??
                  [];
              if (oldCartItems.isEmpty &&
                  existingInvoice != null) {
                oldCartItems = returnInvoicesProvider()
                    .convertInvoiceToCartItems(
                      invoice: existingInvoice,
                      saleRecords:
                          existingInvoice
                              .getItemsNoVoid() ??
                          [],
                      context: context,
                    );
              }
              await _applyReceiptInventoryUpdate(
                oldCartItems: oldCartItems,
                newCartItems: salesCartItem.getCartItems(),
                receiptUuid: invoice.uuid ?? '',
                shopId: shopId,
                isInvoice: true,
                createdAt: createdAt,
              );
            } else {
              final groupedCartItems =
                  <String, List<TempCartItem>>{};
              for (final cartItem
                  in salesCartItem.getCartItems()) {
                // Service lines take no stock and write no item
                // history.
                if (cartItem.isServiceLine) continue;
                final key =
                    (cartItem.item.uuid != null &&
                            cartItem.item.uuid!.isNotEmpty)
                        ? cartItem.item.uuid!
                        : 'name_${cartItem.item.name}';
                groupedCartItems
                    .putIfAbsent(key, () => [])
                    .add(cartItem);
              }

              for (final lines in groupedCartItems.values) {
                final refCartItem = lines.first;
                final totalStockQuantity = lines
                    .fold<double>(
                      0.0,
                      (sum, i) =>
                          sum + i.getStockQuantity(),
                    );
                final totalDisplayQuantity = lines
                    .fold<double>(
                      0.0,
                      (sum, i) =>
                          sum + i.historyQuantityChange(),
                    );
                final totalWastage = lines.fold<double>(
                  0.0,
                  (sum, i) => sum + i.wastageInSaleUnit(),
                );

                TempProductClass? mainItem;
                var products = returnData().productListMain
                    .where(
                      (item) =>
                          item.uuid ==
                          refCartItem.item.uuid,
                    );
                if (products.isNotEmpty) {
                  mainItem = products.first.copyWith();
                } else {
                  mainItem = refCartItem.item.copyWith();
                }
                if (shouldDeductStock(
                  isManaged:
                      refCartItem.getItem()?.isManaged ??
                      false,
                  inProductList: products.isNotEmpty,
                  stock: mainItem.getActualQuantity() ?? 0,
                )) {
                  // Stock math is in area for 2D items; store the
                  // result back as a sheet count.
                  final oldStockArea =
                      mainItem.getActualQuantity() ?? 0;
                  mainItem.quantity = mainItem
                      .quantityAfterRemoving(
                        totalStockQuantity,
                      );
                  final newStockArea =
                      mainItem.getActualQuantity() ?? 0;
                  final primaryUnit =
                      refCartItem.getPrimaryUnit();
                  final primaryQtyEquiv = primaryUnit
                      .getQuantityEquivDivided(
                        index: 1,
                        newQuantity: totalStockQuantity,
                        product: mainItem,
                      );
                  final historyUnitName = formatHistoryUnit(
                    selectedUnit:
                        refCartItem.getSelectedUnit().name,
                    primaryUnit: primaryUnit.name,
                    primaryQuantity: primaryQtyEquiv,
                  );
                  final primUnitName =
                      primaryUnit.name == 'Others'
                          ? 'Unit(s)'
                          : primaryUnit.name;
                  final wastageText =
                      totalWastage > 1e-9
                          ? ' (including ${formatDimension(totalWastage)} $primUnitName wastage)'
                          : '';
                  ItemHistory itemHistory = ItemHistory(
                    createdAt: createdAt,
                    event: ItemHistoryEventClass.sold,
                    isManaged: refCartItem.item.isManaged,
                    source:
                        ItemHistoryEventClass.productSource,
                    destination:
                        ItemHistoryEventClass
                            .invoiceDestination,
                    unit: historyUnitName,
                    primaryUnit: primaryUnit.name,
                    shopId: shopId,
                    desc:
                        '${formatDimension(totalDisplayQuantity)} "$historyUnitName"$wastageText of This Item was Sold on Credit. Invoice Id: #${returnOnlyDigits(invoice.uuid ?? '')}',
                    isIncreased: false,

                    title: 'Item Sold On Credit',
                    quantityChange: -totalDisplayQuantity,
                    newValue: formatLargeNumberDouble(
                      primaryUnit.getQuantityEquivDivided(
                        index: 1,
                        newQuantity: newStockArea,
                        product: mainItem,
                      ),
                    ),
                    oldValue: formatLargeNumberDouble(
                      primaryUnit.getQuantityEquivDivided(
                        index: 1,
                        product: mainItem,
                        newQuantity: oldStockArea,
                      ),
                    ),
                  );
                  await returnData().updateProduct(
                    itemHistory:
                        products.isEmpty
                            ? null
                            : itemHistory,
                    includeQuantity: false,
                    product: mainItem,
                    isQuantityUpdate: true,
                    quantityChange:
                        totalStockQuantity /
                        mainItem.dimensionArea(),
                    isMultipleUpdate: true,
                    isIncrement: false,
                  );
                } else {
                  if (products.isNotEmpty) {
                    final primaryUnit =
                        refCartItem.getPrimaryUnit();
                    final primaryQtyEquiv = primaryUnit
                        .getQuantityEquivDivided(
                          index: 1,
                          newQuantity: totalStockQuantity,
                          product: mainItem,
                        );
                    final historyUnitName =
                        formatHistoryUnit(
                          selectedUnit:
                              refCartItem
                                  .getSelectedUnit()
                                  .name,
                          primaryUnit: primaryUnit.name,
                          primaryQuantity: primaryQtyEquiv,
                        );
                    final wastageText =
                        totalWastage > 1e-9
                            ? ' (including ${formatDimension(totalWastage)} wastage)'
                            : '';
                    ItemHistory itemHistory = ItemHistory(
                      createdAt: createdAt,
                      event: ItemHistoryEventClass.sold,
                      isManaged: refCartItem.item.isManaged,
                      source:
                          ItemHistoryEventClass
                              .productSource,
                      destination:
                          ItemHistoryEventClass
                              .invoiceDestination,
                      unit: historyUnitName,
                      primaryUnit: primaryUnit.name,
                      desc:
                          '${formatDimension(totalDisplayQuantity)} "$historyUnitName"$wastageText of This Item was Sold On Credit, but Not Deducted Because Item is Not Managed. Receipt Id: #${returnOnlyDigits(invoice.uuid ?? '')}',
                      shopId: shopId,
                      isIncreased: false,
                      oldValue: formatLargeNumberDouble(
                        mainItem
                            .getPrimaryUnit()
                            .getQuantityEquivDivided(
                              index: 1,
                              newQuantity:
                                  (mainItem
                                          .getActualQuantity() ??
                                      0),
                            ),
                      ),
                      title:
                          'Item Sold On Credit (Unmanaged)',
                      quantityChange: 0,
                      newValue: formatLargeNumberDouble(
                        mainItem
                            .getPrimaryUnit()
                            .getQuantityEquivDivided(
                              index: 1,
                              newQuantity:
                                  (mainItem
                                          .getActualQuantity() ??
                                      0),
                            ),
                      ),
                    );
                    itemHistory.itemName = mainItem.name;
                    itemHistory.itemUuid = mainItem.uuid;
                    await returnItemHistoryProvider()
                        .createItemHistory(itemHistory);
                  }
                }
              }
            }

            try {
              await mainLocalLog(
                'Products Decrementation Done',
              );

              // Step 4: Create new product for items with addToStock == true
              for (final record in productSaleRecords) {
                // ignore: use_build_context_synchronously
                if (record.isVoid != true &&
                    record.serviceUuid == null &&
                    record.addToStock == true &&
                    // ignore: use_build_context_synchronously
                    returnData()
                        .productList()
                        .where(
                          (pro) =>
                              pro.name ==
                              record.productName,
                        )
                        .isEmpty) {
                  final double costPrice =
                      (record.costPrice == null ||
                              record.costPrice == 0)
                          ? 0
                          : record.costPrice!;

                  final double sellingPrice =
                      record.discount == null
                          ? record.revenue / record.quantity
                          : (record.originalCost ?? 0) /
                              record.quantity;

                  final double wholeSalePrice =
                      record.discount == null
                          ? record.revenue / record.quantity
                          : (record.originalCost ?? 0) /
                              record.quantity;
                  var productUuid =
                      record.productUuid ?? uuidGen();

                  TempProductClass
                  product = TempProductClass(
                    manageSalesWastage:
                        record.manageSalesWastage,
                    heightDimension: record.heightDimension,
                    quantityType: record.quantityType,
                    widthDimension: record.widthDimension,
                    pricesList: [
                      ProductPricesClass(
                        uuid: uuidGen(),
                        staffUuid: currentUser().userId,
                        createdAt: createdAt,
                        staffName: currentUser().name,
                        priceValue: 0,
                        name: 'Price',
                        isPrimary: true,
                        itemUuid: productUuid,
                        priceType: 1,
                      ),
                    ],
                    unitsList: [
                      ProductUnitsClass(
                        uuid: uuidGen(),
                        staffUuid: currentUser().userId,
                        createdAt: createdAt,
                        staffName: currentUser().name,
                        conversion: 1,
                        name: 'Unit(s)',
                        isPrimary: true,
                        productUuid: productUuid,
                      ),
                    ],
                    useGroupUnit: false,
                    categories: [],
                    storageUuid: null,
                    groupUnit: 'Group(s)',
                    qttyPerGroup: null,
                    name: record.productName,
                    unit: 'Unit(s)',
                    isRefundable: false,
                    costPrice: costPrice,
                    shopId: record.shopId,
                    setCustomPrice: true,
                    isManaged: false,
                    barcode: null,
                    brand: null,
                    // categoryUuid: null,
                    color: null,
                    createdAt: DateTime.now(),
                    departmentUuid: record.departmentUuid,
                    departmentName: record.departmentName,
                    discount: null,
                    endDate: null,
                    expiryDate: null,
                    lowQtty: 10,
                    quantity: null,
                    sellingPrice: sellingPrice,
                    wholeSalePrice: wholeSalePrice,
                    size: null,
                    sizeType: null,
                    startDate: null,
                    updatedAt: DateTime.now(),
                    uuid: productUuid,
                  );
                  if (context.mounted) {
                    ItemHistory itemHistory = ItemHistory(
                      event:
                          ItemHistoryEventClass.itemCreated,
                      isManaged: false,
                      source:
                          ItemHistoryEventClass
                              .invoiceSource,
                      destination:
                          ItemHistoryEventClass
                              .productDestination,
                      shopId: shopId,
                      title: 'Item Created',
                      quantityChange: 0,
                      newValue: '0',
                      desc: 'Item Created Now',
                      isIncreased: true,
                      oldValue: '0',
                    );
                    await returnData().createProduct(
                      isMultiple: true,
                      itemHistory: itemHistory,
                      product: product,
                    );
                  } else {
                    await mainLocalLog(
                      'Context Not Mounted to Created New Product',
                    );
                  }
                }
              }
              // Step 5: Reset state
              // resetPaymentMethod();
              await endCheckoutCart(
                // ignore: use_build_context_synchronously
                context: context,
                reload: () async {
                  await returnInvoicesProvider().loadInvoicesOffline(shopId);
                  await returnReceiptProviderSingle().loadReceiptsOffline(
                    shopId,
                  );
                },
              );
              notifyListeners();
              returnData().syncData();
              return CheckoutResponse(invoice: invoiceRes);
            } catch (e) {
              await mainLocalLog(
                'Error Step 4: ${e.toString()}',
              );
              return null;
            }
          } catch (e) {
            await mainLocalLog(
              'Error Step 3: ${e.toString()}',
            );
            return null;
          }
        } catch (e) {
          await mainLocalLog(
            'Error Step 2: ${e.toString()}',
          );
          return null;
        }
      } catch (e) {
        await mainLocalLog('Error Step 1: ${e.toString()}');
        return null;
      }
    } else {
      await mainLocalLog('Order Creation Begin');
      if (context.mounted && !_planAllowsOrderCart(context)) {
        return null;
      }
      if (bookingRecordType == null &&
          currentCart().orderUuidEdit == null) {
        final orderRecordType = currentCart().bookingUuid != null
            ? BusinessSessionRecordTypes.bookingOrders
            : holdsOnlyAppointments(currentCart().getCartItems())
            ? BusinessSessionRecordTypes.serviceAppointments
            : BusinessSessionRecordTypes.orders;
        final isOpen = await ensureBusinessOpenForRecord(
          context,
          recordType: orderRecordType,
          departmentUuid: departmentUuid(),
          departmentName: departmentName(),
        );
        if (!isOpen) return null;
      }
      final uuid =
          currentCart().orderUuidEdit ??
          currentCart().id ??
          uuidGen();
      await mainLocalLog('🌹🌹 Created Date: $createdAt');
      final isOrderEdit =
          currentCart().orderUuidEdit != null;
      // The saved order being edited. What the edit doesn't change
      // (barcode, session, department...) is kept from it.
      final existingOrder =
          isOrderEdit
              ? _savedOrder(currentCart().orderUuidEdit!)
              : null;
      final orderDepartmentUuid =
          existingOrder != null
              ? existingOrder.departmentUuid
              : departmentUuid();
      final orderDepartmentName =
          existingOrder != null
              ? existingOrder.departmentName
              : departmentName();
      // The exact time it was created, unless the edit sets another
      // date or time (returnDate drops the seconds).
      final orderCreatedAt =
          existingOrder != null &&
                  currentCart().customDate == null &&
                  currentCart().timeOfDay == null
              ? existingOrder.createdAt
              : createdAt;
      Orders order = Orders(
        barcode: existingOrder?.barcode,
        sessionUuid: existingOrder?.sessionUuid,
        orderItems: [],
        updatedAt: DateTime.now(),
        comment: currentCart().comment,
        subStaffName:
            currentCart().subStaffName ??
            currentMainCart().subStaff?.staffName,
        departmentName: orderDepartmentName,
        departmentUuid: orderDepartmentUuid,
        createdAt: orderCreatedAt,
        shopId: shopId,
        staffId: salesCartItem.staffId ?? staffUuid(), // staffId,
        staffName: salesCartItem.staffName ?? staffName(), // staffName,
        checkoutStaffUuid:
            existingOrder?.checkoutStaffUuid ??
            currentActorUuid,
        checkoutStaffName:
            existingOrder?.checkoutStaffName ??
            (currentActorName.isNotEmpty ? currentActorName : staffName()),
        customerName: customerName(),
        customerId: customerUuid(),
        uuid: uuid,
        generalDiscount: currentCart().discount,
        fixedDiscount: currentCart().fixedDiscount,
        vat:
            returnShopProvider().userShop()?.applyVAT ==
                    true
                ? vat
                : null,
        originalCost: calcSubTotal(),
        balance: calcFinalTotal(),
        subStaffUuid:
            currentCart().subStaffUuid ??
            currentMainCart().subStaff?.uuid,
        cartName:
            currentCart().cartName ?? existingOrder?.cartName,
        total: calcFinalTotal(),
        // An order from a booking's cart, or an edit of one.
        bookingUuid:
            currentCart().bookingUuid ??
            existingOrder?.bookingUuid,
      );
      // Order lines have no void mark, so a voided cart line saved
      // here could be delivered. Invoices leave them out too.
      final orderItems =
          salesCartItem.getCartItems().map((cartItem) {
            final product = cartItem.getItem();

            mainLocalLog(
              'Sales Record about to be Created: ${cartItem.getItem()?.name}',
            );

            double? computedRemainingQuantity =
                cartItem.quantity;
            final origItem =
                existingOrder?.orderItems
                    .where(
                      (oi) => oi.uuid == cartItem.uuid,
                    )
                    .firstOrNull;
            if (isOrderEdit) {
              if (origItem != null) {
                final delivered = (origItem.quantity -
                        (origItem.remainingQuantity ??
                            origItem.quantity))
                    .clamp(0.0, double.infinity);
                computedRemainingQuantity = (cartItem
                            .quantity -
                        delivered)
                    .clamp(0.0, cartItem.quantity);
              } else if (cartItem.remainingQuantity != null) {
                computedRemainingQuantity = cartItem
                    .remainingQuantity!
                    .clamp(0.0, cartItem.quantity);
              }
            }

            return OrderItems(
              serviceUuid: cartItem.serviceUuid,
              scheduledStart: cartItem.scheduledStart,
              scheduledEnd: cartItem.scheduledEnd,
              assignedStaffType: cartItem.assignedStaffType,
              assignedStaffId: cartItem.assignedStaffId,
              assignedStaffName: cartItem.assignedStaffName,
              serviceStatus: orderLineServiceStatus(
                line: cartItem,
                previous: origItem,
              ),
              isPercentageWastage:
                  cartItem.isPercentageWastage,
              wastageAmount: cartItem.wastageAmount,
              wastageUnitUuid: cartItem.wastageUnitUuid,
              manageSalesWastage:
                  cartItem.manageSalesWastage,
              heightDimension: cartItem.heightDimension,
              quantityType: cartItem.quantityType,
              widthDimension: cartItem.widthDimension,
              dimensionUnit: cartItem.item.dimensionUnit,
              dimensionUnitConversion:
                  cartItem.item.dimensionUnitConversion,
              priceUuid: cartItem.priceUuid,
              pricesList: cartItem.getPriceListFinal(),
              unitUuid: cartItem.unitUuid,
              unitsList: cartItem.getUnitListFinal(),
              originalUseGroupQuantity:
                  cartItem.getItem()?.useGroupUnit ?? false,
              remainingQuantity: computedRemainingQuantity,
              qttyPerGroup: cartItem.qttyPerGroup,
              useGroupQuantity: cartItem.useGroupQuantity,
              tempUseGroupQuantity:
                  cartItem.useGroupQuantity,
              customPriceSet: cartItem.setCustomPrice,
              useWholeSalePrice: cartItem.useWholeSalePrice,
              createdAt: orderCreatedAt,
              productUuid: product?.uuid ?? '',
              productName: product?.name ?? 'Item Name',
              staffId: staffUuid(), // staffId,
              staffName: staffName(), // staffName,
              customerUuid: customerUuid(),
              customerName: customerName(),
              quantity: cartItem.quantity,
              revenue:
                  (cartItem.revenue() /
                      cartItem.getRealQuantity()),
              discountedAmount: cartItem.discountCost(),
              originalCost:
                  (cartItem.totalCost() /
                      cartItem.getRealQuantity()),
              discount:
                  cartItem.discount ??
                  cartItem.getItem()?.discount,
              fixedDiscount: cartItem.fixedDiscount,
              costPrice:
                  cartItem.costPrice() == null
                      ? null
                      : ((cartItem.costPrice() ?? 0) /
                          cartItem.getRealQuantity()),
              addToStock: cartItem.addToStock,
              departmentName: orderDepartmentName,
              departmentUuid: orderDepartmentUuid,
              uuid: cartItem.uuid ?? uuidGen(),
              isProductManaged:
                  cartItem.getItem()?.isManaged,
              setTotalPrice: cartItem.setTotalPrice,
              unit: cartItem.getUnit(),
              groupUnit:
                  cartItem.getItem()?.groupUnit ??
                  'Group(s)',
              orderId: order.uuid!,
            );
          }).toList();
      order.orderItems = orderItems;
      if (isOrderEdit) {
        await mainLocalLog(
          'Order UUid is not null: ${currentCart().orderUuidEdit}',
        );
        final updateRes = await returnOrdersProvider()
            .updateOrder(order: order);
        if (updateRes == 0) {
          await mainLocalLog('Error Updating Order');
          return null;
        }
        await mainLocalLog('Order Updated');
      } else {
        await mainLocalLog('Order Uuid is null');
        await returnOrdersProvider().createOrder(order);
        await mainLocalLog('Order Created');
      }

      await mainLocalLog('Order Checkout Started');

      try {
        // Step 2: Create product sale records

        try {
          //
          //
          //
          //
          try {
            final groupedCartItems =
                <String, List<TempCartItem>>{};
            for (final cartItem
                in salesCartItem.getCartItems()) {
              // Service lines take no stock and write no item
              // history.
              if (cartItem.isServiceLine) continue;
              final key =
                  (cartItem.item.uuid != null &&
                          cartItem.item.uuid!.isNotEmpty)
                      ? cartItem.item.uuid!
                      : 'name_${cartItem.item.name}';
              groupedCartItems
                  .putIfAbsent(key, () => [])
                  .add(cartItem);
            }

            for (final lines in groupedCartItems.values) {
              final refCartItem = lines.first;
              final totalDisplayQuantity = lines
                  .fold<double>(
                    0.0,
                    (sum, i) =>
                        sum + i.historyQuantityChange(),
                  );
              final totalStockQuantity = lines.fold<double>(
                0.0,
                (sum, i) => sum + i.getStockQuantity(),
              );
              final totalWastage = lines.fold<double>(
                0.0,
                (sum, i) => sum + i.wastageInSaleUnit(),
              );

              TempProductClass? mainItem;
              var products = returnData().productListMain
                  .where(
                    (item) =>
                        item.uuid == refCartItem.item.uuid,
                  );
              if (products.isNotEmpty) {
                mainItem = products.first.copyWith();
              } else {
                mainItem = refCartItem.item.copyWith();
              }
              final primaryUnit =
                  refCartItem.getPrimaryUnit();
              final primaryQtyEquiv = primaryUnit
                  .getQuantityEquivDivided(
                    index: 1,
                    newQuantity: totalStockQuantity,
                    product: mainItem,
                  );
              final historyUnitName = formatHistoryUnit(
                selectedUnit:
                    refCartItem.getSelectedUnit().name,
                primaryUnit: primaryUnit.name,
                primaryQuantity: primaryQtyEquiv,
              );
              final primUnitName =
                  primaryUnit.name == 'Others'
                      ? 'Unit(s)'
                      : primaryUnit.name;
              final wastageText =
                  totalWastage > 1e-9
                      ? ' (including ${formatDimension(totalWastage)} $primUnitName wastage)'
                      : '';
              ItemHistory itemHistory = ItemHistory(
                event: ItemHistoryEventClass.sold,
                isManaged: refCartItem.item.isManaged,
                source: ItemHistoryEventClass.productSource,
                destination:
                    ItemHistoryEventClass.orderDestination,
                unit: historyUnitName,
                primaryUnit: primaryUnit.name,
                desc:
                    isOrderEdit
                        ? '${formatDimension(totalDisplayQuantity)} "$historyUnitName"$wastageText of This Item was Ordered for (Order Updated), but Not Deducted. Order Id: #${returnOnlyDigits(order.uuid ?? '')}'
                        : '${formatDimension(totalDisplayQuantity)} "$historyUnitName"$wastageText of This Item was Ordered for, but Not Deducted. Order Id: #${returnOnlyDigits(order.uuid ?? '')}',
                shopId: shopId,
                isIncreased: false,
                title:
                    isOrderEdit
                        ? 'Order Updated'
                        : 'Order Created',
                quantityChange: 0,
                newValue: formatLargeNumberDouble(
                  primaryUnit.getQuantityEquivDivided(
                    index: 1,
                    newQuantity:
                        (mainItem.getActualQuantity() ?? 0),
                    product: mainItem,
                  ),
                ),
                oldValue: formatLargeNumberDouble(
                  primaryUnit.getQuantityEquivDivided(
                    index: 1,
                    product: mainItem,
                    newQuantity:
                        (mainItem.getActualQuantity() ?? 0),
                  ),
                ),
              );
              itemHistory.itemName = mainItem.name;
              itemHistory.itemUuid = mainItem.uuid;
              await returnItemHistoryProvider()
                  .createItemHistory(itemHistory);
            }

            try {
              // Step 4: Create new product for items with addToStock == true
              for (final record in orderItems) {
                if (record.serviceUuid == null &&
                    record.addToStock == true &&
                    returnData()
                        .productList()
                        .where(
                          (pro) =>
                              pro.name ==
                              record.productName,
                        )
                        .isEmpty) {
                  final double costPrice =
                      (record.costPrice == null ||
                              record.costPrice == 0)
                          ? 0
                          : record.costPrice!;

                  final double sellingPrice =
                      (record.originalCost ?? 0);

                  final double wholeSalePrice =
                      record.revenue;

                  var productUuid = record.productUuid;

                  TempProductClass
                  product = TempProductClass(
                    manageSalesWastage:
                        record.manageSalesWastage,
                    heightDimension: record.heightDimension,
                    quantityType: record.quantityType,
                    widthDimension: record.widthDimension,
                    pricesList: [
                      ProductPricesClass(
                        uuid: uuidGen(),
                        staffUuid: currentUser().userId,
                        createdAt: createdAt,
                        staffName: currentUser().name,
                        priceValue: 0,
                        name: 'Price',
                        isPrimary: true,
                        itemUuid: productUuid,
                        priceType: 1,
                      ),
                    ],
                    unitsList: [
                      ProductUnitsClass(
                        uuid: uuidGen(),
                        staffUuid: currentUser().userId,
                        createdAt: createdAt,
                        staffName: currentUser().name,
                        conversion: 1,
                        name: 'Unit(s)',
                        isPrimary: true,
                        productUuid: productUuid,
                      ),
                    ],
                    useGroupUnit: false,
                    categories: [],
                    storageUuid: null,
                    groupUnit: 'Group(s)',
                    qttyPerGroup: null,
                    name: record.productName,
                    unit: 'Unit(s)',
                    isRefundable: false,
                    costPrice: costPrice,
                    shopId: shopId,
                    setCustomPrice: true,
                    isManaged: false,
                    barcode: null,
                    brand: null,
                    // categoryUuid: null,
                    color: null,
                    createdAt: DateTime.now(),
                    departmentUuid: record.departmentUuid,
                    departmentName: record.departmentName,
                    discount: null,
                    endDate: null,
                    expiryDate: null,
                    lowQtty: 10,
                    quantity: null,
                    sellingPrice: sellingPrice,
                    wholeSalePrice: wholeSalePrice,
                    size: null,
                    sizeType: null,
                    startDate: null,
                    updatedAt: DateTime.now(),
                    uuid: productUuid,
                  );
                  if (context.mounted) {
                    ItemHistory itemHistory = ItemHistory(
                      event:
                          ItemHistoryEventClass.itemCreated,
                      isManaged: false,
                      source:
                          ItemHistoryEventClass.orderSource,
                      destination:
                          ItemHistoryEventClass
                              .productDestination,
                      shopId: shopId,
                      title: 'Item Created',
                      quantityChange: 0,
                      newValue: '0',
                      desc: 'Item Created Now',
                      isIncreased: true,
                      oldValue: '0',
                    );
                    await returnData().createProduct(
                      isMultiple: true,
                      itemHistory: itemHistory,
                      product: product,
                    );
                  } else {
                    await mainLocalLog(
                      'Context Not Mounted to Created New Product',
                    );
                  }
                }
              }
              // Step 5: Reset state
              // resetPaymentMethod();
              await endCheckoutCart(
                // ignore: use_build_context_synchronously
                context: context,
                reload:
                    () => returnOrdersProvider().loadOrdersOffline(
                      shopId,
                    ),
              );
              returnData().syncData();
              notifyListeners();
              return CheckoutResponse(order: order);
            } catch (e) {
              await mainLocalLog(
                'Error Step 4: ${e.toString()}',
              );
              if (!isOrderEdit) {
                await returnOrdersProvider().deleteOrder(
                  order,
                  [],
                );
              }
              return null;
            }
          } catch (e) {
            await mainLocalLog(
              'Error Step 3: ${e.toString()}',
            );
            if (!isOrderEdit) {
              await returnOrdersProvider().deleteOrder(
                order,
                [],
              );
            }
            return null;
          }
        } catch (e) {
          await mainLocalLog(
            'Error Step 2: ${e.toString()}',
          );
          if (!isOrderEdit) {
            await returnOrdersProvider().deleteOrder(
              order,
              [],
            );
          }
          return null;
        }
      } catch (e) {
        await mainLocalLog('Error Step 1: ${e.toString()}');
        return null;
      }
    }
  }

  // Future<void> deleteCart

  // Saves the current Draft cart (new or continued). If other carts are open,
  // closes this draft cart and switches to the previous cart in line; otherwise
  // resets the last available cart to a fresh empty Real Sale cart.
  Future<bool> saveDraft({BuildContext? context}) async {
    if (currentCart().cartItemTypeIndex != 4 ||
        !currentCart().canUseDraft() ||
        currentCart().getCartItemsAll().isEmpty) {
      return false;
    }

    if (currentCart().draftUuid == null &&
        context != null &&
        context.mounted) {
      final isOpen = await ensureBusinessOpenForRecord(
        context,
        recordType: BusinessSessionRecordTypes.drafts,
        departmentUuid: departmentUuid(),
        departmentName: departmentName(),
      );
      if (!isOpen) return false;
    }

    final savedCartId = currentCart().id;

    final uuid = currentCart().draftUuid ?? uuidGen();
    final existing =
        returnDraftsProvider().drafts
            .where((draft) => draft.uuid == uuid)
            .firstOrNull;

    Drafts draft = Drafts(
      uuid: uuid,
      createdAt: existing?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
      shopId: shopId(),
      staffId: existing?.staffId ?? staffUuid(),
      staffName: existing?.staffName ?? staffName(),
      subStaffUuid:
          currentMainCart().subStaff?.uuid ??
          currentCart().subStaffUuid,
      subStaffName:
          currentCart().subStaffName ??
          currentMainCart().subStaff?.staffName,
      customerUuid: customerUuid(),
      customerName: customerName(),
      departmentUuid:
          existing != null
              ? existing.departmentUuid
              : departmentUuid(),
      departmentName:
          existing != null
              ? existing.departmentName
              : departmentName(),
      sessionUuid: existing?.sessionUuid,
      cartName:
          currentCart().cartName ??
          existing?.cartName ??
          'Draft',
      comment: currentCart().comment,
      generalDiscount: currentCart().discount,
      fixedDiscount: currentCart().fixedDiscount,
      total: calcFinalTotal(),
      payments:
          currentCart().draftPayments
              ?.map(
                (p) => PaymentEntry(
                  method: p.method,
                  amount: p.amount,
                  createdAt: p.createdAt,
                ),
              )
              .toList(),
      draftItems: returnDraftsProvider()
          .cartItemsToDraftItems(
            cartItems: currentCart().getCartItemsAll(),
            draftId: uuid,
          ),
    );

    if (existing != null) {
      final res = await returnDraftsProvider().updateDraft(
        draft: draft,
      );
      if (res == 0) {
        return false;
      }
    } else {
      final res = await returnDraftsProvider().createDraft(
        draft,
      );
      if (res == null) {
        return false;
      }
    }

    await mainLocalLog('Draft Saved: $uuid');
    if (currentMainCart().cartQueue.length > 1 && savedCartId != null) {
      if (context != null && context.mounted) {
        await deleteCart(cartId: savedCartId, context: context);
      } else {
        final idx = getIndexOfCartItem(savedCartId);
        final nextIdx = idx == 0 ? 1 : idx - 1;
        final nextCartId = getTempCartByIndex(nextIdx).id;
        if (nextCartId != null) {
          await selectCart(nextCartId);
        }
        currentMainCart().cartQueue.removeWhere(
          (cart) => cart.id == savedCartId,
        );
        await CartFunc().updateMainCart(currentMainCart());
        await returnMultiDisplayProvider().closeWindow(cartId: savedCartId);
        notifyListeners();
      }
    } else {
      await clearCart(cartItemTypeIndex: 4);
    }
    return true;
  }

  // [keepCustomer]: a booking's New Order keeps the booking's customer.
  Future<void> clearCart({
    bool keepCustomer = false,
    int cartItemTypeIndex = 1,
  }) async {
    final clearedId = currentCart().id;
    currentCart().cartItems.clear();
    currentCart().cartItemTypeIndex = cartItemTypeIndex;
    currentCart().draftUuid = null;
    currentCart().draftPayments = null;
    if (!keepCustomer) {
      currentCart().selectedCustomer = null;
      currentCart().selectedCustomerName = null;
    }
    currentCart().paymentMethod = 0;
    currentCart().splitPayments = null;
    currentCart().discount = null;
    currentCart().fixedDiscount = null;
    currentCart().customDate = null;
    currentCart().timeOfDay = null;
    currentCart().comment = null;
    currentCart().cartName = null;
    currentCart().subStaffUuid = null;
    currentCart().subStaffName = null;
    currentCart().selectedBank = null;
    currentCart().selectedBankName = null;
    currentCart().isSettingDiscountOpen = false;
    currentCart().setCustomPrice = false;
    currentCart().isReceiptEdit = false;
    currentCart().receiptUuidEdit = null;
    currentCart().invoiceUuidEdit = null;
    currentCart().orderUuidEdit = null;
    await returnMultiDisplayProvider().updateWindow(
      cartClass: AltCartClass(
        manageCustomerReward:
            returnShopProvider()
                .userShop()!
                .manageCustomerReward ??
            false,
        cashBack:
            returnShopProvider()
                .userShop()!
                .customerPercentageReward,
        cartId: currentCart().id!,
        currency: returnShopProvider().userShop()!.currency,
        cartItems: [],
        fixedDiscount: currentCart().fixedDiscount,
        percentDiscount: currentCart().discount,
        vat:
            returnShopProvider().userShop()?.applyVAT == true
                ? vat
                : 0,
      ),
    );
    await CartFunc().updateMainCart(currentMainCart());
    if (clearedId != null && clearedId.isNotEmpty) {
      await OnlineCartsProvider().enqueueDeleteCart(clearedId);
    }
    await mainLocalLog('Cart Cleared');

    notifyListeners();
  }

  /// Opens a fetched [OnlineCart] into the current main cart queue so a
  /// manager or staff member can review, edit, or check it out.
  Future<void> openOnlineCart(OnlineCart onlineCart) async {
    final restored = onlineCart.toTempCart();
    if (restored.id == null || restored.id!.isEmpty) return;

    OnlineCartsProvider.suppressSync = true;
    try {
      final queue = currentMainCart().cartQueue;
      final existingIdx = queue.indexWhere((c) => c.id == restored.id);
      if (existingIdx != -1) {
        queue[existingIdx] = restored;
      } else {
        queue.add(restored);
      }
      cartIdCache = restored.id!;
      await CartFunc().updateMainCart(currentMainCart());
      notifyListeners();
    } finally {
      OnlineCartsProvider.suppressSync = false;
    }
  }

  /// Removes any locally held carts whose UUIDs are in [removedIds] because
  /// they were already checked out on another device.
  Future<void> removeCheckedOutOnlineCarts(Set<String> removedIds) async {
    if (removedIds.isEmpty) return;
    OnlineCartsProvider.suppressSync = true;
    try {
      bool changed = false;
      for (final mainCart in mainCartQueue) {
        final before = mainCart.cartQueue.length;
        mainCart.cartQueue.removeWhere(
          (c) => c.id != null && removedIds.contains(c.id),
        );
        if (mainCart.cartQueue.length != before) {
          changed = true;
          if (mainCart.cartQueue.isEmpty) {
            final replacement = TempCart(
              tempCartItems: null,
              comment: null,
              timeOfDay: null,
              hasPrintedDocket: false,
              subStaffName: null,
              customDate: null,
              departmentName: null,
              departmentUuid: null,
              staffId: currentUser().userId,
              staffName: serviceStaffFullName(
                currentUser().name,
                currentUser().lastName,
              ),
              cartItems: [],
              cartItemTypeIndex: 1,
              id: uuidGen(),
              orderUuidEdit: null,
            );
            mainCart.cartQueue.add(replacement);
          }
          if (mainCart.mainCartId == mainCartIdCache &&
              !mainCart.cartQueue.any((c) => c.id == cartIdCache)) {
            cartIdCache = mainCart.cartQueue.first.id ?? '';
          }
          await CartFunc().updateMainCart(mainCart);
        }
      }
      if (changed) {
        notifyListeners();
      }
    } finally {
      OnlineCartsProvider.suppressSync = false;
    }
  }

  double discountCheck(TempProductClass product) {
    double tempValue = 0;
    if (product.discount == null || product.discount == 0) {
      tempValue = product.getPrimaryPrice().priceValue;
    } else {
      tempValue =
          product.getPrimaryPrice().priceValue -
          (product.getPrimaryPrice().priceValue *
              (product.discount! / 100));
    }
    return tempValue;
  }

  double calcDiscountMain() {
    final sub = calcSubTotal();
    if (sub <= 0) return 0;
    double raw;
    if (currentCart().fixedDiscount != null) {
      raw = chargedFixedDiscount(currentCart()) ?? 0;
    } else if (currentCart().discount != null) {
      final pct = (currentCart().discount ?? 0).clamp(0.0, 100.0);
      raw = sub * (pct / 100);
    } else {
      raw = 0;
      for (var item in currentCart().getCartItems()) {
        raw +=
            item.discountCost() *
            chargedShareOf(currentCart(), item);
      }
    }
    return raw.clamp(0.0, sub);
  }

  double calcCashBackReward() {
    if (currentCart().cartItemTypeIndex == 2 ||
        currentCart().invoiceUuidEdit != null) {
      return 0.0;
    }
    return calcFinalTotal() *
        ((returnShopProvider()
                    .userShop()
                    ?.customerPercentageReward ??
                0) /
            100);
  }

  // Null when no customer is selected. When editing a receipt for the same
  // customer, its old account debit is added back because saving the edit
  // reverses that debit first.
  double? availableAccountBalance() {
    List<TempCustomersClass> customers =
        returnCustomersSingle().customers
            .where(
              (item) =>
                  item.uuid ==
                  currentCart().selectedCustomer,
            )
            .toList();
    if (customers.isEmpty) {
      return null;
    }
    double balance = customers.first.getBalance();
    if (currentCart().isReceiptEdit &&
        currentCart().receiptUuidEdit != null) {
      var editedReceipts =
          returnReceiptProviderSingle().receipts
              .where(
                (rec) =>
                    rec.uuid ==
                        currentCart().receiptUuidEdit &&
                    rec.customerUuid ==
                        currentCart().selectedCustomer,
              )
              .toList();
      if (editedReceipts.isNotEmpty) {
        balance +=
            editedReceipts.first.customerAccount ?? 0;
      } else {
        var r = MainReceiptFunc().getSingleReceipt(
          uuid: currentCart().receiptUuidEdit!,
        );
        if (r != null &&
            r.customerUuid ==
                currentCart().selectedCustomer) {
          balance += r.customerAccount ?? 0;
        }
      }
    }
    return balance;
  }

  bool isBalanceSufficient() {
    var balance = availableAccountBalance();
    if (balance != null) {
      return balance >= calcFinalTotal();
    } else {
      return false;
    }
  }

  // Customer account payments are restricted to Real Sales (and Draft
  // installment payments when [allowDraft] is true).
  bool canUseAccount({bool allowDraft = false}) {
    final typeIdx = currentCart().cartItemTypeIndex;
    return (typeIdx == 1 || (allowDraft && typeIdx == 4)) &&
        GeneralSettingsAuthAction()
                .manageCustomersAccountAndPoints(
                  context: null,
                ) ==
            true &&
        returnShopProvider()
                .userShop()
                ?.manageCustomerAccount ==
            true &&
        currentCart().selectedCustomer != null &&
        authorization(
          authorized:
              Authorizations()
                  .makeSalesFromCustomersAccount,
        );
  }

  // Builds the payment entries for checkout from the selected option.
  // The split amounts are only read when Split is selected.
  List<PaymentEntry> resolvePayments({
    required double cash,
    required double bank,
    required double account,
    List<PaymentEntry>? splitPayments,
    String? selectedBankMethod,
  }) {
    double total = calcFinalTotal();
    switch (currentCart().paymentMethod) {
      case 1:
        return [
          PaymentEntry(
            method:
                selectedBankMethod ??
                currentCart().selectedBankName ??
                PaymentMethods.bank,
            amount: total,
          ),
        ];
      case 2:
        if (splitPayments != null &&
            splitPayments.isNotEmpty) {
          return PaymentBreakdown(splitPayments).compact;
        }
        if (currentCart().splitPayments != null &&
            currentCart().splitPayments!.isNotEmpty) {
          return PaymentBreakdown(
            currentCart().splitPayments!,
          ).compact;
        }
        return const [];
      case 3:
        return [
          PaymentEntry(
            method: PaymentMethods.account,
            amount: total,
          ),
        ];
      default:
        return [
          PaymentEntry(
            method: PaymentMethods.cash,
            amount: total,
          ),
        ];
    }
  }

  Future<void> addDraftPayment(PaymentEntry entry) async {
    final list = List<PaymentEntry>.from(
      currentCart().draftPayments ?? const [],
    );
    list.add(entry);
    currentCart().draftPayments = list;
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  Future<void> removeDraftPayment(int index) async {
    final list = List<PaymentEntry>.from(
      currentCart().draftPayments ?? const [],
    );
    if (index >= 0 && index < list.length) {
      list.removeAt(index);
      currentCart().draftPayments = list.isEmpty ? null : list;
      await CartFunc().updateMainCart(currentMainCart());
      notifyListeners();
    }
  }

  // Null when valid, otherwise a user-facing message.
  String? validatePayments(
    List<PaymentEntry> payments, {
    bool allowOverpayment = false,
  }) {
    if (currentCart().paymentMethod == 2 && payments.isEmpty) {
      return 'Please select at least one payment method for Split Payment.';
    }
    var breakdown = PaymentBreakdown(payments);
    if (breakdown.account > 0 && !canUseAccount()) {
      return 'Customer Account payments are only available for Real Sales with a selected customer.';
    }
    if (currentCart().paymentMethod == 3 &&
        !isBalanceSufficient()) {
      return 'This Customers Balance is not enough to make this Purchase. Top up the balance, or pay the remainder with Cash or Bank.';
    }
    return breakdown.validate(
      total: calcFinalTotal(),
      accountBalance: availableAccountBalance(),
      allowOverpayment: allowOverpayment,
    );
  }

  Future<void> setSplitPayments(
    List<PaymentEntry>? payments,
  ) async {
    currentCart().splitPayments = payments;
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  // Insufficient balance shortcut: use the whole available balance and pay
  // the rest with [method] (cash or bank) as a split payment.
  Future<List<PaymentEntry>> splitRemainderWith(
    String method,
  ) async {
    double total = calcFinalTotal();
    double balance = availableAccountBalance() ?? 0;
    double accountPart = balance < 0 ? 0 : balance;
    if (accountPart > total) {
      accountPart = total;
    }
    var payments = [
      PaymentEntry(
        method: PaymentMethods.account,
        amount: accountPart,
      ),
      PaymentEntry(
        method: method,
        amount: total - accountPart,
      ),
    ];
    currentCart().paymentMethod = 2;
    await setSplitPayments(payments);
    return payments;
  }

  double calcVatAmount() {
    final vatRate = returnShopProvider().getVat();
    if (vatRate <= 0) return 0.0;
    final taxableBase = (calcSubTotal() - calcDiscountMain()).clamp(
      0.0,
      double.infinity,
    );
    return taxableBase * (vatRate / 100.0);
  }

  double calcServiceChargeAmount() {
    final rate = returnShopProvider().getServiceChargePercent();
    if (rate <= 0) return 0.0;
    final taxableBase = (calcSubTotal() - calcDiscountMain()).clamp(
      0.0,
      double.infinity,
    );
    return taxableBase * (rate / 100.0);
  }

  double calcSubTotal() {
    double tempTotal = 0;
    for (var item in currentCart().getCartItems()) {
      tempTotal +=
          item.totalCost() * chargedShareOf(currentCart(), item);
    }
    return tempTotal;
  }

  // -------------------------------------------------------------
  // LINES CALLED OFF (an order or invoice being edited)
  //
  // A service that was cancelled, or whose customer didn't show up,
  // stays in the cart but isn't charged, as on the saved order. On an
  // invoice that is so once its money was settled; the line is then
  // locked, and charges what the shop kept.

  // What a settled invoice line comes to in full in this cart: its
  // price less its discount, with VAT and service charge.
  double settledLineFull(TempCartItem line) =>
      line.revenue() *
      (1 +
          returnShopProvider().getVat() / 100 +
          returnShopProvider().getServiceChargePercent() / 100);

  // Why [line] can't be changed or removed in the cart, or null.
  String? lockedLineError(TempCartItem line) =>
      line.isSettled
          ? 'This service was cancelled and its money settled, so it can\'t '
              'be changed here. To change it, undo the settlement first.'
          : null;

  Orders? _savedOrder(String uuid) =>
      returnOrdersProvider().orders
          .where((order) => order.uuid == uuid)
          .firstOrNull ??
      OrdersFunc()
          .getOrders()
          .where((order) => order.uuid == uuid)
          .firstOrNull;

  // The saved line a service [line] edits, when [cart] edits an order.
  OrderItems? savedOrderLineOf(TempCart cart, TempCartItem line) {
    if (cart.cartItemTypeIndex != 3 ||
        cart.orderUuidEdit == null ||
        !line.isServiceLine) {
      return null;
    }
    return _savedOrder(cart.orderUuidEdit!)?.orderItems
        .where((saved) => saved.uuid == line.uuid)
        .firstOrNull;
  }

  // Whether saving [cart] leaves [line] called off. A new time in the
  // cart books it again.
  bool isCalledOffLine(TempCart cart, TempCartItem line) {
    if (line.settlement?.onInvoice == true) return true;
    final saved = savedOrderLineOf(cart, line);
    return saved != null &&
        calledOffStatuses.contains(
          orderLineServiceStatus(line: line, previous: saved),
        );
  }

  // The part of [line] that [cart] charges for: all of it, or only
  // what was delivered before it was called off (what the shop kept, on
  // an invoice).
  double chargedShareOf(TempCart cart, TempCartItem line) {
    final settlement = line.settlement;
    if (settlement?.onInvoice == true) {
      return settlement!.withFull(settledLineFull(line)).chargedShare;
    }
    if (!isCalledOffLine(cart, line)) return 1;
    if (line.quantity <= 0) return 0;
    final saved = savedOrderLineOf(cart, line)!;
    final delivered =
        saved.quantity - (saved.remainingQuantity ?? saved.quantity);
    return (delivered / line.quantity).clamp(0.0, 1.0);
  }

  // [cart]'s fixed discount. A line's part of it leaves with the line.
  double? chargedFixedDiscount(TempCart cart) {
    final lines = cart.getCartItems();
    if (cart.fixedDiscount == null ||
        !lines.any((line) => isCalledOffLine(cart, line))) {
      return cart.fixedDiscount;
    }
    return lines.fold<double>(
      0,
      (total, line) =>
          total + line.discountCost() * chargedShareOf(cart, line),
    );
  }

  // [lines] of [cart] as they are charged, for the customer display
  // and the printed bill.
  List<TempCartItem> chargedLines(
    TempCart cart,
    List<TempCartItem> lines,
  ) => [
    for (final line in lines)
      if (!isCalledOffLine(cart, line))
        line
      else if (chargedShareOf(cart, line) > 0)
        line.copyWith(
          quantity: line.quantity * chargedShareOf(cart, line),
          customPrice:
              line.setTotalPrice && line.customPrice != null
                  ? line.customPrice! * chargedShareOf(cart, line)
                  : null,
          fixedDiscount:
              line.fixedDiscount == null
                  ? null
                  : line.fixedDiscount! * chargedShareOf(cart, line),
        ),
  ];

  // Called when a line of the order [orderUuid] is saved outside its
  // cart: an open cart that edits the order shows the new total.
  Future<void> refreshOrderCart(String orderUuid) async {
    final cart =
        mainCartQueue
            .expand((mainCart) => mainCart.cartQueue)
            .where((cart) => cart.orderUuidEdit == orderUuid)
            .firstOrNull;
    if (cart == null) return;
    notifyListeners();
    final shop = returnShopProvider().userShop();
    if (shop == null || cart.id == null || cart.id != cartIdCache) return;
    await returnMultiDisplayProvider().updateWindow(
      cartClass: AltCartClass(
        manageCustomerReward: shop.manageCustomerReward ?? false,
        cashBack: shop.customerPercentageReward,
        cartId: cart.id!,
        currency: shop.currency,
        cartItems: cart.getCartItemsAll().reversed.toList(),
        fixedDiscount: cart.fixedDiscount,
        percentDiscount: cart.discount,
        vat: shop.applyVAT == true ? vat : 0,
      ),
    );
  }

  double calcFinalTotal() {
    double total =
        ((calcSubTotal() - calcDiscountMain()) +
            calcVatAmount() +
            calcServiceChargeAmount());
    return total < 0 ? 0.0 : total;
  }

  bool isSetCustomPrice() {
    return currentCart().setCustomPrice;
  }

  void toggleSetCustomPrice() {
    currentCart().setCustomPrice =
        !currentCart().setCustomPrice;
    CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  void setComment({required String? comment}) {
    if (comment == null) {
      currentCart().comment = comment;
    } else {
      if (comment.isEmpty) {
        currentCart().comment = null;
      } else {
        currentCart().comment = comment;
      }
    }
    CartFunc().updateMainCart(currentMainCart());
    mainLocalLog('Comment Updated: $comment');
    notifyListeners();
  }

  void closeCustomPrice() {
    currentCart().setCustomPrice = false;
    CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  // void notifyListenersLocal() {
  //   notifyListeners();
  // }

  // bool useWholeSalePriceTempEdit = false;

  // bool isSetWholeSalePrice(TempCartItem cartItem) {
  //   return cartItem.useWholeSalePrice;
  // }

  // void toggleSetWholeSalePrice(TempCartItem cartItem) {
  //   currentCart().cartItems.firstWhere((cart) => cart.item)
  //   notifyListeners();
  // }

  // void closeWholeSalePrice() {
  //   currentCart().setWholeSalePrice = false;
  //   notifyListeners();
  // }

  //
  //
  //
  //

  // double totalInAllCarts({
  //   required TempCartItem newCartItem,
  // }) {
  //   double totalInAllCarts = 0;
  //   for (var mainCart in mainCartQueue) {
  //     for (final cart in mainCart.cartQueue.where(
  //       (item) => item.cartItemTypeIndex != 3,
  //     )) {
  //       for (final cartItem in cart.getCartItems().where(
  //         (item) => item != newCartItem,
  //       )) {
  //         if ((cartItem.itemUuid ?? cartItem.item.uuid) ==
  //             (newCartItem.itemUuid ??
  //                 newCartItem.item.uuid)) {
  //           if (newCartItem.useGroupQuantity == true) {
  //             totalInAllCarts += cartItem.getRealQuantity();
  //           } else {
  //             totalInAllCarts += cartItem.quantity;
  //           }
  //         }
  //       }
  //     }
  //   }
  //   return totalInAllCarts;
  // }

  double totalInAllCarts({
    required TempCartItem newCartItem,
    required bool isEdit,
  }) {
    double totalInAllCarts = 0;

    final itemUuid =
        newCartItem.itemUuid ?? newCartItem.item.uuid;

    for (var mainCart in _allMainCarts) {
      for (final cart in mainCart.cartQueue.where(
        (item) =>
            !isStockFreeCartType(item.cartItemTypeIndex),
      )) {
        for (final cartItem in cart.getCartItems()) {
          final cartItemUuid =
              cartItem.itemUuid ?? cartItem.item.uuid;

          // During edit, ignore only the line being edited, so
          // other lines of the same item (e.g. other 2D sizes)
          // still count. Lines without a uuid fall back to
          // skipping by item.
          if (isEdit &&
              (newCartItem.uuid != null
                  ? cartItem.uuid == newCartItem.uuid
                  : cartItemUuid == itemUuid)) {
            continue;
          }

          // During normal adding, don't count the exact object
          // being added if it already exists somewhere.
          if (!isEdit && cartItem == newCartItem) {
            continue;
          }

          if (cartItemUuid == itemUuid) {
            // if (newCartItem.useGroupQuantity == true) {
            totalInAllCarts += cartItem.getStockQuantity();
            // } else {
            //   totalInAllCarts += cartItem.quantity;
            // }
          }
        }
      }
    }

    return totalInAllCarts;
  }

  double remainingQttyInAllCarts({
    required TempCartItem newCartItem,
    required bool isEdit,
  }) {
    var tempList = returnData().productListMain.where(
      (item) =>
          item.uuid ==
          (newCartItem.itemUuid ?? newCartItem.item.uuid),
    );
    if (tempList.isNotEmpty) {
      return (tempList.first.getActualQuantity() ?? 0) -
          totalInAllCarts(
            newCartItem: newCartItem,
            isEdit: isEdit,
          );
    } else {
      return (newCartItem.getItem()?.getActualQuantity() ??
              0) -
          totalInAllCarts(
            newCartItem: newCartItem,
            isEdit: isEdit,
          );
    }
  }

  double totalItemQuantityInAllCarts({
    required TempProductClass product,
  }) {
    double totalInAllCarts = 0;
    for (var mainCart in _allMainCarts) {
      for (final cart in mainCart.cartQueue.where(
        (item) =>
            !isStockFreeCartType(item.cartItemTypeIndex),
      )) {
        for (final cartItem in cart.getCartItems().where(
          (item) => item.getItem()?.uuid == product.uuid,
        )) {
          totalInAllCarts += cartItem.getStockQuantity();
        }
      }
    }
    return totalInAllCarts;
  }

  double remainingItemQttyInAllCarts({
    required TempProductClass product,
  }) {
    var tempList = returnData().productListMain.where(
      (item) => item.uuid == (product.uuid ?? item.uuid),
    );
    if (tempList.isNotEmpty) {
      return (tempList.first.getActualQuantity() ?? 0) -
          totalItemQuantityInAllCarts(product: product);
    } else {
      return (product.getActualQuantity() ?? 0) -
          totalItemQuantityInAllCarts(product: product);
    }
  }

  // bool canAddProductToCart({
  //   required TempCartItem newCartItem,
  //   required double quantityToAdd,
  //   required bool? useGroupUnit,
  //   // required bool isEdit,
  // }) {
  //   if (currentCart().cartItemTypeIndex == 3) {
  //     return true;
  //   } else {
  //     double quantityToAddCalc() {
  //       if (useGroupUnit ??
  //           newCartItem.useGroupQuantity == true) {
  //         return (quantityToAdd *
  //             (newCartItem.getQttyPerGroup()));
  //       } else {
  //         return quantityToAdd;
  //       }
  //     }

  //     double newTotal =
  //         totalInAllCarts(newCartItem: newCartItem) +
  //         quantityToAddCalc();

  //     double availableQty() {
  //       var tempProducts = returnData().productListMain
  //           .where(
  //             (item) =>
  //                 item.uuid ==
  //                 (newCartItem.itemUuid ??
  //                     newCartItem.item.uuid),
  //           );
  //       if (tempProducts.isNotEmpty) {
  //         var product = tempProducts.first;
  //         return product.quantity ?? 0;
  //       } else {
  //         return newCartItem.getItem()?.quantity ?? 0;
  //       }
  //     }

  //     double remainingQtty =
  //         availableQty() -
  //         totalInAllCarts(newCartItem: newCartItem);
  //     if (newTotal > availableQty() &&
  //         returnData().productList().contains(
  //           newCartItem.getItem(),
  //         ) &&
  //         (newCartItem.getItem()?.isManaged ?? false)) {
  //       mainLocalLog(
  //         'Cannot add — total ($newTotal) exceeds available stock ($remainingQtty) : Avaliable Quantity: ${availableQty()}',
  //       );
  //       return false;
  //     }
  //     return true;
  //   }
  // }

  // Checked right before checkout: stock can change after lines
  // were added (sync, manual edits). Returns a message naming the
  // first managed item whose lines (with wastage) need more than
  // is in stock, or null when the cart can be checked out.
  String? checkoutStockConflict() {
    final cart = currentCart();
    if (isStockFreeCartType(cart.cartItemTypeIndex)) {
      return null;
    }

    // Stock each managed item needs, in base units (area for 2D).
    double quantityByItem(
      Iterable<TempCartItem> lines,
      String itemUuid,
    ) {
      double total = 0;
      for (final line in lines) {
        if (line.isVoid == true) continue;
        if ((line.itemUuid ?? line.item.uuid) != itemUuid)
          continue;
        total += line.getStockQuantity();
      }
      return total;
    }

    final isEdit =
        cart.receiptUuidEdit != null ||
        cart.invoiceUuidEdit != null;
    final checked = <String>{};

    for (final line in cart.getCartItems()) {
      // Service lines hold no stock.
      if (line.isServiceLine) continue;
      final itemUuid = line.itemUuid ?? line.item.uuid;
      if (itemUuid == null || !checked.add(itemUuid))
        continue;

      final product = returnData().productListMain
          .cast<TempProductClass?>()
          .firstWhere(
            (item) => item?.uuid == itemUuid,
            orElse: () => null,
          );
      if (product == null || !product.isManaged) continue;

      final required = quantityByItem(
        cart.getCartItems(),
        itemUuid,
      );
      // Editing restores the old lines before deducting the new.
      final available =
          (product.getActualQuantity() ?? 0) +
          (isEdit
              ? quantityByItem(
                cart.tempCartItems ?? [],
                itemUuid,
              )
              : 0);

      // Tolerance for float noise when summing several lines.
      if (required > available + 1e-9) {
        final unit = product.getPrimaryUnit();
        String inUnit(double quantity) {
          final value = unit.getQuantityEquivDivided(
            index: 1,
            newQuantity: quantity < 0 ? 0 : quantity,
            product: product,
          );
          return '${formatDimension(value)} ${unit.name}';
        }

        return 'Not enough stock for ${product.name}. This sale '
            'needs ${inUnit(required)} but only '
            '${inUnit(available)} is available. Reduce the '
            'quantity or remove the item before checking out.';
      }
    }
    return null;
  }

  // Checkout deducts managed stock items even when their stock is
  // 0. Items not in the stock list (custom items) keep the old
  // rule of deducting only when they carry stock.
  bool shouldDeductStock({
    required bool isManaged,
    required bool inProductList,
    required double stock,
  }) {
    return isManaged && (inProductList || stock > 0);
  }

  bool canAddProductToCart({
    required TempCartItem newCartItem,
    required double quantityToAdd,
    // bool? useGroupUnit,
    required bool isEdit,
  }) {
    // Services have no stock.
    if (newCartItem.isServiceLine) {
      return true;
    }

    // This cart type does not have stock restrictions.
    if (isStockFreeCartType(
      currentCart().cartItemTypeIndex,
    )) {
      return true;
    }

    final itemUuid =
        newCartItem.itemUuid ?? newCartItem.item.uuid;

    // Find the actual product in stock.
    final product = returnData().productListMain
        .cast<TempProductClass?>()
        .firstWhere(
          (item) => item?.uuid == itemUuid,
          orElse: () => null,
        );

    // Item doesn't exist in stock → custom item.
    // Custom items have no quantity restriction.
    if (product == null) {
      return true;
    }

    // Product exists but inventory management is disabled.
    // Therefore, quantity doesn't matter.
    if (!product.isManaged) {
      return true;
    }

    if (product.isExpired()) {
      mainLocalLog('Cannot add Expired Item');
      return false;
    }

    // From this point onward, we KNOW:
    // - It is a real stock product.
    // - It is managed.
    // Therefore stock restrictions apply.

    final availableQuantity =
        product.getActualQuantity() ?? 0;

    final currentQuantity = totalInAllCarts(
      newCartItem: newCartItem,
      isEdit: isEdit,
    );

    final quantityToAddInStock = quantityToAdd;

    final newTotal = currentQuantity + quantityToAddInStock;

    if (newTotal > availableQuantity) {
      mainLocalLog(
        'Cannot add — requested total ($newTotal) exceeds '
        'available stock ($availableQuantity).',
      );

      return false;
    }

    return true;
  }

  /// Returns a non-blocking warning message when adding or editing an item in
  /// a Draft cart (`cartItemTypeIndex == 4`) that is expired, out of stock, or
  /// exceeds available stock. Returns `null` if no warning is needed.
  ({String title, String message})? draftStockOrExpiryWarning({
    required TempCartItem newCartItem,
    required double quantityToAdd,
    required bool isEdit,
  }) {
    if (currentCart().cartItemTypeIndex != 4) {
      return null;
    }

    final itemUuid = newCartItem.itemUuid ?? newCartItem.item.uuid;
    final product = returnData().productListMain
        .cast<TempProductClass?>()
        .firstWhere(
          (item) => item?.uuid == itemUuid,
          orElse: () => null,
        );

    if (product == null || !product.isManaged) {
      return null;
    }

    if (product.isExpiredReal()) {
      return (
        title: 'Item Expired',
        message:
            '${product.name} is already expired. You won\'t be able to sell this item unless you update its expiry date or turn off Is-Managed. Add to draft anyway?',
      );
    }

    final availableQuantity = product.getActualQuantity() ?? 0;
    if (availableQuantity <= 0) {
      return (
        title: 'Item Out of Stock',
        message:
            '${product.name} is out of stock. You won\'t be able to sell this item unless you restock. Add to draft anyway?',
      );
    }

    double inCurrentDraft = 0;
    for (final line in currentCart().getCartItems()) {
      final lineUuid = line.itemUuid ?? line.item.uuid;
      if (isEdit &&
          (newCartItem.uuid != null
              ? line.uuid == newCartItem.uuid
              : lineUuid == itemUuid)) {
        continue;
      }
      if (!isEdit && line == newCartItem) {
        continue;
      }
      if (lineUuid == itemUuid) {
        inCurrentDraft += line.getStockQuantity();
      }
    }

    final newTotal = inCurrentDraft + quantityToAdd;
    if (newTotal > availableQuantity + 1e-9) {
      final unit = product.getPrimaryUnit();
      final availableStr = formatLargeNumberDouble(
        unit.getQuantityEquivDivided(
          index: 1,
          newQuantity: availableQuantity,
          product: product,
        ),
      );
      return (
        title: 'Quantity Exceeds Stock',
        message:
            'Only $availableStr ${unit.name} of ${product.name} available in stock. You won\'t be able to sell this quantity unless you restock. Add to draft anyway?',
      );
    }

    return null;
  }

  /// Shows a non-blocking confirmation dialog for Draft stock/expiry warnings.
  /// Returns `true` if there is no warning or the user chooses to proceed.
  Future<bool> confirmDraftStockOrExpiryWarning(
    BuildContext context, {
    required TempCartItem newCartItem,
    required double quantityToAdd,
    required bool isEdit,
  }) async {
    final warning = draftStockOrExpiryWarning(
      newCartItem: newCartItem,
      quantityToAdd: quantityToAdd,
      isEdit: isEdit,
    );
    if (warning == null || !context.mounted) {
      return true;
    }

    bool proceed = false;
    await showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: returnTheme(context, listen: false),
          title: warning.title,
          message: warning.message,
          action: () {
            proceed = true;
            Navigator.of(dialogContext).pop();
          },
        );
      },
    );
    return proceed;
  }

  bool isAddMultipleItemsToCart = false;
  List<TempCartItem> tempCartItems = [];

  void toggleAddMultipleItemsToCart() {
    isAddMultipleItemsToCart = !isAddMultipleItemsToCart;
    tempCartItems.clear();
    notifyListeners();
  }

  // 2D lines added without dimensions (barcode, quick add)
  // are priced at the item's full width × height.
  void applyDefaultDimensions(TempCartItem cartItem) {
    if (cartItem.item.quantityType == 2 &&
        cartItem.widthDimension == null &&
        cartItem.heightDimension == null) {
      cartItem.widthDimension =
          cartItem.item.widthDimension;
      cartItem.heightDimension =
          cartItem.item.heightDimension;
    }
  }

  // Width/height equal within float noise; both null is equal.
  bool _sameDimension(double? a, double? b) {
    if (a == null || b == null) return a == b;
    return (a - b).abs() < 1e-6;
  }

  // Unit a line is sold in. Lines without a unit use the primary
  // one. Items without stored units get a new default unit (new
  // uuid) on every read, so they have only one unit: ''.
  String _lineUnitKey(TempCartItem line) {
    if (line.item.unitsList?.isNotEmpty != true) return '';
    return line.unitUuid ??
        line.item.unitsList!
            .where((unit) => unit.isPrimary)
            .firstOrNull
            ?.uuid ??
        '';
  }

  // Same item, and for 2D items the same unit, width × height and
  // wastage. Area-unit lines (m²) ignore width × height: their
  // quantity is already area.
  bool isSameCartLine(TempCartItem a, TempCartItem b) {
    final sameProduct =
        (a.itemUuid ?? a.item.uuid) ==
        (b.itemUuid ?? b.item.uuid);
    if (!sameProduct) return false;
    // A service at another time or with another staff member is its
    // own line.
    if ((a.isServiceLine || b.isServiceLine) &&
        !a.hasSameServiceDetails(b)) {
      return false;
    }
    if (b.item.quantityType == 2) {
      if (a.item.quantityType != 2 ||
          _lineUnitKey(a) != _lineUnitKey(b)) {
        return false;
      }
      final unitKey = _lineUnitKey(b);
      final isAreaUnit =
          b.item.unitsList
              ?.where((unit) => unit.uuid == unitKey)
              .firstOrNull
              ?.isAreaUnit ??
          false;
      return (isAreaUnit ||
              (_sameDimension(
                    a.widthDimension,
                    b.widthDimension,
                  ) &&
                  _sameDimension(
                    a.heightDimension,
                    b.heightDimension,
                  ))) &&
          a.wastageAmount == b.wastageAmount &&
          a.wastageUnitUuid == b.wastageUnitUuid &&
          a.isPercentageWastage == b.isPercentageWastage;
    }
    return true;
  }

  // Existing line the sale dialog starts from when adding
  // [product]: the first live line for 1D items (adding replaces
  // it), none for 2D items (each size and unit is its own line,
  // picked in the dialog). Void lines are never reused.
  TempCartItem? existingLineForAdd(
    TempCart cart,
    TempProductClass product,
  ) {
    if (product.quantityType == 2) return null;
    return cart
        .getCartItems()
        .where(
          (item) =>
              (item.itemUuid ?? item.item.uuid) ==
              product.uuid,
        )
        .firstOrNull;
  }

  // Live line an added [line] merges into, or null to add it as
  // a new line.
  TempCartItem? findCartLine(
    TempCart cart,
    TempCartItem line,
  ) {
    return cart
        .getCartItems()
        .where((item) => isSameCartLine(item, line))
        .firstOrNull;
  }

  // Existing void line for this line's item (and size, for 2D).
  TempCartItem? findVoidLine(
    TempCart cart,
    TempCartItem line,
  ) {
    for (final voidLine in cart.getCartItemsVoid()) {
      if (isSameCartLine(voidLine, line)) return voidLine;
    }
    return null;
  }

  void addItemToTempCart({required TempCartItem item}) {
    var newItem = item.copyWith();
    applyDefaultDimensions(newItem);
    var items = tempCartItems.where(
      (cartItem) => isSameCartLine(cartItem, newItem),
    );
    if (items.isNotEmpty) {
      tempCartItems.remove(items.first);
      tempCartItems.add(newItem);
    } else {
      tempCartItems.add(newItem);
    }

    notifyListeners();
  }

  void deleteItemFromTempCart({
    required TempCartItem item,
  }) {
    tempCartItems.remove(item);
    notifyListeners();
  }

  void clearTempCartList() {
    tempCartItems.clear();
    notifyListeners();
  }

  Future<void> addMultipleItemsToCart({
    required BuildContext context,
  }) async {
    for (var newItem in tempCartItems) {
      if (canAddProductToCart(
        newCartItem: newItem,
        quantityToAdd: newItem.getStockQuantity(),
        isEdit: false,
        // isEdit: false,
        // useGroupUnit: newItem.useGroupQuantity ?? false,
      )) {
        final existing = findCartLine(
          currentCart(),
          newItem,
        );

        if (existing != null) {
          final oldUnit = existing.getSelectedUnit();
          final newUnit = newItem.getSelectedUnit();
          final double oldConversion =
              (oldUnit.conversion <= 0)
                  ? 1.0
                  : oldUnit.conversion;
          final double newConversion =
              (newUnit.conversion <= 0)
                  ? 1.0
                  : newUnit.conversion;
          final double addedQuantity =
              (newItem.quantity * newConversion) /
              oldConversion;
          existing.quantity += addedQuantity;
        } else {
          currentCart().cartItems.add(newItem);
        }
        addAnyDiscount();
        await returnMultiDisplayProvider().updateWindow(
          cartClass: AltCartClass(
            manageCustomerReward:
                returnShopProvider()
                    .userShop()!
                    .manageCustomerReward ??
                false,
            cashBack:
                returnShopProvider()
                    .userShop()!
                    .customerPercentageReward,
            cartId: currentCart().id!,
            currency:
                returnShopProvider().userShop()!.currency,
            cartItems:
                currentCart()
                    .getCartItemsAll()
                    .reversed
                    .toList(),
            fixedDiscount: currentCart().fixedDiscount,
            percentDiscount: currentCart().discount,
            vat:
                returnShopProvider().userShop()!.applyVAT!
                    ? vat
                    : 0,
          ),
        );
        await CartFunc().updateMainCart(currentMainCart());

        notifyListeners();
      } else {}
    }
  }

  Future<String> replaceCartItem({
    required TempCartItem existingLine,
    required TempCartItem newItem,
    required bool isCustomEdit,
  }) async {
    final locked = lockedLineError(existingLine);
    if (locked != null) return locked;
    var item = existingLine;
    var voidItem = findVoidLine(currentCart(), newItem);

    final newUnit = newItem.getSelectedUnit();
    final double newConversion =
        (newUnit.conversion <= 0)
            ? 1.0
            : newUnit.conversion;

    if (returnShopProvider().userShop()!.trackCart ==
            true &&
        item.getStockQuantity() >
            newItem.getStockQuantity()) {
      final diffStock =
          item.getStockQuantity() -
          newItem.getStockQuantity();
      final diffInNewUnit =
          (newConversion > 0)
              ? diffStock / newConversion
              : diffStock;
      if (voidItem != null) {
        voidItem.quantity += diffInNewUnit;
      } else {
        var deletedItem = newItem.copyWith(
          quantity: diffInNewUnit,
          isVoid: true,
          uuid: uuidGen(),
        );
        currentCart().cartItems.add(deletedItem);
      }
    }

    if (isCustomEdit) {
      item.item.name = newItem.item.name;
      item.item.sellingPrice = newItem.item.sellingPrice;
      item.item.costPrice = newItem.item.costPrice;
      item.item.setCustomPrice =
          newItem.item.setCustomPrice;
      item.addToStock = newItem.addToStock;
      item.customPrice = newItem.customPrice;
      item.quantity = newItem.quantity;
      item.setCustomPrice = newItem.setCustomPrice;
      item.setTotalPrice = newItem.setTotalPrice;
      item.useWholeSalePrice = newItem.useWholeSalePrice;
      item.useGroupQuantity = newItem.useGroupQuantity;
      item.qttyPerGroup = newItem.qttyPerGroup;
      item.item.unit = newItem.item.unit;
      item.unitUuid = newItem.unitUuid;
      item.priceUuid = newItem.priceUuid;
    } else {
      item.item = newItem.item;
      item.itemUuid = newItem.itemUuid ?? newItem.item.uuid;
      item.serviceUuid = newItem.serviceUuid;
      item.unitUuid = newItem.unitUuid;
      item.priceUuid = newItem.priceUuid;
      item.quantity = newItem.quantity;
      item.addToStock = newItem.addToStock;
      item.customPrice = newItem.customPrice;
      item.discount = newItem.discount;
      item.fixedDiscount = newItem.fixedDiscount;
      item.isVoid = newItem.isVoid;
      item.qttyPerGroup = newItem.qttyPerGroup;
      item.salesRecordId = newItem.salesRecordId;
      item.setCustomPrice = newItem.setCustomPrice;
      item.setTotalPrice = newItem.setTotalPrice;
      item.useWholeSalePrice = newItem.useWholeSalePrice;
      item.useGroupQuantity = newItem.useGroupQuantity;
      item.wastageAmount = newItem.wastageAmount;
      item.wastageUnitUuid = newItem.wastageUnitUuid;
      item.isPercentageWastage =
          newItem.isPercentageWastage;
      item.manageSalesWastage = newItem.manageSalesWastage;
      item.widthDimension = newItem.widthDimension;
      item.heightDimension = newItem.heightDimension;
      item.quantityType = newItem.quantityType;
      item.setServiceDetailsFrom(newItem);
    }

    await returnMultiDisplayProvider().updateWindow(
      cartClass: AltCartClass(
        manageCustomerReward:
            returnShopProvider()
                .userShop()!
                .manageCustomerReward ??
            false,
        cartId: currentCart().id!,
        currency: returnShopProvider().userShop()!.currency,
        cartItems:
            currentCart()
                .getCartItemsAll()
                .reversed
                .toList(),
        cashBack:
            returnShopProvider()
                .userShop()!
                .customerPercentageReward,
        fixedDiscount: currentCart().fixedDiscount,
        percentDiscount: currentCart().discount,
        vat:
            returnShopProvider().userShop()?.applyVAT == true
                ? vat
                : 0,
      ),
    );
    addAnyDiscount();
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
    return 'Item Replaced Successfully';
  }

  Future<String> addToCartItemQuantity({
    required TempCartItem existingLine,
    required double addedQuantityInOldUnit,
  }) async {
    existingLine.quantity += addedQuantityInOldUnit;

    await returnMultiDisplayProvider().updateWindow(
      cartClass: AltCartClass(
        manageCustomerReward:
            returnShopProvider()
                .userShop()!
                .manageCustomerReward ??
            false,
        cartId: currentCart().id!,
        currency: returnShopProvider().userShop()!.currency,
        cartItems:
            currentCart()
                .getCartItemsAll()
                .reversed
                .toList(),
        cashBack:
            returnShopProvider()
                .userShop()!
                .customerPercentageReward,
        fixedDiscount: currentCart().fixedDiscount,
        percentDiscount: currentCart().discount,
        vat:
            returnShopProvider().userShop()?.applyVAT == true
                ? vat
                : 0,
      ),
    );
    addAnyDiscount();
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
    return 'Quantity Updated Successfully';
  }

  bool isOnlyQuantityDifference(
    TempCartItem a,
    TempCartItem b,
  ) {
    // 1. Unit comparison: match unit UUID if set, or unit name and conversion
    final unitA = a.getSelectedUnit();
    final unitB = b.getSelectedUnit();
    final bool sameUnit =
        (unitA.uuid == unitB.uuid) ||
        (unitA.name.trim().toLowerCase() ==
                unitB.name.trim().toLowerCase() &&
            unitA.conversion == unitB.conversion);
    if (!sameUnit) return false;

    // 2. Price tier comparison: match price UUID if set, or price name, value, and price type
    final priceA = a.getSelectedPrice();
    final priceB = b.getSelectedPrice();
    final bool samePriceTier =
        (a.priceUuid != null &&
            b.priceUuid != null &&
            a.priceUuid == b.priceUuid) ||
        (priceA.name?.trim().toLowerCase() ==
                priceB.name?.trim().toLowerCase() &&
            priceA.priceValue == priceB.priceValue &&
            priceA.priceType == priceB.priceType);
    if (!samePriceTier) return false;

    // 3. Custom price comparison
    final bool aHasCustom =
        (a.setCustomPrice == true) &&
        a.customPrice != null &&
        a.customPrice! > 0;
    final bool bHasCustom =
        (b.setCustomPrice == true) &&
        b.customPrice != null &&
        b.customPrice! > 0;
    if (aHasCustom != bHasCustom) return false;
    if (aHasCustom) {
      if (a.customPrice != b.customPrice) return false;
      if (a.setTotalPrice != b.setTotalPrice) return false;
    }

    // 4. Wholesale price toggle
    if ((a.useWholeSalePrice == true) !=
        (b.useWholeSalePrice == true))
      return false;

    // 5. Discount comparison
    final double discountA = a.discount ?? 0.0;
    final double discountB = b.discount ?? 0.0;
    if (discountA != discountB) return false;

    final double fixedDiscountA = a.fixedDiscount ?? 0.0;
    final double fixedDiscountB = b.fixedDiscount ?? 0.0;
    if (fixedDiscountA != fixedDiscountB) return false;

    // 6. 2D Item attributes (dimensions and wastage)
    if (a.item.quantityType == 2 ||
        b.item.quantityType == 2) {
      if (a.item.quantityType != b.item.quantityType)
        return false;
      if (a.widthDimension != b.widthDimension)
        return false;
      if (a.heightDimension != b.heightDimension)
        return false;
      final double wastageA = a.wastageAmount ?? 0.0;
      final double wastageB = b.wastageAmount ?? 0.0;
      if (wastageA != wastageB) return false;
      if (a.wastageUnitUuid != b.wastageUnitUuid)
        return false;
      if ((a.isPercentageWastage == true) !=
          (b.isPercentageWastage == true)) {
        return false;
      }
    }

    return true;
  }

  Future<String> addItemToCart({
    required BuildContext context,
    required TempCartItem newItem,
    required bool isCustomEdit,
    Future<bool> Function(DuplicateCartItemChoice choice)?
    onBeforeCommitDuplicate,
  }) async {
    applyDefaultDimensions(newItem);
    var existingLine = findCartLine(currentCart(), newItem);

    if (existingLine != null) {
      final oldUnit = existingLine.getSelectedUnit();
      final newUnit = newItem.getSelectedUnit();
      final double oldConversion =
          (oldUnit.conversion <= 0)
              ? 1.0
              : oldUnit.conversion;
      final double newConversion =
          (newUnit.conversion <= 0)
              ? 1.0
              : newUnit.conversion;

      double addedQuantityInOldUnit;
      if (existingLine.item.quantityType == 2) {
        final double newRealQty = newItem.getRealQuantity();
        addedQuantityInOldUnit = oldUnit
            .getQuantityEquivDivided(
              newQuantity: newRealQty,
              index: 1,
              product: existingLine.item,
            );
      } else {
        addedQuantityInOldUnit =
            (newItem.quantity * newConversion) /
            oldConversion;
      }

      final double finalQuantityAfterAdd =
          existingLine.quantity + addedQuantityInOldUnit;

      final bool onlyQuantityDiff =
          isOnlyQuantityDifference(existingLine, newItem);

      DuplicateCartItemChoice choice;

      if (onlyQuantityDiff) {
        // If the only difference is the quantity, directly add to quantity without alert
        choice = DuplicateCartItemChoice.addToQuantity;
      } else {
        // Show Duplicate Cart Item Alert when other properties differ (unit, price, dimensions, etc.)
        final dialogChoice =
            await showDialog<DuplicateCartItemChoice>(
              context: context,
              builder:
                  (_) => DuplicateCartItemAlert(
                    theme: returnTheme(
                      context,
                      listen: false,
                    ),
                    existingItem: existingLine,
                    newItem: newItem,
                    addedQuantityInOldUnit:
                        addedQuantityInOldUnit,
                    finalQuantityAfterAdd:
                        finalQuantityAfterAdd,
                  ),
            );

        if (dialogChoice == null ||
            dialogChoice ==
                DuplicateCartItemChoice.cancel) {
          return '';
        }
        choice = dialogChoice;
      }

      if (choice == DuplicateCartItemChoice.replace) {
        if (!canAddProductToCart(
          isEdit: true,
          newCartItem: existingLine,
          quantityToAdd: newItem.getStockQuantity(),
        )) {
          final isExp = newItem.getItem()?.isExpired() == true;
          showDialog(
            context: context,
            builder:
                (_) => InfoAlert(
                  title: isExp ? "Item Expired" : "Quantity Limit Reached",
                  message:
                      isExp
                          ? "${newItem.getItem()?.name ?? 'This item'} is already expired and cannot be sold."
                          : "Only ${newItem.getItem()?.getActualQuantity() ?? 0} available in stock.",
                  theme: returnTheme(
                    context,
                    listen: false,
                  ),
                ),
          );
          return isExp ? "Item Expired" : "Quantity Limit Exceeded";
        }

        if (!await confirmDraftStockOrExpiryWarning(
          context,
          newCartItem: existingLine,
          quantityToAdd: newItem.getStockQuantity(),
          isEdit: true,
        )) {
          return '';
        }

        if (onBeforeCommitDuplicate != null) {
          final proceed = await onBeforeCommitDuplicate(
            choice,
          );
          if (!proceed) {
            return '';
          }
        }

        return await replaceCartItem(
          existingLine: existingLine,
          newItem: newItem,
          isCustomEdit: isCustomEdit,
        );
      } else if (choice ==
          DuplicateCartItemChoice.addToQuantity) {
        final double totalStockNeeded =
            existingLine.getStockQuantity() +
            newItem.getStockQuantity();

        if (!canAddProductToCart(
          isEdit: true,
          newCartItem: existingLine,
          quantityToAdd: totalStockNeeded,
        )) {
          final isExp = newItem.getItem()?.isExpired() == true;
          showDialog(
            context: context,
            builder:
                (_) => InfoAlert(
                  title: isExp ? "Item Expired" : "Quantity Limit Reached",
                  message:
                      isExp
                          ? "${newItem.getItem()?.name ?? 'This item'} is already expired and cannot be sold."
                          : "Only ${newItem.getItem()?.getActualQuantity() ?? 0} available in stock.",
                  theme: returnTheme(
                    context,
                    listen: false,
                  ),
                ),
          );
          return isExp ? "Item Expired" : "Quantity Limit Exceeded";
        }

        if (!await confirmDraftStockOrExpiryWarning(
          context,
          newCartItem: existingLine,
          quantityToAdd: totalStockNeeded,
          isEdit: true,
        )) {
          return '';
        }

        if (onBeforeCommitDuplicate != null) {
          final proceed = await onBeforeCommitDuplicate(
            choice,
          );
          if (!proceed) {
            return '';
          }
        }

        return await addToCartItemQuantity(
          existingLine: existingLine,
          addedQuantityInOldUnit: addedQuantityInOldUnit,
        );
      }
      return '';
    } else {
      if (canAddProductToCart(
        isEdit: false,
        newCartItem: newItem,
        quantityToAdd: newItem.getStockQuantity(),
      )) {
        if (!await confirmDraftStockOrExpiryWarning(
          context,
          newCartItem: newItem,
          quantityToAdd: newItem.getStockQuantity(),
          isEdit: false,
        )) {
          return '';
        }
        currentCart().cartItems.add(newItem);
        await returnMultiDisplayProvider().updateWindow(
          cartClass: AltCartClass(
            manageCustomerReward:
                returnShopProvider()
                    .userShop()!
                    .manageCustomerReward ??
                false,
            cashBack:
                returnShopProvider()
                    .userShop()!
                    .customerPercentageReward,
            cartId: currentCart().id!,
            currency:
                returnShopProvider().userShop()!.currency,
            cartItems:
                currentCart()
                    .getCartItemsAll()
                    .reversed
                    .toList(),
            fixedDiscount: currentCart().fixedDiscount,
            percentDiscount: currentCart().discount,
            vat:
                returnShopProvider().userShop()!.applyVAT!
                    ? vat
                    : 0,
          ),
        );
        addAnyDiscount();
        await CartFunc().updateMainCart(currentMainCart());
        notifyListeners();
        return 'Item Added Successfully';
      } else {
        final isExp = newItem.getItem()?.isExpired() == true;
        showDialog(
          context: context,
          builder:
              (_) => InfoAlert(
                title: isExp ? "Item Expired" : "Quantity Limit Reached",
                message:
                    isExp
                        ? "${newItem.getItem()?.name ?? 'This item'} is already expired and cannot be sold."
                        : "Only ${newItem.getItem()?.getActualQuantity() ?? 0} available in stock.",
                theme: returnTheme(context, listen: false),
              ),
        );
        return isExp ? "Item Expired" : "Quantity Limit Exceeded";
      }
    }
  }

  String? _mergeVoidReason(String? existing, String? added) {
    final e = existing?.trim();
    final a = added?.trim();
    if (a == null || a.isEmpty) return e;
    if (e == null || e.isEmpty) return a;
    if (e == a) return e;
    return '$e; $a';
  }

  Future<bool> editCartItemQuantity({
    required TempCartItem cartItem,
    required double number,
    double? customPrice,
    required bool setTotalPrice,
    required bool setCustomPrice,
    String? voidReason,
  }) async {
    if (lockedLineError(cartItem) != null) return false;
    final originalLine =
        currentCart()
            .getCartItems()
            .where((item) => item.uuid == cartItem.uuid)
            .firstOrNull ??
        cartItem;
    final double oldStockQty = originalLine.getStockQuantity();
    final double oldQuantity = cartItem.quantity;
    final double? oldCustomPrice = cartItem.customPrice;
    final bool oldSetTotalPrice = cartItem.setTotalPrice;
    final bool oldSetCustomPrice = cartItem.setCustomPrice;
    cartItem.quantity = number;
    cartItem.customPrice = customPrice;
    cartItem.setTotalPrice = setTotalPrice;
    cartItem.setCustomPrice = setCustomPrice;

    final double quantityToAdd =
        cartItem.getStockQuantity();

    if (canAddProductToCart(
      isEdit: true,
      newCartItem: cartItem,
      quantityToAdd: quantityToAdd,
    )) {
      if (returnShopProvider().userShop()!.trackCart ==
              true &&
          oldStockQty > quantityToAdd + 1e-9) {
        final double voidedStockQty = oldStockQty - quantityToAdd;
        final double voidedInOriginalUnit =
            originalLine.unitUuid == cartItem.unitUuid &&
                    originalLine.widthDimension == cartItem.widthDimension &&
                    originalLine.heightDimension == cartItem.heightDimension
                ? (oldQuantity - number).clamp(0.0, double.infinity)
                : originalLine.getSelectedUnit().getQuantityEquivDivided(
                  index: 1,
                  newQuantity: voidedStockQty,
                  product: originalLine.item,
                );
        var voidItem = findVoidLine(
          currentCart(),
          originalLine,
        );

        if (voidItem != null) {
          var beanItem = voidItem;
          beanItem.quantity += voidedInOriginalUnit;
          beanItem.voidReason = _mergeVoidReason(beanItem.voidReason, voidReason);
        } else {
          var deletedItem = cartItem.copyWith(
            quantity: voidedInOriginalUnit,
            isVoid: true,
            uuid: uuidGen(),
            widthDimension: originalLine.widthDimension,
            heightDimension: originalLine.heightDimension,
            voidReason: voidReason?.trim().isEmpty == true ? null : voidReason?.trim(),
          );
          deletedItem.unitUuid = originalLine.unitUuid;
          deletedItem.wastageAmount =
              originalLine.wastageAmount;
          deletedItem.wastageUnitUuid =
              originalLine.wastageUnitUuid;
          deletedItem.isPercentageWastage =
              originalLine.isPercentageWastage;
          currentCart().cartItems.add(deletedItem);
        }
      }
      addAnyDiscount();
      await updateCurrentCartItem(cartItem);
      await returnMultiDisplayProvider().updateWindow(
        cartClass: AltCartClass(
          manageCustomerReward:
              returnShopProvider()
                  .userShop()!
                  .manageCustomerReward ??
              false,
          cashBack:
              returnShopProvider()
                  .userShop()!
                  .customerPercentageReward,
          cartId: currentCart().id!,
          currency:
              returnShopProvider().userShop()!.currency,
          cartItems:
              currentCart()
                  .getCartItemsAll()
                  .reversed
                  .toList(),
          fixedDiscount: currentCart().fixedDiscount,
          percentDiscount: currentCart().discount,
          vat:
              returnShopProvider().userShop()!.applyVAT!
                  ? vat
                  : 0,
        ),
      );

      await CartFunc().updateMainCart(currentMainCart());
      notifyListeners();
      return true;
    } else {
      cartItem.quantity = oldQuantity;
      cartItem.customPrice = oldCustomPrice;
      cartItem.setTotalPrice = oldSetTotalPrice;
      cartItem.setCustomPrice = oldSetCustomPrice;
      await mainLocalLog(
        'Cannot Add to Cart Because Quantity Ti Wa',
      );
      return false;
    }
  }

  Future<void> removeItemFromCart(
    TempCartItem item,
    BuildContext context, {
    String? voidReason,
  }) async {
    if (lockedLineError(item) != null) return;
    if (returnShopProvider().userShop()!.trackCart ==
        true) {
      var newItem = item.copyWith(
        isVoid: true,
        uuid: uuidGen(),
        voidReason: voidReason?.trim().isEmpty == true ? null : voidReason?.trim(),
      );
      var voidItem = findVoidLine(currentCart(), item);

      if (voidItem != null) {
        var beanItem = voidItem;
        beanItem.quantity += item.quantity;
        beanItem.voidReason = _mergeVoidReason(beanItem.voidReason, voidReason);
      } else {
        currentCart().cartItems.add(newItem);
      }
    }
    currentCart().cartItems.remove(item);
    await returnMultiDisplayProvider().updateWindow(
      cartClass: AltCartClass(
        manageCustomerReward:
            returnShopProvider()
                .userShop()!
                .manageCustomerReward ??
            false,
        cashBack:
            returnShopProvider()
                .userShop()!
                .customerPercentageReward,
        cartId: currentCart().id!,
        currency: returnShopProvider().userShop()!.currency,
        cartItems:
            currentCart()
                .getCartItemsAll()
                .reversed
                .toList(),
        fixedDiscount: currentCart().fixedDiscount,
        percentDiscount: currentCart().discount,
        vat:
            returnShopProvider().userShop()?.applyVAT == true
                ? vat
                : 0,
      ),
    );
    addAnyDiscount();
    CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  Future<void> resetPaymentMethod() async {
    currentCart().paymentMethod = 0;
    currentCart().splitPayments = null;
    await CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  List<Map<String, dynamic>> paymentMethods = [
    {
      'number': 0,
      'method': 'Pay with Cash',
      'subText': 'Use Cash to Make Payment',
    },
    {
      'number': 1,
      'method': 'Pay with Transfer / Atm',
      'subText': 'Use Bank to Make Payment',
    },
    {
      'number': 2,
      'method': 'Split Payment',
      'subText': 'Combine Cash, Bank and Customer Account',
    },
    {
      'number': 3,
      'method': 'Customer Account',
      'subText': 'Make Payment From Customer Balace',
    },
  ];

  void setSelectedBank(PaymentMethod? bank) {
    currentCart().selectedBank = bank;
    currentCart().selectedBankName = bank?.displayName;
    CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  void setSelectedBankName(String? name) {
    currentCart().selectedBankName = name;
    if (name == null) {
      currentCart().selectedBank = null;
    } else {
      final customBanks =
          returnShopProvider().getCustomPaymentMethods();
      final match = customBanks.where(
        (b) => b.matchesLabel(name),
      );
      currentCart().selectedBank =
          match.isNotEmpty
              ? match.first
              : PaymentMethod(bankName: name);
    }
    CartFunc().updateMainCart(currentMainCart());
    notifyListeners();
  }

  void changePaymentMethod({
    required int index,
    required BuildContext context,
  }) {
    SalesAuthAction().paymentMethodSelectionAction(
      context: context,
      action: () {
        currentCart().paymentMethod = index;
        CartFunc().updateMainCart(currentMainCart());
        notifyListeners();
      },
    );
  }

  String returnPaymentMethod({int? index}) {
    switch (index ?? currentCart().paymentMethod) {
      case 0:
        return 'Cash';
      case 1:
        return currentCart().selectedBank?.displayName ??
            currentCart().selectedBankName ??
            'Bank';
      case 2:
        return 'Split';
      case 3:
        return 'Account';
      default:
        return 'Cash';
    }
  }

  // Maps a saved receipt back to a checkout option using its amounts, so
  // old receipts and account receipts reopen on the right option.
  int paymentMethodIndexForReceipt(
    TempMainReceipt receipt,
  ) {
    // Invoice / order receipts keep the old mapping; customer account
    // splits are Real Sales only for now.
    if (receipt.invoiceUuid != null ||
        receipt.orderUuid != null) {
      return receipt.paymentMethod == PaymentMethods.cash
          ? 0
          : receipt.paymentMethod == PaymentMethods.bank
          ? 1
          : 2;
    }
    var breakdown = receipt.paymentBreakdown();
    if (breakdown.isSplit) {
      return 2;
    }
    switch (breakdown.label) {
      case PaymentMethods.bank:
        return 1;
      case PaymentMethods.account:
        return 3;
      default:
        return 0;
    }
  }

  Map<String, dynamic> returnPaymentMethodSalesPage(
    int index,
  ) {
    return paymentMethods.firstWhere(
      (item) => item['number'] == index,
      orElse: () {
        return {
          'number': 0,
          'method': 'Pay with Cash',
          'subText': 'Use Cash to Make Payment',
        };
      },
    );
  }

  Map<String, dynamic> selectedPaymentMethod() {
    return paymentMethods.firstWhere(
      (item) =>
          item['number'] == currentCart().paymentMethod,
      orElse: () {
        return {
          'number': 0,
          'method': 'Pay with Cash',
          'subText': 'Use Cash to Make Payment',
        };
      },
    );
  }

  //
  //
  //
  //
  //
  //
  //
  //
  //
  //
  //
  //
  //
  //
  //
  // The line's price, added back from the receipt line's snapshot
  // if it was removed from the item. Units already come from the
  // snapshot (convertReceiptToCartItems).
  static TempProductClass editLineProduct({
    required TempProductSaleRecord record,
    required TempProductClass product,
    void Function(String message)? onMissing,
  }) {
    return product.withLineSnapshot(
      priceUuid: record.priceUuid,
      snapshotPrices: record.pricesList,
      onMissing:
          onMissing ?? (message) => mainLocalLog(message),
    );
  }

  // EDIT RECEIPT
  TempCartItem saleRecordToCartItem({
    required TempProductSaleRecord record,
    required TempProductClass product,
  }) {
    double tempRev = 0;
    if (record.customPriceSet) {
      if (record.setTotalPrice != null &&
          record.setTotalPrice == true) {
        tempRev = record.originalCost ?? 0;
      } else {
        // originalCost was billed on the line's base quantity
        // (area for 2D, after unit conversion) + wastage.
        tempRev =
            (record.originalCost ?? 0) /
            record.getStockQuantity();
      }
    }
    return TempCartItem(
      isPercentageWastage: record.isPercentageWastage,
      // Lines saved before wastage was applied keep none, so
      // they aren't re-priced or re-deducted.
      wastageAmount:
          record.manageSalesWastage == true
              ? record.wastageAmount
              : null,
      wastageUnitUuid:
          record.manageSalesWastage == true
              ? record.wastageUnitUuid
              : null,
      manageSalesWastage: record.manageSalesWastage,
      heightDimension: record.heightDimension,
      quantityType: record.quantityType,
      widthDimension: record.widthDimension,
      priceUuid: record.priceUuid,
      unitUuid: record.unitUuid,
      uuid: record.uuid,
      itemUuid: product.uuid,
      isVoid: record.isVoid ?? false,
      item: product,
      quantity: record.quantity,
      discount: record.discount,
      fixedDiscount: record.fixedDiscount,
      customPrice: record.customPriceSet ? tempRev : null,
      addToStock: record.addToStock ?? false,
      setCustomPrice: record.customPriceSet,
      setTotalPrice: record.setTotalPrice ?? false,
      // salesRecordId: record.uuid,
      useWholeSalePrice: record.useWholeSalePrice ?? false,
      useGroupQuantity: record.useGroupQuantity ?? false,
      qttyPerGroup: record.qttyPerGroup,
      voidReason: record.voidReason,
      serviceUuid: record.serviceUuid,
      scheduledStart: record.scheduledStart,
      scheduledEnd: record.scheduledEnd,
      assignedStaffType: record.assignedStaffType,
      assignedStaffId: record.assignedStaffId,
      assignedStaffName: record.assignedStaffName,
      serviceSettlement: record.serviceSettlement,
    );
  }

  List<TempCartItem> convertReceiptToCartItems({
    required TempMainReceipt receipt,
    required List<TempProductSaleRecord> saleRecords,
    required BuildContext context,
  }) {
    List<TempCartItem> cartItems = [];

    for (var record in saleRecords) {
      if (record.isServiceLine) {
        cartItems.add(
          saleRecordToCartItem(
            record: record.copy(),
            product: serviceSaleRecordProduct(record),
          ),
        );
        continue;
      }
      var product = returnData().productListMain.where(
        (p) => p.uuid == record.productUuid,
      );

      if (product.isNotEmpty) {
        var newRecord = record.copy();
        if (newRecord.discount != null) {
          newRecord.revenue = newRecord.originalCost!;
          // record.discount = 0;
        }
        var newProduct = product.first.copyWith();
        newProduct.unitsList = record.getUnitListFinal();
        if (record.dimensionUnit != null) {
          newProduct.dimensionUnit = record.dimensionUnit;
        }
        if (record.dimensionUnitConversion != null &&
            record.dimensionUnitConversion! > 0) {
          newProduct.dimensionUnitConversion =
              record.dimensionUnitConversion;
        }
        final cartItem = saleRecordToCartItem(
          record: newRecord,
          product: editLineProduct(
            record: newRecord,
            product: newProduct,
          ),
        );
        cartItems.add(cartItem);
      } else {
        var newRecord = record.copy();
        if (newRecord.discount != null) {
          newRecord.revenue = newRecord.originalCost!;
          // record.discount = 0;
        }
        final double costPrice =
            (record.costPrice == null ||
                    record.costPrice == 0)
                ? 0
                : record.costPrice!;

        final double sellingPrice =
            record.discount == null
                ? record.revenue / record.quantity
                : (record.originalCost ?? 0) /
                    record.quantity;

        final double wholeSalePrice =
            record.discount == null
                ? record.revenue / record.quantity
                : (record.originalCost ?? 0) /
                    record.quantity;

        TempProductClass productNew = TempProductClass(
          manageSalesWastage: record.manageSalesWastage,
          heightDimension: record.heightDimension,
          quantityType: record.quantityType,
          widthDimension: record.widthDimension,
          dimensionUnit: record.dimensionUnit,
          dimensionUnitConversion:
              record.dimensionUnitConversion,
          pricesList: record.getPriceListFinal(),
          unitsList: record.getUnitListFinal(),
          useGroupUnit: false,
          categories: [],
          storageUuid: null,
          groupUnit: 'Group(s)',
          qttyPerGroup: null,
          name: record.productName,
          unit: record.unit ?? 'Unit(s)',
          isRefundable: false,
          costPrice: costPrice,
          shopId: record.shopId,
          setCustomPrice: true,
          isManaged: false,
          barcode: null,
          brand: null,
          // categoryUuid: null,
          color: null,
          createdAt: DateTime.now(),
          departmentUuid: record.departmentUuid,
          departmentName: record.departmentName,
          discount: null,
          endDate: null,
          expiryDate: null,
          lowQtty: 10,
          quantity: null,
          sellingPrice: sellingPrice,
          wholeSalePrice: wholeSalePrice,
          size: null,
          sizeType: null,
          startDate: null,
          updatedAt: DateTime.now(),
          uuid: uuidGen(),
        );
        final cartItem = saleRecordToCartItem(
          record: newRecord,
          product: productNew,
        );
        cartItems.add(cartItem);
      }
    }

    return cartItems;
  }

  Future<void> onEditReceipt({
    required TempMainReceipt receipt,
    required BuildContext context,
  }) async {
    if (receipt.orderUuid != null || receipt.invoiceUuid != null) {
      await mainLocalLog(
        'Cannot edit order delivery or invoice payment receipt via onEditReceipt: ${receipt.uuid}',
      );
      return;
    }
    // Money was given back for a service on it, or it is the refund.
    final settled =
        receipt.isServiceRefund
            ? 'A refund can\'t be edited. Delete it to undo it.'
            : settledReceiptError(receipt);
    if (settled != null) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: returnTheme(context, listen: false),
              title: 'Can\'t Edit This Receipt',
              message: settled,
            ),
      );
      return;
    }
    SalesAuthAction().editReceiptAction(
      context: context,
      action: () async {
        TempMainReceipt newReceipt = receipt.copyWith();
        // Convert them back to cart items
        final cartItems = convertReceiptToCartItems(
          receipt: newReceipt,
          saleRecords:
              newReceipt
                  .getItems()
                  .map((item) => item.copy())
                  .toList(),
          context: context,
        );

        final tempCartItems = convertReceiptToCartItems(
          receipt: newReceipt,
          saleRecords:
              newReceipt
                  .getItems()
                  .map((item) => item.copy())
                  .toList(),
          context: context,
        );

        if (currentMainCart().cartQueue
            .where(
              (cart) =>
                  cart.receiptUuidEdit != null &&
                  cart.receiptUuidEdit == newReceipt.uuid,
            )
            .isEmpty) {
          var newId = uuidGen();
          var tempCart = TempCart(
            tempCartItems: tempCartItems,
            orderUuidEdit: null,
            comment: newReceipt.comment,
            timeOfDay: null,
            hasPrintedDocket: false,
            subStaffName: newReceipt.subStaffName,
            customDate: null,
            departmentName: newReceipt.departmentName,
            departmentUuid: newReceipt.departmentUuidNew,
            subStaffUuid: newReceipt.subStaffUuid,
            staffId: newReceipt.staffId,
            staffName: newReceipt.staffName,
            id: newId,
            fixedDiscount: newReceipt.fixedDiscount,
            createdDate: newReceipt.createdAt,
            cartItems: cartItems,
            cartItemTypeIndex:
                newReceipt.invoiceUuid != null
                    ? 2
                    : newReceipt.orderUuid != null
                    ? 3
                    : 1,
            discount: newReceipt.generalDiscount,
            receiptUuidEdit: newReceipt.uuid,
            paymentMethod: paymentMethodIndexForReceipt(
              newReceipt,
            ),
            splitPayments:
                newReceipt.invoiceUuid == null &&
                        newReceipt.orderUuid == null &&
                        newReceipt
                            .paymentBreakdown()
                            .isSplit
                    ? newReceipt.payments()
                    : null,
            selectedCustomer: newReceipt.customerUuid,
            selectedCustomerName: newReceipt.customerName,
            isReceiptEdit: true,
            // A sale made from a booking stays linked to it. (Booking
            // payments and refunds aren't edited here.)
            bookingUuid:
                newReceipt.isBookingReceipt ? null : newReceipt.bookingUuid,
          );
          await addNewCart(context, tempCart);
          await returnMultiDisplayProvider().updateWindow(
            cartClass: AltCartClass(
              manageCustomerReward:
                  returnShopProvider()
                      .userShop()!
                      .manageCustomerReward ??
                  false,
              cashBack: newReceipt.getCustomerReward(),
              cartId: tempCart.id!,
              cartItems:
                  tempCart
                      .getCartItemsAll()
                      .reversed
                      .toList(),
              fixedDiscount: currentCart().fixedDiscount,
              percentDiscount: currentCart().discount,
              vat: newReceipt.vat ?? 0,
              currency:
                  returnShopProvider().userShop()!.currency,
            ),
          );
          notifyListeners();
        } else {
          await selectCart(
            currentMainCart().cartQueue
                .where(
                  (cart) =>
                      cart.receiptUuidEdit ==
                      newReceipt.uuid,
                )
                .first
                .id!,
          );
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) {
              return MakeSalesPage(isMain: true);
            },
          ),
        );
      },
    );
  }

  Future<dynamic> cancelReceiptEdit(BuildContext context) {
    return showDialog(
      context: context,
      builder: (context) {
        return ConfirmationAlert(
          theme: returnTheme(context, listen: false),
          message:
              'You are currently editing this receipt, are you sure you want to cancel this edit?',
          title: 'Cancel Edit?',
          action: () async {
            if (currentCart().isReceiptEdit) {
              if (currentMainCart().cartQueue.length == 1) {
                await addNewCart(
                  context,
                  TempCart(
                    tempCartItems: null,
                    comment: null,
                    timeOfDay: null,
                    // createdDate: DateTime.now(),
                    hasPrintedDocket: false,
                    subStaffName: null,
                    customDate: null,
                    departmentName: null,
                    departmentUuid: null,
                    cartItems: [],
                    cartItemTypeIndex: 1,
                    staffId: currentUser().userId,
                    staffName: serviceStaffFullName(
                      currentUser().name,
                      currentUser().lastName,
                    ),
                    id: uuidGen(),
                    orderUuidEdit: null,
                  ),
                );
              }

              await deleteCart(
                cartId: cartIdCache,
                context: context,
              );
              // await selectCart(cartIndex - 1);
              notifyListeners();
              Navigator.of(context).pop();
              Navigator.of(context).pop();
            } else {
              Navigator.of(context).pop();
            }
          },
        );
      },
    );
  }
}

class CartItemConflictClass {
  final String uuid;
  final double quantity;
  final bool isExpired;

  CartItemConflictClass({
    required this.uuid,
    required this.quantity,
    required this.isExpired,
  });
}
