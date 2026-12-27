import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_event_log/temp_event_log_class.dart';
import 'package:stockall/classes/temp_item_history/item_history.dart';
import 'package:stockall/classes/temp_item_history/item_history_event_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_storage_item_history/storage_item_history.dart';
import 'package:stockall/classes/temp_storage_item_history/storage_item_history_event_class.dart';
import 'package:stockall/classes/temp_storage_product/storage_transfer.dart';
import 'package:stockall/classes/temp_storage_product/temp_storage_products.dart';
import 'package:stockall/classes/temp_storage_records/storage_record.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/local_database/storage_records/storage_records_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StorageRecordDraftItem {
  final TempStorageProducts storageProduct;
  final double quantity;
  final String? unitUuid;
  final String unitName;
  final TempProductClass? destinationProduct;
  final String? destinationDepartmentUuid;
  final String? destinationDepartmentName;

  const StorageRecordDraftItem({
    required this.storageProduct,
    required this.quantity,
    this.unitUuid,
    required this.unitName,
    this.destinationProduct,
    this.destinationDepartmentUuid,
    this.destinationDepartmentName,
  });
}

class StorageRecordResult {
  final bool isOk;
  final String? error;
  final StorageRecord? record;

  const StorageRecordResult._({required this.isOk, this.error, this.record});

  factory StorageRecordResult.ok(StorageRecord record) =>
      StorageRecordResult._(isOk: true, record: record);

  factory StorageRecordResult.error(String message) =>
      StorageRecordResult._(isOk: false, error: message);
}

class StorageRecordsProvider extends ChangeNotifier {
  static final StorageRecordsProvider _instance =
      StorageRecordsProvider._internal();
  factory StorageRecordsProvider() => _instance;
  StorageRecordsProvider._internal();

  final SupabaseClient supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'storage_records';

  List<StorageRecord> recordsMain = [];
  bool isLoading = false;

  StorageRecord? recordByUuid(String uuid) {
    for (final r in recordsMain) {
      if (r.uuid == uuid) return r;
    }
    return null;
  }

  void clearRecords() {
    recordsMain.clear();
    notifyListeners();
  }

  String _currentStaffName() {
    final user = currentUser();
    return '${user.name} ${user.lastName ?? ''}'.trim();
  }

