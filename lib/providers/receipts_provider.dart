import 'package:data_table_2/data_table_2.dart';
import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_customer_account_receipts/customer_account_receipts.dart';
import 'package:stockall/classes/temp_main_receipt/receipt_queue_rules.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_main_receipt/unsynced/created_receipts/created_receipts.dart';
import 'package:stockall/classes/temp_main_receipt/unsynced/deleted_customers/deleted_receipts.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/local_database/customer_account_receipts/customer_account_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/created/created_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/deleted/deleted_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/rejected/rejected_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/updated/updated_receipts_func.dart';
import 'package:stockall/local_database/product_record_func.dart/product_record_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/general_report/class/general_report_class.dart';
import 'package:stockall/pages/report/sales_report_/receipt_sales_report/platforms/receipt_sales_report_desktop.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/navigation_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// // //

// // // //

// I WANT TO START WORKING ON THE INVOICE

// ///////

class ReceiptsProvider extends ChangeNotifier {
  static final ReceiptsProvider _instance =
      ReceiptsProvider._internal();
  factory ReceiptsProvider() => _instance;
  ReceiptsProvider._internal();
  bool isLoading = false;
  void toggleIsLoading(bool value) {
    isLoading = value;
    mainLocalLog(
      'Receipt is ${value ? 'Loading on' : 'Loading Off'}',
    );
    notifyListeners();
  }
  //
  //
  //

  final SupabaseClient supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity =
      ConnectivityProvider();
  List<TempMainReceipt> _receipts = [];
  List<TempMainReceipt> get receipts => _receipts;
  final Set<String> _fetchedDateKeys = {};
  int? _fetchedShopId;

  String _dateKey(DateTime d) =>
      '${d.year}-${d.month}-${d.day}';

  bool _isRangeFetched(
    int shopId,
    DateTime start,
    DateTime end,
  ) {
    if (_fetchedShopId != shopId) return false;
    var cursor = DateTime(
      start.year,
      start.month,
      start.day,
    );
    final last = DateTime(end.year, end.month, end.day);
    while (!cursor.isAfter(last)) {
      if (!_fetchedDateKeys.contains(_dateKey(cursor)))
        return false;
      cursor = cursor.add(const Duration(days: 1));
    }
    return true;
  }

  void _markRangeFetched(
    int shopId,
    DateTime start,
    DateTime end,
  ) {
    if (_fetchedShopId != shopId) {
      _fetchedDateKeys.clear();
      _fetchedShopId = shopId;
    }
    var cursor = DateTime(
      start.year,
      start.month,
      start.day,
    );
    final last = DateTime(end.year, end.month, end.day);
    while (!cursor.isAfter(last)) {
      _fetchedDateKeys.add(_dateKey(cursor));
      cursor = cursor.add(const Duration(days: 1));
    }
  }

  void clearReceipts() {
    _receipts.clear();
    _fetchedDateKeys.clear();
    _fetchedShopId = null;
    mainLocalLog('Receipts Cleared');
    notifyListeners();
  }

  bool isLoaded = false;
  void load(bool value) {
    isLoaded = value;
    mainLocalLog(
      value == true
          ? 'Receipts Loaded is now true'
          : 'Receipts Loaded is now false',
    );
    notifyListeners();
  }

  // CREATE a new receipt
  Future<TempMainReceipt?> createReceipt(
    TempMainReceipt receipt,
  ) async {
    try {
      await mainLocalLog('Inner Receipt Creation Started');
      // A sale from a booking is stamped with its own type (Room Booking
      // Orders or Extra Service Orders).
      receipt.sessionUuid ??= returnBusinessSessionProviderSingle()
          .activeSessionUuidForNewRecord(
            receiptSessionRecordType(receipt),
            receipt.departmentUuidNew,
          );
      var barcode = returnOnlyDigits(uuidGen());
      receipt.barcode = barcode;
      await MainReceiptFunc().createReceipt(receipt);
      await CreatedReceiptsFunc().createReceipts(
        CreatedReceipts(receipt: receipt),
      );
      notifyListeners();
      if (receipt.customerUuid != null) {
        if (returnShopProvider()
                    .userShop()
                    ?.manageCustomerReward ==
                true &&
            !receipt.isInvoice &&
            receipt.invoiceUuid == null &&
            // Customer rewards are off for booking receipts.
            !receipt.isBookingReceipt) {
          CustomerAccountReceipts customerAccountReceipt =
              CustomerAccountReceipts(
                receiptUuid: receipt.uuid,
                isBalance: false,
                isAdd: true,
                amount: receipt.getCustomerReward(),
                customerName: receipt.customerName,
                customerUuid: receipt.customerUuid,
              );
          await returnCustomerAccountReceiptsProvider()
              .createCustomerAccountReceipts(
                customerAccountReceipt:
                    customerAccountReceipt,
              );
        }

        if (returnShopProvider()
                    .userShop()
                    ?.manageCustomerAccount ==
                true &&
            (receipt.customerAccount ?? 0) > 0) {
          CustomerAccountReceipts customerAccountReceipt =
              CustomerAccountReceipts(
                receiptUuid: receipt.uuid,
                isBalance: true,
                isAdd: false,
                amount: receipt.customerAccount ?? 0,
                customerName: receipt.customerName,
                customerUuid: receipt.customerUuid,
              );
          await returnCustomerAccountReceiptsProvider()
              .createCustomerAccountReceipts(
                customerAccountReceipt:
                    customerAccountReceipt,
              );
        }
      }

      return receipt;
    } catch (e) {
      await mainLocalLog(
        'Error Creating Receipt: ${e.toString()}',
      );
      return null;
    }
    // }
  }

  // UPDATE an existing receipt
  // [refreshCustomerAccounts] false skips redoing the receipt's
  // customer reward and account entries (a service status change).
  Future<TempMainReceipt?> updateReceipt(
    TempMainReceipt receipt, {
    bool refreshCustomerAccounts = true,
  }) async {
    try {
      await mainLocalLog('Inner Receipt Update Started');
      await MainReceiptFunc().createReceipt(receipt);
      var containsCreated =
          CreatedReceiptsFunc()
              .getReceipts()
              .where(
                (rec) => rec.receipt.uuid == receipt.uuid,
              )
              .toList();
      if (containsCreated.isNotEmpty) {
        await CreatedReceiptsFunc().createReceipts(
          CreatedReceipts(receipt: receipt),
        );
      } else {
        await UpdatedReceiptsFunc().createUpdatedReceipt(
          receipt.uuid!,
        );
      }

      if (refreshCustomerAccounts) {
        // Re-evaluate customer rewards & accounts:
        List<CustomerAccountReceipts> accountReceipts =
            returnCustomerAccountReceiptsProvider()
                .customerAccountReceipts
                .where(
                  (item) => item.receiptUuid == receipt.uuid,
                )
                .toList();
        if (accountReceipts.isEmpty) {
          accountReceipts =
              CustomerAccountReceiptsFunc()
                  .getCustomerAccountReceipts()
                  .where(
                    (item) =>
                        item.receiptUuid == receipt.uuid,
                  )
                  .toList();
        }
        final prevReceipt =
            receipt.uuid != null
                ? MainReceiptFunc().getSingleReceipt(
                  uuid: receipt.uuid!,
                )
                : null;
        final prevRewardEntry =
            accountReceipts
                .where((r) => r.isBalance == false)
                .firstOrNull;
        if (accountReceipts.isNotEmpty) {
          await returnCustomerAccountReceiptsProvider()
              .deleteCustomerAccountReceipts(
                customerReceipts: accountReceipts,
                updateCustomerBalance: true,
              );
        }

        if (receipt.customerUuid != null) {
          final eligibleForReward =
              returnShopProvider()
                      .userShop()
                      ?.manageCustomerReward ==
                  true &&
              receipt.invoiceUuid == null &&
              (!receipt.isInvoice || receipt.orderUuid != null) &&
              // Customer rewards are off for booking receipts.
              !receipt.isBookingReceipt;
          if (eligibleForReward) {
            double rewardAmount;
            if (prevRewardEntry != null) {
              final prevAmt = prevRewardEntry.amount ?? 0.0;
              final prevTotal =
                  prevReceipt?.getTotalRevenue() ?? 0.0;
              if (prevTotal > 0) {
                final originalRate = prevAmt / prevTotal;
                rewardAmount =
                    receipt.getTotalRevenue() * originalRate;
              } else {
                rewardAmount = prevAmt;
              }
            } else {
              rewardAmount = receipt.getCustomerReward();
            }
            if (rewardAmount > 0) {
              CustomerAccountReceipts customerAccountReceipt =
                  CustomerAccountReceipts(
                    receiptUuid: receipt.uuid,
                    isBalance: false,
                    isAdd: true,
                    amount: rewardAmount,
                    customerName: receipt.customerName,
                    customerUuid: receipt.customerUuid,
                  );
              await returnCustomerAccountReceiptsProvider()
                  .createCustomerAccountReceipts(
                    customerAccountReceipt:
                        customerAccountReceipt,
                  );
            }
          }

          if (returnShopProvider()
                      .userShop()
                      ?.manageCustomerAccount ==
                  true &&
              (receipt.customerAccount ?? 0) > 0) {
            CustomerAccountReceipts customerAccountReceipt =
                CustomerAccountReceipts(
                  receiptUuid: receipt.uuid,
                  isBalance: true,
                  isAdd: false,
                  amount: receipt.customerAccount ?? 0,
                  customerName: receipt.customerName,
                  customerUuid: receipt.customerUuid,
                );
            await returnCustomerAccountReceiptsProvider()
                .createCustomerAccountReceipts(
                  customerAccountReceipt:
                      customerAccountReceipt,
                );
          }
        }
      }

      await loadReceiptsOffline(receipt.shopId);
      notifyListeners();
      return receipt;
    } catch (e) {
      await mainLocalLog(
        'Error Updating Receipt: ${e.toString()}',
      );
      return null;
    }
  }

  Future<void> loadSingleReceipt({
    required String uuid,
  }) async {
    bool isOnline = await connectivity.isOnline();
    try {
      if (isOnline) {
        final data =
            await supabase
                .from('receipts')
                .select()
                .eq('uuid', uuid)
                .maybeSingle();
        if (data == null) {
          await mainLocalLog('Receipt Not Found');
          return;
        } else {
          TempMainReceipt tempMainReceipt =
              TempMainReceipt.fromJson(data);
          TempMainReceipt? existingReceipt =
              receipts
                      .where(
                        (rec) =>
                            rec.uuid ==
                            tempMainReceipt.uuid,
                      )
                      .isNotEmpty
                  ? receipts
                      .where(
                        (rec) =>
                            rec.uuid ==
                            tempMainReceipt.uuid,
                      )
                      .first
                  : null;
          if (existingReceipt != null) {
            await mainLocalLog('💖💖👏🥰Receipt Exists');
            receipts.remove(existingReceipt);
          }
          receipts.add(tempMainReceipt);
          receipts.sort(
            (a, b) => b.createdAt.compareTo(a.createdAt),
          );
          await mainLocalLog(
            '💖💖👏🥰 Single Receipt Loaded',
          );
        }
        notifyListeners();
      }
    } catch (e) {
      await mainLocalLog(
        'Error Fetching Single Receipt: ${e.toString()}',
      );
    }
  }

