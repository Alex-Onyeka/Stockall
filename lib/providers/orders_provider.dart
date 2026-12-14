import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_item_history/item_history.dart';
import 'package:stockall/classes/temp_item_history/item_history_event_class.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_orders/unsynced/created/created_orders.dart';
import 'package:stockall/classes/temp_orders/unsynced/deleted/deleted_orders.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/helpers/appointment_documents.dart';
import 'package:stockall/local_database/orders_func/orders_func.dart';
import 'package:stockall/local_database/orders_func/unsync_funcs/created/created_orders_func.dart';
import 'package:stockall/local_database/orders_func/unsync_funcs/deleted/deleted_orders_func.dart';
import 'package:stockall/local_database/orders_func/unsync_funcs/updated/updated_orders_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/alt_display/alt_display.dart';
import 'package:stockall/pages/sales/make_sales/page1/make_sales_page.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// // //

class OrdersProvider extends ChangeNotifier {
  static final OrdersProvider _instance =
      OrdersProvider._internal();
  factory OrdersProvider() => _instance;
  OrdersProvider._internal();
  bool isLoading = false;
  void toggleIsLoading(bool value) {
    isLoading = value;
    mainLocalLog(
      'Order is ${value ? 'Loading on' : 'Loading Off'}',
    );
    notifyListeners();
  }
  //
  //
  //

  final SupabaseClient supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity =
      ConnectivityProvider();
  List<Orders> _orders = [];
  List<Orders> get orders => _orders;
  final Set<String> _fetchedDateKeys = {};
  int? _fetchedShopId;