  /// Creates a single bulk Storage Record (Stock-Out, Stock-In, or Return),
  /// updates every storage item's quantity, updates optional destination sales
  /// products, writes matching StorageItemHistory & ItemHistory entries,
  /// saves offline, and queues/runs sync.
  Future<StorageRecordResult> createStorageRecordWithItems({
    required int recordType,
    required List<StorageRecordDraftItem> draftItems,
    String? collectorUuid,
    String? collectorName,
    bool isCollectorSubStaff = false,
    String? departmentUuid,
    String? departmentName,
    String? comment,
  }) async {
    if (draftItems.isEmpty) {
      return StorageRecordResult.error('Add at least one item first.');
    }

    try {
      final sid = shopId();
      final now = DateTime.now();
      final recordUuid = uuidGen();
      final user = currentUser();
      final storekeeperId = user.userId ?? AuthService().currentUser;
      final storekeeperName = _currentStaffName();
      final currentDept = returnDepartmentProvider().currentDepartment();
      final shortRef =
          recordUuid.split('-').first.substring(0, 6).toUpperCase();

      final isStockOut = recordType == StorageRecordType.stockOut;
      final isReturn = recordType == StorageRecordType.returnItem;
      final isStockIn = recordType == StorageRecordType.stockIn;
      final isIncrement = !isStockOut;

      // Stock-In does not involve a collecting staff or department; the
      // storekeeper is automatically recorded as the creator.
      final effectiveCollectorUuid = isStockIn ? null : collectorUuid;
      final effectiveCollectorName = isStockIn ? null : collectorName;
      final effectiveIsCollectorSubStaff =
          isStockIn ? false : isCollectorSubStaff;
      final effectiveDepartmentUuid = isStockIn ? null : departmentUuid;
      final effectiveDepartmentName = isStockIn ? null : departmentName;

      final historyTitle =
          isStockOut
              ? 'Stock Out'
              : isReturn
              ? 'Return Item'
              : 'Stock In';
      final historyEvent =
          isStockOut
              ? StorageItemHistoryEventClass.stockOut
              : isReturn
              ? StorageItemHistoryEventClass.returnEvent
              : StorageItemHistoryEventClass.stockIn;

      // Atomic pre-validation pass across the entire batch before mutating any
      // stock (handles duplicate items in one receipt and switching record type
      // after items were added).
      final Map<String, double> totalStorageActualOut = {};
      final Map<String, double> totalSalesActualOut = {};
      for (final draft in draftItems) {
        if (draft.quantity <= 0) {
          return StorageRecordResult.error(
            'Quantity for ${draft.storageProduct.name} must be greater than 0.',
          );
        }
        final latestStorage =
            returnStorageProductProvider().storageProductListMain
                .where((p) => p.uuid == draft.storageProduct.uuid)
                .firstOrNull ??
            draft.storageProduct;
        final selectedUnit = latestStorage.getProductUnit(
          unitUuid: draft.unitUuid,
        );
        final actualAmount = latestStorage.actualFromUnit(
          selectedUnit,
          draft.quantity,
        );
        final storageKey = latestStorage.uuid ?? latestStorage.name;
        if (isStockOut) {
          final nextTotal =
              (totalStorageActualOut[storageKey] ?? 0.0) + actualAmount;
          totalStorageActualOut[storageKey] = nextTotal;
          final available = latestStorage.getActualQuantity() ?? 0.0;
          if (nextTotal > available + 0.0001) {
            final pri = latestStorage.getProductUnit();
            final availDisp = pri.getQuantityEquivDivided(
              index: 4,
              newQuantity: available,
            );
            return StorageRecordResult.error(
              'Insufficient stock for ${latestStorage.name}: only ${formatLargeNumberDouble(availDisp)} ${pri.name} available.',
            );
          }
        }
        if ((isStockOut || isReturn) && draft.destinationProduct != null) {
          final latestSales =
              returnData().productListMain
                  .where((p) => p.uuid == draft.destinationProduct!.uuid)
                  .firstOrNull ??
              draft.destinationProduct!;
          if (!storageCanManage(latestStorage, latestSales)) {
            return StorageRecordResult.error(
              '${latestSales.name} and ${latestStorage.name} have incompatible dimension types.',
            );
          }
          if (isReturn && latestSales.isManaged) {
            final salesKey = latestSales.uuid ?? latestSales.name;
            final nextSalesTotal =
                (totalSalesActualOut[salesKey] ?? 0.0) + actualAmount;
            totalSalesActualOut[salesKey] = nextSalesTotal;
            final salesAvail = latestSales.getActualQuantity() ?? 0.0;
            if (nextSalesTotal > salesAvail + 0.0001) {
              final pri = latestSales.getProductUnit();
              final availDisp = pri.getQuantityEquivDivided(
                index: 1,
                newQuantity: salesAvail,
              );
              return StorageRecordResult.error(
                'Insufficient sales stock for ${latestSales.name}: only ${formatLargeNumberDouble(availDisp)} ${pri.name} available.',
              );
            }
          }
        }
      }

      final savedItems = <StorageRecordItem>[];

      for (final draft in draftItems) {
        final latestStorage =
            returnStorageProductProvider().storageProductListMain
                .where((p) => p.uuid == draft.storageProduct.uuid)
                .firstOrNull ??
            draft.storageProduct;

        final selectedUnit = latestStorage.getProductUnit(
          unitUuid: draft.unitUuid,
        );
        final primaryStorageUnit = latestStorage.getProductUnit();
        final actualAmount = latestStorage.actualFromUnit(
          selectedUnit,
          draft.quantity,
        );
        final double storageOldActual = latestStorage.getActualQuantity() ?? 0.0;

        TempProductClass? destProduct =
            (isStockOut || isReturn) ? draft.destinationProduct : null;
        if (destProduct != null) {
          destProduct =
              returnData().productListMain
                  .where((p) => p.uuid == destProduct!.uuid)
                  .firstOrNull ??
              destProduct;
        }

        final StorageTransferResult transfer;
        try {
          transfer = computeStorageTransfer(
            mode:
                isStockOut
                    ? StorageTransferMode.stockOut
                    : StorageTransferMode.stockIn,
            storage: latestStorage,
            sales: destProduct,
            actualAmount: actualAmount,
          );
        } on StorageTypeMismatch catch (e) {
          return StorageRecordResult.error(e.toString());
        }

        final updatedStorage = latestStorage.copyWith(
          quantity: transfer.storageQuantity,
        );
        final double storageNewActual =
            updatedStorage.getActualQuantity() ?? 0.0;
        final double storageOldDisplay = primaryStorageUnit
            .getQuantityEquivDivided(index: 4, newQuantity: storageOldActual);
        final double storageNewDisplay = primaryStorageUnit
            .getQuantityEquivDivided(index: 4, newQuantity: storageNewActual);
        final double storageChangeSelectedUnit = selectedUnit
            .getQuantityEquivDivided(
              index: 4,
              newQuantity: storageNewActual - storageOldActual,
            );
        final double storagePrimaryAbsDelta =
            (storageNewDisplay - storageOldDisplay).abs();
        final String formattedStorageUnit = formatHistoryUnit(
          selectedUnit: selectedUnit.name,
          primaryUnit: primaryStorageUnit.name,
          primaryQuantity: storagePrimaryAbsDelta,
        );

        // Update optional destination sales product (Stock-Out transfers in;
        // Return transfers back out of sales into storage).
        double? destOldDisplay;
        double? destNewDisplay;
        String? destUnit;

        if (destProduct != null && transfer.salesQuantity != null) {
          final latestSales = destProduct;
          final double salesOldActual = latestSales.getActualQuantity() ?? 0.0;
          final updatedSales = latestSales.copyWith(
            quantity: transfer.salesQuantity,
            isManaged: latestSales.isManaged,
          );
          final double salesNewActual = updatedSales.getActualQuantity() ?? 0.0;
          final salesPrimaryUnit = latestSales.getProductUnit();
          final double salesOld = salesPrimaryUnit.getQuantityEquivDivided(
            index: 1,
            newQuantity: salesOldActual,
          );
          final double salesNew = salesPrimaryUnit.getQuantityEquivDivided(
            index: 1,
            newQuantity: salesNewActual,
          );
          final double salesDeltaDisplay = salesNew - salesOld;
          final String formattedSalesUnit = formatHistoryUnit(
            selectedUnit: salesPrimaryUnit.name,
            primaryUnit: salesPrimaryUnit.name,
            primaryQuantity: salesDeltaDisplay.abs(),
          );
          destOldDisplay = salesOld;
          destNewDisplay = salesNew;
          destUnit = salesPrimaryUnit.name;

          final salesHistory = ItemHistory(
            uuid: uuidGen(),
            createdAt: now,
            shopId: sid,
            itemName: latestSales.name,
            itemUuid: latestSales.uuid,
            isManaged: latestSales.isManaged,
            title: isStockOut ? 'Stock In From Storage' : 'Returned To Storage',
            event:
                isStockOut
                    ? ItemHistoryEventClass.transferedIn
                    : ItemHistoryEventClass.transferedOut,
            source:
                isStockOut
                    ? ItemHistoryEventClass.storageSource
                    : ItemHistoryEventClass.productSource,
            destination:
                isStockOut
                    ? ItemHistoryEventClass.productDestination
                    : ItemHistoryEventClass.storageDestination,
            oldValue: formatLargeNumberDouble(salesOld),
            newValue: formatLargeNumberDouble(salesNew),
            staffId: storekeeperId,
            staffName: storekeeperName,
            departmentUuid:
                draft.destinationDepartmentUuid ??
                effectiveDepartmentUuid ??
                latestSales.departmentUuid,
            departmentName:
                draft.destinationDepartmentName ??
                effectiveDepartmentName ??
                latestSales.departmentName,
            desc:
                '${comment?.trim().isNotEmpty == true ? '${comment!.trim()} · ' : ''}Storage Record #$shortRef',
            isIncreased: salesNewActual > salesOldActual,
            quantityChange: salesDeltaDisplay,
            unit: formattedSalesUnit,
            primaryUnit: salesPrimaryUnit.name,
          );
          await returnData().updateProduct(
            itemHistory: salesHistory,
            includeQuantity: false,
            isIncrement: salesNewActual > salesOldActual,
            isQuantityUpdate: true,
            quantityChange: transfer.salesChange ?? 0,
            product: updatedSales,
          );
        }

        final targetDeptUuid =
            isStockIn
                ? null
                : (draft.destinationDepartmentUuid ??
                    effectiveDepartmentUuid ??
                    destProduct?.departmentUuid);
        final targetDeptName =
            isStockIn
                ? null
                : (draft.destinationDepartmentName ??
                    effectiveDepartmentName ??
                    destProduct?.departmentName);

        final storageHistory = StorageItemHistory(
          uuid: uuidGen(),
          createdAt: now,
          shopId: sid,
          title: historyTitle,
          event: historyEvent,
          source:
              isStockOut
                  ? StorageItemHistoryEventClass.storageSource
                  : isReturn
                  ? (destProduct != null
                      ? StorageItemHistoryEventClass.productSource
                      : StorageItemHistoryEventClass.manualSource)
                  : StorageItemHistoryEventClass.manualSource,
          destination:
              isStockOut
                  ? (destProduct != null
                      ? StorageItemHistoryEventClass.productDestination
                      : (targetDeptUuid != null
                          ? StorageItemHistoryEventClass.departmentDestination
                          : StorageItemHistoryEventClass.manualDestination))
                  : StorageItemHistoryEventClass.storageDestination,
          storageItemName: latestStorage.name,
          storageItemUuid: latestStorage.uuid,
          storageItemOldValue: formatLargeNumberDouble(storageOldDisplay),
          storageItemNewValue: formatLargeNumberDouble(storageNewDisplay),
          storageStaffId: storekeeperId,
          storageStaffName: storekeeperName,
          storageDepartmentUuid: currentDept?.uuid,
          storageDepartmentName: currentDept?.name,
          quantityChange: storageChangeSelectedUnit,
          isIncreased: isIncrement,
          storageUnit: formattedStorageUnit,
          storagePrimaryUnit: primaryStorageUnit.name,
          salesStaffUuid: effectiveCollectorUuid,
          salesStaffName: effectiveCollectorName,
          salesDepartmentUuid: targetDeptUuid,
          salesDepartmentName: targetDeptName,
          salesItemUuid: destProduct?.uuid,
          salesItemName: destProduct?.name,
          salesItemOldValue:
              destOldDisplay != null
                  ? formatLargeNumberDouble(destOldDisplay)
                  : null,
          salesItemNewValue:
              destNewDisplay != null
                  ? formatLargeNumberDouble(destNewDisplay)
                  : null,
          salesUnit: destUnit,
          salesPrimaryUnit: destProduct?.getProductUnit().name,
          trackingNumber: '#$shortRef',
          desc:
              '${comment?.trim().isNotEmpty == true ? '${comment!.trim()} · ' : ''}Storage Record #$shortRef',
        );

        await returnStorageProductProvider().updateProduct(
          product: updatedStorage,
          isQuantityUpdate: true,
          quantityChange: transfer.storageChange,
          isIncrement: storageNewActual > storageOldActual,
          storageItemHistory: storageHistory,
        );

        savedItems.add(
          StorageRecordItem(
            storageProductUuid: latestStorage.uuid ?? '',
            storageProductName: latestStorage.name,
            quantity: draft.quantity,
            actualQuantity: storagePrimaryAbsDelta,
            unitName: selectedUnit.name,
            primaryUnit: primaryStorageUnit.name,
            unitUuid: draft.unitUuid,
            oldQuantity: storageOldDisplay,
            newQuantity: storageNewDisplay,
            destinationProductUuid: destProduct?.uuid,
            destinationProductName: destProduct?.name,
            destinationOldQuantity: destOldDisplay,
            destinationNewQuantity: destNewDisplay,
            destinationUnit: destUnit,
            destinationDepartmentUuid: targetDeptUuid,
            destinationDepartmentName: targetDeptName,
          ),
        );
      }

      final record = StorageRecord(
        uuid: recordUuid,
        shopId: sid,
        recordType: recordType,
        items: savedItems,
        createdAt: now,
        updatedAt: now,
        staffId: storekeeperId,
        staffName: storekeeperName,
        collectorUuid: effectiveCollectorUuid,
        collectorName: effectiveCollectorName,
        isCollectorSubStaff: effectiveIsCollectorSubStaff,
        departmentUuid: effectiveDepartmentUuid,
        departmentName: effectiveDepartmentName,
        comment: comment?.trim().isEmpty == true ? null : comment?.trim(),
        sessionUuid: returnBusinessSessionProviderSingle()
            .activeSessionUuidForNewRecord(
              BusinessSessionRecordTypes.storageRecords,
              effectiveDepartmentUuid ?? currentDept?.uuid,
            ),
      );

      await StorageRecordsFunc().put(record);
      await CreatedStorageRecordsFunc().put(
        CreatedStorageRecord(record: record),
      );
      await getRecordsOffline();

      await returnEventsLogProvider().createLog(
        TempEventLogClass(
          shopId: sid,
          tableName: tableName,
          title: '${StorageRecordType.label(recordType)} #$shortRef',
          event: 'created',
          message:
              '${StorageRecordType.label(recordType)} Record #$shortRef · '
              '${savedItems.length} ${savedItems.length == 1 ? 'item' : 'items'}'
              '${collectorName != null && collectorName.isNotEmpty ? ' · Staff: $collectorName' : ''}',
          staffName: storekeeperName,
          departmentName: record.departmentName,
          departmentUuid: record.departmentUuid,
        ),
      );

      syncData();
      return StorageRecordResult.ok(record);
    } catch (e) {
      await mainLocalLog('Error Creating Storage Record: $e');
      return StorageRecordResult.error(
        'Could not create storage record. Please try again.',
      );
    }
  }