  /// Fetches receipts from Supabase linked to any of [invoiceUuids] that are
  /// not already present in [_receipts], avoiding duplicate fetches.
  Future<void> loadReceiptsForInvoices(
    List<String> invoiceUuids,
  ) async {
    final uniqueInvoiceUuids =
        invoiceUuids.where((u) => u.isNotEmpty).toSet().toList();
    if (uniqueInvoiceUuids.isEmpty) return;

    bool isOnline = await connectivity.isOnline();
    if (!isOnline) return;

    try {
      final deletedReceiptUuids =
          DeletedReceiptsFunc()
              .getReceiptIds()
              .map((e) => e.receiptUuid)
              .toSet();

      final List<TempMainReceipt> newlyFetched = [];
      const int chunkSize = 50;

      for (var i = 0; i < uniqueInvoiceUuids.length; i += chunkSize) {
        final batch = uniqueInvoiceUuids.sublist(
          i,
          i + chunkSize > uniqueInvoiceUuids.length
              ? uniqueInvoiceUuids.length
              : i + chunkSize,
        );
        final batchSet = batch.toSet();

        final existingUuidSet =
            _receipts
                .where(
                  (rec) =>
                      rec.invoiceUuid != null &&
                      batchSet.contains(rec.invoiceUuid),
                )
                .map((rec) => rec.uuid)
                .whereType<String>()
                .where((u) => u.isNotEmpty)
                .toSet();
        final existingUuids = existingUuidSet.toList();

        var query =
            batch.length == 1
                ? supabase
                    .from('receipts')
                    .select()
                    .eq('invoice_uuid', batch.first)
                : supabase
                    .from('receipts')
                    .select()
                    .inFilter('invoice_uuid', batch);

        if (existingUuids.isNotEmpty && existingUuids.length <= 50) {
          query = query.not('uuid', 'in', existingUuids);
        }

        final data = await query;
        final fetched =
            (data as List)
                .map((json) => TempMainReceipt.fromJson(json))
                .where(
                  (rec) =>
                      rec.uuid != null &&
                      !existingUuidSet.contains(rec.uuid) &&
                      !deletedReceiptUuids.contains(rec.uuid),
                )
                .toList();
        newlyFetched.addAll(fetched);
      }

      if (newlyFetched.isEmpty) return;

      final fetchedUuids = newlyFetched.map((e) => e.uuid).toSet();
      _receipts.removeWhere((rec) => fetchedUuids.contains(rec.uuid));
      _receipts.addAll(newlyFetched);
      _receipts.sort(
        (a, b) => b.createdAt.compareTo(a.createdAt),
      );
      await MainReceiptFunc().insertAllReceipts(_receipts);
      await mainLocalLog(
        'Loaded ${newlyFetched.length} missing receipt(s) for invoice(s)',
      );
      notifyListeners();
      returnInvoicesProvider().notifyInvoiceListeners();
    } catch (e) {
      await mainLocalLog(
        'Error Fetching Receipts For Invoices: ${e.toString()}',
      );
    }
  }

  /// Fetches any payment/delivery receipts belonging to [orderUuids] that are
  /// not already loaded in memory, so order balances/statuses reflect all
  /// historical delivery receipts across days.
  Future<void> loadReceiptsForOrders(List<String> orderUuids) async {
    final uniqueOrderUuids =
        orderUuids.where((u) => u.isNotEmpty).toSet().toList();
    if (uniqueOrderUuids.isEmpty) return;

    final isOnline = await connectivity.isOnline();
    if (!isOnline) return;

    final deletedReceiptUuids =
        DeletedReceiptsFunc()
            .getReceiptIds()
            .map((e) => e.receiptUuid)
            .toSet();

    try {
      const chunkSize = 50;
      final newlyFetched = <TempMainReceipt>[];

      for (var i = 0; i < uniqueOrderUuids.length; i += chunkSize) {
        final batch = uniqueOrderUuids.sublist(
          i,
          i + chunkSize > uniqueOrderUuids.length
              ? uniqueOrderUuids.length
              : i + chunkSize,
        );
        final batchSet = batch.toSet();
        final existingUuids =
            _receipts
                .where(
                  (rec) =>
                      rec.orderUuid != null &&
                      batchSet.contains(rec.orderUuid),
                )
                .map((rec) => rec.uuid)
                .whereType<String>()
                .where((u) => u.isNotEmpty)
                .toSet()
                .toList();

        const int pageSize = 1000;
        int offset = 0;
        while (true) {
          var query =
              batch.length == 1
                  ? supabase
                      .from('receipts')
                      .select()
                      .eq('order_uuid', batch.first)
                  : supabase
                      .from('receipts')
                      .select()
                      .inFilter('order_uuid', batch);
          if (existingUuids.isNotEmpty) {
            query = query.not('uuid', 'in', existingUuids);
          }
          final page = await query
              .order('created_at', ascending: false)
              .range(offset, offset + pageSize - 1);
          final fetched =
              (page as List)
                  .map((json) => TempMainReceipt.fromJson(json))
                  .where(
                    (rec) =>
                        rec.uuid != null &&
                        !deletedReceiptUuids.contains(rec.uuid),
                  )
                  .toList();
          newlyFetched.addAll(fetched);
          if (page.length < pageSize) break;
          offset += pageSize;
        }
      }

      if (newlyFetched.isEmpty) return;

      final fetchedUuids = newlyFetched.map((e) => e.uuid).toSet();
      _receipts.removeWhere((rec) => fetchedUuids.contains(rec.uuid));
      _receipts.addAll(newlyFetched);
      _receipts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      await MainReceiptFunc().insertAllReceipts(_receipts);
      await mainLocalLog(
        'Loaded ${newlyFetched.length} missing receipt(s) for order(s)',
      );
      notifyListeners();
    } catch (e) {
      await mainLocalLog(
        'Error Fetching Receipts For Orders: ${e.toString()}',
      );
    }
  }

  //
  // Receipts the server rejected with a CHECK constraint (23514). They
  // stay in the created queue and are retried on every sync.
  //

  // Rejected receipts still waiting to upload (the stored ids are
  // matched against the queue, so uploaded or deleted ones drop out).
  List<TempMainReceipt> rejectedReceipts() {
    final rejected = RejectedReceiptsFunc().getAll();
    if (rejected.isEmpty) return [];
    return CreatedReceiptsFunc()
        .getReceipts()
        .map((c) => c.receipt)
        .where((r) => r.uuid != null && rejected.contains(r.uuid))
        .toList();
  }

  bool canPullFromServer() {
    return canPullReceipts(
      queuedCreatedUuids: CreatedReceiptsFunc().getReceipts().map(
        (c) => c.receipt.uuid,
      ),
      queuedUpdatedCount: UpdatedReceiptsFunc().getReceiptIds().length,
      queuedDeletedCount: DeletedReceiptsFunc().getReceiptIds().length,
      isSyncing: returnData().isSyncing,
      rejectedUuids: RejectedReceiptsFunc().getAll(),
    );
  }

