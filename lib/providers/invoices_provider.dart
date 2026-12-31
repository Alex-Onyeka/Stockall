import 'package:flutter/material.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_invoices/unsynced/created_invoices/created_invoices.dart';
import 'package:stockall/classes/temp_invoices/unsynced/deleted_invoices/deleted_invoices.dart';
import 'package:stockall/classes/temp_invoices/unsynced/updated/updated_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/local_database/invoices/unsync_funcs/created/created_invoices_func.dart';
import 'package:stockall/local_database/invoices/unsync_funcs/deleted/deleted_invoices_func.dart';
import 'package:stockall/local_database/invoices/unsync_funcs/updated/updated_invoices_func.dart';
import 'package:stockall/local_database/product_record_func.dart/product_record_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/alt_display/alt_display.dart';
import 'package:stockall/pages/sales/make_sales/page1/make_sales_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class InvoicesProvider extends ChangeNotifier {
  static final InvoicesProvider _instance =
      InvoicesProvider._internal();
  factory InvoicesProvider() => _instance;
  InvoicesProvider._internal();
  bool isLoading = false;
  void toggleIsLoading(bool value) {
    isLoading = value;
    mainLocalLog(
      'Invoice is ${value ? 'Loading on' : 'Loading Off'}',
    );
    notifyListeners();
  }
  //
  //
  //

  SupabaseClient get supabase => Supabase.instance.client;
  final ConnectivityProvider connectivity =
      ConnectivityProvider();
  List<TempInvoice> _invoices = [];
  List<TempInvoice> get invoicesMain => _invoices;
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

  void clearinvoices() {
    _invoices.clear();
    _fetchedDateKeys.clear();
    _fetchedShopId = null;
    // clearRecords();
    mainLocalLog('Invoices Cleared');
    notifyListeners();
  }

  bool isLoaded = false;
  void load(bool value) {
    isLoaded = value;
    mainLocalLog(
      value == true
          ? 'Invoices Loaded is now true'
          : 'Invoices Loaded is now false',
    );
    notifyListeners();
  }

  // CREATE a new Invoice
  Future<TempInvoice?> createInvoices(
    TempInvoice invoice,
  ) async {
    await mainLocalLog('Inner Invoice Creation Started');
    var barcode = returnOnlyDigits(uuidGen());
    invoice.barcode = barcode;
    // An invoice from a booking is stamped with its own type (Room
    // Booking Orders or Extra Service Orders).
    invoice.sessionUuid ??= returnBusinessSessionProviderSingle()
        .activeSessionUuidForNewRecord(
          invoiceSessionRecordType(invoice),
          invoice.departmentUuidNew,
        );
    await InvoicesFunc().createInvoices(invoice);
    await CreatedInvoicesFunc().createInvoice(
      CreatedInvoices(invoice: invoice),
    );
    await loadInvoicesOffline(invoice.shopId);
    return invoice;
  }

  Future<void> loadSingleInvoice({
    required String uuid,
  }) async {
    bool isOnline = await connectivity.isOnline();
    try {
      if (isOnline) {
        final data =
            await supabase
                .from('invoices')
                .select()
                .eq('invoice_uuid', uuid)
                .maybeSingle();
        if (data == null) {
          await mainLocalLog('Invoice Not Found');
          return;
        } else {
          TempInvoice tempInvoice = TempInvoice.fromJson(
            data,
          );
          TempInvoice? existingInvoice =
              invoicesMain
                      .where(
                        (rec) =>
                            rec.uuid == tempInvoice.uuid,
                      )
                      .isNotEmpty
                  ? invoicesMain
                      .where(
                        (rec) =>
                            rec.uuid == tempInvoice.uuid,
                      )
                      .first
                  : null;
          if (existingInvoice != null) {
            await mainLocalLog('Invoice Exists');
            invoicesMain.remove(existingInvoice);
          }
          invoicesMain.add(tempInvoice);
          invoicesMain.sort(
            (a, b) => b.createdAt.compareTo(a.createdAt),
          );
          await mainLocalLog(
            "💖💖👏🥰 Single Invoice Loaded",
          );
          await returnReceiptProviderSingle().loadReceiptsForInvoices([
            tempInvoice.uuid ?? uuid,
          ]);
          notifyListeners();
        }
      }
    } catch (e) {
      await mainLocalLog(
        'Error Fetching Single Invoice: ${e.toString()}',
      );
    }
  }

  void notifyInvoiceListeners() {
    notifyListeners();
  }

  Future<void> _loadReceiptsForLoadedInvoices(
    Iterable<TempInvoice> newlyFetched,
  ) async {
    final uuidsToCheck = <String>{
      for (final inv in newlyFetched)
        if (inv.uuid != null && inv.uuid!.isNotEmpty) inv.uuid!,
      for (final inv in _invoices)
        if (inv.uuid != null &&
            inv.uuid!.isNotEmpty &&
            inv.getInvoiceStatus() != 2)
          inv.uuid!,
    };
    if (uuidsToCheck.isEmpty) return;
    await returnReceiptProviderSingle().loadReceiptsForInvoices(
      uuidsToCheck.toList(),
    );
  }

  // READ Invoices for a shop (defaults to current business day; fetches older ranges on demand)
  Future<List<TempInvoice>> loadInvoices(
    int shopId, {
    bool forceRefresh = false,
    bool fetchAll = false,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    await loadInvoicesOffline(shopId);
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
    if (isOnline && InvoicesFunc().isSynced()) {
      if (!forceRefresh &&
          !fetchAll &&
          _isRangeFetched(
            shopId,
            effectiveStart,
            effectiveEnd,
          )) {
        await _loadReceiptsForLoadedInvoices(const []);
        notifyListeners();
        return _invoices;
      }
      try {
        const int pageSize = 1000;
        int offset = 0;
        final List<dynamic> data = [];
        while (true) {
          var pageQuery = supabase
              .from('invoices')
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
          data.addAll(page);
          if (page.length < pageSize) break;
          offset += pageSize;
        }
        if (data.isNotEmpty) {
          await mainLocalLog(
            'Invoices Gotten ${data.length}',
          );
        }

        final deletedUuids =
            DeletedInvoicesFunc()
                .getInvoiceIds()
                .map((e) => e.invoiceUuid)
                .toSet();

        final fetched =
            data
                .map((json) => TempInvoice.fromJson(json))
                .where(
                  (inv) =>
                      inv.uuid != null &&
                      !deletedUuids.contains(inv.uuid),
                )
                .toList();

        if (fetchAll) {
          _invoices = fetched;
        } else {
          final fetchedUuids =
              fetched.map((e) => e.uuid).toSet();
          final outsideWindow =
              _invoices.where((inv) {
                if (fetchedUuids.contains(inv.uuid))
                  return false;
                final inWindow =
                    !inv.createdAt.isBefore(windowStart) &&
                    inv.createdAt.isBefore(windowEnd);
                return !inWindow;
              }).toList();
          _invoices = [...fetched, ...outsideWindow]..sort(
            (a, b) => b.createdAt.compareTo(a.createdAt),
          );
          _markRangeFetched(
            shopId,
            effectiveStart,
            effectiveEnd,
          );
        }

        await InvoicesFunc().insertAllInvoices(_invoices);
        await _loadReceiptsForLoadedInvoices(fetched);
        notifyListeners();
        await mainLocalLog('Invoices Loaded');
      } catch (e) {
        await mainLocalLog(
          '❌❌Error Getting Invoices: ${e.toString()}',
        );
        return _invoices;
      }
    } else {
      _invoices =
          InvoicesFunc()
              .getInvoices()
              .where((i) => i.shopId == shopId)
              .toList();
      if (isOnline) {
        await _loadReceiptsForLoadedInvoices(const []);
      }
      notifyListeners();
      await mainLocalLog('Offline Invoices Gotten');
    }
    notifyListeners();
    return _invoices;
  }

  Future<List<TempInvoice>> loadInvoicesOffline(
    int shopId,
  ) async {
    _invoices =
        InvoicesFunc()
            .getInvoices()
            .where((i) => i.shopId == shopId)
            .toList();
    notifyListeners();
    await mainLocalLog('Offline Invoices Gotten');
    notifyListeners();
    return _invoices;
  }

  Future<int> updateInvoice({
    required TempInvoice invoice,
    // required List<TempProductSaleRecord> records,
  }) async {
    invoice.updatedAt = DateTime.now();
    try {
      await InvoicesFunc().updateInvoice(invoice);
      var containsCreated =
          CreatedInvoicesFunc()
              .getInvoices()
              .where(
                (exp) => exp.invoice.uuid == invoice.uuid,
              )
              .toList();
      if (containsCreated.isEmpty) {
        await UpdatedInvoicesFunc().createUpdatedInvoice(
          UpdatedInvoices(updatedInvoice: invoice),
        );
      } else {
        await CreatedInvoicesFunc().createInvoice(
          CreatedInvoices(invoice: invoice),
        );
      }
      // await returnEventsLogProvider().createLog(
      //   returnEventsLogProvider().invoiceAdapter(
      //     invoice,
      //     records.map((rec) => rec.productName).toList(),
      //     2,
      //   ),
      // );
      notifyListeners();
      await loadInvoicesOffline(shopId());
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Updating Invoices: ${e.toString()}',
      );
      notifyListeners();
      return 0;
    }
  }

  Future<int> deleteInvoice(
    TempInvoice invoice,
    List<String> productNames,
  ) async {
    return await deleteInvoiceAndUpdateInventory(
      invoice,
      productNames,
    );
  }

  Future<int> deleteInvoiceAndUpdateInventory(
    TempInvoice invoice,
    List<String> productNames,
  ) async {
    try {
      await mainLocalLog('Deleting Invoices Offline');
      await InvoicesFunc().deleteInvoices(invoice.uuid!);
      var containsCreated =
          CreatedInvoicesFunc()
              .getInvoices()
              .where(
                (rec) => rec.invoice.uuid == invoice.uuid,
              )
              .toList();
      var containsUpdate = UpdatedInvoicesFunc()
          .getInvoiceIds()
          .where(
            (rec) =>
                rec.updatedInvoice.uuid == invoice.uuid!,
          );
      if (containsCreated.isNotEmpty) {
        await CreatedInvoicesFunc().deleteInvoice(
          invoice.uuid!,
        );
      } else {
        await DeletedInvoicesFunc().createDeletedInvoice(
          DeletedInvoices(invoiceUuid: invoice.uuid!),
        );
      }
      if (containsUpdate.isNotEmpty) {
        await UpdatedInvoicesFunc().deleteUpdatedInvoice(
          invoice.uuid!,
        );
      }
      await ProductRecordFunc().deleteRecordsInInvoice(
        invoice: invoice,
      );
      final associatedByUuid = <String, TempMainReceipt>{};
      for (final rec in [
        ...returnReceiptProviderSingle().receipts,
        ...MainReceiptFunc().getReceipts(),
      ]) {
        if (rec.invoiceUuid == invoice.uuid && rec.uuid != null) {
          associatedByUuid[rec.uuid!] = rec;
        }
      }
      for (final r in associatedByUuid.values) {
        await returnReceiptProviderSingle()
            .deleteReceiptWithoutUpdatingInventory(receipt: r);
      }
      if (productNames.isNotEmpty) {
        await returnEventsLogProvider().createLog(
          returnEventsLogProvider().invoiceAdapter(
            invoice,
            productNames,
            3,
          ),
        );
      }

      await mainLocalLog(
        '✅ Invoice and inventory successfully Delete and Updated.',
      );

      await loadInvoicesOffline(
        returnShopProvider().userShop()!.shopId!,
      );

      await mainLocalLog(
        'Totally Finished Deleting Invoices',
      );
      notifyListeners();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Deleting Invoice: ${e.toString()}',
      );
      return 0;
    }
  }

  // DELETE an Invoice Without Updating Inventory
  Future<int> deleteInvoiceWithoutUpdatingInventory({
    required TempInvoice invoice,
  }) async {
    try {
      await mainLocalLog('Deleting Invoice Offline');
      await InvoicesFunc().deleteInvoices(
        invoice.uuid ?? '',
      );
      var containsCreated =
          CreatedInvoicesFunc()
              .getInvoices()
              .where(
                (inv) => inv.invoice.uuid == invoice.uuid,
              )
              .toList();
      var containsUpdate = UpdatedInvoicesFunc()
          .getInvoiceIds()
          .where(
            (inv) =>
                inv.updatedInvoice.uuid == invoice.uuid,
          );
      if (containsCreated.isNotEmpty) {
        await CreatedInvoicesFunc().deleteInvoice(
          invoice.uuid ?? '',
        );
      } else {
        await DeletedInvoicesFunc().createDeletedInvoice(
          DeletedInvoices(invoiceUuid: invoice.uuid ?? ''),
        );
      }
      if (containsUpdate.isNotEmpty) {
        await UpdatedInvoicesFunc().deleteUpdatedInvoice(
          invoice.uuid ?? '',
        );
      }
      await ProductRecordFunc()
          .deleteRecordsInInvoiceWithoutUpdatingInventory(
            invoice: invoice,
          );
      final associatedByUuid = <String, TempMainReceipt>{};
      for (final rec in [
        ...returnReceiptProviderSingle().receipts,
        ...MainReceiptFunc().getReceipts(),
      ]) {
        if (rec.invoiceUuid == invoice.uuid && rec.uuid != null) {
          associatedByUuid[rec.uuid!] = rec;
        }
      }
      for (final r in associatedByUuid.values) {
        await returnReceiptProviderSingle()
            .deleteReceiptWithoutUpdatingInventory(receipt: r);
      }
      // }

      await mainLocalLog(
        '✅ Invoice and inventory successfully Delete and Updated.',
      );

      await loadInvoicesOffline(
        returnShopProvider().userShop()!.shopId!,
      );

      await mainLocalLog(
        'Totally Finished Deleting Invoice',
      );
      notifyListeners();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Deleting Invoice without Updating Inventory: ${e.toString()}',
      );
      return 0;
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

  String? comment;

  void setComment({required String? newComment}) {
    comment = newComment;
    notifyListeners();
  }

  int paymentOption = 1;
  PaymentMethod? selectedBank;
  String? selectedBankName;

  void setSelectedBank(PaymentMethod? bank) {
    selectedBank = bank;
    selectedBankName = bank?.displayName;
    notifyListeners();
  }

  void setSelectedBankName(String? name) {
    selectedBankName = name;
    if (name == null) {
      selectedBank = null;
    } else {
      final customBanks =
          returnShopProvider().getCustomPaymentMethods();
      final match = customBanks.where(
        (b) => b.matchesLabel(name),
      );
      selectedBank =
          match.isNotEmpty
              ? match.first
              : PaymentMethod(bankName: name);
    }
    notifyListeners();
  }

  void changePaymentOptions(int index) {
    paymentOption = index;
    notifyListeners();
  }

  bool isBalanceSufficient(
    String customerUuid,
    double enteredValue,
  ) {
    List<TempCustomersClass> customers =
        returnCustomersSingle().customers
            .where((item) => item.uuid == customerUuid)
            .toList();
    if (customers.isNotEmpty) {
      var customer = customers.first;
      return customer.getBalance() >= enteredValue;
    } else {
      return false;
    }
  }

  Future<int> payAllCustomersBalance({
    required List<TempInvoice> invoices,
    required double cashAmount,
    required double bankAmount,
    required double customerAmount,
  }) async {
    try {
      double remainingCash = cashAmount;
      double remainingBank = bankAmount;
      double remainingCustomer = customerAmount;

      for (var item in invoices) {
        final balance = item.getBalance();
        if (balance <= 0.01) continue;

        double invCash = 0;
        double invBank = 0;
        double invCustomer = 0;
        double needed = balance;

        if (remainingCash > 0 && needed > 0) {
          invCash =
              remainingCash >= needed ? needed : remainingCash;
          remainingCash -= invCash;
          needed -= invCash;
        }
        if (remainingBank > 0 && needed > 0) {
          invBank =
              remainingBank >= needed ? needed : remainingBank;
          remainingBank -= invBank;
          needed -= invBank;
        }
        if (remainingCustomer > 0 && needed > 0) {
          invCustomer =
              remainingCustomer >= needed
                  ? needed
                  : remainingCustomer;
          remainingCustomer -= invCustomer;
          needed -= invCustomer;
        }

        final paid = invCash + invBank + invCustomer;
        if (paid <= 0.0001) continue;

        await makeInvoicePayment(
          invoice: item,
          salesRecords: item.getItems(),
          currentPayment: paid,
          cashAmount: invCash,
          bankAmount: invBank,
          customerAmount: invCustomer,
          isMultiple: true,
        );
      }
      syncData();
      await mainLocalLog(
        'Finished Paying all Customers Invoices Success',
      );
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Paying all Customers Invoices: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> makeInvoicePayment({
    required TempInvoice invoice,
    required List<TempProductSaleRecord> salesRecords,
    required double currentPayment,
    required double cashAmount,
    required double bankAmount,
    required double customerAmount,
    String? comment,
    bool? isMultiple,
    DateTime? paymentDate,
    String? paymentMethod,
    // The amounts per method, saved as they are (custom bank names
    // kept), with [entriesBank] as the receipt's selected bank; used by a
    // room booking's Add Payment. Without them the entries are built
    // from the amounts and the bank picked on this provider.
    List<PaymentEntry>? entries,
    PaymentMethod? entriesBank,
    String? collectorDepartmentUuid,
    String? collectorDepartmentName,
  }) async {
    try {
      final createdAt =
          paymentDate ?? DateTime.now().toUtc();
      final actor = currentUser();
      final actorId =
          actor.userId ?? AuthService().currentUser ?? '';
      final actorName =
          '${actor.name} ${actor.lastName ?? ''}'.trim();
      final manageDepts =
          returnShopProvider()
              .userShop()
              ?.manageDepartments ==
          true;
      final currentDept =
          manageDepts
              ? returnDepartmentProvider()
                  .currentDepartment()
              : null;
      final resolvedDeptUuid =
          manageDepts
              ? (currentDept?.uuid ??
                  collectorDepartmentUuid ??
                  invoice.departmentUuidNew)
              : invoice.departmentUuidNew;
      final resolvedDeptName =
          manageDepts
              ? (currentDept?.name ??
                  collectorDepartmentName ??
                  invoice.departmentName)
              : invoice.departmentName;
      final resolvedBankName =
          selectedBank?.displayName ?? selectedBankName;
      final effectivePaymentMethod =
          paymentMethod ??
          (entries != null
              ? PaymentBreakdown(entries).label
              : null) ??
          (bankAmount > 0 &&
                  cashAmount == 0 &&
                  customerAmount == 0
              ? (resolvedBankName ?? PaymentMethods.bank)
              : PaymentBreakdown.fromAmounts(
                bank: bankAmount,
                cash: cashAmount,
                account: customerAmount,
              ).label);

      TempMainReceipt receipt = TempMainReceipt(
        tempItems: null,
        orderUuid: null,
        salesTypeIndex: 2,
        comment: comment,
        subStaffName: invoice.subStaffName,
        createdAt: createdAt,
        shopId: invoice.shopId,
        staffId: actorId,
        staffName: actorName,
        checkoutStaffUuid: actorId,
        checkoutStaffName: actorName,
        paymentMethod: effectivePaymentMethod,
        bank: bankAmount,
        customerAccount: customerAmount,
        cashAlt: cashAmount,
        isInvoice: true,
        customerName: invoice.customerName,
        customerUuid: invoice.customerUuid,
        departmentName: resolvedDeptName,
        departmentUuidNew: resolvedDeptUuid,
        invoiceUuid: invoice.uuid,
        bookingUuid: invoice.bookingUuid,
        uuid: uuidGen(),
        generalDiscount: invoice.generalDiscount,
        fixedDiscount: invoice.fixedDiscount,
        vat: invoice.vat,
        serviceCharge: invoice.serviceCharge,
        originalCost: invoice.originalCost,
        balance: invoice.getBalance() - currentPayment,
        subStaffUuid: invoice.subStaffUuid,
        cartName: invoice.cartName,
        paymentEntries:
            entries != null
                ? entries
                    .where((e) => e.amount > 0)
                    .toList()
                : [
                  if (cashAmount > 0)
                    PaymentEntry(
                      method: PaymentMethods.cash,
                      amount: cashAmount,
                    ),
                  if (bankAmount > 0)
                    PaymentEntry(
                      method:
                          resolvedBankName ??
                          PaymentMethods.bank,
                      amount: bankAmount,
                    ),
                  if (customerAmount > 0)
                    PaymentEntry(
                      method: PaymentMethods.account,
                      amount: customerAmount,
                    ),
                ],
        selectedBank: entriesBank ?? selectedBank,
      );

      // Built before the receipt is saved so the same lines are
      // stored in receipt.items and in product_sales.
      final productSaleRecords =
          salesRecords.map((record) {
            mainLocalLog(
              'Sales Record about to be Created',
            );
            return TempProductSaleRecord(
              // A payment's lines are the invoice's: same service,
              // but the status lives on the invoice line only.
              serviceUuid: record.serviceUuid,
              serviceStatus: null,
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
              isVoid: record.isVoid ?? false,
              customPriceSet: record.customPriceSet,
              createdAt: createdAt,
              productId: record.productId,
              productUuid: record.productUuid,
              productName: record.productName,
              shopId: invoice.shopId,
              staffId: actorId,
              staffName: actorName,
              // customerId: customerId,
              customerUuid: invoice.customerUuid,
              customerName: invoice.customerName,
              recepitId: 0,
              receiptUuid: receipt.uuid,
              quantity: record.quantity,
              revenue: calcSalesRecordRevenue(
                invoceTotalAmount:
                    invoice.getTotalMainRevenueInvoice(),
                receiptPayment: currentPayment,
                salesRecodRevenue: record.revenue,
              ),
              costPrice: calcSalesRecordCostPrice(
                invoceTotalAmount:
                    invoice.getTotalMainRevenueInvoice(),
                receiptPayment: currentPayment,
                salesRecodCostPrice:
                    (record.costPrice ?? 0),
              ),
              discountedAmount:
                  calcSalesRecordDiscountedAmount(
                    invoceTotalAmount:
                        invoice
                            .getTotalMainRevenueInvoice(),
                    receiptPayment: currentPayment,
                    salesRecodDiscountedAmount:
                        (record.discountedAmount ?? 0),
                  ),
              originalCost: calcSalesRecordOriginalCost(
                invoceTotalAmount:
                    invoice.getTotalMainRevenueInvoice(),
                receiptPayment: currentPayment,
                salesRecodOriginalCost:
                    (record.originalCost ?? 0),
              ),
              discount: record.discount,
              fixedDiscount: record.fixedDiscount,

              addToStock: record.addToStock,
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
              unit: record.unit,
              useWholeSalePrice: record.useWholeSalePrice,
              useGroupQuantity: record.useGroupQuantity,
              qttyPerGroup: record.qttyPerGroup,
              // invoiceUuid: invoice.uuid,
            );
          }).toList();
      receipt.items = productSaleRecords;

      await mainLocalLog('Checkout Started');
      var res = await returnReceiptProviderSingle()
          .createReceipt(receipt);
      if (res != null) {
        await mainLocalLog('Receipt Created');

        await returnEventsLogProvider().createLog(
          returnEventsLogProvider().receiptAdapter(
            receipt,
            salesRecords
                .map((rec) => rec.productName)
                .toList(),
            1,
          ),
        );

        await mainLocalLog(
          'Creating Record Sales About to Start',
        );
        // await returnReceiptProviderSingle()
        //     .createProductSaleRecord(
        //       records: productSaleRecords,
        //       isPartPayment: true,
        //     );
        await mainLocalLog('Sales Record Inserted');
        // invoice.balance =
        //    invoice.getBalance() - currentPayment;
        // invoice.status =
        await updateInvoice(
          invoice: invoice,
          // records: productSaleRecords,
        );
        await returnReceiptProviderSingle()
            .loadReceiptsOffline(shopId());
        if (isMultiple != true) {
          returnData().syncData();
        }
        await mainLocalLog(
          'Context is Not Mounted So Offline Data Cannot Be Synchronized',
        );
        notifyListeners();
        return 1;
      } else {
        await mainLocalLog(
          'Failed to Create Receipt From Invoice',
        );
        return 0;
      }
    } catch (e) {
      await mainLocalLog(
        'Error Creating Receipt From Invoice: ${e.toString()}',
      );
      return 0;
    }
  }

  double calcSalesRecordRevenue({
    required double invoceTotalAmount,
    required double receiptPayment,
    required double salesRecodRevenue,
  }) {
    if (invoceTotalAmount <= 0) return 0.0;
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
    if (invoceTotalAmount <= 0) return 0.0;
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
    if (invoceTotalAmount <= 0) return 0.0;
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
    if (invoceTotalAmount <= 0) return 0.0;
    double paymentPercent =
        ((receiptPayment * 100) / invoceTotalAmount);
    double result =
        ((paymentPercent * salesRecodOriginalCost) / 100);
    return result;
  }

  Future<void> onEditInvoice({
    required TempInvoice invoice,
    required BuildContext context,
  }) async {
    SalesAuthAction().editReceiptAction(
      context: context,
      action: () async {
        // final saleRecords =
        //     returnReceiptProvider(context, listen: false)
        //         .produtRecordSalesMain
        //         .where((r) => r.invoiceUuid == invoice.uuid)
        //         .toList();

        // Convert them back to cart items
        final cartItems = convertInvoiceToCartItems(
          invoice: invoice,
          saleRecords: invoice.getItemsNoVoid() ?? [],
          context: context,
        );

        final tempCartItems = convertInvoiceToCartItems(
          invoice: invoice,
          saleRecords: invoice.getItemsNoVoid() ?? [],
          context: context,
        );

        if (returnSalesProvider()
            .currentMainCart()
            .cartQueue
            .where(
              (cart) =>
                  cart.invoiceUuidEdit != null &&
                  cart.invoiceUuidEdit == invoice.uuid,
            )
            .isEmpty) {
          var newId = uuidGen();
          var tempCart = TempCart(
            tempCartItems: tempCartItems,
            comment: invoice.comment,
            timeOfDay: null,
            hasPrintedDocket: false,
            subStaffName: invoice.subStaffName,
            customDate: null,
            departmentName: invoice.departmentName,
            departmentUuid: invoice.departmentUuidNew,
            staffId: invoice.staffId,
            staffName: invoice.staffName,
            id: newId,
            fixedDiscount: invoice.fixedDiscount,
            createdDate: invoice.createdAt,
            cartItems: cartItems,
            cartItemTypeIndex: 2,
            orderUuidEdit: null,
            discount: invoice.generalDiscount,
            invoiceUuidEdit: invoice.uuid,
            paymentMethod:
                invoice.paymentMethod == 'Cash'
                    ? 0
                    : (invoice.paymentMethod == 'Split'
                        ? 2
                        : 1),
            selectedCustomer: invoice.customerUuid,
            selectedCustomerName: invoice.customerName,
            isReceiptEdit: true,
            subStaffUuid: invoice.subStaffUuid,
            // An invoice made from a booking stays linked to it.
            bookingUuid: invoice.bookingUuid,
          );
          await returnSalesProvider().addNewCart(
            context,
            tempCart,
          );
          if (!returnSalesProvider().checkIfCartExists(tempCart.id!)) {
            return;
          }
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
              fixedDiscount: invoice.fixedDiscount,
              percentDiscount: invoice.generalDiscount,
              vat: invoice.vat ?? 0,
              cashBack: invoice.getCustomerReward(),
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
                      cart.invoiceUuidEdit == invoice.uuid,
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

  // The line's unit, wastage unit and price, added back from the
  // invoice line's snapshot if they were removed from the item.
  static TempProductClass editLineProduct({
    required TempProductSaleRecord record,
    required TempProductClass product,
    void Function(String message)? onMissing,
  }) {
    return product.withLineSnapshot(
      unitUuids: [
        record.unitUuid,
        if (record.manageSalesWastage == true)
          record.wastageUnitUuid,
      ],
      snapshotUnits: record.getUnitListFinal(),
      priceUuid: record.priceUuid,
      snapshotPrices: record.getPriceListFinal(),
      onMissing:
          onMissing ?? (message) => mainLocalLog(message),
    );
  }

  // EDIT Invoice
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
      voidReason: record.voidReason,
      voidedByName: record.voidedByName,
      voidedAt: record.voidedAt,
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
    );
  }

  List<TempCartItem> convertInvoiceToCartItems({
    required TempInvoice invoice,
    required List<TempProductSaleRecord> saleRecords,
    required BuildContext context,
  }) {
    List<TempCartItem> cartItems = [];

    for (var record in saleRecords) {
      // A service line keeps its service, never a custom item.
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
        newProduct.pricesList = record.getPriceListFinal();
        if (record.dimensionUnit != null) {
          newProduct.dimensionUnit = record.dimensionUnit;
        }
        if (record.dimensionUnitConversion != null &&
            record.dimensionUnitConversion! > 0) {
          newProduct.dimensionUnitConversion =
              record.dimensionUnitConversion;
        }

        if (newRecord.unitUuid == null ||
            !newProduct.getUnitsList().any(
              (u) => u.uuid == newRecord.unitUuid,
            )) {
          final matchedUnit =
              newProduct.getUnitsList().where((u) {
                final recUnit =
                    newRecord.unit?.trim().toLowerCase() ??
                    '';
                final uName = u.name.trim().toLowerCase();
                return uName == recUnit ||
                    (recUnit.isNotEmpty &&
                        recUnit.startsWith(uName));
              }).firstOrNull;
          if (matchedUnit != null) {
            newRecord.unitUuid = matchedUnit.uuid;
          }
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
          setCustomPrice: record.customPriceSet,
          isManaged: record.isProductManaged ?? false,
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
          groupUnit: 'Group(s)',
          storageUuid: null,
          qttyPerGroup: null,
          name: record.productName,
          unit: record.unit ?? 'Unit(s)',
          isRefundable: false,
          costPrice: costPrice,
          shopId: record.shopId,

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

        if (newRecord.unitUuid == null ||
            !productNew.getUnitsList().any(
              (u) => u.uuid == newRecord.unitUuid,
            )) {
          final matchedUnit =
              productNew.getUnitsList().where((u) {
                final recUnit =
                    newRecord.unit?.trim().toLowerCase() ??
                    '';
                final uName = u.name.trim().toLowerCase();
                return uName == recUnit ||
                    (recUnit.isNotEmpty &&
                        recUnit.startsWith(uName));
              }).firstOrNull;
          if (matchedUnit != null) {
            newRecord.unitUuid = matchedUnit.uuid;
          }
        }

        final cartItem = saleRecordToCartItem(
          record: newRecord,
          product: productNew,
        );
        cartItems.add(cartItem);
      }
    }

    return cartItems;
  }

  Future<dynamic> cancelInvoiceEdit(BuildContext context) {
    return showDialog(
      context: context,
      builder: (context) {
        return ConfirmationAlert(
          theme: returnTheme(context, listen: false),
          message:
              'You are currently editing this invoice, are you sure you want to cancel this edit?',
          title: 'Cancel Edit?',
          action: () async {
            if (returnSalesProvider()
                .currentCart()
                .isReceiptEdit) {
              final editCartId =
                  returnSalesProvider().cartIdCache;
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
                    staffName:
                        "${currentUser().name} ${currentUser().lastName}",
                    id: uuidGen(),
                  ),
                );
              }

              if (context.mounted) {
                await returnSalesProvider().deleteCart(
                  cartId: editCartId,
                  context: context,
                );
              }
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
      if (sid != null &&
          !_isRangeFetched(sid, date, date)) {
        loadInvoices(sid, startDate: date, endDate: date);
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
    if (sid != null &&
        !_isRangeFetched(sid, rangeStart, endOfrange)) {
      loadInvoices(
        sid,
        startDate: rangeStart,
        endDate: endOfrange,
      );
    }
    notifyListeners();
  }

  List<TempInvoice> departmentInvoices() {
    return invoicesMain.where((cat) {
      return returnDepartmentProvider()
          .matchesCurrentDepartment(
            departmentUuid: cat.departmentUuidNew,
          );
    }).toList();
  }

  List<TempInvoice> returnAllOrSetDateInvoices() {
    if (dateSet == null &&
        rangeEndDate == null &&
        rangeStartDate == null) {
      final canViewAll = authorization(
        authorized: Authorizations().viewAllTransactionRecords,
      );
      final currentUid = currentUser().userId;
      final baseList = departmentInvoices();
      if (!canViewAll) {
        return baseList
            .where((invoice) => invoice.staffId == currentUid)
            .toList();
      }
      return baseList;
    } else {
      return returnInvoicesByDayOrWeekAll();
    }
  }

  List<TempInvoice> returnUnpaidInvoices({
    bool ignoreDepartment = false,
  }) {
    return returnInvoicesBasedOnPaymentStatus(
          ignoreDepartment: ignoreDepartment,
        )
        .where((inv) => inv.getInvoiceStatus() == 0)
        .toList();
  }

  List<TempInvoice> returnPartiallyPaidInvoices({
    bool ignoreDepartment = false,
  }) {
    return returnInvoicesBasedOnPaymentStatus(
          ignoreDepartment: ignoreDepartment,
        )
        .where((inv) => inv.getInvoiceStatus() == 1)
        .toList();
  }

  List<TempInvoice> returnPaidInvoices({
    bool ignoreDepartment = false,
  }) {
    return returnInvoicesBasedOnPaymentStatus(
          ignoreDepartment: ignoreDepartment,
        )
        .where((inv) => inv.getInvoiceStatus() == 2)
        .toList();
  }

  int invoicePaymentStatusIndex = 0;

  void selectPaymentStatus(int index) {
    invoicePaymentStatusIndex = index;
    notifyListeners();
  }

  List<TempInvoice> returnInvoicesBasedOnPaymentStatus({
    bool ignoreDepartment = false,
  }) {
    final canViewAll = authorization(
      authorized: Authorizations().viewAllTransactionRecords,
    );
    final currentUid = currentUser().userId;
    var baseList =
        ignoreDepartment ? invoicesMain : departmentInvoices();
    if (!canViewAll) {
      baseList =
          baseList
              .where((invoice) => invoice.staffId == currentUid)
              .toList();
    }
    if (rangeStartDate != null) {
      return baseList.where((invoice) {
        final created = invoice.createdAt.toLocal();
        return !created.isBefore(
              fourAm(rangeStartDate ?? DateTime.now()),
            ) &&
            !created.isAfter(
              fourAmNextDay(rangeEndDate ?? DateTime.now()),
            );
      }).toList();
    }

    if (dateSet != null) {
      return baseList.where((invoice) {
        final created = invoice.createdAt.toLocal();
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
    return baseList;
  }

  List<TempInvoice> returnInvoicesByDayOrWeekAll({
    bool ignoreDepartment = false,
  }) {
    if (invoicePaymentStatusIndex == 0) {
      return returnUnpaidInvoices(
        ignoreDepartment: ignoreDepartment,
      );
    } else if (invoicePaymentStatusIndex == 1) {
      return returnPaidInvoices(
        ignoreDepartment: ignoreDepartment,
      );
    } else if (invoicePaymentStatusIndex == 2) {
      return returnPartiallyPaidInvoices(
        ignoreDepartment: ignoreDepartment,
      );
    } else {
      return returnInvoicesBasedOnPaymentStatus(
        ignoreDepartment: ignoreDepartment,
      ).toList();
    }
  }

  double getTotalRevenueForSelectedDayAll({
    String? staffId,
    String? customerId,
    String? subStaffId,
  }) {
    double tempTotalRevenue = 0;
    final ignoreDeptForCustomer =
        customerId != null &&
        returnShopProvider().userShop()?.customersByDepartment != true;

    for (var invoice
        in (staffId != null
            ? returnInvoicesByDayOrWeekAll().where(
              (rec) => rec.staffId == staffId,
            )
            : subStaffId != null
            ? returnInvoicesByDayOrWeekAll().where(
              (rec) => rec.subStaffUuid == subStaffId,
            )
            : customerId != null
            ? returnInvoicesByDayOrWeekAll(
              ignoreDepartment: ignoreDeptForCustomer,
            ).where(
              (rec) => rec.customerUuid == customerId,
            )
            : returnInvoicesByDayOrWeekAll())) {
      tempTotalRevenue += invoice.getBalance();
    }

    return tempTotalRevenue;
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

  Future<void> createInvoicesSync(
    // BuildContext context,
  ) async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (CreatedInvoicesFunc().getInvoices().isNotEmpty &&
          isOnline) {
        final tempInvoice =
            CreatedInvoicesFunc().getInvoices().toList();
        // createdAt is serialized to UTC in toJson(); don't mutate the
        // shared in-memory invoice.
        var newInvoices = tempInvoice;
        int count = 0;
        for (var item in newInvoices) {
          try {
            // Insert all at once
            await supabase
                .from('invoices')
                .insert(item.invoice.toJson());
            count++;
            await CreatedInvoicesFunc().deleteInvoice(
              item.invoice.uuid!,
            );
          } on PostgrestException catch (e) {
            if (e.code == '23505') {
              await CreatedInvoicesFunc().deleteInvoice(
                item.invoice.uuid!,
              );
            }
            await mainLocalLog(
              'Error Synchronizing Invoice ${item.invoice.bank + item.invoice.cashAlt}: $e',
            );
          }
        }

        await mainLocalLog(
          '$count items added successfully ✅',
        );
        await mainLocalLog(
          'Mounted, refreshing Invoices ✅',
        );
        await loadInvoices(
          returnShopProvider().userShop()!.shopId!,
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Invoices insert failed ❌: $e',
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

  Future<void> deleteInvoicesSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (DeletedInvoicesFunc()
              .getInvoiceIds()
              .isNotEmpty &&
          isOnline) {
        final tempInvoice =
            DeletedInvoicesFunc().getInvoiceIds().toList();

        for (var inv in tempInvoice) {
          try {
            await supabase
                .from('invoices')
                .delete()
                .eq('invoice_uuid', inv.invoiceUuid);

            await DeletedInvoicesFunc()
                .deletedDeletedInvoices(inv.invoiceUuid);
            await mainLocalLog(
              'Invoice ${inv.invoiceUuid} remote deletion succeeded ✅',
            );
          } catch (e) {
            await mainLocalLog(
              'Error Syncing Deleted Invoice ${inv.invoiceUuid}: ${e.toString()}',
            );
          }
        }

        if (DeletedInvoicesFunc().getInvoiceIds().isEmpty) {
          await mainLocalLog(
            'All Unsynced Deleted Invoices Cleared ✅',
          );
          await loadInvoices(
            returnShopProvider().userShop()!.shopId!,
          );
        } else {
          await mainLocalLog(
            'Some deleted invoices could not be synced and remain in queue.',
          );
        }
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Invoices Deleted failed ❌: $e',
      );
    }
  }

  //
  //
  //
  //
  //
  Future<void> updateInvoicesSync(
    // BuildContext context,
  ) async {
    try {
      bool isOnline = await connectivity.isOnline();
      await mainLocalLog(
        UpdatedInvoicesFunc()
            .getInvoiceIds()
            .length
            .toString(),
      );

      if (UpdatedInvoicesFunc()
              .getInvoiceIds()
              .isNotEmpty &&
          isOnline) {
        final updatedInvoices =
            UpdatedInvoicesFunc().getInvoiceIds();

        for (final updated in updatedInvoices) {
          final localInvoices = updated.updatedInvoice;

          localInvoices.updatedAt ??=
              DateTime.now().toLocal();

          if (localInvoices.uuid == null) {
            await mainLocalLog(
              'Local Invoices Uuid is Null',
            );
            continue;
          }
          try {
          final remoteData =
              await supabase
                  .from('invoices')
                  .select('invoice_uuid, updated_at')
                  .eq('invoice_uuid', localInvoices.uuid!)
                  .maybeSingle();

          if (remoteData == null) {
            await mainLocalLog(
              'Skipped Invoice ${localInvoices.uuid}, deleted remotely',
            );
            await UpdatedInvoicesFunc()
                .deleteUpdatedInvoice(
                  localInvoices.uuid ?? '',
                );
          } else {
            final remoteUpdatedAtRaw =
                remoteData['updated_at'];
            final remoteUpdatedAt =
                remoteUpdatedAtRaw == null
                    ? null
                    : DateTime.parse(
                      remoteUpdatedAtRaw,
                    ).toUtc();

            localInvoices.updatedAt =
                (localInvoices.updatedAt ?? DateTime.now())
                    .toUtc(); // ✅ keep both UTC
            await mainLocalLog(
              "Local updatedAt: ${localInvoices.updatedAt}",
            );
            await mainLocalLog(
              "Remote updatedAt: $remoteUpdatedAt",
            );

            if (remoteUpdatedAt == null ||
                localInvoices.updatedAt!.isAfter(
                  remoteUpdatedAt,
                )) {
              await supabase
                  .from('invoices')
                  .update(localInvoices.toJson())
                  .eq('invoice_uuid', localInvoices.uuid!);
              await mainLocalLog(
                'Updated Invoices with uuid ${localInvoices.uuid}',
              );
              await UpdatedInvoicesFunc()
                  .deleteUpdatedInvoice(
                    localInvoices.uuid ?? '',
                  );
            } else {
              await mainLocalLog(
                'Skipped Invoices ${localInvoices.uuid}, remote is newer ✅',
              );
              await UpdatedInvoicesFunc()
                  .deleteUpdatedInvoice(
                    localInvoices.uuid ?? '',
                  );
            }
          }
          } catch (e) {
            await mainLocalLog(
              'Error Synchronizing Updated Invoice ${localInvoices.uuid}: $e',
            );
          }
        }
        await mainLocalLog(
          'Unsynced updated Invoices cleared',
        );
        await mainLocalLog(
          'Mounted, refreshing Invoices ✅',
        );
        await loadInvoices(
          returnShopProvider().userShop()!.shopId!,
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Invoices update failed ❌: $e',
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
}