  Future<int> deleteStorageRecord(
    StorageRecord record, {
    bool reverseItems = false,
  }) async {
    try {
      final sid = shopId();
      final user = currentUser();
      final storekeeperId = user.userId ?? AuthService().currentUser;
      final storekeeperName = _currentStaffName();
      final currentDept = returnDepartmentProvider().currentDepartment();

      if (reverseItems && record.items.isNotEmpty) {
        final bool wasStockOut = record.recordType == StorageRecordType.stockOut;
        final bool wasReturn = record.recordType == StorageRecordType.returnItem;
        // Reversing Stock-Out adds back to storage (and subtracts from sales).
        // Reversing Stock-In or Return subtracts from storage (and for Return,
        // adds back to sales).
        final StorageTransferMode reverseMode =
            wasStockOut
                ? StorageTransferMode.stockIn
                : StorageTransferMode.stockOut;

        final String reverseStorageTitle =
            wasStockOut
                ? 'Stock-Out Reversed'
                : wasReturn
                ? 'Return Reversed'
                : 'Stock-In Reversed';
        final String reverseStorageEvent =
            wasStockOut
                ? StorageItemHistoryEventClass.quantityUpdatedIncrease
                : StorageItemHistoryEventClass.quantityUpdatedDecrease;
        final String reverseDesc =
            'Reversed deleted ${StorageRecordType.label(record.recordType)} Record #${record.shortRef}';

        if (returnData().productListMain.isEmpty) {
          await returnData().getProductsOffline(sid);
        }

        for (final item in record.items) {
          final latestStorage =
              returnStorageProductProvider().storageProductListMain
                  .where((p) => p.uuid == item.storageProductUuid)
                  .firstOrNull;
          if (latestStorage == null) continue;

          final selectedUnit = latestStorage.getProductUnit(
            unitUuid: item.unitUuid,
          );
          final primaryStorageUnit = latestStorage.getProductUnit();
          final double actualAmount = latestStorage.actualFromUnit(
            selectedUnit,
            item.quantity,
          );
          final double storageOldActual =
              latestStorage.getActualQuantity() ?? 0.0;

          TempProductClass? destProduct;
          if ((wasStockOut || wasReturn) &&
              item.destinationProductUuid != null &&
              item.destinationProductUuid!.isNotEmpty) {
            final candidate =
                returnData().productListMain
                    .where((p) => p.uuid == item.destinationProductUuid)
                    .firstOrNull;
            if (candidate != null &&
                storageCanManage(latestStorage, candidate)) {
              destProduct = candidate;
            }
          }

          final transfer = computeStorageTransfer(
            mode: reverseMode,
            storage: latestStorage,
            sales: destProduct,
            actualAmount: actualAmount,
          );

          final double clampedStorageQty =
              transfer.storageQuantity < 0 ? 0.0 : transfer.storageQuantity;
          final double storageStoredDelta =
              clampedStorageQty - (latestStorage.quantity ?? 0.0);
          final updatedStorage = latestStorage.copyWith(
            quantity: clampedStorageQty,
          );
          final double storageNewActual =
              updatedStorage.getActualQuantity() ?? 0.0;
          final double storageOldDisplay = primaryStorageUnit
              .getQuantityEquivDivided(index: 4, newQuantity: storageOldActual);
          final double storageNewDisplay = primaryStorageUnit
              .getQuantityEquivDivided(index: 4, newQuantity: storageNewActual);
          final double storageChangeSelectedUnit = selectedUnit
              .getQuantityEquivDivided(
                index: 4,
                newQuantity: storageNewActual - storageOldActual,
              );
          final double storagePrimaryAbsDelta =
              (storageNewDisplay - storageOldDisplay).abs();
          final String formattedStorageUnit = formatHistoryUnit(
            selectedUnit: selectedUnit.name,
            primaryUnit: primaryStorageUnit.name,
            primaryQuantity: storagePrimaryAbsDelta,
          );

          double? destOldDisplay;
          double? destNewDisplay;
          String? destUnit;

          if (destProduct != null && transfer.salesQuantity != null) {
            final double salesOldActual =
                destProduct.getActualQuantity() ?? 0.0;
            final double clampedSalesQty =
                transfer.salesQuantity! < 0 ? 0.0 : transfer.salesQuantity!;
            final double salesStoredDelta =
                clampedSalesQty - (destProduct.quantity ?? 0.0);
            final updatedSales = destProduct.copyWith(
              quantity: clampedSalesQty,
              isManaged: destProduct.isManaged,
            );
            final double salesNewActual =
                updatedSales.getActualQuantity() ?? 0.0;
            final salesPrimaryUnit = destProduct.getProductUnit();
            final double salesOld = salesPrimaryUnit.getQuantityEquivDivided(
              index: 1,
              newQuantity: salesOldActual,
            );
            final double salesNew = salesPrimaryUnit.getQuantityEquivDivided(
              index: 1,
              newQuantity: salesNewActual,
            );
            final double salesDeltaDisplay = salesNew - salesOld;
            final String formattedSalesUnit = formatHistoryUnit(
              selectedUnit: salesPrimaryUnit.name,
              primaryUnit: salesPrimaryUnit.name,
              primaryQuantity: salesDeltaDisplay.abs(),
            );
            destOldDisplay = salesOld;
            destNewDisplay = salesNew;
            destUnit = salesPrimaryUnit.name;

            final salesHistory = ItemHistory(
              uuid: uuidGen(),
              createdAt: DateTime.now(),
              shopId: sid,
              itemName: destProduct.name,
              itemUuid: destProduct.uuid,
              isManaged: destProduct.isManaged,
              title:
                  wasStockOut
                      ? 'Storage Stock-Out Reversed'
                      : 'Storage Return Reversed',
              event:
                  wasStockOut
                      ? ItemHistoryEventClass.transferedOut
                      : ItemHistoryEventClass.transferedIn,
              source:
                  wasStockOut
                      ? ItemHistoryEventClass.productSource
                      : ItemHistoryEventClass.storageSource,
              destination:
                  wasStockOut
                      ? ItemHistoryEventClass.storageDestination
                      : ItemHistoryEventClass.productDestination,
              oldValue: formatLargeNumberDouble(salesOld),
              newValue: formatLargeNumberDouble(salesNew),
              staffId: storekeeperId,
              staffName: storekeeperName,
              departmentUuid:
                  item.destinationDepartmentUuid ??
                  record.departmentUuid ??
                  destProduct.departmentUuid,
              departmentName:
                  item.destinationDepartmentName ??
                  record.departmentName ??
                  destProduct.departmentName,
              desc: reverseDesc,
              isIncreased: salesNewActual > salesOldActual,
              quantityChange: salesDeltaDisplay,
              unit: formattedSalesUnit,
              primaryUnit: salesPrimaryUnit.name,
            );
            await returnData().updateProduct(
              itemHistory: salesHistory,
              includeQuantity: false,
              isIncrement: salesNewActual > salesOldActual,
              isQuantityUpdate: true,
              quantityChange: salesStoredDelta,
              product: updatedSales,
            );
          }

          final storageHistory = StorageItemHistory(
            uuid: uuidGen(),
            createdAt: DateTime.now(),
            shopId: sid,
            title: reverseStorageTitle,
            event: reverseStorageEvent,
            source:
                wasStockOut
                    ? (destProduct != null
                        ? StorageItemHistoryEventClass.productSource
                        : StorageItemHistoryEventClass.manualSource)
                    : StorageItemHistoryEventClass.storageSource,
            destination:
                wasStockOut
                    ? StorageItemHistoryEventClass.storageDestination
                    : (destProduct != null
                        ? StorageItemHistoryEventClass.productDestination
                        : StorageItemHistoryEventClass.adjustmentDestination),
            storageItemName: latestStorage.name,
            storageItemUuid: latestStorage.uuid,
            storageItemOldValue: formatLargeNumberDouble(storageOldDisplay),
            storageItemNewValue: formatLargeNumberDouble(storageNewDisplay),
            storageStaffId: storekeeperId,
            storageStaffName: storekeeperName,
            storageDepartmentUuid: currentDept?.uuid,
            storageDepartmentName: currentDept?.name,
            quantityChange: storageChangeSelectedUnit,
            isIncreased: storageNewActual > storageOldActual,
            storageUnit: formattedStorageUnit,
            storagePrimaryUnit: primaryStorageUnit.name,
            salesStaffUuid: record.collectorUuid,
            salesStaffName: record.collectorName,
            salesDepartmentUuid:
                item.destinationDepartmentUuid ?? record.departmentUuid,
            salesDepartmentName:
                item.destinationDepartmentName ?? record.departmentName,
            salesItemUuid: destProduct?.uuid,
            salesItemName: destProduct?.name,
            salesItemOldValue:
                destOldDisplay != null
                    ? formatLargeNumberDouble(destOldDisplay)
                    : null,
            salesItemNewValue:
                destNewDisplay != null
                    ? formatLargeNumberDouble(destNewDisplay)
                    : null,
            salesUnit: destUnit,
            salesPrimaryUnit: destProduct?.getProductUnit().name,
            trackingNumber: '#${record.shortRef}',
            desc: reverseDesc,
          );

          await returnStorageProductProvider().updateProduct(
            product: updatedStorage,
            isQuantityUpdate: true,
            quantityChange: storageStoredDelta,
            isIncrement: storageNewActual > storageOldActual,
            storageItemHistory: storageHistory,
          );
        }
      }

      await StorageRecordsFunc().delete(record.uuid);
      await UpdatedStorageRecordsFunc().delete(record.uuid);
      if (CreatedStorageRecordsFunc().contains(record.uuid)) {
        await CreatedStorageRecordsFunc().delete(record.uuid);
      } else {
        await DeletedStorageRecordsFunc().put(
          DeletedStorageRecord(recordUuid: record.uuid, shopId: record.shopId),
        );
      }
      await getRecordsOffline();

      await returnEventsLogProvider().createLog(
        TempEventLogClass(
          shopId: sid,
          tableName: tableName,
          title: 'Deleted ${StorageRecordType.label(record.recordType)} #${record.shortRef}',
          event: 'deleted',
          message:
              'Deleted Storage Record #${record.shortRef}'
              '${reverseItems ? ' (items reversed)' : ' (stock unchanged)'}',
          staffName: storekeeperName,
          departmentName: record.departmentName,
          departmentUuid: record.departmentUuid,
        ),
      );

      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog('Error Deleting Storage Record: $e');
      return 0;
    }
  }