  // Shown wherever the user is when a sync gets a new rejection; the
  // dashboard banner (RejectedReceiptsBanner) stays while any remain.
  void _warnRejected(int count) {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 8),
        content: Text(
          '${count == 1 ? 'A receipt was' : '$count receipts were'} rejected by the server. ${count == 1 ? 'It is' : 'They are'} kept on this device and will be sent again on the next sync.',
        ),
      ),
    );
  }

  // READ receipts for a shop (defaults to current business day; fetches older ranges on demand)
  Future<List<TempMainReceipt>> loadReceipts(
    int shopId, {
    bool forceRefresh = false,
    bool fetchAll = false,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    await loadReceiptsOffline(shopId);
    final effectiveStart =
        startDate ??
        rangeStartDate ??
        dateSet ??
        resolveBusinessDate(DateTime.now());
    final effectiveEnd =
        endDate ??
        rangeEndDate ??
        dateSet ??
        effectiveStart;
    final windowStart = fourAm(effectiveStart);
    final windowEnd = fourAmNextDay(effectiveEnd);

    bool isOnline = await connectivity.isOnline();
    List<Map<String, dynamic>> tempList = [];
    // Pulls when nothing is waiting to upload, or when the only receipts
    // waiting are ones the server rejected (23514): those are put back
    // after the pull (keepQueuedReceipts), never overwritten or removed.
    if (isOnline && canPullFromServer()) {
      if (!forceRefresh &&
          !fetchAll &&
          _isRangeFetched(
            shopId,
            effectiveStart,
            effectiveEnd,
          )) {
        return _receipts;
      }
      try {
        const int pageSize = 1000;
        int offset = 0;
        while (true) {
          var pageQuery = supabase
              .from('receipts')
              .select()
              .eq('shop_id', shopId);
          if (!fetchAll) {
            pageQuery = pageQuery
                .gte(
                  'created_at',
                  windowStart.toUtc().toIso8601String(),
                )
                .lt(
                  'created_at',
                  windowEnd.toUtc().toIso8601String(),
                );
          }
          final page = await pageQuery
              .order('created_at', ascending: false)
              .range(offset, offset + pageSize - 1);
          tempList.addAll(page);
          if (page.length < pageSize) break;
          offset += pageSize;
        }
        await mainLocalLog(
          'Receipts Gotten ${tempList.length}',
        );

        final deletedReceiptUuids =
            DeletedReceiptsFunc()
                .getReceiptIds()
                .map((e) => e.receiptUuid)
                .toSet();

        final fetched =
            (tempList as List)
                .map(
                  (json) => TempMainReceipt.fromJson(json),
                )
                .where(
                  (rec) =>
                      rec.uuid != null &&
                      !deletedReceiptUuids.contains(
                        rec.uuid,
                      ),
                )
                .toList();

        if (fetchAll) {
          _receipts = fetched;
        } else {
          final fetchedUuids =
              fetched.map((e) => e.uuid).toSet();
          final outsideWindow =
              _receipts.where((rec) {
                if (fetchedUuids.contains(rec.uuid)) {
                  return false;
                }
                final inWindow =
                    !rec.createdAt.isBefore(windowStart) &&
                    rec.createdAt.isBefore(windowEnd);
                return !inWindow;
              }).toList();
          _receipts = [...fetched, ...outsideWindow]..sort(
            (a, b) => b.createdAt.compareTo(a.createdAt),
          );
          _markRangeFetched(
            shopId,
            effectiveStart,
            effectiveEnd,
          );
        }

        // insertAllReceipts replaces the whole box, so every receipt
        // still waiting to upload goes back in with this device's copy.
        _receipts = keepQueuedReceipts(
          pulled: _receipts,
          local: MainReceiptFunc().getReceipts(),
          queued:
              CreatedReceiptsFunc()
                  .getReceipts()
                  .map((c) => c.receipt)
                  .toList(),
          shopId: shopId,
        );
        await MainReceiptFunc().insertAllReceipts(
          _receipts,
        );
        await mainLocalLog('Loaded');
        await returnInvoicesProvider().loadInvoices(
          shopId,
          startDate: startDate,
          endDate: endDate,
        );
        final dataProvider = returnData();
        if (dataProvider.productListMain.isNotEmpty) {
          await dataProvider.syncProductsIncremental();
        } else {
          await dataProvider.getProducts(
            returnShopProvider().userShop()!.shopId!,
          );
        }
        await loadProductSalesRecord(
          returnShopProvider().userShop()!.shopId!,
        );
        notifyListeners();
      } catch (e) {
        await mainLocalLog(
          'Error Getting Receipts: ${e.toString()}',
        );
        return _receipts;
      }
    } else {
      _receipts =
          MainReceiptFunc()
              .getReceipts()
              .where((r) => r.shopId == shopId)
              .toList();
      await mainLocalLog('Offline Receipts Gotten');
      await returnInvoicesProvider().loadInvoices(
        returnShopProvider().userShop()!.shopId!,
      );
      await returnData().getProducts(
        returnShopProvider().userShop()!.shopId!,
      );
      await loadProductSalesRecord(
        returnShopProvider().userShop()!.shopId!,
      );
      notifyListeners();
    }
    notifyListeners();
    return _receipts;
  }

  Future<List<TempMainReceipt>> loadReceiptsOffline(
    int shopId,
  ) async {
    // This shop's only (receipts queued for another shop never show).
    _receipts =
        MainReceiptFunc()
            .getReceipts()
            .where((r) => r.shopId == shopId)
            .toList();
    await mainLocalLog('Offline Receipts Gotten');
    await returnInvoicesProvider().loadInvoicesOffline(
      returnShopProvider().userShop()!.shopId!,
    );
    await returnData().getProductsOffline(
      returnShopProvider().userShop()!.shopId!,
    );
    // await loadProductSalesRecordOffline(
    //   returnShopProvider().userShop()!.shopId!,
    // );
    notifyListeners();

    notifyListeners();
    return _receipts;
  }

  DateTime? dateSet;
  BusinessSession? sessionFilter;

  void setSessionFilter(BusinessSession? session) {
    sessionFilter = session;
    if (session != null) {
      dateSet = null;
      rangeStartDate = null;
      rangeEndDate = null;
      final sid = returnShopProvider().userShop()?.shopId;
      if (sid != null) {
        loadReceipts(
          sid,
          startDate: session.openedAt,
          endDate: session.closedAt ?? DateTime.now(),
        );
      }
    }
    notifyListeners();
  }

  void clearSessionFilter() {
    sessionFilter = null;
    notifyListeners();
  }

  void clearDate() {
    dateSet = null;
    rangeStartDate = null;
    rangeEndDate = null;
    sessionFilter = null;
    notifyListeners();
  }

  void setDate(DateTime date) {
    if (dateSet == null) {
      dateSet = date;
      rangeStartDate = null;
      rangeEndDate = null;
      sessionFilter = null;
      mainLocalLog('Date set: $date');
      final sid = returnShopProvider().userShop()?.shopId;
      if (sid != null &&
          !_isRangeFetched(sid, date, date)) {
        loadReceipts(sid, startDate: date, endDate: date);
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
    sessionFilter = null;
    mainLocalLog(
      'Date Range set: Start: $rangeStart End: $endOfrange ',
    );
    dateSet = null;
    final sid = returnShopProvider().userShop()?.shopId;
    if (sid != null &&
        !_isRangeFetched(sid, rangeStart, endOfrange)) {
      loadReceipts(
        sid,
        startDate: rangeStart,
        endDate: endOfrange,
      );
    }
    notifyListeners();
  }

  // DELETE a receipt
  Future<int> deleteReceipt(
    TempMainReceipt receipt,
    List<String> productNames,
  ) async {
    try {
      await mainLocalLog('Deleting Receipt Offline');
      await MainReceiptFunc().deleteReceipt(receipt.uuid!);
      var containsCreated =
          CreatedReceiptsFunc()
              .getReceipts()
              .where(
                (rec) => rec.receipt.uuid == receipt.uuid,
              )
              .toList();
      var containsUpdate = UpdatedReceiptsFunc()
          .getReceiptIds()
          .where((rec) => rec.receiptUuid == receipt.uuid!);
      if (containsCreated.isNotEmpty) {
        await CreatedReceiptsFunc().deleteReceipt(
          receipt.uuid!,
        );
        // Never uploaded: drop any server rejection kept for it.
        await RejectedReceiptsFunc().remove(receipt.uuid!);
      } else {
        await DeletedReceiptsFunc().createDeletedReceipt(
          DeletedReceipts(receiptUuid: receipt.uuid!),
        );
      }
      if (containsUpdate.isNotEmpty) {
        await UpdatedReceiptsFunc().deleteUpdatedReceipt(
          receipt.uuid!,
        );
      }
      if (receipt.invoiceUuid == null) {
        await ProductRecordFunc().deleteRecordsInReceipt(
          receipt: receipt,
        );
      }
      // }
      if (productNames.isNotEmpty) {
        await returnEventsLogProvider().createLog(
          returnEventsLogProvider().receiptAdapter(
            receipt,
            productNames,
            3,
          ),
        );
      }
      List<CustomerAccountReceipts> accountReceipts =
          returnCustomerAccountReceiptsProvider()
              .customerAccountReceipts
              .where(
                (item) => item.receiptUuid == receipt.uuid,
              )
              .toList();
      if (accountReceipts.isEmpty) {
        accountReceipts =
            CustomerAccountReceiptsFunc()
                .getCustomerAccountReceipts()
                .where(
                  (item) =>
                      item.receiptUuid == receipt.uuid,
                )
                .toList();
      }
      if (receipt.customerUuid != null &&
          accountReceipts.isNotEmpty) {
        await returnCustomerAccountReceiptsProvider()
            .deleteCustomerAccountReceipts(
              customerReceipts: accountReceipts,
              updateCustomerBalance: true,
            );
      }

      await mainLocalLog(
        '✅ Receipt and inventory successfully Delete and Updated.',
      );

      await loadReceiptsOffline(
        returnShopProvider().userShop()!.shopId!,
      );

      await mainLocalLog(
        'Totally Finished Deleting Receipt',
      );
      notifyListeners();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Deleting Receipt: ${e.toString()}',
      );
      return 0;
    }
  }

  // DELETE a receipt
  Future<void> deleteReceiptWithoutUpdatingInventory({
    required TempMainReceipt receipt,
  }) async {
    await mainLocalLog('Deleting Receipt 2');
    await mainLocalLog('Deleting Receipt Offline');
    await MainReceiptFunc().deleteReceipt(
      receipt.uuid ?? '',
    );
    var containsCreated =
        CreatedReceiptsFunc()
            .getReceipts()
            .where(
              (rec) => rec.receipt.uuid == receipt.uuid,
            )
            .toList();
    var containsUpdate = UpdatedReceiptsFunc()
        .getReceiptIds()
        .where((rec) => rec.receiptUuid == receipt.uuid);
    if (containsCreated.isNotEmpty) {
      await CreatedReceiptsFunc().deleteReceipt(
        receipt.uuid ?? '',
      );
      // Never uploaded: drop any server rejection kept for it.
      await RejectedReceiptsFunc().remove(receipt.uuid ?? '');
    } else {
      await DeletedReceiptsFunc().createDeletedReceipt(
        DeletedReceipts(receiptUuid: receipt.uuid ?? ''),
      );
    }
    if (containsUpdate.isNotEmpty) {
      await UpdatedReceiptsFunc().deleteUpdatedReceipt(
        receipt.uuid ?? '',
      );
    }
    await ProductRecordFunc()
        .deleteRecordsInReceiptWithoutUpdatingInventory(
          receipt: receipt,
        );

    List<CustomerAccountReceipts> accountReceipts =
        returnCustomerAccountReceiptsProvider()
            .customerAccountReceipts
            .where(
              (item) => item.receiptUuid == receipt.uuid,
            )
            .toList();
    if (accountReceipts.isEmpty) {
      accountReceipts =
          CustomerAccountReceiptsFunc()
              .getCustomerAccountReceipts()
              .where(
                (item) => item.receiptUuid == receipt.uuid,
              )
              .toList();
    }
    if (receipt.customerUuid != null &&
        accountReceipts.isNotEmpty) {
      await returnCustomerAccountReceiptsProvider()
          .deleteCustomerAccountReceipts(
            customerReceipts: accountReceipts,
            updateCustomerBalance: true,
          );
    }
    // }

    await mainLocalLog(
      '✅ Receipt and inventory successfully Delete and Updated.',
    );

    await loadReceiptsOffline(
      returnShopProvider().userShop()!.shopId!,
    );

    await mainLocalLog('Totally Finished Deleting Receipt');
    notifyListeners();
    returnData().syncData();
  }

  //
  //
  //
  //

  Future<void> createReceiptsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (CreatedReceiptsFunc().getReceipts().isNotEmpty &&
          isOnline) {
        List<CreatedReceipts> tempReceipts =
            CreatedReceiptsFunc().getReceipts().toList();
        // createdAt is serialized to UTC inside toJson(), so the
        // shared in-memory receipt must not be mutated here (doing so
        // made the receipt page show UTC time until it was reloaded).
        List<CreatedReceipts> newReceipts = tempReceipts;
        int count = 0;
        int newlyRejected = 0;
        for (var item in newReceipts) {
          try {
            // Insert all at once
            await supabase
                .from('receipts')
                .insert(item.receipt.toJson());
            count++;
            await CreatedReceiptsFunc().deleteReceipt(
              item.receipt.uuid!,
            );
            await RejectedReceiptsFunc().remove(item.receipt.uuid!);
          } on PostgrestException catch (e) {
            if (e.code == '23505') {
              await CreatedReceiptsFunc().deleteReceipt(
                item.receipt.uuid!,
              );
              await RejectedReceiptsFunc().remove(item.receipt.uuid!);
            } else if (e.code == '23514') {
              // A database CHECK constraint rejected it (e.g. the
              // negative amounts of a booking refund). Never dropped:
              // it stays queued and is retried on every sync.
              await mainLocalLog(
                'Receipt ${item.receipt.uuid} (type ${item.receipt.salesTypeIndex}) was rejected by a database check constraint (23514) and stays in the sync queue: ${e.message}',
              );
              if (!RejectedReceiptsFunc().contains(item.receipt.uuid!)) {
                newlyRejected++;
              }
              await RejectedReceiptsFunc().add(item.receipt.uuid!);
            }
            await mainLocalLog(
              'Error Synchronizing Receipt ${item.receipt.bank + item.receipt.cashAlt + (item.receipt.customerAccount ?? 0)}: $e',
            );
          }
        }

        await mainLocalLog(
          '$count items added successfully ✅',
        );
        if (newlyRejected > 0) _warnRejected(newlyRejected);
        notifyListeners();
        // await CreatedReceiptsFunc().clearReceipts();
        await mainLocalLog('Unsynced Receipts Cleared');
        await mainLocalLog(
          'Mounted, refreshing Receipts ✅',
        );
        await loadReceipts(
          returnShopProvider().userShop()!.shopId!,
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Receipts Insert failed ❌: $e',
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

  Future<void> deleteReceiptsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (DeletedReceiptsFunc()
              .getReceiptIds()
              .isNotEmpty &&
          isOnline) {
        final tempReceipts =
            DeletedReceiptsFunc().getReceiptIds().toList();

        for (var rec in tempReceipts) {
          try {
            await supabase
                .from('receipts')
                .delete()
                .eq('uuid', rec.receiptUuid);

            await DeletedReceiptsFunc()
                .deletedDeletedReceipts(rec.receiptUuid);
            await mainLocalLog(
              'Receipt ${rec.receiptUuid} remote deletion succeeded ✅',
            );
          } catch (e) {
            await mainLocalLog(
              'Error Syncing Deleted Receipt ${rec.receiptUuid}: ${e.toString()}',
            );
          }
        }

        if (DeletedReceiptsFunc().getReceiptIds().isEmpty) {
          await mainLocalLog(
            'All Unsynced Deleted Receipts Cleared ✅',
          );
          await loadReceipts(
            returnShopProvider().userShop()!.shopId!,
          );
        } else {
          await mainLocalLog(
            'Some deleted receipts could not be synced and remain in queue.',
          );
        }
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Receipts Delete failed ❌: $e',
      );
    }
  }
  //
  //
  //
  //
  //

  Future<void> updateReceiptsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (UpdatedReceiptsFunc()
              .getReceiptIds()
              .isNotEmpty &&
          isOnline) {
        final tempReceipts =
            UpdatedReceiptsFunc().getReceiptIds().toList();
        for (var rec in tempReceipts) {
          try {
            final localReceipt = MainReceiptFunc()
                .getSingleReceipt(uuid: rec.receiptUuid);
            if (localReceipt != null) {
              await supabase
                  .from('receipts')
                  .upsert(
                    localReceipt.toJson(),
                    onConflict: 'uuid',
                  );
            } else {
              await mainLocalLog(
                'Skipped Updated Receipt ${rec.receiptUuid}: missing locally',
              );
            }
            await UpdatedReceiptsFunc().deleteUpdatedReceipt(
              rec.receiptUuid,
            );
          } catch (e) {
            await mainLocalLog(
              'Error Syncing Updated Receipt ${rec.receiptUuid}: $e',
            );
          }
        }

        await mainLocalLog(
          '${tempReceipts.length} items processed ✅',
        );
        await mainLocalLog(
          'Mounted, refreshing Receipts ✅',
        );
        await loadReceipts(
          returnShopProvider().userShop()!.shopId!,
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Receipts Update failed ❌: $e',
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

  List<TempProductSaleRecord> _sales = [];

  List<TempProductSaleRecord> get mainSales => _sales;

  List<TempProductSaleRecord> salesReceipts() {
    return departmentReceipts()
        .expand((item) => item.getItems())
        .toList();
    // return _salesReceipts;
  }

  List<TempProductSaleRecord> getProductRecordsNoVoid() {
    return salesReceipts()
        .where((item) => item.isVoid != true)
        .toList();
  }

  List<TempProductSaleRecord> getProductRecordsVoid() {
    return salesReceipts()
        .where((item) => item.isVoid == true)
        .toList();
  }

  List<TempProductSaleRecord> salesInvoice({
    BuildContext? context,
  }) {
    return returnInvoicesProvider(
          context: context,
          listen: false,
        ).invoicesMain
        .expand((item) => item.getItems())
        .toList();
    // return _sales;
  }

  // CREATE a new product sale record
  // Future<void> createProductSaleRecord({
  //   required List<TempProductSaleRecord> records,
  //   required bool isPartPayment,
  // }) async {
  //   try {
  //     await mainLocalLog(
  //       'About to Create Product Sales Offline: ${records.length}',
  //     );
  //     var newRecords =
  //         records.map((rec) {
  //           mainLocalLog(
  //             'Record to Create: ${rec.productName}',
  //           );

  //           return rec;
  //         }).toList();
  //     if (!isPartPayment) {
  //       await ProductRecordFunc().insertSalesProductRecords(
  //         newRecords,
  //       );
  //     }
  //     List<CreatedRecords> cRecords =
  //         newRecords.map((r) {
  //           return CreatedRecords(record: r);
  //         }).toList();
  //     await CreatedRecordsFunc().insertAllRecords(cRecords);
  //     // await loadProductSalesRecordOffline(shopId());
  //     await mainLocalLog(
  //       'Finished Creating Product Sales Offline',
  //     );
  //   } catch (e) {
  //     await mainLocalLog('Error ${e.toString()}');
  //   }

  //   notifyListeners();
  // }

  // READ sales for a shop
  Future<List<TempProductSaleRecord>>
  loadProductSalesRecord(int shopId) async {
    _sales = ProductRecordFunc().getProductRecords();
    notifyListeners();
    return _sales;
  }

  Future<List<TempProductSaleRecord>>
  loadProductSalesRecordOffline(int shopId) async {
    _sales = ProductRecordFunc().getProductRecords();

    notifyListeners();
    return _sales;
  }

  // // UPDATE a sale record
  // Future<void> updateProductSaleRecord(
  //   TempProductSaleRecord record,
  //   BuildContext context,
  // ) async {
  //   // Use toJson but remove the ID because you don't update the primary key
  //   final updateData = record.toJson()..remove('uuid');

  //   await supabase
  //       .from('product_sales')
  //       .update(updateData)
  //       .eq('uuid', record.uuid!);

  //   if (context.mounted) {
  //     await loadProductSalesRecord(
  //       returnShopProvider().userShop()!.shopId!,
  //     );
  //   }
  //   notifyListeners();
  //   // }
  // }

  // // DELETE a sale record
  // Future<void> deleteProductSaleRecord(
  //   String recordUuid,
  //   BuildContext context,
  // ) async {
  //   await supabase
  //       .from('product_sales')
  //       .delete()
  //       .eq('uuid', recordUuid);
  //   // _sales.removeWhere(
  //   //   (r) => r.productRecordId == recordId,
  //   // );
  //   if (context.mounted) {
  //     loadProductSalesRecord(
  //       returnShopProvider().userShop()!.shopId!,
  //     );
  //   }
  //   notifyListeners();
  // }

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

  // Future<void> createRecordsSync() async {
  //   try {
  //     bool isOnline = await connectivity.isOnline();
  //     // Prepare batch payload
  //     if (CreatedRecordsFunc().getRecords().isNotEmpty &&
  //         isOnline) {
  //       final tempRecords =
  //           CreatedRecordsFunc().getRecords().toList();
  //       var newRecords = tempRecords.map((rec) {
  //         rec.record.createdAt =
  //             rec.record.createdAt.toUtc();
  //         return rec;
  //       });
  //       // final payload =
  //       //     newRecords
  //       //         .map((p) => p.record.toJson())
  //       //         .toList();
  //       int count = 0;
  //       for (var item in newRecords) {
  //         try {
  //           await supabase
  //               .from('product_sales')
  //               .insert(item.record.toJson())
  //               .select();

  //           count++;
  //           await CreatedRecordsFunc().deleteRecords(
  //             item.record.uuid!,
  //           );
  //         } on PostgrestException catch (e) {
  //           if (e.code == '23505') {
  //             await CreatedRecordsFunc().deleteRecords(
  //               item.record.uuid!,
  //             );
  //           }
  //           await mainLocalLog(
  //             '🎶🎶🤦‍♀️💖💋✅Error Synchronizing Product Sales Record ${item.record.productName}: $e',
  //           );
  //         }
  //       }

  //       await mainLocalLog(
  //         '$count items added successfully ✅',
  //       );
  //       // await CreatedRecordsFunc().clearRecords();
  //       await mainLocalLog('Unsynced Records Cleared');
  //     }
  //   } catch (e) {
  //     await mainLocalLog(
  //       'Batch Sales Records insert failed ❌: $e',
  //     );
  //   }
  // }

  List<TempMainReceipt> departmentReceipts() {
    return receipts.where((cat) {
      return returnDepartmentProvider()
          .matchesCurrentDepartment(
            departmentUuid: cat.departmentUuidNew,
          );
    }).toList();
  }

  int paymentMethod = 0;
  String? selectedCustomPaymentMethod;

  void selectPaymentMethod(
    int index, {
    String? customMethodName,
  }) {
    paymentMethod = index;
    selectedCustomPaymentMethod = customMethodName;
    notifyListeners();
  }

  String paymentMethodText() {
    if (selectedCustomPaymentMethod != null &&
        paymentMethod >= 5) {
      return selectedCustomPaymentMethod!;
    }
    String tempMeth = 'All';
    switch (paymentMethod) {
      case 0:
        tempMeth = 'All';
        break;
      case 1:
        tempMeth = 'Cash';
        break;
      case 2:
        tempMeth = 'Bank';
        break;
      case 3:
        tempMeth = 'Split';
        break;
      case 4:
        tempMeth = 'Account';
        break;
      default:
        tempMeth = 'All';
    }
    return tempMeth;
  }

  List<TempMainReceipt> returnReceiptsBasedOnPaymentMethod({
    bool ignoreDepartment = false,
  }) {
    final sessionProvider = returnBusinessSessionProviderSingle();
    final manageDepts =
        !ignoreDepartment &&
        returnShopProvider().userShop()?.manageDepartments == true;
    final canViewAll = authorization(
      authorized: Authorizations().viewAllTransactionRecords,
    );
    final currentUid = currentUser().userId;

    if (sessionFilter != null) {
      final baseList = manageDepts ? departmentReceipts() : receipts;
      return baseList.where((receipt) {
        if (!canViewAll && receipt.staffId != currentUid) {
          return false;
        }
        return sessionMatchesRecord(
          session: sessionFilter!,
          recordSessionUuid: receipt.sessionUuid,
          recordCreatedAt: receipt.createdAt.toLocal(),
        );
      }).toList();
    }

    if (dateSet == null &&
        rangeStartDate == null &&
        sessionProvider.isRecordTypeControlled(
          BusinessSessionRecordTypes.receipts,
        )) {
      String? activeDeptUuid;
      if (manageDepts) {
        try {
          activeDeptUuid =
              returnDepartmentProvider().currentDepartment()?.uuid;
        } catch (_) {}
      }
      final isPerDeptSessions =
          returnShopProvider().userShop()?.isPerDepartmentSessions == true;
      final canViewAllDepts =
          isPerDeptSessions &&
          activeDeptUuid == null &&
          authorization(authorized: Authorizations().viewAllDepartments);
      final singleSession =
          canViewAllDepts
              ? null
              : sessionProvider.effectiveSessionForDashboard(activeDeptUuid);
      if (!canViewAllDepts && singleSession == null) {
        return [];
      }
      final baseList = manageDepts ? departmentReceipts() : receipts;
      return baseList.where((receipt) {
        if (!canViewAll && receipt.staffId != currentUid) {
          return false;
        }
        final targetSession =
            canViewAllDepts
                ? sessionProvider.effectiveSessionForDashboard(
                  receipt.departmentUuidNew ??
                      receipt.departmentUuid?.toString(),
                )
                : singleSession;
        if (targetSession == null) return false;
        return sessionMatchesRecord(
          session: targetSession,
          recordSessionUuid: receipt.sessionUuid,
          recordCreatedAt: receipt.createdAt.toLocal(),
        );
      }).toList();
    }

    if (manageDepts) {
      if (rangeStartDate != null) {
        return departmentReceipts().where((receipt) {
          if (!canViewAll && receipt.staffId != currentUid) {
            return false;
          }
          final created = receipt.createdAt.toLocal();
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
        // final currentDate = dateSet ?? DateTime.now();
        final currentDate =
            dateSet ?? resolveBusinessDate(DateTime.now());

        return departmentReceipts()
            .where(
              (receipt) {
                if (!canViewAll && receipt.staffId != currentUid) {
                  return false;
                }
                final created = receipt.createdAt.toLocal();
                return !created.isBefore(fourAm(currentDate)) &&
                    created.isBefore(fourAmNextDay(currentDate));
              },
            )
            .toList();
      }
    } else {
      if (rangeStartDate != null) {
        if (authorization(
          authorized:
              Authorizations().viewAllTransactionRecords,
        )) {
          return receipts.where((receipt) {
            final created = receipt.createdAt.toLocal();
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
          return receipts.where((receipt) {
            final created = receipt.createdAt.toLocal();
            return !created.isBefore(
                  fourAm(rangeStartDate!),
                ) &&
                created.isBefore(
                  fourAmNextDay(
                    rangeEndDate ??
                        resolveBusinessDate(DateTime.now()),
                  ),
                ) &&
                receipt.staffId == currentUser().userId;
          }).toList();
        }
      } else {
        final currentDate =
            dateSet ?? resolveBusinessDate(DateTime.now());

        if (authorization(
          authorized:
              Authorizations().viewAllTransactionRecords,
        )) {
          return receipts
              .where(
                (receipt) {
                  final created = receipt.createdAt.toLocal();
                  return !created.isBefore(fourAm(currentDate)) &&
                      created.isBefore(fourAmNextDay(currentDate));
                },
              )
              .toList();
        } else {
          return receipts
              .where(
                (receipt) {
                  final created = receipt.createdAt.toLocal();
                  return !created.isBefore(fourAm(currentDate)) &&
                      created.isBefore(fourAmNextDay(currentDate)) &&
                      receipt.staffId == currentUser().userId;
                },
              )
              .toList();
        }
      }
    }
  }

  // Filters by the amounts paid, not the saved label: Cash / Bank / Account
  // match any receipt that used that method, Split matches 2+ methods.
  List<TempMainReceipt> returnOwnReceiptsByDayOrWeek({
    bool ignoreDepartment = false,
  }) {
    return returnReceiptsBasedOnPaymentMethod(
          ignoreDepartment: ignoreDepartment,
        )
        .where(matchesPaymentFilter)
        .toList();
  }

  // The payment chip's test for one receipt (always true on All).
  bool matchesPaymentFilter(TempMainReceipt rec) => paymentFilterMatches(
    paymentMethod: paymentMethod,
    customMethod: selectedCustomPaymentMethod,
    shows: rec.showsPaymentMethod,
    isSplit: () => rec.paymentBreakdown().isSplit,
  );

  List<StaffGroupReceipts> groupReceiptsByStaff() {
    final Map<String?, StaffGroupReceipts> grouped = {};

    for (final receipt in returnOwnReceiptsByDayOrWeek()) {
      final String? staffUuid = receipt.staffId;

      if (!grouped.containsKey(staffUuid)) {
        grouped[staffUuid] = StaffGroupReceipts(
          staffUuid: staffUuid ?? '',
          staffName:
              staffUuid == null
                  ? null
                  : receipt.staffName ?? '',
          number: 0,
          totalBalance: 0,
          totalOriginalCost: 0,
          totalRevenue: 0,
        );
      }

      final group = grouped[staffUuid]!;

      if (countsAsSale(receipt)) group.number++;
      group.totalBalance += receipt.balance ?? 0;
      group.totalOriginalCost += receipt.originalCost ?? 0;
      group.totalRevenue +=
          receipt.cashAlt +
          receipt.bank +
          (receipt.customerAccount ?? 0);
    }

    var res = grouped.values.toList();
    res.sort(
      (a, b) => ((a.staffName ?? 'Not Set').toLowerCase())
          .compareTo(
            (b.staffName ?? 'Not Set').toLowerCase(),
          ),
    );
    return res;
  }

  List<CustomerGroupReceipts> groupReceiptsByCustomer() {
    final Map<String?, CustomerGroupReceipts> grouped = {};

    for (final receipt in returnOwnReceiptsByDayOrWeek()) {
      final String? customerUuid = receipt.customerUuid;

      if (!grouped.containsKey(customerUuid)) {
        grouped[customerUuid] = CustomerGroupReceipts(
          customerUuid: customerUuid ?? '',
          customerName:
              customerUuid == null
                  ? null
                  : receipt.customerName ?? '',
          number: 0,
          totalBalance: 0,
          totalOriginalCost: 0,
          totalRevenue: 0,
        );
      }

      final group = grouped[customerUuid]!;

      if (countsAsSale(receipt)) group.number++;
      group.totalBalance += receipt.balance ?? 0;
      group.totalOriginalCost += receipt.originalCost ?? 0;
      group.totalRevenue +=
          receipt.cashAlt +
          receipt.bank +
          (receipt.customerAccount ?? 0);
    }

    var res = grouped.values.toList();
    res.sort(
      (a, b) =>
          ((a.customerName ?? 'Not Set').toLowerCase())
              .compareTo(
                (b.customerName ?? 'Not Set').toLowerCase(),
              ),
    );
    return res;
  }

  // One row per method actually paid. A split receipt counts under each
  // method it used; revenue is that method's amount, and balance / cost are
  // shared out by the same proportion so column totals still match.
  List<ChannelGroupReceipts>
  groupReceiptsByPaymentChannel() {
    final Map<String, ChannelGroupReceipts> grouped = {};

    for (final receipt in returnOwnReceiptsByDayOrWeek()) {
      final payments = receipt.displayPayments();
      final receiptTotal = receipt.getTotalRevenue();

      for (final payment in payments) {
        final paymentMethod = payment.method;

        if (!grouped.containsKey(paymentMethod)) {
          grouped[paymentMethod] = ChannelGroupReceipts(
            paymentMethod: paymentMethod,
            number: 0,
            totalBalance: 0,
            totalOriginalCost: 0,
            totalRevenue: 0,
          );
        }

        final group = grouped[paymentMethod]!;
        final share =
            receiptTotal > 0
                ? payment.amount / receiptTotal
                : 1 / payments.length;

        if (countsAsSale(receipt)) group.number++;
        group.totalBalance +=
            (receipt.balance ?? 0) * share;
        group.totalOriginalCost +=
            (receipt.originalCost ?? 0) * share;
        group.totalRevenue += payment.amount;
      }
    }

    var res = grouped.values.toList();
    res.sort((a, b) {
      final aIdx = PaymentMethods.all.indexOf(
        a.paymentMethod,
      );
      final bIdx = PaymentMethods.all.indexOf(
        b.paymentMethod,
      );
      if (aIdx != -1 && bIdx != -1) {
        return aIdx.compareTo(bIdx);
      } else if (aIdx != -1) {
        return -1;
      } else if (bIdx != -1) {
        return 1;
      }
      return a.paymentMethod.compareTo(b.paymentMethod);
    });
    return res;
  }

  List<DepartmentGroupReceipts>
  groupReceiptsByDepartment() {
    final Map<String?, DepartmentGroupReceipts> grouped =
        {};

    for (final receipt in returnOwnReceiptsByDayOrWeek()) {
      final String? departmentUuid =
          receipt.departmentUuidNew;

      if (!grouped.containsKey(departmentUuid)) {
        grouped[departmentUuid] = DepartmentGroupReceipts(
          departmentUuid: departmentUuid ?? '',
          departmentName:
              departmentUuid == null
                  ? null
                  : receipt.departmentName ?? '',
          number: 0,
          totalBalance: 0,
          totalOriginalCost: 0,
          totalRevenue: 0,
        );
      }

      final group = grouped[departmentUuid]!;

      if (countsAsSale(receipt)) group.number++;
      group.totalBalance += receipt.balance ?? 0;
      group.totalOriginalCost += receipt.originalCost ?? 0;
      group.totalRevenue +=
          receipt.cashAlt +
          receipt.bank +
          (receipt.customerAccount ?? 0);
    }

    var res = grouped.values.toList();
    res.sort(
      (a, b) => ((a.departmentName ?? 'Not Set')
              .toLowerCase())
          .compareTo(
            (b.departmentName ?? 'Not Set').toLowerCase(),
          ),
    );
    return res;
  }

  List<TempProductSaleRecord>
  returnProductsRecordByDayOrWeek() {
    if (rangeStartDate != null) {
      if (authorization(
        authorized:
            Authorizations().viewAllTransactionRecords,
      )) {
        return getProductRecordsNoVoid().where((record) {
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
        return getProductRecordsNoVoid().where((record) {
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

    final currentDate =
        dateSet ?? resolveBusinessDate(DateTime.now());

    if (authorization(
      authorized:
          Authorizations().viewAllTransactionRecords,
    )) {
      return getProductRecordsNoVoid()
          .where(
            (record) =>
                !record.createdAt.isBefore(
                  fourAm(currentDate),
                ) &&
                record.createdAt.isBefore(
                  fourAmNextDay(currentDate),
                ),
          )
          .toList();
    } else {
      return getProductRecordsNoVoid()
          .where(
            (record) =>
                !record.createdAt.isBefore(
                  fourAm(currentDate),
                ) &&
                record.createdAt.isBefore(
                  fourAmNextDay(currentDate),
                ) &&
                record.staffId == currentUser().userId,
          )
          .toList();
    }
  }

  List<TempProductSaleRecord>
  returnProductsRecordByDayOrWeekVoid() {
    if (rangeStartDate != null) {
      if (authorization(
        authorized:
            Authorizations().viewAllTransactionRecords,
      )) {
        return getProductRecordsVoid().where((record) {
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
        return getProductRecordsVoid().where((record) {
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

    final currentDate =
        dateSet ?? resolveBusinessDate(DateTime.now());

    if (authorization(
      authorized:
          Authorizations().viewAllTransactionRecords,
    )) {
      return getProductRecordsVoid()
          .where(
            (record) =>
                !record.createdAt.isBefore(
                  fourAm(currentDate),
                ) &&
                record.createdAt.isBefore(
                  fourAmNextDay(currentDate),
                ),
          )
          .toList();
    } else {
      return getProductRecordsVoid()
          .where(
            (record) =>
                !record.createdAt.isBefore(
                  fourAm(currentDate),
                ) &&
                record.createdAt.isBefore(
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

  double getTotalRevenueForSelectedDay(
    // List<TempMainReceipt> receipts,
  ) {
    double tempTotalRevenue = 0;

    for (var receipt in returnOwnReceiptsByDayOrWeek(
      // context,
    )) {
      tempTotalRevenue += getTotalMainRevenueReceipt(
        receipt,
      );
    }

    return tempTotalRevenue;
  }

  double getTotalRevenueForSelectedDayAll({
    String? staffId,
    String? customerId,
    String? subStaffId,
  }) {
    double tempTotalRevenue = 0;

    for (var receipt
        in (staffId != null
            ? returnOwnReceiptsByDayOrWeek().where(
              (rec) => rec.staffId == staffId,
            )
            : subStaffId != null
            ? returnOwnReceiptsByDayOrWeek().where(
              (rec) => rec.subStaffUuid == subStaffId,
            )
            : customerId != null
            ? returnOwnReceiptsByDayOrWeek(
              ignoreDepartment:
                  returnShopProvider()
                      .userShop()
                      ?.customersByDepartment !=
                  true,
            ).where(
              (rec) => rec.customerUuid == customerId,
            )
            : returnOwnReceiptsByDayOrWeek())) {
      tempTotalRevenue += getTotalMainRevenueReceipt(
        receipt,
      );
    }

    return tempTotalRevenue;
  }
  //
  //
  //
  //

  double getTotalCostPriceForSelectedDay(
    BuildContext context,
    List<TempMainReceipt> receipts,
    List<TempProductSaleRecord> productSalesRecords,
  ) {
    double tempTotalCostPrice = 0;

    for (var receipt in returnOwnReceiptsByDayOrWeek(
      // context,
    )) {
      var productRecords =
          productSalesRecords
              .where(
                (record) =>
                    record.receiptUuid == receipt.uuid,
              )
              .toList();

      for (var record in productRecords) {
        tempTotalCostPrice += record.costPrice ?? 0;
      }
    }

    return tempTotalCostPrice;
  }

  double getVATForReceipt(TempMainReceipt receipt) {
    final rate = receipt.vat ?? 0;
    if (rate <= 0) return 0.0;
    final subtotal = receipt.originalCost ?? 0;
    double discount = getDiscountAmountForReceipt(receipt);
    if (discount <= 0) {
      discount = receipt.getItemsNoVoid().fold<double>(
        0.0,
        (sum, item) => sum + (item.discountedAmount ?? 0),
      );
    }
    final taxableBase = (subtotal - discount).clamp(0.0, double.infinity);
    return taxableBase * (rate / 100.0);
  }

  double getServiceChargeForReceipt(TempMainReceipt receipt) {
    final rate = receipt.serviceCharge ?? 0;
    if (rate <= 0) return 0.0;
    final subtotal = receipt.originalCost ?? 0;
    double discount = getDiscountAmountForReceipt(receipt);
    if (discount <= 0) {
      discount = receipt.getItemsNoVoid().fold<double>(
        0.0,
        (sum, item) => sum + (item.discountedAmount ?? 0),
      );
    }
    final taxableBase = (subtotal - discount).clamp(0.0, double.infinity);
    return taxableBase * (rate / 100.0);
  }

  double getDiscountAmountForReceipt(
    TempMainReceipt receipt,
  ) {
    final sub = getOriginalCostReceipt(receipt);
    if (sub <= 0) return 0;
    double raw;
    if (receipt.fixedDiscount != null) {
      raw = receipt.fixedDiscount ?? 0;
    } else if (receipt.generalDiscount != null) {
      final pct = (receipt.generalDiscount ?? 0).clamp(0.0, 100.0);
      raw = sub * (pct / 100);
    } else {
      raw = 0;
    }
    return raw.clamp(0.0, sub);
  }

  double getOriginalCostReceipt(TempMainReceipt receipt) {
    return receipt.originalCost ?? 0;
  }

  double getTotalMainRevenueReceipt(
    TempMainReceipt receipt,
  ) {
    var total =
        ((receipt.bank +
            receipt.cashAlt +
            (receipt.customerAccount ?? 0)));

    return total;
  }

  // String unitText({required TempProductSaleRecord record}){
  //   if (record.useGroupQuantity == true) {

  //   }
  // }

  //
  //
  //
  ////////////  GENERAL REPORT PRINTING  // // // /  /  // // //

  List<GeneralReportSalesSummaryItem>
  returnGeneralReportSalesSummary() {
    final List<TempProductSaleRecord> records =
        returnProductsRecordByDayOrWeek()
            .where((item) => item.invoiceUuid == null)
            .toList();

    Map<String, List<TempProductSaleRecord>> grouped = {};

    for (var item in records) {
      if (returnShopProvider()
              .userShop()
              ?.manageInventoryStorage ==
          true) {
        List<TempProductClass> productList =
            returnData().productListMain
                .where(
                  (pro) => pro.uuid == item.productUuid,
                )
                .toList();
        if (productList.isNotEmpty) {
          TempProductClass product = productList.first;
          if (product.storageUuid != null) {
            final uuid = product.storageUuid ?? '';
            // await mainLocalLog(
            //   '✅ Product Storage Exist: ${product.name}',
            // );

            grouped.putIfAbsent(uuid, () => []);
            grouped[uuid]!.add(item);
          } else {
            // await mainLocalLog(
            //   '🔥 Product Storage Uuid does not Exist: ${product.name}',
            // );
            final uuid = product.uuid ?? '';

            grouped.putIfAbsent(uuid, () => []);
            grouped[uuid]!.add(item);
          }
        } else {
          final uuid = item.productUuid ?? '';
          // await mainLocalLog(
          //   '❌ Product Does Not Exist: ${item.productName}',
          // );

          grouped.putIfAbsent(uuid, () => []);
          grouped[uuid]!.add(item);
        }
      } else {
        final uuid = item.productUuid ?? '';

        grouped.putIfAbsent(uuid, () {
          return [];
        });
        grouped[uuid]!.add(item);
      }
    }

    List<GeneralReportSalesSummaryItem> result = [];

    grouped.forEach((uuid, items) {
      double totalQtty = items.fold(
        0,
        (sum, e) => sum + e.displayQuantity(),
      );

      double totalCost = items.fold(
        0,
        (sum, e) => sum + e.revenue,
      );

      double totalCostPrice = items.fold(
        0,
        (sum, e) => sum + (e.costPrice ?? 0),
      );

      String itemName() {
        List<TempProductClass> products =
            returnData().productListMain
                .where(
                  (pro) =>
                      pro.uuid == items.first.productUuid,
                )
                .toList();
        if (products.isNotEmpty) {
          TempProductClass product = products.first;
          if (returnShopProvider()
                  .userShop()
                  ?.manageInventoryStorage ==
              true) {
            var storageItems =
                returnStorageProductProvider()
                    .storageProductListMain
                    .where(
                      (item) =>
                          item.uuid == product.storageUuid,
                    )
                    .toList();
            if (storageItems.isNotEmpty) {
              return storageItems.first.name;
            } else {
              return product.name;
            }
          } else {
            return product.name;
          }
        } else {
          return items.first.productName;
        }
      }

      result.add(
        GeneralReportSalesSummaryItem(
          costPrice: totalCostPrice,
          itemName: itemName(),
          itemUuid: uuid,
          quantity: totalQtty,
          totalCost: totalCost,
          departmentName:
              items.first.departmentName ??
              'Departmant Not Set',
          departmentUuid:
              items.first.departmentUuid ??
              'Department Not Set',
          staffName: items.first.staffName ?? '',
          staffUuid: items.first.staffId,
        ),
      );
    });
    result.sort((a, b) => b.quantity.compareTo(a.quantity));
    return result;
  }

  double getTotalSalesRevenue() {
    return returnProductsRecordByDayOrWeek()
        .where((item) => item.invoiceUuid == null)
        .toList()
        .map((item) => item.revenue)
        .toList()
        .fold(0, (first, second) => first + second);
  }

  //
  //
  //
  //
  List<GeneralReportSalesSummaryItem>
  returnGeneralReportSalesSummaryVoid() {
    final List<TempProductSaleRecord> records =
        returnProductsRecordByDayOrWeekVoid()
            .where((item) => item.invoiceUuid == null)
            .toList();

    Map<String, List<TempProductSaleRecord>> grouped = {};

    for (var item in records) {
      if (returnShopProvider()
              .userShop()
              ?.manageInventoryStorage ==
          true) {
        List<TempProductClass> productList =
            returnData().productListMain
                .where(
                  (pro) => pro.uuid == item.productUuid,
                )
                .toList();
        if (productList.isNotEmpty) {
          TempProductClass product = productList.first;
          if (product.storageUuid != null) {
            final uuid = product.storageUuid ?? '';
            // await mainLocalLog(
            //   '✅ Product Storage Exist: ${product.name}',
            // );

            grouped.putIfAbsent(uuid, () => []);
            grouped[uuid]!.add(item);
          } else {
            // await mainLocalLog(
            //   '🔥 Product Storage Uuid does not Exist: ${product.name}',
            // );
            final uuid = product.uuid ?? '';

            grouped.putIfAbsent(uuid, () => []);
            grouped[uuid]!.add(item);
          }
        } else {
          final uuid = item.productUuid ?? '';
          // await mainLocalLog(
          //   '❌ Product Does Not Exist: ${item.productName}',
          // );

          grouped.putIfAbsent(uuid, () => []);
          grouped[uuid]!.add(item);
        }
      } else {
        final uuid = item.productUuid ?? '';

        grouped.putIfAbsent(uuid, () {
          return [];
        });
        grouped[uuid]!.add(item);
      }
    }

    List<GeneralReportSalesSummaryItem> result = [];

    grouped.forEach((uuid, items) {
      double totalQtty = items.fold(
        0,
        (sum, e) => sum + e.displayQuantity(),
      );

      double totalCost = items.fold(
        0,
        (sum, e) => sum + e.revenue,
      );

      double totalCostPrice = items.fold(
        0,
        (sum, e) => sum + (e.originalCost ?? 0),
      );

      String itemName() {
        List<TempProductClass> products =
            returnData().productListMain
                .where(
                  (pro) =>
                      pro.uuid == items.first.productUuid,
                )
                .toList();
        if (products.isNotEmpty) {
          TempProductClass product = products.first;
          if (returnShopProvider()
                  .userShop()
                  ?.manageInventoryStorage ==
              true) {
            var storageItems =
                returnStorageProductProvider()
                    .storageProductListMain
                    .where(
                      (item) =>
                          item.uuid == product.storageUuid,
                    )
                    .toList();
            if (storageItems.isNotEmpty) {
              return storageItems.first.name;
            } else {
              return product.name;
            }
          } else {
            return product.name;
          }
        } else {
          return items.first.productName;
        }
      }

      result.add(
        GeneralReportSalesSummaryItem(
          costPrice: totalCostPrice,
          itemName: itemName(),
          itemUuid: uuid,
          quantity: totalQtty,
          totalCost: totalCost,
          departmentName:
              items.first.departmentName ??
              'Departmant Not Set',
          departmentUuid:
              items.first.departmentUuid ??
              'Department Not Set',
          staffName: items.first.staffName ?? 'Not Set',
          staffUuid: items.first.staffId,
        ),
      );
    });
    result.sort((a, b) => b.quantity.compareTo(a.quantity));
    return result;
  }

  List<GeneralReportSalesSummaryItem>
  returnGeneralReportSalesSummaryNoDepartment() {
    final List<TempProductSaleRecord> records =
        returnProductsRecordByDayOrWeek()
            .where(
              (item) =>
                  item.departmentUuid == null &&
                  item.invoiceUuid == null,
            )
            .toList();

    Map<String, List<TempProductSaleRecord>> grouped = {};

    for (var item in records) {
      if (returnShopProvider()
              .userShop()
              ?.manageInventoryStorage ==
          true) {
        List<TempProductClass> productList =
            returnData().productListMain
                .where(
                  (pro) => pro.uuid == item.productUuid,
                )
                .toList();
        if (productList.isNotEmpty) {
          TempProductClass product = productList.first;
          if (product.storageUuid != null) {
            final uuid = product.storageUuid ?? '';
            // await mainLocalLog(
            //   '✅ Product Storage Exist: ${product.name}',
            // );

            grouped.putIfAbsent(uuid, () => []);
            grouped[uuid]!.add(item);
          } else {
            // await mainLocalLog(
            //   '🔥 Product Storage Uuid does not Exist: ${product.name}',
            // );
            final uuid = product.uuid ?? '';

            grouped.putIfAbsent(uuid, () => []);
            grouped[uuid]!.add(item);
          }
        } else {
          final uuid = item.productUuid ?? '';
          // await mainLocalLog(
          //   '❌ Product Does Not Exist: ${item.productName}',
          // );

          grouped.putIfAbsent(uuid, () => []);
          grouped[uuid]!.add(item);
        }
      } else {
        final uuid = item.productUuid ?? '';

        grouped.putIfAbsent(uuid, () {
          return [];
        });
        grouped[uuid]!.add(item);
      }
    }

    List<GeneralReportSalesSummaryItem> result = [];

    grouped.forEach((uuid, items) {
      double totalQtty = items.fold(
        0,
        (sum, e) => sum + e.displayQuantity(),
      );

      double totalCost = items.fold(
        0,
        (sum, e) => sum + e.revenue,
      );

      double totalCostPrice = items.fold(
        0,
        (sum, e) => sum + (e.originalCost ?? 0),
      );

      String itemName() {
        List<TempProductClass> products =
            returnData().productListMain
                .where(
                  (pro) =>
                      pro.uuid == items.first.productUuid,
                )
                .toList();
        if (products.isNotEmpty) {
          TempProductClass product = products.first;
          if (returnShopProvider()
                  .userShop()
                  ?.manageInventoryStorage ==
              true) {
            var storageItems =
                returnStorageProductProvider()
                    .storageProductListMain
                    .where(
                      (item) =>
                          item.uuid == product.storageUuid,
                    )
                    .toList();
            if (storageItems.isNotEmpty) {
              return storageItems.first.name;
            } else {
              return product.name;
            }
          } else {
            return product.name;
          }
        } else {
          return items.first.productName;
        }
      }

      result.add(
        GeneralReportSalesSummaryItem(
          costPrice: totalCostPrice,
          itemName: itemName(),
          itemUuid: uuid,
          quantity: totalQtty,
          totalCost: totalCost,
          departmentName:
              items.first.departmentName ??
              'Departmant Not Set',
          departmentUuid:
              items.first.departmentUuid ??
              'Department Not Set',
          staffName: items.first.staffName ?? 'Not Set',
          staffUuid: items.first.staffId,
        ),
      );
    });
    result.sort((a, b) => b.quantity.compareTo(a.quantity));
    return result;
  }

  //
  //
  //

  List<GeneralReportSalesSummaryItem>
  returnGeneralReportSalesSummaryByDepartment(
    String departmentUuid,
  ) {
    return returnGeneralReportSalesSummary()
        .where(
          (item) => item.departmentUuid == departmentUuid,
        )
        .toList();
  }

  double getTotalSalesRevenueForDepartment({
    required String deptUuid,
  }) {
    return returnProductsRecordByDayOrWeek()
        .where(
          (item) =>
              item.departmentUuid == deptUuid &&
              item.invoiceUuid == null,
        )
        .map((item) => item.revenue)
        .toList()
        .fold(0, (first, second) => first + second);
  }

  //
  //
  //

  double getTotalSalesRevenueNoDepartment() {
    return returnProductsRecordByDayOrWeek()
        .where(
          (item) =>
              item.departmentUuid == null &&
              item.invoiceUuid == null,
        )
        .map((item) => item.revenue)
        .toList()
        .fold(0, (first, second) => first + second);
  }

  //
  //
  //
  //
  double getTotalSalesRevenueVoid() {
    return returnProductsRecordByDayOrWeekVoid()
        .map((item) => item.revenue)
        .toList()
        .fold(0, (first, second) => first + second);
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

  List<GeneralReportSalesSummaryItemStaff>
  returnGeneralReportSalesSummaryByStaff() {
    final List<TempProductSaleRecord> records =
        returnProductsRecordByDayOrWeek()
            .where((item) => item.invoiceUuid == null)
            .toList();

    Map<String, List<TempProductSaleRecord>> grouped = {};

    // STEP 1: Group by staff + product
    for (var item in records) {
      final staffId = item.staffId;
      final productId =
          item.productUuid ?? 'unknown_product';

      final key = '$staffId|$productId';

      grouped.putIfAbsent(key, () => []);
      grouped[key]!.add(item);
    }

    // STEP 2: Build result
    List<GeneralReportSalesSummaryItemStaff> result = [];

    grouped.forEach((key, items) {
      final first = items.first;

      double totalQuantity = items.fold(
        0,
        (sum, e) => sum + (e.quantity),
      );

      double totalCost = items.fold(
        0,
        (sum, e) => sum + (e.revenue),
      );

      result.add(
        GeneralReportSalesSummaryItemStaff(
          itemName: first.productName,
          itemUuid: first.productUuid ?? 'unknown_product',
          staffName: first.staffName ?? 'Not Set',
          staffUuid: first.staffId,
          quantity: totalQuantity,
          totalCost: totalCost,
        ),
      );
    });
    result.sort((a, b) => b.quantity.compareTo(a.quantity));

    return result;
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
  //

  int sortColumnIndex = 0;
  bool sortAscending = true;

  List<DataColumn> _headingTotal({
    required BuildContext context,
  }) {
    return [
      DataColumn2(label: HeadingTextWidget(title: '#Id')),
      DataColumn2(
        size: ColumnSize.L,
        label: HeadingTextWidget(title: 'Staff'),
      ),
      DataColumn2(
        size: ColumnSize.L,

        label: HeadingTextWidget(title: 'Customer'),
      ),
      DataColumn2(
        size: ColumnSize.S,
        label: HeadingTextWidget(title: 'Channel'),
      ),
      DataColumn2(label: HeadingTextWidget(title: 'Date')),
      DataColumn2(label: HeadingTextWidget(title: 'Time')),
      DataColumn2(
        size: ColumnSize.S,
        label: HeadingTextWidget(title: 'Discount'),
      ),
      DataColumn2(
        size: ColumnSize.S,
        label: HeadingTextWidget(title: 'VAT'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Balance'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Sub-Total'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Revenue'),
      ),
    ];
  }

  List<DataColumn> _headingStaffs() {
    return [
      DataColumn2(
        size: ColumnSize.L,
        label: HeadingTextWidget(title: 'Staff'),
      ),
      DataColumn2(
        size: ColumnSize.S,
        label: HeadingTextWidget(title: 'Quantity'),
      ),
      DataColumn2(
        size: ColumnSize.M,
        label: HeadingTextWidget(title: 'Balance'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Sub-Total'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Revenue'),
      ),
    ];
  }

  List<DataColumn> _headingCustomers() {
    return [
      DataColumn2(
        size: ColumnSize.L,

        label: HeadingTextWidget(title: 'Customer'),
      ),
      DataColumn2(
        size: ColumnSize.S,
        label: HeadingTextWidget(title: 'Quantity'),
      ),
      DataColumn2(
        size: ColumnSize.M,
        label: HeadingTextWidget(title: 'Balance'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Sub-Total'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Revenue'),
      ),
    ];
  }

  List<DataColumn> _headingChannel() {
    return [
      DataColumn2(
        size: ColumnSize.L,
        label: HeadingTextWidget(title: 'Channel'),
      ),
      DataColumn2(
        size: ColumnSize.S,
        label: HeadingTextWidget(title: 'Quantity'),
      ),
      DataColumn2(
        size: ColumnSize.M,
        label: HeadingTextWidget(title: 'Balance'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Sub-Total'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Revenue'),
      ),
    ];
  }

  List<DataColumn> _headingDepartments() {
    return [
      DataColumn2(
        size: ColumnSize.L,
        label: HeadingTextWidget(title: 'Department'),
      ),
      DataColumn2(
        size: ColumnSize.S,
        label: HeadingTextWidget(title: 'Quantity'),
      ),
      DataColumn2(
        size: ColumnSize.M,
        label: HeadingTextWidget(title: 'Balance'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Sub-Total'),
      ),
      DataColumn2(
        label: HeadingTextWidget(title: 'Revenue'),
      ),
    ];
  }

  double rowTotalTotalBalance() {
    return returnOwnReceiptsByDayOrWeek()
        .map((item) => (item.balance ?? 0))
        .toList()
        .fold(0, (p, n) => p + n);
  }

  double rowTotalTotalCostPrice() {
    return returnOwnReceiptsByDayOrWeek()
        .map((item) => (item.originalCost ?? 0))
        .toList()
        .fold(0, (p, n) => p + n);
  }

  double rowTotalTotalRevenue() {
    return returnOwnReceiptsByDayOrWeek()
        .map(
          (item) =>
              (item.cashAlt +
                  item.bank +
                  (item.customerAccount ?? 0)),
        )
        .toList()
        .fold(0, (p, n) => p + n);
  }

  List<DataRow> _rowTotal({required BuildContext context}) {
    return [
      ...returnOwnReceiptsByDayOrWeek().toList().map((
        item,
      ) {
        return DataRow2(
          specificRowHeight:
              (item.staffName ?? '').length > 18 ||
                      (item.customerName ?? '').length > 18
                  ? 40
                  : 30,
          cells: [
            DataCell(
              Text(
                "#${item.barcode ?? returnOnlyDigits(item.uuid ?? '')}",
              ),
            ),
            DataCell(Text(item.staffName ?? 'Not Set')),
            DataCell(Text(item.customerName ?? 'Not Set')),
            DataCell(Text(item.paymentMethod)),
            DataCell(Text(formatDateTime(item.createdAt))),
            DataCell(Text(formatTime(item.createdAt))),
            DataCell(
              Text(
                "${item.generalDiscount != null ? "" : '${shop(context, listen: false)?.currency}'}${formatLargeNumberDouble(item.fixedDiscount ?? item.generalDiscount ?? 0)}${item.generalDiscount != null ? "%" : ''}",
              ),
            ),
            DataCell(
              Text(
                "${formatLargeNumberDouble(item.vat ?? 0)}%",
              ),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.balance ?? 0,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.originalCost ?? 0,
                  context: context,
                ),
              ),
            ),
            DataCell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) {
                      return ReceiptPage(
                        response: CheckoutResponse(
                          receipt: item,
                        ),
                        isMain: false,
                      );
                    },
                  ),
                );
              },
              Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                spacing: 5,
                children: [
                  Text(
                    formatMoneyBig(
                      amount:
                          item.bank +
                          item.cashAlt +
                          (item.customerAccount ?? 0),
                      context: context,
                    ),
                  ),
                  Icon(
                    size: 14,
                    color: Colors.grey.shade500,
                    Icons.arrow_forward_ios_rounded,
                  ),
                ],
              ),
            ),
          ],
        );
      }),
      DataRow2(
        specificRowHeight: 40,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey),
          color: Colors.grey.shade300,
        ),
        cells: [
          DataCell(
            Text(style: TextStyle(fontSize: 14), 'TOTAL'),
          ),
          DataCell(Text('')),
          DataCell(Text('')),
          DataCell(Text('')),
          DataCell(Text('')),
          DataCell(Text('')),
          DataCell(Text("")),
          DataCell(Text("")),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowTotalTotalBalance(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowTotalTotalCostPrice(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 16),
              formatMoneyBig(
                amount: rowTotalTotalRevenue(),
                context: context,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  rowStaffsTotalQuantity() {
    return groupReceiptsByStaff()
        .map((item) => item.number)
        .toList()
        .fold(0, (p, n) => p + n);
  }

  rowStaffsTotalBalance() {
    return groupReceiptsByStaff()
        .map((item) => item.totalBalance)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  rowStaffsTotalCostPrice() {
    return groupReceiptsByStaff()
        .map((item) => item.totalOriginalCost)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  rowStaffsTotalRevenue() {
    return groupReceiptsByStaff()
        .map((item) => item.totalRevenue)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  List<DataRow> _rowStaffs({
    required BuildContext context,
  }) {
    return [
      ...groupReceiptsByStaff().map((item) {
        return DataRow2(
          specificRowHeight:
              (item.staffName ?? '').length > 15 ? 40 : 30,
          cells: [
            DataCell(Text(item.staffName ?? 'Not Set')),
            DataCell(
              Text(formatLargeNumberDouble(item.number)),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalBalance,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalOriginalCost,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalRevenue,
                  context: context,
                ),
              ),
            ),
          ],
        );
      }),
      DataRow2(
        specificRowHeight: 40,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey),
          color: Colors.grey.shade300,
        ),
        cells: [
          DataCell(
            Text(style: TextStyle(fontSize: 14), 'TOTAL'),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatLargeNumberDouble(
                rowStaffsTotalQuantity(),
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowStaffsTotalBalance(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowStaffsTotalCostPrice(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowStaffsTotalRevenue(),
                context: context,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  rowCustomersTotalQuantity() {
    return groupReceiptsByCustomer()
        .map((item) => item.number)
        .toList()
        .fold(0, (p, n) => p + n);
  }

  rowCustomersTotalBalance() {
    return groupReceiptsByCustomer()
        .map((item) => item.totalBalance)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  rowCustomersTotalCostPrice() {
    return groupReceiptsByCustomer()
        .map((item) => item.totalOriginalCost)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  rowCustomersTotalRevenue() {
    return groupReceiptsByCustomer()
        .map((item) => item.totalRevenue)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  List<DataRow> _rowCustomers({
    required BuildContext context,
  }) {
    return [
      ...groupReceiptsByCustomer().map((item) {
        return DataRow2(
          specificRowHeight:
              (item.customerName ?? '').length > 15
                  ? 40
                  : 30,
          cells: [
            DataCell(Text(item.customerName ?? 'Not Set')),
            DataCell(
              Text(formatLargeNumberDouble(item.number)),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalBalance,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalOriginalCost,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalRevenue,
                  context: context,
                ),
              ),
            ),
          ],
        );
      }),
      DataRow2(
        specificRowHeight: 40,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey),
          color: Colors.grey.shade300,
        ),
        cells: [
          DataCell(
            Text(style: TextStyle(fontSize: 14), 'TOTAL'),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatLargeNumberDouble(
                rowCustomersTotalQuantity(),
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowCustomersTotalBalance(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowCustomersTotalCostPrice(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 16),
              formatMoneyBig(
                amount: rowCustomersTotalRevenue(),
                context: context,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  // Distinct receipts: a split receipt appears under several channels.
  rowChannelTotalQuantity() {
    return returnOwnReceiptsByDayOrWeek().length;
  }

  rowChannelTotalBalance() {
    return groupReceiptsByPaymentChannel()
        .map((item) => item.totalBalance)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  rowChannelTotalCostPrice() {
    return groupReceiptsByPaymentChannel()
        .map((item) => item.totalOriginalCost)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  rowChannelTotalRevenue() {
    return groupReceiptsByPaymentChannel()
        .map((item) => item.totalRevenue)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  List<DataRow> _rowChannel({
    required BuildContext context,
  }) {
    return [
      ...groupReceiptsByPaymentChannel().map((item) {
        return DataRow2(
          specificRowHeight: 30,
          cells: [
            DataCell(Text(item.paymentMethod)),
            DataCell(
              Text(formatLargeNumberDouble(item.number)),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalBalance,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalOriginalCost,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                spacing: 5,
                children: [
                  Text(
                    formatMoneyBig(
                      amount: item.totalRevenue,
                      context: context,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
      DataRow2(
        specificRowHeight: 40,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey),
          color: Colors.grey.shade300,
        ),
        cells: [
          DataCell(
            Text(style: TextStyle(fontSize: 14), 'TOTAL'),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatLargeNumberDouble(
                rowChannelTotalQuantity(),
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowChannelTotalBalance(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowChannelTotalCostPrice(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 16),
              formatMoneyBig(
                amount: rowChannelTotalRevenue(),
                context: context,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  rowDepartmentsTotalQuantity() {
    return groupReceiptsByDepartment()
        .map((item) => item.number)
        .toList()
        .fold(0, (p, n) => p + n);
  }

  rowDepartmentsTotalBalance() {
    return groupReceiptsByDepartment()
        .map((item) => item.totalBalance)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  rowDepartmentsTotalCostPrice() {
    return groupReceiptsByDepartment()
        .map((item) => item.totalOriginalCost)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  rowDepartmentsTotalRevenue() {
    return groupReceiptsByDepartment()
        .map((item) => item.totalRevenue)
        .toList()
        .fold<double>(0, (p, n) => p + n);
  }

  List<DataRow> _rowDepartment({
    required BuildContext context,
  }) {
    return [
      ...groupReceiptsByDepartment().map((item) {
        return DataRow2(
          specificRowHeight: 30,
          cells: [
            DataCell(
              Text(item.departmentName ?? 'Not Set'),
            ),
            DataCell(
              Text(formatLargeNumberDouble(item.number)),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalBalance,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Text(
                formatMoneyBig(
                  amount: item.totalOriginalCost,
                  context: context,
                ),
              ),
            ),
            DataCell(
              Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                spacing: 5,
                children: [
                  Text(
                    formatMoneyBig(
                      amount: item.totalRevenue,
                      context: context,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
      DataRow2(
        specificRowHeight: 40,
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey),
          color: Colors.grey.shade300,
        ),
        cells: [
          DataCell(
            Text(style: TextStyle(fontSize: 14), 'TOTAL'),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatLargeNumberDouble(
                rowDepartmentsTotalQuantity(),
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowDepartmentsTotalBalance(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 14),
              formatMoneyBig(
                amount: rowDepartmentsTotalCostPrice(),
                context: context,
              ),
            ),
          ),
          DataCell(
            Text(
              style: TextStyle(fontSize: 16),
              formatMoneyBig(
                amount: rowDepartmentsTotalRevenue(),
                context: context,
              ),
            ),
          ),
        ],
      ),
    ];
  }

  List<DataRow> row({
    required int sortIndex,
    required BuildContext context,
  }) {
    if (sortIndex == 1) {
      return _rowTotal(context: context);
    } else if (sortIndex == 2) {
      return _rowStaffs(context: context);
    } else if (sortIndex == 3) {
      return _rowCustomers(context: context);
    } else if (sortIndex == 4) {
      return _rowChannel(context: context);
    } else {
      return _rowDepartment(context: context);
    }
  }

  List<DataColumn> heading({
    required int sortIndex,
    required BuildContext context,
  }) {
    if (sortIndex == 1) {
      return _headingTotal(context: context);
    } else if (sortIndex == 2) {
      return _headingStaffs();
    } else if (sortIndex == 3) {
      return _headingCustomers();
    } else if (sortIndex == 4) {
      return _headingChannel();
    } else {
      return _headingDepartments();
    }
  }
}

// The Sales page's payment chip as a test: [paymentMethod] is the chip
// (0 All, 1 Cash, 2 Bank, 3 Split, 4 Account, 5+ the custom method
// [customMethod]); [shows] says whether the payments used a method and
// [isSplit] whether they used 2+ methods.
bool paymentFilterMatches({
  required int paymentMethod,
  required String? customMethod,
  required bool Function(String method) shows,
  required bool Function() isSplit,
}) {
  if (customMethod != null && paymentMethod >= 5) {
    return shows(customMethod);
  }
  switch (paymentMethod) {
    case 1:
      return shows(PaymentMethods.cash);
    case 2:
      return shows(PaymentMethods.bank);
    case 3:
      return isSplit();
    case 4:
      return shows(PaymentMethods.account);
    default:
      return true;
  }
}