  String _dateKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  bool _isRangeFetched(int shopId, DateTime start, DateTime end) {
    if (_fetchedShopId != shopId) return false;
    var cursor = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!cursor.isAfter(last)) {
      if (!_fetchedDateKeys.contains(_dateKey(cursor))) return false;
      cursor = cursor.add(const Duration(days: 1));
    }
    return true;
  }

  void _markRangeFetched(int shopId, DateTime start, DateTime end) {
    if (_fetchedShopId != shopId) {
      _fetchedDateKeys.clear();
      _fetchedShopId = shopId;
    }
    var cursor = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!cursor.isAfter(last)) {
      _fetchedDateKeys.add(_dateKey(cursor));
      cursor = cursor.add(const Duration(days: 1));
    }
  }

  final String tableName = 'orders';

  void clearOrders() {
    _orders.clear();
    _fetchedDateKeys.clear();
    _fetchedShopId = null;
    // clearRecords();
    mainLocalLog('Orders Cleared');
    notifyListeners();
  }

  // void clearRecords() {
  //   orderItems.clear();
  // }

  bool isLoaded = false;
  void load(bool value) {
    isLoaded = value;
    mainLocalLog(
      value == true
          ? 'Orders Loaded is now true'
          : 'Orders Loaded is now false',
    );
    notifyListeners();
  }

  // CREATE a new order
  Future<Orders?> createOrder(Orders order) async {
    try {
      await mainLocalLog('Inner Order Creation Started');
      var barcode = returnOnlyDigits(uuidGen());
      order.barcode = barcode;
      final recordType = order.bookingUuid != null
          ? BusinessSessionRecordTypes.bookingOrders
          : order.isAppointmentsOnly
          ? BusinessSessionRecordTypes.serviceAppointments
          : BusinessSessionRecordTypes.orders;
      order.sessionUuid ??= returnBusinessSessionProviderSingle()
          .activeSessionUuidForNewRecord(
            recordType,
            order.departmentUuid,
          );
      await OrdersFunc().createOrder(order);
      await CreatedOrdersFunc().createOrders(
        CreatedOrders(order: order),
      );
      notifyListeners();
      return order;
    } catch (e) {
      await mainLocalLog(
        'Error Creating Order: ${e.toString()}',
      );
      return null;
    }
    // }
  }

  Future<int> updateOrder({required Orders order}) async {
    order.updatedAt = DateTime.now();
    try {
      await OrdersFunc().createOrder(order);
      var containsCreated =
          CreatedOrdersFunc()
              .getOrders()
              .where((exp) => exp.order.uuid == order.uuid)
              .toList();
      if (containsCreated.isEmpty) {
        await UpdatedOrdersFunc().createUpdatedOrder(order);
      } else {
        await CreatedOrdersFunc().createOrders(
          CreatedOrders(order: order),
        );
      }
      notifyListeners();
      await loadOrdersOffline(shopId());
      // syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Updating Orders: ${e.toString()}',
      );
      notifyListeners();
      return 0;
    }
  }

  Future<void> loadSingleOrder({
    required String uuid,
  }) async {
    bool isOnline = await connectivity.isOnline();
    try {
      if (isOnline) {
        final data =
            await supabase
                .from(tableName)
                .select()
                .eq('uuid', uuid)
                .maybeSingle();
        if (data == null) {
          await mainLocalLog('Order Not Found');
          return;
        } else {
          Orders tempMainOrder = Orders.fromJson(data);
          Orders? existingOrder =
              orders
                      .where(
                        (rec) =>
                            rec.uuid == tempMainOrder.uuid,
                      )
                      .isNotEmpty
                  ? orders
                      .where(
                        (rec) =>
                            rec.uuid == tempMainOrder.uuid,
                      )
                      .first
                  : null;
          if (existingOrder != null) {
            await mainLocalLog('💖💖👏🥰Order Exists');
            orders.remove(existingOrder);
          }
          orders.add(tempMainOrder);
          orders.sort(
            (a, b) => b.createdAt.compareTo(a.createdAt),
          );
          await mainLocalLog(
            '💖💖👏🥰 Single Order Loaded',
          );
        }
        notifyListeners();
      }
    } catch (e) {
      await mainLocalLog(
        'Error Fetching Single Order: ${e.toString()}',
      );
    }
  }

  // Loads the orders with an appointment on the days [from] to [to]
  // (from then on without [to]), whenever they were made, beside those
  // already here. Does nothing offline, or while a change on this
  // device is waiting to upload.
  Future<void> loadAppointmentOrders(
    int shopId, {
    required DateTime from,
    DateTime? to,
  }) async {
    if (!await connectivity.isOnline() || !OrdersFunc().isSynced()) return;
    // As they are now, to tell which change while the server answers.
    final before = {
      for (final order in _orders)
        if (order.uuid != null &&
            hasAppointmentInDays(order.orderItems, from: from, to: to))
          order.uuid!: order.toJson().toString(),
    };
    try {
      final found = await fetchAppointmentDocuments(
        supabase: supabase,
        table: tableName,
        shopId: shopId,
        from: from,
        to: to,
        known: before.keys,
      );
      if (!OrdersFunc().isSynced()) return;
      final merged = mergeAppointmentDocuments(
        local: _orders,
        fetched: found.rows.map(Orders.fromJson).toList(),
        gone: found.gone,
        uuidOf: (order) => order.uuid,
        createdAtOf: (order) => order.createdAt,
        changed: {
          for (final order in _orders)
            if (before.containsKey(order.uuid) &&
                before[order.uuid] != order.toJson().toString())
              order.uuid!,
        },
      );
      _orders = merged.all;
      for (final order in merged.saved) {
        await OrdersFunc().createOrder(order);
      }
      for (final uuid in merged.removed) {
        await OrdersFunc().deleteOrder(uuid);
      }
      await mainLocalLog('Appointment Orders Gotten ${found.rows.length}');
    } catch (e) {
      await mainLocalLog('Error Getting Appointment Orders: $e');
    }
    notifyListeners();
  }

  // READ orders for a shop (defaults to current business day; fetches older ranges on demand)
  Future<List<Orders>> loadOrders(
    int shopId, {
    bool forceRefresh = false,
    bool fetchAll = false,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    await loadOrdersOffline(shopId);
    final effectiveStart =
        startDate ??
        rangeStartDate ??
        dateSet ??
        resolveBusinessDate(DateTime.now());
    final effectiveEnd =
        endDate ?? rangeEndDate ?? dateSet ?? effectiveStart;
    final windowStart = fourAm(effectiveStart);
    final windowEnd = fourAmNextDay(effectiveEnd);

    bool isOnline = await connectivity.isOnline();
    List<Map<String, dynamic>> tempList = [];
    if (isOnline && OrdersFunc().isSynced()) {
      if (!forceRefresh &&
          !fetchAll &&
          _isRangeFetched(shopId, effectiveStart, effectiveEnd)) {
        return _orders;
      }
      try {
        var baseQuery = supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId);
        if (!fetchAll) {
          baseQuery = baseQuery
              .gte('created_at', windowStart.toUtc().toIso8601String())
              .lt('created_at', windowEnd.toUtc().toIso8601String());
        }
        final data = await baseQuery
            .order('created_at', ascending: false)
            .range(0, 1000);
        tempList.addAll(data);
        await mainLocalLog(
          'Orders Gotten ${tempList.length}',
        );

        if (data.length >= 1000) {
          var baseQuery2 = supabase
              .from(tableName)
              .select()
              .eq('shop_id', shopId);
          if (!fetchAll) {
            baseQuery2 = baseQuery2
                .gte('created_at', windowStart.toUtc().toIso8601String())
                .lt('created_at', windowEnd.toUtc().toIso8601String());
          }
          final data2 = await baseQuery2
              .order('created_at', ascending: false)
              .range(1001, 2000);
          tempList.addAll(data2);
          await mainLocalLog(
            'Orders Gotten Second ${tempList.length}',
          );
        }

        if (!fetchAll) {
          final openData = await supabase
              .from(tableName)
              .select()
              .eq('shop_id', shopId)
              .or('balance.gt.0,balance.is.null')
              .order('created_at', ascending: false)
              .range(0, 1000);
          tempList.addAll(openData);
        }

        final deletedOrderUuids =
            DeletedOrdersFunc()
                .getOrderIds()
                .map((e) => e.orderUuid)
                .toSet();

        final seenUuids = <String>{};
        final fetched = <Orders>[];
        for (final json in tempList) {
          final ord = Orders.fromJson(json);
          final id = ord.uuid;
          if (id == null || deletedOrderUuids.contains(id)) continue;
          if (seenUuids.add(id)) {
            fetched.add(ord);
          }
        }

        if (fetchAll) {
          _orders = fetched;
        } else {
          final fetchedUuids = fetched.map((e) => e.uuid).toSet();
          final outsideWindow =
              _orders.where((ord) {
                if (fetchedUuids.contains(ord.uuid)) return false;
                final inWindow =
                    !ord.createdAt.isBefore(windowStart) &&
                    ord.createdAt.isBefore(windowEnd);
                return !inWindow;
              }).toList();
          _orders = [...fetched, ...outsideWindow]
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          _markRangeFetched(shopId, effectiveStart, effectiveEnd);
        }

        await OrdersFunc().insertAllOrders(_orders);
        await mainLocalLog('Loaded');
        notifyListeners();
      } catch (e) {
        await mainLocalLog(
          'Error Getting Orders: ${e.toString()}',
        );
        return [];
      }
    } else {
      _orders = OrdersFunc().getOrders();
      await mainLocalLog('Offline Orders Gotten');
      notifyListeners();
    }
    notifyListeners();
    return _orders;
  }

  Future<List<Orders>> loadOrdersOffline(int shopId) async {
    _orders = OrdersFunc().getOrders();
    await mainLocalLog('Offline Orders Gotten');
    notifyListeners();
    return _orders;
  }

  DateTime? dateSet;

  void clearDate() {
    dateSet = null;
    rangeStartDate = null;
    rangeEndDate = null;
    notifyListeners();
  }

  void setDate(DateTime date) {
    if (dateSet == null) {
      dateSet = date;
      rangeStartDate = null;
      rangeEndDate = null;
      mainLocalLog('Date set: $date');
      final sid = returnShopProvider().userShop()?.shopId;
      if (sid != null && !_isRangeFetched(sid, date, date)) {
        loadOrders(sid, startDate: date, endDate: date);
      }
    } else {
      dateSet = null;
      mainLocalLog('Date Cleared');
    }
    notifyListeners();
  }

  DateTime? rangeStartDate;
  DateTime? rangeEndDate;

  void setRange(DateTime rangeStart, DateTime endOfrange) {
    rangeStartDate = rangeStart;
    rangeEndDate = endOfrange;
    mainLocalLog(
      'Date Range set: Start: $rangeStart End: $endOfrange ',
    );
    dateSet = null;
    final sid = returnShopProvider().userShop()?.shopId;
    if (sid != null && !_isRangeFetched(sid, rangeStart, endOfrange)) {
      loadOrders(sid, startDate: rangeStart, endDate: endOfrange);
    }
    notifyListeners();
  }

  // DELETE a order
  Future<int> deleteOrder(
    Orders order,
    List<String> productNames,
  ) async {
    try {
      await mainLocalLog('Deleting Order Offline');
      // Cascade-delete any linked delivery receipts so stock and customer
      // account balances are restored and no orphaned receipts remain.
      if (order.uuid != null) {
        final linkedReceipts =
            returnReceiptProviderSingle().receipts
                .where((r) => r.orderUuid == order.uuid)
                .toList();
        for (final rec in linkedReceipts) {
          await deleteDeliveryReceipt(
            receipt: rec,
            records: rec.getItems(),
            orderUuid: order.uuid,
          );
        }
      }
      await OrdersFunc().deleteOrder(order.uuid!);
      var containsCreated =
          CreatedOrdersFunc()
              .getOrders()
              .where((rec) => rec.order.uuid == order.uuid)
              .toList();
      var containsUpdate = UpdatedOrdersFunc()
          .getOrderIds()
          .where((rec) => rec.order.uuid == order.uuid!);
      if (containsCreated.isNotEmpty) {
        await CreatedOrdersFunc().deleteOrder(order.uuid!);
      } else {
        await DeletedOrdersFunc().createDeletedOrder(
          DeletedOrders(orderUuid: order.uuid!),
        );
      }
      if (containsUpdate.isNotEmpty) {
        await UpdatedOrdersFunc().deleteUpdatedOrder(
          order.uuid!,
        );
      }

      await loadOrdersOffline(
        returnShopProvider().userShop()!.shopId!,
      );

      await mainLocalLog('Totally Finished Deleting Order');
      notifyListeners();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Deleting Order: ${e.toString()}',
      );
      return 0;
    }
  }

  //
  //
  //
  //

  Future<void> createOrdersSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (CreatedOrdersFunc().getOrders().isNotEmpty &&
          isOnline) {
        List<CreatedOrders> tempOrders =
            CreatedOrdersFunc().getOrders().toList();
        // createdAt is serialized to UTC in toJson(); don't mutate the
        // shared in-memory order.
        List<CreatedOrders> newOrders = tempOrders;
        int count = 0;
        for (var item in newOrders) {
          try {
            // Insert all at once
            await supabase
                .from(tableName)
                .insert(item.order.toJson());
            count++;
            await CreatedOrdersFunc().deleteOrder(
              item.order.uuid!,
            );
          } on PostgrestException catch (e) {
            if (e.code == '23505') {
              await CreatedOrdersFunc().deleteOrder(
                item.order.uuid!,
              );
            }
            await mainLocalLog(
              'Error Synchronizing Order ${item.order.total ?? 0}: $e',
            );
          }
        }

        await mainLocalLog(
          '$count items added successfully ✅',
        );
        // await CreatedOrdersFunc().clearOrders();
        await mainLocalLog('Unsynced Orders Cleared');
        await mainLocalLog('Mounted, refreshing Orders ✅');
        await loadOrders(
          returnShopProvider().userShop()!.shopId!,
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Orders Insert failed ❌: $e',
      );
    }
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

  Future<void> deleteOrdersSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (DeletedOrdersFunc().getOrderIds().isNotEmpty &&
          isOnline) {
        final tempOrders =
            DeletedOrdersFunc().getOrderIds().toList();

        for (var rec in tempOrders) {
          try {
            await supabase
                .from(tableName)
                .delete()
                .eq('uuid', rec.orderUuid);
            await DeletedOrdersFunc().deletedDeletedOrders(
              rec.orderUuid,
            );
            await mainLocalLog(
              'Order ${rec.orderUuid} remote deletion succeeded ✅',
            );
          } catch (e) {
            await mainLocalLog(
              'Error Syncing Deleted Order ${rec.orderUuid}: ${e.toString()}',
            );
          }
        }

        if (DeletedOrdersFunc().getOrderIds().isEmpty) {
          await mainLocalLog(
            'All Unsynced Deleted Orders Cleared ✅',
          );
          await loadOrders(
            returnShopProvider().userShop()!.shopId!,
          );
        } else {
          await mainLocalLog(
            'Some deleted orders could not be synced and remain in queue.',
          );
        }
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Orders Delete failed ❌: $e',
      );
    }
  }
  //
  //
  //
  //
  //

  Future<void> updateOrdersSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (UpdatedOrdersFunc().getOrderIds().isNotEmpty &&
          isOnline) {
        final tempOrders =
            UpdatedOrdersFunc().getOrderIds().toList();
        for (var rec in tempOrders) {
          await supabase
              .from(tableName)
              .update(rec.order.toJson())
              .eq('uuid', rec.order.uuid ?? '');
          await UpdatedOrdersFunc().deleteUpdatedOrder(
            rec.order.uuid ?? '',
          );
        }

        await mainLocalLog(
          '${tempOrders.length} items added successfully ✅',
        );
        await UpdatedOrdersFunc().clearUpdatedOrders();
        await mainLocalLog('Unsynced Orders Cleared');
        await mainLocalLog('Mounted, refreshing Orders ✅');
        await loadOrders(
          returnShopProvider().userShop()!.shopId!,
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Orders Update failed ❌: $e',
      );
    }
  }

  //
  //
  //
  //
  //
  //
  //

  Future<void> onEditOrder({
    required Orders order,
    required BuildContext context,
  }) async {
    SalesAuthAction().editReceiptAction(
      context: context,
      action: () async {
        // Convert them back to cart items
        final cartItems = convertOrderToCartItems(
          order: order,
          saleRecords: order.orderItems,
          context: context,
        );

        final tempCartItems = convertOrderToCartItems(
          order: order.copyWith(),
          saleRecords:
              order.orderItems
                  .map((item) => item.copyWith())
                  .toList(),
          context: context,
        );

        if (returnSalesProvider()
            .currentMainCart()
            .cartQueue
            .where(
              (cart) =>
                  cart.orderUuidEdit != null &&
                  cart.orderUuidEdit == order.uuid,
            )
            .isEmpty) {
          var newId = uuidGen();
          var tempCart = TempCart(
            tempCartItems: tempCartItems,
            comment: order.comment,
            timeOfDay: null,
            hasPrintedDocket: false,
            subStaffName: order.subStaffName,
            customDate: null,
            departmentName: order.departmentName,
            departmentUuid: order.departmentUuid,
            staffId: order.staffId,
            staffName: order.staffName,
            id: newId,
            fixedDiscount: order.fixedDiscount,
            createdDate: order.createdAt,
            cartItems: cartItems,
            cartItemTypeIndex: 3,
            orderUuidEdit: order.uuid,
            discount: order.generalDiscount,
            paymentMethod: 0,
            selectedCustomer: order.customerId,
            selectedCustomerName: order.customerName,
            isReceiptEdit: true,
            subStaffUuid: order.subStaffUuid,
            // An order made from a booking stays linked to it.
            bookingUuid: order.bookingUuid,
          );
          await returnSalesProvider().addNewCart(
            context,
            tempCart,
          );
          await returnMultiDisplayProvider().updateWindow(
            cartClass: AltCartClass(
              manageCustomerReward:
                  returnShopProvider()
                      .userShop()!
                      .manageCustomerReward ??
                  false,
              cartId: tempCart.id!,
              cartItems:
                  tempCart.cartItems.reversed.toList(),
              fixedDiscount: order.fixedDiscount,
              percentDiscount: order.generalDiscount,
              vat: order.vat ?? 0,
              cashBack: null,
              currency:
                  returnShopProvider().userShop()!.currency,
            ),
          );
          notifyListeners();
        } else {
          await returnSalesProvider().selectCart(
            returnSalesProvider()
                .currentMainCart()
                .cartQueue
                .where(
                  (cart) =>
                      cart.orderUuidEdit == order.uuid,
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

  // The line's unit and price, added back from the order line's
  // snapshot if they were removed from the item.
  static TempProductClass editLineProduct({
    required OrderItems record,
    required TempProductClass product,
    void Function(String message)? onMissing,
  }) {
    return product.withLineSnapshot(
      unitUuids: [record.unitUuid],
      snapshotUnits: record.unitsList,
      priceUuid: record.priceUuid,
      snapshotPrices: record.pricesList,
      onMissing:
          onMissing ?? (message) => mainLocalLog(message),
    );
  }

  // EDIT Order
  TempCartItem saleRecordToCartItem({
    required OrderItems record,
    required TempProductClass product,
  }) {
    double tempRev = 0;
    if (record.customPriceSet) {
      if (record.setTotalPrice != null &&
          record.setTotalPrice == true) {
        tempRev =
            ((record.originalCost ?? 0) *
                record.getActualQuantity());
      } else {
        tempRev = (record.originalCost ?? 0);
      }
    }
    return TempCartItem(
      isPercentageWastage: record.isPercentageWastage,
      wastageAmount: record.wastageAmount,
      wastageUnitUuid: record.wastageUnitUuid,
      manageSalesWastage: record.manageSalesWastage,
      heightDimension: record.heightDimension,
      quantityType: record.quantityType,
      widthDimension: record.widthDimension,
      priceUuid: record.priceUuid,
      unitUuid: record.unitUuid,
      uuid: record.uuid,
      itemUuid: product.uuid,
      isVoid: false,
      remainingBalance: record.getRemainingBalance(),
      remainingQuantity: record.remainingQuantity,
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
      serviceUuid: record.serviceUuid,
      scheduledStart: record.scheduledStart,
      scheduledEnd: record.scheduledEnd,
      assignedStaffType: record.assignedStaffType,
      assignedStaffId: record.assignedStaffId,
      assignedStaffName: record.assignedStaffName,
    );
  }

  List<TempCartItem> convertOrderToCartItems({
    required Orders order,
    required List<OrderItems> saleRecords,
    required BuildContext context,
  }) {
    List<TempCartItem> cartItems = [];

    for (var record in saleRecords) {
      // A service line keeps its service, never a custom item.
      if (record.isServiceLine) {
        cartItems.add(
          saleRecordToCartItem(
            record: record.copyWith(),
            product: serviceOrderItemProduct(record),
          ),
        );
        continue;
      }
      var product = returnData().productList().where(
        (p) => p.uuid == record.productUuid,
      );

      if (product.isNotEmpty) {
        var newProduct = product.first.copyWith();
        if (record.dimensionUnit != null) {
          newProduct.dimensionUnit = record.dimensionUnit;
        }
        if (record.dimensionUnitConversion != null &&
            record.dimensionUnitConversion! > 0) {
          newProduct.dimensionUnitConversion =
              record.dimensionUnitConversion;
        }
        var newRecord = record.copyWith();
        if (newRecord.discount != null) {
          newRecord.revenue = newRecord.originalCost!;
          // record.discount = 0;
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
        var newRecord = record.copyWith();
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
                ? record.getTotalRevenue() / record.quantity
                : (record.originalCost ?? 0) /
                    record.quantity;
        final double wholeSalePrice =
            record.discount == null
                ? record.getTotalRevenue() / record.quantity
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
          pricesList: record.pricesList ?? [],
          unitsList: record.unitsList ?? [],
          useGroupUnit: record.useGroupQuantity ?? false,
          categories: [],
          groupUnit: 'Group(s)',
          storageUuid: null,
          qttyPerGroup: null,
          name: record.productName,
          unit: record.unit ?? 'Unit(s)',
          isRefundable: false,
          costPrice: costPrice,
          shopId: shopId(),
          setCustomPrice: record.customPriceSet,
          isManaged: false,
          barcode: null,
          brand: null,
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

  Future<dynamic> cancelOrderEdit(BuildContext context) {
    return showDialog(
      context: context,
      builder: (context) {
        return ConfirmationAlert(
          theme: returnTheme(context, listen: false),
          message:
              'You are currently editing this order, are you sure you want to cancel this edit?',
          title: 'Cancel Edit?',
          action: () async {
            if (returnSalesProvider()
                .currentCart()
                .isReceiptEdit) {
              if (returnSalesProvider()
                      .currentMainCart()
                      .cartQueue
                      .length ==
                  1) {
                await returnSalesProvider().addNewCart(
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
                    cartItemTypeIndex: 2,
                    orderUuidEdit: null,
                    staffId: currentUser().userId,
                    staffName: serviceStaffFullName(
                      currentUser().name,
                      currentUser().lastName,
                    ),
                    id: uuidGen(),
                  ),
                );
              }

              await returnSalesProvider().deleteCart(
                cartId: returnSalesProvider().cartIdCache,
                context: context,
              );
              // await selectCart(cartIndex - 1);
              notifyListeners();
              if (context.mounted) {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              }
            } else {
              Navigator.of(context).pop();
            }
          },
        );
      },
    );
  }

  //
  //
  //
  //
  //

  double calcSalesRecordRevenue({
    required double invoceTotalAmount,
    required double receiptPayment,
    required double salesRecodRevenue,
  }) {
    double paymentPercent =
        ((receiptPayment * 100) / invoceTotalAmount);
    double result =
        ((paymentPercent * salesRecodRevenue) / 100);
    return result;
  }

  double calcSalesRecordCostPrice({
    required double invoceTotalAmount,
    required double receiptPayment,
    required double salesRecodCostPrice,
  }) {
    double paymentPercent =
        ((receiptPayment * 100) / invoceTotalAmount);
    double result =
        ((paymentPercent * salesRecodCostPrice) / 100);
    return result;
  }

  double calcSalesRecordDiscountedAmount({
    required double invoceTotalAmount,
    required double receiptPayment,
    required double salesRecodDiscountedAmount,
  }) {
    double paymentPercent =
        ((receiptPayment * 100) / invoceTotalAmount);
    double result =
        ((paymentPercent * salesRecodDiscountedAmount) /
            100);
    return result;
  }

  double calcSalesRecordOriginalCost({
    required double invoceTotalAmount,
    required double receiptPayment,
    required double salesRecodOriginalCost,
  }) {
    double paymentPercent =
        ((receiptPayment * 100) / invoceTotalAmount);
    double result =
        ((paymentPercent * salesRecodOriginalCost) / 100);
    return result;
  }
  //

  bool areOrderDeliveryQuantitiesValid(Orders order) {
    final deliveredByProduct = <String, double>{};

    for (final deliveryItem
        in returnOrdersActionProvider().orderListItems) {
      if (!deliveryItem.quantity.isFinite ||
          deliveryItem.quantity <= 0) {
        return false;
      }

      final orderItem = order.getOrderItem(
        newItem: deliveryItem,
      );
      if (orderItem == null || orderItem.isCalledOff) {
        return false;
      }

      final deliveryUnit = deliveryItem.getSelectedUnit();
      final orderUnit = orderItem.getSelectedUnit();
      if (!deliveryUnit.conversion.isFinite ||
          deliveryUnit.conversion <= 0 ||
          !orderUnit.conversion.isFinite ||
          orderUnit.conversion <= 0) {
        return false;
      }

      final deliveredPrimary =
          deliveryItem.getActualQuantity();
      final remainingPrimary =
          orderItem.getActualRemainingQuantity();
      if (deliveredPrimary > remainingPrimary + 1e-9) {
        return false;
      }

      if (deliveryItem.isProductManaged ?? false) {
        deliveredByProduct.update(
          deliveryItem.productUuid,
          (quantity) => quantity + deliveredPrimary,
          ifAbsent: () => deliveredPrimary,
        );
      }
    }

    for (final entry in deliveredByProduct.entries) {
      final products = returnData().productListMain.where(
        (product) => product.uuid == entry.key,
      );
      if (products.length != 1 ||
          entry.value >
              (products.first.getActualQuantity() ?? 0) +
                  1e-9) {
        return false;
      }
    }
    return true;
  }

  Future<void> makeOrderItemDelivery({
    required Orders order,
    required BuildContext context,
    required double cashAmount,
    required double bankAmount,
    required double customerAmount,
  }) async {
    try {
      if (!areOrderDeliveryQuantitiesValid(order)) {
        await mainLocalLog(
          'Order delivery quantities are invalid or exceed order remainder/stock.',
        );
        showDialog(
          context: context,
          builder: (errorContext) {
            return InfoAlert(
              theme: returnTheme(context, listen: false),
              message:
                  'One or more delivery quantities exceed the remaining order quantity or available stock. Review the quantities and try again.',
              title: 'Delivery Quantity Changed',
            );
          },
        );
        return;
      }

      final createdAt = DateTime.now().toUtc();
      TempMainReceipt receipt = TempMainReceipt(
        tempItems: null,
        salesTypeIndex: 3,
        orderUuid: order.uuid,
        comment: returnOrdersActionProvider().comment,
        subStaffName: null,
        createdAt: createdAt,
        shopId: order.shopId,
        staffId: currentUser().userId,
        staffName: serviceStaffFullName(
          returnUserProviderSingle().currentUserMain!.name,
          returnUserProviderSingle().currentUserMain!.lastName,
        ),
        paymentMethod: returnSalesProvider()
            .returnPaymentMethod(
              index:
                  returnOrdersActionProvider()
                      .paymentOption,
            ),
        bank: bankAmount,
        customerAccount: customerAmount,
        cashAlt: cashAmount,
        isInvoice: true,
        customerName: order.customerName,
        customerUuid: order.customerId,
        departmentName: order.departmentName,
        departmentUuidNew: order.departmentUuid,
        invoiceUuid: null,
        uuid: uuidGen(),
        generalDiscount: null,
        fixedDiscount: null,
        vat: order.vat,
        originalCost: order.originalCost,
        balance:
            (order.getCalculatedRemainingBalance() -
                        returnOrdersActionProvider()
                            .totalOrdersAmount()) <=
                    0
                ? 0
                : order.getCalculatedRemainingBalance() -
                    returnOrdersActionProvider()
                        .totalOrdersAmount(),
        subStaffUuid: null,
        cartName: null,
      );

      // Built before the receipt is saved so the same lines are
      // stored in receipt.items and in product_sales.
      List<OrderItems> orderItemsTemp =
          returnOrdersActionProvider().orderListItems;

      final productSaleRecords =
          orderItemsTemp.map((record) {
            mainLocalLog(
              'Sales Record about to be Created',
            );
            return TempProductSaleRecord(
              // A delivered appointment keeps its status; a walk-in
              // starts at the service's starting status.
              serviceUuid: record.serviceUuid,
              serviceStatus:
                  record.serviceStatus ??
                  serviceStartingStatus(
                    record.serviceUuid,
                  ),
              scheduledStart: record.scheduledStart,
              scheduledEnd: record.scheduledEnd,
              assignedStaffType: record.assignedStaffType,
              assignedStaffId: record.assignedStaffId,
              assignedStaffName: record.assignedStaffName,
              orderLineUuid: record.uuid,
              isPercentageWastage:
                  record.isPercentageWastage,
              wastageAmount: record.wastageAmount,
              wastageUnitUuid: record.wastageUnitUuid,
              manageSalesWastage: record.manageSalesWastage,
              heightDimension: record.heightDimension,
              quantityType: record.quantityType,
              widthDimension: record.widthDimension,
              dimensionUnit: record.dimensionUnit,
              dimensionUnitConversion:
                  record.dimensionUnitConversion,
              priceUuid: record.priceUuid,
              pricesList: record.getPriceListFinal(),
              unitUuid: record.unitUuid,
              unitsList: record.getUnitListFinal(),
              isVoid: false,
              customPriceSet: record.customPriceSet,
              createdAt: createdAt,
              productId: 1,
              productUuid: record.productUuid,
              productName: record.productName,
              shopId: order.shopId,
              staffId: currentUser().userId!,
              staffName: serviceStaffFullName(
                returnUserProviderSingle().currentUserMain!.name,
                returnUserProviderSingle().currentUserMain!.lastName,
              ),
              // customerId: customerId,
              customerUuid: order.customerId,
              customerName: order.customerName,
              recepitId: 0,
              receiptUuid: receipt.uuid,
              quantity: record.quantity,
              revenue: record.getTotalRevenue(),
              costPrice: record.getTotalCostPrice(),
              discountedAmount: null,
              originalCost:
                  record.getTotalOriginalSellingPrice(),
              discount: record.discount,
              fixedDiscount: record.fixedDiscount,
              addToStock: false,
              departmentName:
                  record.departmentName ??
                  returnDepartmentProvider()
                      .currentDepartment()
                      ?.name,
              departmentUuid:
                  record.departmentUuid ??
                  returnDepartmentProvider()
                      .currentDepartment()
                      ?.uuid,
              uuid: uuidGen(),
              isProductManaged: record.isProductManaged,
              setTotalPrice: record.setTotalPrice,
              unit: record.getUnit(),
              useWholeSalePrice: record.useWholeSalePrice,
              useGroupQuantity: record.useGroupQuantity,
              qttyPerGroup: record.qttyPerGroup,
              // orderUuid: order.uuid,
            );
          }).toList();
      receipt.items = productSaleRecords;

      await mainLocalLog('Checkout Started');
      var res = await returnReceiptProviderSingle()
          .createReceipt(receipt);
      if (res != null) {
        await mainLocalLog('Receipt Created');

        await mainLocalLog(
          'Creating Record Sales About to Start',
        );
        // await returnReceiptProviderSingle()
        //     .createProductSaleRecord(
        //       records: productSaleRecords,
        //       isPartPayment: false,
        //     );
        await mainLocalLog('Sales Record Inserted');
        var newOrder = order.copyWith(
          orderItems:
              order.orderItems
                  .map((item) => item.copyWith())
                  .toList(),
        );

        for (var item in orderItemsTemp) {
          var itemTemp = newOrder.getOrderItem(
            newItem: item,
          );
          if (itemTemp != null) {
            itemTemp.remainingQuantity =
                (itemTemp.remainingQuantity ??
                    itemTemp.quantity) -
                itemTemp.getQuantityFromPrimaryUnits(
                  item.getActualQuantityDuringDeliveryCheckout(),
                );
            if ((itemTemp.remainingQuantity ?? 0) <= 0) {
              itemTemp.remainingQuantity = 0;
            }
          }
        }
        await updateOrder(order: newOrder);
        await returnReceiptProviderSingle()
            .loadReceiptsOffline(shopId());
        for (var item in orderItemsTemp) {
          // Service lines hold no stock.
          if (item.isServiceLine) continue;
          List<TempProductClass> products =
              returnData().productListMain
                  .where(
                    (it) => it.uuid == item.productUuid,
                  )
                  .toList();
          if (products.isNotEmpty) {
            var productTemp = products.first;
            var product = productTemp.copyWith();
            if (item.isProductManaged ?? false) {
              final oldQuantity =
                  product.getActualQuantity() ?? 0;
              final quantityChange =
                  item.getStockQuantity();
              // Stock math is in area for 2D items; store the
              // result back as a sheet count.
              product.quantity = product
                  .quantityAfterRemoving(quantityChange);
              final newQuantity =
                  product.getActualQuantity() ?? 0;
              final primaryUnit = product.getPrimaryUnit();
              final primaryUnitConversion =
                  primaryUnit.conversion;
              final unitName = item.historyUnit(
                product: product,
              );
              ItemHistory itemHistory = ItemHistory(
                event: ItemHistoryEventClass.delivered,
                isManaged: item.isProductManaged ?? false,
                source: ItemHistoryEventClass.productSource,
                destination:
                    ItemHistoryEventClass.orderDestination,
                shopId: shopId(),
                desc:
                    '${formatDimension(item.historyQuantityChange())} $unitName of This Item was Delivered. Receipt Id: #${returnOnlyDigits(receipt.uuid ?? '')}... Order Id: #${returnOnlyDigits(order.uuid ?? '')}',
                isIncreased: false,
                title: 'Order Item Delivered',
                quantityChange:
                    -item.historyQuantityChange(),
                oldValue: formatLargeNumberDouble(
                  oldQuantity / primaryUnitConversion,
                ),
                newValue: formatLargeNumberDouble(
                  newQuantity / primaryUnitConversion,
                ),
                unit: unitName,
                primaryUnit: primaryUnit.name,
              );
              await returnData().updateProduct(
                itemHistory: itemHistory,
                includeQuantity: false,
                product: product,
                isQuantityUpdate: true,
                quantityChange:
                    quantityChange /
                    product.dimensionArea(),
                isMultipleUpdate: true,
                isIncrement: false,
              );
            } else {
              final primaryUnit = product.getPrimaryUnit();
              final primaryUnitConversion =
                  primaryUnit.conversion;
              final stockQuantity =
                  product.getActualQuantity() ?? 0;
              final unitName = item.historyUnit(
                product: product,
              );
              ItemHistory itemHistory = ItemHistory(
                event: ItemHistoryEventClass.delivered,
                isManaged: item.isProductManaged ?? false,
                source: ItemHistoryEventClass.productSource,
                destination:
                    ItemHistoryEventClass.orderDestination,
                desc:
                    '${formatDimension(item.historyQuantityChange())} $unitName of This Item was Delivered, but Not Deducted Because Item is Not Managed. Receipt Id: #${returnOnlyDigits(receipt.uuid ?? '')}... Order Id: #${returnOnlyDigits(order.uuid ?? '')}',
                shopId: shopId(),
                isIncreased: false,
                oldValue: formatLargeNumberDouble(
                  stockQuantity / primaryUnitConversion,
                ),
                newValue: formatLargeNumberDouble(
                  stockQuantity / primaryUnitConversion,
                ),
                unit: unitName,
                primaryUnit: primaryUnit.name,
                title: 'Order Item Delivered (Unmanaged)',
                quantityChange: 0,
              );
              itemHistory.itemName = product.name;
              itemHistory.itemUuid = product.uuid;
              await returnItemHistoryProvider()
                  .createItemHistory(itemHistory);
            }
          }
        }
        returnData().syncData();
        await mainLocalLog(
          'Context is Not Mounted So Offline Data Cannot Be Synchronized',
        );
        notifyListeners();
        returnOrdersActionProvider().clearAll();
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) {
              return ReceiptPage(
                response: CheckoutResponse(receipt: res),
                isMain: false,
              );
            },
          ),
        ).then((_) {
          Navigator.of(context).pop();
        });
      } else {
        await mainLocalLog(
          'Failed to Create Receipt From Order',
        );
        showDialog(
          // ignore: use_build_context_synchronously
          context: context,
          builder: (errorContext) {
            return InfoAlert(
              theme: returnTheme(context, listen: false),
              message:
                  'An Error Occoured While Performing This Operation. Please Try again Later.',
              title: 'An Error Occoured',
            );
          },
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Error Converting Delivery Items to Cart Item For Delivery Receipt Creating: ${e.toString()}',
      );
    }
  }

  //
  //
  //
  //
  //

  Future<int> deleteDeliveryReceipt({
    required TempMainReceipt receipt,
    required List<TempProductSaleRecord> records,
    required String? orderUuid,
  }) async {
    try {
      Orders? orderToUpdate;
      if (orderUuid == null) {
        await mainLocalLog(
          'Skipping order quantity restoration: delivery receipt has no order UUID.',
        );
      } else {
        final matchingOrders =
            orders
                .where((item) => item.uuid == orderUuid)
                .toList();
        if (matchingOrders.length == 1) {
          orderToUpdate = matchingOrders.first;
        } else {
          await mainLocalLog(
            'Skipping order quantity restoration: expected one matching order, found ${matchingOrders.length}.',
          );
        }
      }

      Orders? updatedOrder;
      bool orderQuantitiesUpdated = false;
      if (orderToUpdate != null) {
        updatedOrder = orderToUpdate.copyWith(
          orderItems:
              orderToUpdate.orderItems
                  .map((item) => item.copyWith())
                  .toList(),
        );
        bool restoredAnyQuantity = false;

        for (final record in records) {
          // The order line it was delivered from; receipts saved
          // before orderLineUuid match by product, as before.
          final ownLine =
              updatedOrder.orderItems
                  .where(
                    (item) =>
                        item.uuid == record.orderLineUuid,
                  )
                  .toList();
          final matchingLines =
              ownLine.isNotEmpty
                  ? ownLine
                  : updatedOrder.orderItems
                      .where(
                        (item) =>
                            item.productUuid ==
                            record.productUuid,
                      )
                      .toList();
          if (matchingLines.length != 1) {
            await mainLocalLog(
              'Skipping order quantity restoration for ${record.productName}: '
              'expected one matching order line, found ${matchingLines.length}.',
            );
            continue;
          }

          final orderLine = updatedOrder.getOrderItem(
            newItem: matchingLines.first,
          );
          if (orderLine == null) {
            await mainLocalLog(
              'Skipping order quantity restoration for ${record.productName}: '
              'the matching order line could not be loaded.',
            );
            continue;
          }

          try {
            final deliveredInOrderUnit = orderLine
                .getQuantityFromPrimaryUnits(
                  record.getActualQuantity(),
                );
            final restoredQuantity =
                (orderLine.remainingQuantity ??
                    orderLine.quantity) +
                deliveredInOrderUnit;
            orderLine.remainingQuantity =
                restoredQuantity > orderLine.quantity
                    ? orderLine.quantity
                    : restoredQuantity;
            restoredAnyQuantity = true;
          } catch (e) {
            await mainLocalLog(
              'Skipping order quantity restoration for ${record.productName}: ${e.toString()}',
            );
          }
        }

        if (restoredAnyQuantity) {
          final orderUpdateResult = await updateOrder(
            order: updatedOrder,
          );
          orderQuantitiesUpdated = orderUpdateResult == 1;
          if (!orderQuantitiesUpdated) {
            await mainLocalLog(
              'Order quantities could not be restored for delivery receipt ${receipt.uuid}; continuing with receipt deletion.',
            );
          }
        }
      }

      final deleteResult =
          await returnReceiptProviderSingle().deleteReceipt(
            receipt,
            records.map((rec) => rec.productName).toList(),
          );
      if (deleteResult != 1) {
        if (orderQuantitiesUpdated &&
            orderToUpdate != null) {
          final rollbackResult = await updateOrder(
            order: orderToUpdate.copyWith(
              orderItems:
                  orderToUpdate.orderItems
                      .map((item) => item.copyWith())
                      .toList(),
            ),
          );
          if (rollbackResult != 1) {
            await mainLocalLog(
              'Receipt deletion failed and the restored order quantities could not be rolled back.',
            );
          }
        }
        return deleteResult;
      }
      syncData();

      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Deleting Delivery Receipt: ${e.toString()}',
      );
      return 0;
    }
  }

  //
  //
  //
  //
  //

  final List<OrderItems> _orderItems = [];
  List<OrderItems> get orderItems => _orderItems;

  List<Orders> departmentOrders() {
    return orders.where((cat) {
      return returnDepartmentProvider()
          .matchesCurrentDepartment(
            departmentUuid: cat.departmentUuid,
          );
    }).toList();
  }

  List<Orders> returnAllOrSetDateOrders() {
    if (dateSet == null &&
        rangeEndDate == null &&
        rangeStartDate == null) {
      return departmentOrders();
    } else {
      return returnOrdersByDayOrWeekAll();
    }
  }

  List<Orders> returnUnpaidOrders() {
    return returnOrdersByDayOrWeekAll()
        .where(
          (order) =>
              (order.total ?? 0) ==
              order.getCalculatedRemainingBalance(),
        )
        .toList();
  }

  List<Orders> returnPartiallyPaidOrders() {
    return returnOrdersByDayOrWeekAll()
        .where(
          (order) =>
              order.getCalculatedRemainingBalance() != 0 &&
              (order.total ?? 0) >
                  order.getCalculatedRemainingBalance(),
        )
        .toList();
  }

  List<Orders> returnPaidOrders() {
    return returnOrdersByDayOrWeekAll()
        .where(
          (order) =>
              order.getCalculatedRemainingBalance() == 0,
        )
        .toList();
  }

  int orderPaymentStatusIndex = 0;

  void selectPaymentStatus(int index) {
    orderPaymentStatusIndex = index;
    notifyListeners();
  }

  List<Orders> returnOrdersBasedOnPaymentStatus() {
    if (rangeStartDate != null) {
      return departmentOrders().where((order) {
        final created = order.createdAt.toLocal();
        return !created.isBefore(
              fourAm(rangeStartDate ?? DateTime.now()),
            ) &&
            !created.isAfter(
              fourAmNextDay(rangeEndDate ?? DateTime.now()),
            );
      }).toList();
    }

    if (dateSet != null) {
      return departmentOrders().where((order) {
        final created = order.createdAt.toLocal();
        final inRange =
            !created.isBefore(
              fourAm(dateSet ?? DateTime.now()),
            ) &&
            !created.isAfter(
              fourAmNextDay(dateSet ?? DateTime.now()),
            );

        return inRange;
      }).toList();
    }
    return departmentOrders();
  }

  List<Orders> returnOrdersByDayOrWeekAll() {
    if (orderPaymentStatusIndex == 0) {
      return returnOrdersBasedOnPaymentStatus()
          .where(
            (order) =>
                (order.total ?? 0) ==
                order.getCalculatedRemainingBalance(),
          )
          .toList();
    } else if (orderPaymentStatusIndex == 1) {
      return returnOrdersBasedOnPaymentStatus()
          .where(
            (order) =>
                order.getCalculatedRemainingBalance() == 0,
          )
          .toList();
    } else if (orderPaymentStatusIndex == 2) {
      return returnOrdersBasedOnPaymentStatus()
          .where(
            (order) =>
                order.getCalculatedRemainingBalance() !=
                    0 &&
                (order.total ?? 0) >
                    order.getCalculatedRemainingBalance(),
          )
          .toList();
    } else {
      return returnOrdersBasedOnPaymentStatus().toList();
    }
  }

  double getTotalRevenueForSelectedDayAll({
    String? staffId,
    String? customerId,
    String? subStaffId,
  }) {
    double tempTotalRevenue = 0;

    for (var order
        in (staffId != null
            ? returnOrdersByDayOrWeekAll().where(
              (rec) => rec.staffId == staffId,
            )
            : subStaffId != null
            ? returnOrdersByDayOrWeekAll().where(
              (rec) => rec.subStaffUuid == subStaffId,
            )
            : customerId != null
            ? returnOrdersByDayOrWeekAll().where(
              (rec) => rec.customerId == customerId,
            )
            : returnOrdersByDayOrWeekAll())) {
      tempTotalRevenue +=
          order.getCalculatedRemainingBalance();
    }

    return tempTotalRevenue;
  }
  //
  //
  //
  //

  double getTotalMainRevenueOrder({required Orders order}) {
    var total = ((order.total ?? 0));

    return total;
  }

  double getAmountPaid({required Orders order}) {
    double tempValue = 0;
    List<TempMainReceipt> receiptsTemp =
        returnReceiptProviderSingle().receipts
            .where((rec) => rec.orderUuid == order.uuid)
            .toList();
    for (var val in receiptsTemp) {
      tempValue +=
          (val.bank +
              val.cashAlt +
              (val.customerAccount ?? 0));
    }
    return tempValue;
  }

  // double getBalance({required Orders order}) {
  //   return order.getCalculatedRemainingBalance();
  // }

  double getDiscountAmountForOrder(Orders order) {
    final sub = getOriginalCostOrder(order);
    if (sub <= 0) return 0;
    double raw;
    if (order.fixedDiscount != null) {
      raw = order.chargedFixedDiscount ?? 0;
    } else if (order.generalDiscount != null) {
      final pct = (order.generalDiscount ?? 0).clamp(0.0, 100.0);
      raw = sub * (pct / 100);
    } else {
      raw = 0;
    }
    return raw.clamp(0.0, sub);
  }

  List<OrderItems> returnOrderItemsByDayOrWeek() {
    if (rangeStartDate != null) {
      if (authorization(
        authorized:
            Authorizations().viewAllTransactionRecords,
      )) {
        return orderItems.where((record) {
          final created = record.createdAt.toLocal();
          return !created.isBefore(
                fourAm(rangeStartDate!),
              ) &&
              created.isBefore(
                fourAmNextDay(
                  rangeEndDate ??
                      resolveBusinessDate(DateTime.now()),
                ),
              );
        }).toList();
      } else {
        return orderItems.where((record) {
          final created = record.createdAt.toLocal();
          return !created.isBefore(
                fourAm(rangeStartDate!),
              ) &&
              created.isBefore(
                fourAmNextDay(
                  rangeEndDate ??
                      resolveBusinessDate(DateTime.now()),
                ),
              ) &&
              record.staffId == currentUser().userId;
        }).toList();
      }
    }

    var currentDate = dateSet ?? DateTime.now();
    if (authorization(
      authorized:
          Authorizations().viewAllTransactionRecords,
    )) {
      return orderItems
          .where(
            (record) =>
                !record.createdAt.isBefore(
                  fourAm(currentDate),
                ) &&
                !record.createdAt.isAfter(
                  fourAmNextDay(currentDate),
                ),
          )
          .toList();
    } else {
      return orderItems
          .where(
            (record) =>
                !record.createdAt.isBefore(
                  fourAm(currentDate),
                ) &&
                !record.createdAt.isAfter(
                  fourAmNextDay(currentDate),
                ) &&
                record.staffId == currentUser().userId,
          )
          .toList();
    }
  }

  //
  //
  //

  double getTotalRevenueForSelectedDay() {
    double tempTotalRevenue = 0;

    for (var order in returnOrdersByDayOrWeekAll()) {
      tempTotalRevenue += getTotalMainRevenueOrder(
        order: order,
      );
    }

    return tempTotalRevenue;
  }

  //
  //
  //

  double getVATForOrder(Orders order) {
    final rate = order.vat ?? 0;
    if (rate <= 0) return 0.0;
    final subtotal = getOriginalCostOrder(order);
    double discount = getDiscountAmountForOrder(order);
    if (discount <= 0) {
      discount = order.orderItems.fold<double>(
        0.0,
        (sum, item) =>
            sum + (item.discountedAmount ?? 0) * item.chargedShare,
      );
    }
    final taxableBase = (subtotal - discount).clamp(0.0, double.infinity);
    return taxableBase * (rate / 100.0);
  }

  double getOriginalCostOrder(Orders order) {
    return order.originalCost ?? 0;
  }

  // double getTotalMainRevenueOrder(Orders order) {
  //   return order.total ?? 0;
  // }

  String unitText({required OrderItems record}) {
    if (record.useGroupQuantity == true) {
      return record.groupUnit ?? 'Group(s)';
    } else {
      return record.unit ?? 'Unit(s)';
    }
  }

  //
  //
  //
  //
  //
  //
  //
}