  Future<void> syncData() async {
    await createStorageRecordsSync();
    await updateStorageRecordsSync();
    await deleteStorageRecordsSync();
  }

  Future<void> createStorageRecordsSync() async {
    try {
      final items = CreatedStorageRecordsFunc().getAll();
      if (items.isEmpty || !await connectivity.isOnline()) return;
      for (final item in items) {
        try {
          await supabase
              .from(tableName)
              .upsert(item.record.toJson(), onConflict: 'uuid');
          await CreatedStorageRecordsFunc().delete(item.record.uuid);
        } catch (e) {
          await mainLocalLog(
            'Error Syncing Created Storage Record ${item.record.uuid}: $e',
          );
        }
      }
    } catch (e) {
      await mainLocalLog('Error in createStorageRecordsSync: $e');
    }
  }

  Future<void> updateStorageRecordsSync() async {
    try {
      final items = UpdatedStorageRecordsFunc().getAll();
      if (items.isEmpty || !await connectivity.isOnline()) return;
      for (final item in items) {
        try {
          await supabase
              .from(tableName)
              .upsert(item.record.toJson(), onConflict: 'uuid');
          await UpdatedStorageRecordsFunc().delete(item.record.uuid);
        } catch (e) {
          await mainLocalLog(
            'Error Syncing Updated Storage Record ${item.record.uuid}: $e',
          );
        }
      }
    } catch (e) {
      await mainLocalLog('Error in updateStorageRecordsSync: $e');
    }
  }

  Future<void> deleteStorageRecordsSync() async {
    try {
      final items = DeletedStorageRecordsFunc().getAll();
      if (items.isEmpty || !await connectivity.isOnline()) return;
      final uuids = items.map((d) => d.recordUuid).toList();
      await supabase.from(tableName).delete().inFilter('uuid', uuids);
      for (final u in uuids) {
        await DeletedStorageRecordsFunc().delete(u);
      }
    } catch (e) {
      await mainLocalLog('Error in deleteStorageRecordsSync: $e');
    }
  }

  Future<List<StorageRecord>> getRecords() async {
    await getRecordsOffline();
    try {
      if (!StorageRecordsFunc().isSynced() || !await connectivity.isOnline()) {
        return recordsMain;
      }
      isLoading = true;
      notifyListeners();
      final fetched = <StorageRecord>[];
      const pageSize = 1000;
      var from = 0;
      while (true) {
        final data = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId())
            .order('created_at', ascending: false)
            .range(from, from + pageSize - 1);
        fetched.addAll(data.map((json) => StorageRecord.fromJson(json)));
        if (data.length < pageSize) break;
        from += pageSize;
      }
      if (StorageRecordsFunc().isSynced()) {
        await StorageRecordsFunc().insertAll(fetched);
        await getRecordsOffline();
      }
    } catch (e) {
      await mainLocalLog('Error Getting Storage Records: $e');
    } finally {
      isLoading = false;
      await getRecordsOffline();
    }
    return recordsMain;
  }

  Future<List<StorageRecord>> getRecordsOffline() async {
    final current = shopId();
    recordsMain =
        StorageRecordsFunc()
            .getAll()
            .where((r) => r.shopId == current)
            .toList();
    notifyListeners();
    return recordsMain;
  }
}
