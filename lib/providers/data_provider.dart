import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stockall/services/item_image_service.dart';
import 'package:stockall/classes/temp_categories/category_class.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_item_history/item_history.dart';
import 'package:stockall/classes/temp_item_history/item_history_event_class.dart';
import 'package:stockall/classes/temp_main_receipt/receipt_queue_rules.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_product_class/unsynced/created_products/created_products.dart';
import 'package:stockall/classes/temp_product_class/unsynced/deleted_products/deleted_products.dart';
import 'package:stockall/classes/temp_product_class/unsynced/quantity_update/quantity_update.dart';
import 'package:stockall/classes/temp_product_class/unsynced/updated/updated_products.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/temp_storage_item_history/storage_item_history.dart';
import 'package:stockall/classes/temp_storage_item_history/storage_item_history_event_class.dart';
import 'package:stockall/classes/temp_storage_product/temp_storage_products.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/local_database/category/unsync_funcs/created_categories/created_categories_func.dart';
import 'package:stockall/local_database/category/unsync_funcs/deleted_categories/deleted_categories_func.dart';
import 'package:stockall/local_database/category/unsync_funcs/updated_categories/updated_categories_func.dart';
import 'package:stockall/local_database/customer_account_receipts/unsync_funcs/created/created_customer_account_receipts_func.dart';
import 'package:stockall/local_database/customer_account_receipts/unsync_funcs/customer_account_updates/customer_account_update_func.dart';
import 'package:stockall/local_database/customer_account_receipts/unsync_funcs/deleted/deleted_customer_account_receipts_func.dart';
import 'package:stockall/local_database/customer_account_receipts/unsync_funcs/updated/updated_customer_account_receipts_func.dart';
import 'package:stockall/local_database/customers/unsync_funcs/created/created_customers_func.dart';
import 'package:stockall/local_database/customers/unsync_funcs/deleted/deleted_customers_func.dart';
import 'package:stockall/local_database/customers/unsync_funcs/updated/updated_customers_func.dart';
import 'package:stockall/local_database/department_func/unsync_funcs/created_departments/created_departments_func.dart';
import 'package:stockall/local_database/department_func/unsync_funcs/deleted_department/deleted_departments_func.dart';
import 'package:stockall/local_database/department_func/unsync_funcs/updated_department/updated_department_func.dart';
import 'package:stockall/local_database/document_templates/document_templates_func.dart';
import 'package:stockall/local_database/error_log/unsync_funcs/created_events_log_func.dart';
import 'package:stockall/local_database/events_log/unsync_funcs/created_events_log_func.dart';
import 'package:stockall/local_database/expenses/expense_categories_func.dart';
import 'package:stockall/local_database/expenses/unsync_funcs/created_expenses/created_expenses_func.dart';
import 'package:stockall/local_database/expenses/unsync_funcs/deleted_expenses/deleted_expenses_func.dart';
import 'package:stockall/local_database/expenses/unsync_funcs/updated_expenses/updated_expenses_func.dart';
import 'package:stockall/local_database/inventory_updates/unsync_funcs/created_inventory_updates_func.dart';
import 'package:stockall/local_database/invoices/unsync_funcs/created/created_invoices_func.dart';
import 'package:stockall/local_database/invoices/unsync_funcs/deleted/deleted_invoices_func.dart';
import 'package:stockall/local_database/invoices/unsync_funcs/updated/updated_invoices_func.dart';
import 'package:stockall/local_database/item_history/unsync_funcs/created_item_histories_func.dart';
import 'package:stockall/local_database/item_purchase_func.dart%20copy/unsync_funcs/created/created_item_purchase_func.dart';
import 'package:stockall/local_database/item_purchase_func.dart%20copy/unsync_funcs/deleted/deleted_item_purchase_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/created/created_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/deleted/deleted_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/rejected/rejected_receipts_func.dart';
import 'package:stockall/local_database/main_receipt/unsync_funcs/updated/updated_receipts_func.dart';
import 'package:stockall/local_database/materials/unsync_funcs/created_materials/created_materials_func.dart';
import 'package:stockall/local_database/materials/unsync_funcs/deleted_materials/deleted_materials_func.dart';
import 'package:stockall/local_database/materials/unsync_funcs/materials_quantity_update/materials_quantity_update_func.dart';
import 'package:stockall/local_database/materials/unsync_funcs/updated_materials/updated_materials_func.dart';
import 'package:stockall/local_database/materials_item_history/unsync_funcs/created_materials_item_histories_func.dart';
import 'package:stockall/local_database/materials_usage/unsync_funcs/created/created_production_materials_usage_func.dart';
import 'package:stockall/local_database/materials_usage/unsync_funcs/deleted/deleted_production_materials_usage_func.dart';
import 'package:stockall/local_database/materials_usage/unsync_funcs/updated/updated_production_materials_usage_func.dart';
import 'package:stockall/local_database/orders_func/unsync_funcs/created/created_orders_func.dart';
import 'package:stockall/local_database/orders_func/unsync_funcs/deleted/deleted_orders_func.dart';
import 'package:stockall/local_database/orders_func/unsync_funcs/updated/updated_orders_func.dart';
import 'package:stockall/local_database/drafts_func/unsync_funcs/created/created_drafts_func.dart';
import 'package:stockall/local_database/drafts_func/unsync_funcs/deleted/deleted_drafts_func.dart';
import 'package:stockall/local_database/drafts_func/unsync_funcs/updated/updated_drafts_func.dart';
import 'package:stockall/local_database/product_record_func.dart/unsync_funcs/created/created_records_func.dart';
import 'package:stockall/local_database/production_item_history/unsync_funcs/created_production_item_histories_func.dart';
import 'package:stockall/local_database/production_items/unsync_funcs/created/created_production_items_func.dart';
import 'package:stockall/local_database/production_items/unsync_funcs/deleted/deleted_production_items_func.dart';
import 'package:stockall/local_database/production_items/unsync_funcs/production_items_quantity_update/production_items_quantity_update_func.dart';
import 'package:stockall/local_database/production_items/unsync_funcs/updated/updated_production_items_func.dart';
import 'package:stockall/local_database/productions/unsync_funcs/created/created_production_record_func.dart';
import 'package:stockall/local_database/productions/unsync_funcs/deleted/deleted_production_records_func.dart';
import 'package:stockall/local_database/productions/unsync_funcs/updated/updated_production_records_func.dart';
import 'package:stockall/local_database/booking_records/booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/created/created_booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/deleted/deleted_booking_records_func.dart';
import 'package:stockall/local_database/booking_records/unsync_funcs/updated/updated_booking_records_func.dart';
import 'package:stockall/local_database/service_categories/service_categories_func.dart';
import 'package:stockall/local_database/service_attendants/service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/created/created_service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/deleted/deleted_service_attendants_func.dart';
import 'package:stockall/local_database/service_attendants/unsync_funcs/updated/updated_service_attendants_func.dart';
import 'package:stockall/local_database/service_records/service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/created/created_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/deleted/deleted_service_records_func.dart';
import 'package:stockall/local_database/service_records/unsync_funcs/updated/updated_service_records_func.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/local_database/room_attendants/room_attendants_func.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/created/created_room_attendants_func.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/deleted/deleted_room_attendants_func.dart';
import 'package:stockall/local_database/room_attendants/unsync_funcs/updated/updated_room_attendants_func.dart';
import 'package:stockall/local_database/room_categories/room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/created/created_room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/deleted/deleted_room_categories_func.dart';
import 'package:stockall/local_database/room_categories/unsync_funcs/updated/updated_room_categories_func.dart';
import 'package:stockall/local_database/room_service_records/room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/created/created_room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/deleted/deleted_room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/updated/updated_room_service_records_func.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/created/created_rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/deleted/deleted_rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/updated/updated_rooms_func.dart';
import 'package:stockall/local_database/products/products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/quantity_update/quantity_update_func.dart';
// import 'package:stockall/local_database/products/unsync_funcs/sales_products/sales_product_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/created_products/created_product_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/deleted_products/deleted_products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/updated_products/updated_products_func.dart';
import 'package:stockall/services/product_linking_helper.dart';
import 'package:stockall/services/stock_adjustment_helper.dart';
import 'package:stockall/local_database/purchases/unsync_funcs/created/created_purchases_func.dart';
import 'package:stockall/local_database/purchases/unsync_funcs/deleted/deleted_purchases_func.dart';
import 'package:stockall/local_database/purchases/unsync_funcs/updated/updated_purchases_func.dart';
import 'package:stockall/local_database/shop/updated_shop/updated_shop_func.dart';
import 'package:stockall/local_database/shop_logos/created_shop_logo/created_shop_logos_func.dart';
import 'package:stockall/local_database/storage_item_history/unsync_funcs/created_item_histories_func.dart';
import 'package:stockall/local_database/room_reports/room_reports_func.dart';
import 'package:stockall/local_database/storage_records/storage_records_func.dart';
import 'package:stockall/local_database/storage_product/unsync_funcs/created/created_storage_products_func.dart';
import 'package:stockall/local_database/storage_product/unsync_funcs/deleted/deleted_storage_products_func.dart';
import 'package:stockall/local_database/storage_product/unsync_funcs/updated/updated_storage_products_func.dart';
import 'package:stockall/local_database/sub_staff/unsync_funcs/created/created_sub_staff_func.dart';
import 'package:stockall/local_database/sub_staff/unsync_funcs/deleted/deleted_sub_staff_func.dart';
import 'package:stockall/local_database/sub_staff/unsync_funcs/updated/updated_sub_staff_func.dart';
import 'package:stockall/local_database/suppliers_func/unsync_funcs/created/created_supplier_func.dart';
import 'package:stockall/local_database/suppliers_func/unsync_funcs/deleted/deleted_supplier_func.dart';
import 'package:stockall/local_database/suppliers_func/unsync_funcs/updated/updated_supplier_func.dart';
import 'package:stockall/local_database/waybills/unsync_funcs/created/created_waybills_func.dart';
import 'package:stockall/local_database/waybills/unsync_funcs/deleted/deleted_waybills_func.dart';
import 'package:stockall/local_database/waybills/unsync_funcs/updated/updated_waybills_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/settings/components/clear_total_cache_widget.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class DataProvider extends ChangeNotifier {
  static final DataProvider _instance =
      DataProvider._internal();
  factory DataProvider() => _instance;
  DataProvider._internal();
  final FocusNode searchNode = FocusNode();

  void keepNodeFocus() {
    if (!searchNode.hasFocus) {
      searchNode.requestFocus();
    }
  }

  void addSearchNodeListener() {
    searchNode.addListener(keepNodeFocus);
    notifyListeners();
  }

  Timer? timer;

  void removeSearchNodeListener() {
    timer = Timer.periodic(Duration(microseconds: 10), (
      timer,
    ) {
      if (searchNode.hasFocus) {
        searchNode.removeListener(keepNodeFocus);
        unFocusSearchNode();
        mainLocalLog('Search Node has Listners');
      } else {
        timer.cancel();
        mainLocalLog('Search Node Does not have Listners');
        notifyListeners();
      }
    });
  }

  void requestFocusSearchNode() {
    searchNode.requestFocus();
    notifyListeners();
  }

  void unFocusSearchNode() {
    searchNode.unfocus();
    notifyListeners();
  }

  bool isLoading = false;
  ConnectivityProvider connectivity =
      ConnectivityProvider();

  void toggleIsLoading(bool value) {
    isLoading = value;
    mainLocalLog('Loading: ${value.toString()}');
    notifyListeners();
  }

  final supabase = Supabase.instance.client;

  Future<void> createProduct({
    required TempProductClass product,
    required ItemHistory? itemHistory,
    required bool isMultiple,
  }) async {
    product.uuid ??= uuidGen();
    product.updatedAt = DateTime.now();
    product.createdAt ??= DateTime.now();

    final saved = await ProductsFunc().createProduct(product);
    if (saved != 1) {
      await mainLocalLog(
        'Failed to save product ${product.name} locally; skipping history & sync queue',
      );
      return;
    }
    await CreatedProductFunc().createProduct(
      CreatedProducts(
        product: product,
        includeQuantity: true,
      ),
    );
    await returnEventsLogProvider().createLog(
      returnEventsLogProvider().productAdapter(product, 1),
    );
    await mainLocalLog(
      'Offline Product inserted Successfully',
    );
    await getProductsOffline(
      returnShopProvider().userShop()!.shopId!,
    );
    if (itemHistory != null) {
      itemHistory.itemName = product.name;
      itemHistory.itemUuid = product.uuid;
      await returnItemHistoryProvider().createItemHistory(
        itemHistory,
      );
    }

    if (!isMultiple) {
      syncData();
    }

    clearFields();
  }

  /// Saves all [products] locally, queues them for upload, and
  /// triggers a single sync at the end.
  /// Returns the UUIDs of any products that failed to save locally.
  Future<List<String>> bulkCreateProducts(
    List<TempProductClass> products,
  ) async {
    final failedUuids = <String>[];
    for (final product in products) {
      final now = DateTime.now();
      product.uuid ??= uuidGen();
      product.updatedAt = now;
      product.createdAt ??= now;

      final saved = await ProductsFunc().createProduct(product);
      if (saved != 1) {
        failedUuids.add(product.uuid!);
        await mainLocalLog(
          'Failed to save bulk product ${product.name} locally; skipping history & sync queue',
        );
        continue;
      }
      await CreatedProductFunc().createProduct(
        CreatedProducts(
          product: product,
          includeQuantity: true,
        ),
      );
      await returnEventsLogProvider().createLog(
        returnEventsLogProvider().productAdapter(
          product,
          1,
        ),
      );

      final quantity = product.quantity ?? 0;
      await returnItemHistoryProvider().createItemHistory(
        ItemHistory(
          source: ItemHistoryEventClass.manualSource,
          destination:
              ItemHistoryEventClass.productDestination,
          event: ItemHistoryEventClass.itemCreated,
          isManaged: product.isManaged,
          unit: product.unit,
          primaryUnit: product.unit,
          shopId: shopId(),
          title: 'Item Created',
          quantityChange: quantity,
          newValue: quantity.toString(),
          desc: 'Item Created Now',
          isIncreased: true,
          oldValue: '0',
          itemName: product.name,
          itemUuid: product.uuid,
        ),
      );
    }
    await mainLocalLog(
      '${products.length} products created offline (bulk)',
    );
    await getProductsOffline(
      returnShopProvider().userShop()!.shopId!,
    );
    syncData();
    return failedUuids;
  }

  Future<void> syncPendingProductImages() async {
    await ItemImageService().syncPendingImages(
      isStorage: false,
      onItemImagesSynced: (
        itemUuid,
        newPrimaryUrl,
        addedUrls,
        removedUrls,
      ) async {
        List<String> mergeUrls(
          List<String> current,
          String? primary,
        ) {
          final merged =
              current
                  .where((u) => u.isNotEmpty && !removedUrls.contains(u))
                  .toList();
          for (final u in addedUrls) {
            if (u.isNotEmpty && !merged.contains(u)) merged.add(u);
          }
          if (primary != null && primary.isNotEmpty) {
            merged.remove(primary);
            merged.insert(0, primary);
          }
          return merged;
        }

        final local = ProductsFunc().getSingleProduct(
          uuid: itemUuid,
        );
        if (local != null) {
          final merged = mergeUrls(
            local.effectiveImageUrls,
            newPrimaryUrl,
          );
          local.imageUrls = merged;
          local.imageUrl = merged.isNotEmpty ? merged.first : null;
          await ProductsFunc().updateProduct(local);
        }

        final createdMatch =
            CreatedProductFunc()
                .getProducts()
                .where((c) => c.product.uuid == itemUuid)
                .toList();
        if (createdMatch.isNotEmpty) {
          final merged = mergeUrls(
            createdMatch.first.product.effectiveImageUrls,
            newPrimaryUrl,
          );
          createdMatch.first.product.imageUrls = merged;
          createdMatch.first.product.imageUrl =
              merged.isNotEmpty ? merged.first : null;
          await CreatedProductFunc().updateProduct(
            createdMatch.first,
          );
          return;
        }

        final updatedMatch =
            UpdatedProductsFunc()
                .getProducts()
                .where((u) => u.product.uuid == itemUuid)
                .toList();
        if (updatedMatch.isNotEmpty) {
          final merged = mergeUrls(
            updatedMatch.first.product.effectiveImageUrls,
            newPrimaryUrl,
          );
          updatedMatch.first.product.imageUrls = merged;
          updatedMatch.first.product.imageUrl =
              merged.isNotEmpty ? merged.first : null;
          updatedMatch.first.product.updatedAt = DateTime.now().toUtc();
          await UpdatedProductsFunc().createUpdatedProduct(
            updatedMatch.first,
          );
        }

        final merged =
            local != null
                ? local.effectiveImageUrls
                : mergeUrls(const [], newPrimaryUrl);
        await supabase
            .from('products')
            .update({
              'image_url': merged.isNotEmpty ? merged.first : null,
              'image_urls': merged,
            })
            .eq('uuid', itemUuid);
      },
    );
  }

  Future<void> createProductsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      if (CreatedProductFunc().getProducts().isNotEmpty &&
          isOnline) {
        final tempProducts =
            CreatedProductFunc().getProducts().toList();
        int count = 0;
        for (var item in tempProducts) {
          final uuid = item.product.uuid;
          if (uuid == null || uuid.isEmpty) {
            await mainLocalLog(
              'Skipping created product with null/empty uuid: ${item.product.name}',
            );
            continue;
          }
          try {
            await supabase
                .from('products')
                .upsert(
                  item.product.toJson(
                    isIncludeQuantity:
                        item.includeQuantity ?? true,
                  ),
                  onConflict: 'uuid',
                );
            count++;
            await CreatedProductFunc().deleteProduct(uuid);
          } on PostgrestException catch (e) {
            // 23505: duplicate already in Supabase; keep transient errors
            // (e.g. 23503 FK on unsynced dept/category) queued for retry.
            if (e.code == '23505') {
              await CreatedProductFunc().deleteProduct(uuid);
            }
            await mainLocalLog(
              'Error Synchronizing Product ${item.product.name}: $e',
            );
          } catch (e) {
            await mainLocalLog(
              'Network error while synchronizing product ${item.product.name}: $e',
            );
            break;
          }
        }

        await mainLocalLog(
          '$count items added successfully',
        );
        await syncProductsIncremental();

        // Not clearFields(): an item form may be open.
        notifyListeners();
        await mainLocalLog('Unsynced Products Cleared');
      }
    } catch (e) {
      await mainLocalLog('Batch Items insert failed: $e');
    }
  }

  Future<void> deleteProductsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();

      if (DeletedProductsFunc()
              .getProductIds()
              .isNotEmpty &&
          isOnline) {
        final pendingDeletes =
            DeletedProductsFunc().getProductIds().toList();
        final uuids =
            pendingDeletes
                .map((p) => p.productUuid)
                .toList();

        try {
          // Attempt bulk delete first
          final data = await supabase
              .from('products')
              .delete()
              .inFilter('uuid', uuids)
              .select('uuid');

          await mainLocalLog(
            '${data.length} items deleted successfully',
          );
          for (final id in uuids) {
            await DeletedProductsFunc().deleteProductUuid(id);
          }
        } catch (batchErr) {
          await mainLocalLog(
            'Batch delete failed, falling back to item-by-item: $batchErr',
          );
          // Fall back to item-by-item delete so non-failing products are deleted
          for (final p in pendingDeletes) {
            try {
              await supabase
                  .from('products')
                  .delete()
                  .eq('uuid', p.productUuid);
              await DeletedProductsFunc().deleteProductUuid(
                p.productUuid,
              );
            } on PostgrestException catch (pe) {
              // 23503: foreign key constraint, 23505 / other terminal constraint
              if (pe.code == '23503' ||
                  pe.code == '23505') {
                await DeletedProductsFunc()
                    .deleteProductUuid(p.productUuid);
              }
              await mainLocalLog(
                'Postgrest error deleting product ${p.productUuid}: $pe',
              );
            } catch (err) {
              await mainLocalLog(
                'Network error deleting product: $err',
              );
              break;
            }
          }
        }

        await syncProductsIncremental();

        // Not clearFields(): an item form may be open.
        notifyListeners();
        await mainLocalLog(
          'Unsynced deleted products cleared',
        );
      }
    } catch (e) {
      await mainLocalLog('Batch Items delete failed: $e');
    }
  }

  Future<void> updateProductsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      await mainLocalLog(
        UpdatedProductsFunc()
            .getProducts()
            .length
            .toString(),
      );

      if (UpdatedProductsFunc().getProducts().isNotEmpty &&
          isOnline) {
        final updatedProducts =
            UpdatedProductsFunc().getProducts();

        for (final updated in updatedProducts) {
          final localProduct = updated.product;

          localProduct.updatedAt ??= DateTime.now().toUtc();

          if (localProduct.uuid == null) {
            await mainLocalLog(
              'Local Product Uuid is Null',
            );
            continue;
          }

          try {
            final remoteData =
                await supabase
                    .from('products')
                    .select('uuid, updated_at')
                    .eq('uuid', localProduct.uuid!)
                    .maybeSingle();

            if (remoteData == null) {
              try {
                await supabase
                    .from('products')
                    .insert(
                      localProduct.toJson(
                        isIncludeQuantity:
                            updated.includeQuantity,
                      ),
                    );
                await mainLocalLog(
                  'Inserted product with uuid ${localProduct.uuid}',
                );
                await UpdatedProductsFunc()
                    .deleteUpdatedProduct(
                      localProduct.uuid ?? '',
                    );
              } on PostgrestException catch (e) {
                if (e.code == '23505' ||
                    e.code == '23503' ||
                    e.code == '23502') {
                  await UpdatedProductsFunc()
                      .deleteUpdatedProduct(
                        localProduct.uuid ?? '',
                      );
                }
                await mainLocalLog(
                  'Error Synchronizing Product ${localProduct.name}: $e',
                );
              }
            } else {
              final remoteUpdatedAtRaw =
                  remoteData['updated_at'];
              final remoteUpdatedAt =
                  remoteUpdatedAtRaw == null
                      ? null
                      : DateTime.parse(
                        remoteUpdatedAtRaw,
                      ).toUtc();

              localProduct.updatedAt =
                  (localProduct.updatedAt ?? DateTime.now())
                      .toUtc();

              if (remoteUpdatedAt == null ||
                  !localProduct.updatedAt!.isBefore(
                    remoteUpdatedAt,
                  )) {
                try {
                  await supabase
                      .from('products')
                      .update(
                        localProduct.toJson(
                          isIncludeQuantity:
                              updated.includeQuantity,
                        ),
                      )
                      .eq('uuid', localProduct.uuid!);
                  await mainLocalLog(
                    'Updated product with uuid ${localProduct.uuid}',
                  );
                  await UpdatedProductsFunc()
                      .deleteUpdatedProduct(
                        localProduct.uuid ?? '',
                      );
                } on PostgrestException catch (e) {
                  if (e.code == '23505' ||
                      e.code == '23503' ||
                      e.code == '23502') {
                    await UpdatedProductsFunc()
                        .deleteUpdatedProduct(
                          localProduct.uuid ?? '',
                        );
                  }
                  await mainLocalLog(
                    'Error Synchronizing Product ${localProduct.name}: $e',
                  );
                }
              } else {
                await mainLocalLog(
                  'Skipped product ${localProduct.uuid}, remote is newer',
                );
                await UpdatedProductsFunc()
                    .deleteUpdatedProduct(
                      localProduct.uuid ?? '',
                    );
              }
            }
          } catch (netErr) {
            await mainLocalLog(
              'Network error updating product ${localProduct.name}: $netErr',
            );
            break;
          }
        }

        await mainLocalLog(
          'Unsynced updated products cleared',
        );
        await getProducts(
          returnShopProvider().userShop()!.shopId!,
        );
        // Not clearFields(): an item form may be open.
        notifyListeners();
      }
    } catch (e) {
      await mainLocalLog('Batch Items update failed: $e');
    }
  }

  Future<void> clearTotalCache() async {
    await CreatedCustomersFunc().clearCustomers();
    await UpdatedCustomersFunc().clearupdatedCustomers();
    await DeletedCustomersFunc().clearDeletedCustomers();

    await CreatedCustomerAccountReceiptsFunc()
        .clearCustomerAccountReceipts();
    await UpdatedCustomerAccountReceiptsFunc()
        .clearUpdatedCustomerAccountReceiptsRecord();
    await DeletedCustomerAccountReceiptsFunc()
        .clearDeletedCustomerAccountReceipts();
    await CustomerAccountUpdateFunc()
        .clearQuantitiesUpdate();

    await CreatedExpensesFunc().clearExpenses();
    await UpdatedExpensesFunc().clearupdatedExpenses();
    await DeletedExpensesFunc().clearDeletedExpenses();
    await ExpenseCategoriesFunc().clearAllQueues();

    await CreatedProductFunc().clearProducts();
    await UpdatedProductsFunc().clearupdatedProducts();
    await DeletedProductsFunc().clearDeletedProducts();
    await CreatedInventoryUpdatesFunc()
        .clearInventoryUpdate();
    await QuantityUpdateFunc().clearQuantitiesUpdate();

    await CreatedReceiptsFunc().clearReceipts();
    await CreatedRecordsFunc().clearRecords();
    await DeletedReceiptsFunc().clearDeletedReceipts();
    await UpdatedReceiptsFunc().clearUpdatedReceipts();

    await UpdatedShopFunc().clearUpdatedShop();
    await CreatedShopLogosFunc().clearCreatedLogos();
    await DocumentTemplatesFunc().clearAllQueues();

    await CreatedEventsLogFunc().clearEvents();

    await CreatedDepartmentsFunc().clearDepartment();
    await UpdatedDepartmentFunc().clearupdatedDepartments();
    await DeletedDepartmentsFunc()
        .clearDeletedDepartments();

    await CreatedSubStaffFunc().clearSubStaffs();
    await UpdatedSubStaffFunc().clearUpdatedSubStaff();
    await DeletedSubStaffFunc().clearDeletedSubStaff();

    await CreatedCategoriesFunc().clearCategories();
    await UpdatedCategoriesFunc().clearUpdatedCategory();
    await DeletedCategoriesFunc().clearDeletedCategories();

    await CreatedSupplierFunc().clearSuppliers();
    await UpdatedSupplierFunc().clearUpdatedSuppliers();
    await DeletedSupplierFunc().clearDeletedSupplier();

    await CreatedPurchasesFunc().clearPurchases();
    await UpdatedPurchasesFunc().clearUpdatedPurchases();
    await DeletedPurchasesFunc().clearDeletedPurchases();
    await CreatedItemPurchaseFunc().clearRecords();
    await DeletedItemPurchaseFunc()
        .clearDeletedItemRecords();

    await CreatedStorageProductsFunc()
        .clearCreatedStorageProducts();
    await UpdatedStorageProductsFunc()
        .clearUpdatedStorageProduct();
    await DeletedStorageProductsFunc()
        .clearDeletedStorageProduct();

    await CreatedWaybillsFunc().clearWaybills();
    await UpdatedWaybillsFunc().clearUpdatedWaybills();
    await DeletedWaybillsFunc().clearDeletedWaybills();

    await CreatedInvoicesFunc().clearInvoices();
    await DeletedInvoicesFunc().clearDeletedInvoices();
    await UpdatedInvoicesFunc()
        .clearupdatedInvoiceUpdatedInvoices();

    await CreatedItemHistoriesFunc().clearItemHistory();

    await CreatedStorageItemHistoriesFunc()
        .clearStorageItemHistory();
    await CreatedStorageRecordsFunc().clear();
    await UpdatedStorageRecordsFunc().clear();
    await DeletedStorageRecordsFunc().clear();
    await CreatedRoomReportsFunc().clear();
    await UpdatedRoomReportsFunc().clear();
    await DeletedRoomReportsFunc().clear();

    await CreatedMaterialsFunc().clearMaterials();
    await DeletedMaterialsFunc().clearDeletedMaterial();
    await UpdatedMaterialsFunc().clearupdatedMaterials();
    await MaterialsQuantityUpdateFunc()
        .clearMaterialsQuantitiesUpdate();
    await CreatedMaterialsItemHistoriesFunc()
        .clearMaterialsItemHistory();

    await CreatedProductionItemsFunc()
        .clearProductionItems();
    await DeletedProductionItemsFunc()
        .clearDeletedProductionItem();
    await UpdatedProductionItemsFunc()
        .clearupdatedProductionItems();
    await ProductionItemsQuantityUpdateFunc()
        .clearProductionItemsQuantitiesUpdate();
    await CreatedProductionItemHistoriesFunc()
        .clearProductionItemHistory();

    await CreatedProductionRecordsFunc().clearProductions();
    await DeletedProductionRecordsFunc()
        .clearDeletedProductionRecords();
    await UpdatedProductionRecordsFunc()
        .clearUpdatedProductionRecordsRecord();

    await CreatedProductionMaterialsUsageFunc()
        .clearCreatedProductionMaterialsUsage();
    await UpdatedProductionMaterialsUsageFunc()
        .clearUpdatedProductionMaterialsUsage();
    await DeletedProductionMaterialsUsageFunc()
        .clearDeletedProductionMaterialsUsage();

    await CreatedOrdersFunc().clearOrders();
    await UpdatedOrdersFunc().clearUpdatedOrders();
    await DeletedOrdersFunc().clearDeletedOrders();

    await CreatedDraftsFunc().clearDrafts();
    await UpdatedDraftsFunc().clearUpdatedDrafts();
    await DeletedDraftsFunc().clearDeletedDrafts();

    // Services, Service Records & Service Categories queues + cached records
    await ServicesFunc().clearAll();
    returnServicesProvider().clearServices();

    await CreatedServiceRecordsFunc().clear();
    await UpdatedServiceRecordsFunc().clear();
    await DeletedServiceRecordsFunc().clear();
    await ServiceRecordsFunc().clear();
    returnServiceRecordsProvider().clearRecords();

    await CreatedServiceCategoriesFunc().clear();
    await UpdatedServiceCategoriesFunc().clear();
    await DeletedServiceCategoriesFunc().clear();
    await ServiceCategoriesFunc().clear();
    returnServiceCategoriesProvider().clearCategories();

    await CreatedServiceAttendantsFunc().clear();
    await UpdatedServiceAttendantsFunc().clear();
    await DeletedServiceAttendantsFunc().clear();
    await ServiceAttendantsFunc().clear();
    returnServiceAttendantsProvider().clearAttendants();

    notifyListeners();
  }

  Future<void> syncData({BuildContext? context}) async {
    if (isSynced() == 0) {
      syncProgress = 0;
      toggleSyncing(true);
      try {
        bool isOnline = await connectivity.isOnline();
        if (isOnline) {
          final shopProvider = returnShopProvider();
          List<TempShopClass> shop =
              shopProvider.userShops.isNotEmpty
                  ? shopProvider.userShops
                  : await shopProvider.getUserShops();
          if (shop.isNotEmpty) {
            if (CreatedCategoriesFunc()
                    .getCreateCategories()
                    .isNotEmpty &&
                isOnline) {
              await returnCategoriesProvider()
                  .createCategoriesSync();
              await mainLocalLog(
                'Finished Syncing Created Categories',
              );
              setSyncProgress(1);
            }
            if (UpdatedCategoriesFunc()
                    .getCategories()
                    .isNotEmpty &&
                isOnline) {
              await returnCategoriesProvider()
                  .updateCategoriesSync();
              await mainLocalLog(
                'Finished Syncing Updated Categories',
              );
              setSyncProgress(2);
            }
            if (DeletedCategoriesFunc()
                    .getCategoryIds()
                    .isNotEmpty &&
                isOnline) {
              await returnCategoriesProvider()
                  .deleteCategoriesSync();
              await mainLocalLog(
                'Finished Syncing Deleted Categories',
              );
              setSyncProgress(3);
            }
            if (CreatedDepartmentsFunc()
                    .getDepartment()
                    .isNotEmpty &&
                isOnline) {
              await DepartmentProvider()
                  .createDepartmentsSync();
              await mainLocalLog(
                'Finished Syncing Created Departments',
              );
              setSyncProgress(4);
            }
            if (UpdatedDepartmentFunc()
                    .getDepartments()
                    .isNotEmpty &&
                isOnline) {
              await DepartmentProvider()
                  .updateDepartmentsSync();
              await mainLocalLog(
                'Finished Syncing Updated Departments',
              );
              setSyncProgress(5);
            }
            if (DeletedDepartmentsFunc()
                    .getDepartmentIds()
                    .isNotEmpty &&
                isOnline) {
              await DepartmentProvider()
                  .deleteDepartmentsSync();
              await mainLocalLog(
                'Finished Syncing Deleted Departments',
              );
              setSyncProgress(6);
            }
            await returnStorageProductProvider()
                .syncPendingStorageProductImages();
            if (CreatedStorageProductsFunc()
                    .getStorageProducts()
                    .isNotEmpty &&
                isOnline) {
              await returnStorageProductProvider()
                  .createStorageProductsSync();
              await mainLocalLog(
                'Finished Syncing Created StorageProductss',
              );
              setSyncProgress(7);
            }
            if (UpdatedStorageProductsFunc()
                    .getStorageProductIds()
                    .isNotEmpty &&
                isOnline) {
              await returnStorageProductProvider()
                  .updateStorageProductsSync();
              await mainLocalLog(
                'Finished Syncing Updated StorageProductss',
              );
              setSyncProgress(8);
            }
            if (DeletedStorageProductsFunc()
                    .getStorageProductIds()
                    .isNotEmpty &&
                isOnline) {
              await returnStorageProductProvider()
                  .deleteStorageProductsSync();
              await mainLocalLog(
                'Finished Syncing Deleted StorageProductss',
              );
              setSyncProgress(9);
            }
            await syncPendingProductImages();
            if (CreatedProductFunc()
                    .getProducts()
                    .isNotEmpty &&
                isOnline) {
              await createProductsSync();
              await mainLocalLog(
                'Finished Syncing Created Products',
              );
              setSyncProgress(10);
            }
            if (DeletedProductsFunc()
                    .getProductIds()
                    .isNotEmpty &&
                isOnline) {
              await deleteProductsSync();
              await mainLocalLog(
                'Finished Syncing Deleted Products',
              );
              setSyncProgress(11);
            }
            if (UpdatedProductsFunc()
                    .getProducts()
                    .isNotEmpty &&
                isOnline) {
              await updateProductsSync();
              await mainLocalLog(
                'Finished Syncing Updated Products',
              );
              setSyncProgress(12);
            }
            if (QuantityUpdateFunc()
                    .getQuantitiesUpdate()
                    .isNotEmpty &&
                isOnline) {
              await returnQuantityUpdateProvider()
                  .quantityUpdateSync();
              await mainLocalLog(
                'Finished Syncing Quantity Updates',
              );
              setSyncProgress(13);
            }
            if (CreatedCustomersFunc()
                    .getCustomers()
                    .isNotEmpty &&
                isOnline) {
              await returnCustomersSingle()
                  .createCustomersSync();
              await mainLocalLog(
                'Finished Syncing Created Customer',
              );
              setSyncProgress(17);
            }
            if (UpdatedCustomersFunc()
                    .getCustomers()
                    .isNotEmpty &&
                isOnline) {
              await returnCustomersSingle()
                  .updateCustomersSync();
              await mainLocalLog(
                'Finished Syncing Updated Customers',
              );
              setSyncProgress(18);
            }
            if (DeletedCustomersFunc()
                    .getCustomerIds()
                    .isNotEmpty &&
                isOnline) {
              await returnCustomersSingle()
                  .deletedCustomersSync();
              await mainLocalLog(
                'Finished Syncing Deleted Customers',
              );
              setSyncProgress(19);
            }
            if (CreatedSubStaffFunc()
                    .getSubStaffs()
                    .isNotEmpty &&
                isOnline) {
              await returnSubStaffProvider()
                  .createSubStaffSync();
              await mainLocalLog(
                'Finished Syncing Created Sub Staffs',
              );
              setSyncProgress(20);
            }
            if (UpdatedSubStaffFunc()
                    .getSubStaffs()
                    .isNotEmpty &&
                isOnline) {
              await returnSubStaffProvider()
                  .updateSubStaffSync();
              await mainLocalLog(
                'Finished Syncing Updated Sub Staffs',
              );
              setSyncProgress(21);
            }
            if (DeletedSubStaffFunc()
                    .getSubStaffIds()
                    .isNotEmpty &&
                isOnline) {
              await returnSubStaffProvider()
                  .deleteSubStaffSync();
              await mainLocalLog(
                'Finished Syncing Deleted Sub Staffs',
              );
              setSyncProgress(22);
            }
            if (CreatedSupplierFunc()
                    .getSuppliers()
                    .isNotEmpty &&
                isOnline) {
              await returnSuppliersProvider()
                  .createSupplierSync();
              await mainLocalLog(
                'Finished Syncing Created Suppliers',
              );
              setSyncProgress(23);
            }
            if (UpdatedSupplierFunc()
                    .getSuppliers()
                    .isNotEmpty &&
                isOnline) {
              await returnSuppliersProvider()
                  .updateSuppliersSync();
              await mainLocalLog(
                'Finished Syncing Updated Suppliers',
              );
              setSyncProgress(24);
            }
            if (DeletedSupplierFunc()
                    .getSupplierIds()
                    .isNotEmpty &&
                isOnline) {
              await returnSuppliersProvider()
                  .deletedSuppliersSync();
              await mainLocalLog(
                'Finished Syncing Deleted Suppliers',
              );
              setSyncProgress(25);
            }
            // Sync child receipt deletions before parent invoice deletions
            // so foreign key constraints and cascade state stay consistent.
            if (DeletedReceiptsFunc()
                    .getReceiptIds()
                    .isNotEmpty &&
                isOnline) {
              await returnReceiptProviderSingle()
                  .deleteReceiptsSync();
              await mainLocalLog(
                'Finished Syncing Deleted Receipts',
              );
              setSyncProgress(25);
            }
            if (DeletedInvoicesFunc()
                    .getInvoiceIds()
                    .isNotEmpty &&
                isOnline) {
              await returnInvoicesProvider()
                  .deleteInvoicesSync();
              await mainLocalLog(
                'Finished Syncing Deleted Invoices',
              );
              setSyncProgress(26);
            }
            if (CreatedInvoicesFunc()
                    .getInvoices()
                    .isNotEmpty &&
                isOnline) {
              await returnInvoicesProvider()
                  .createInvoicesSync();
              await mainLocalLog(
                'Finished Syncing Created Invoices',
              );
              setSyncProgress(27);
            }
            if (UpdatedInvoicesFunc()
                    .getInvoiceIds()
                    .isNotEmpty &&
                isOnline) {
              await returnInvoicesProvider()
                  .updateInvoicesSync();
              await mainLocalLog(
                'Finished Syncing Updated Invoices',
              );
              setSyncProgress(28);
            }
            // Hotel: bookings whose payment/refund receipts are about to
            // be uploaded; their amount paid is re-checked from the
            // server's receipts before the bookings are uploaded below.
            final bookingsToRepair =
                returnBookingRecordsProvider().bookingsWithQueuedReceipts();
            // The same for service bookings.
            final serviceRecordsToRepair =
                returnServiceRecordsProvider().recordsWithQueuedReceipts();
            if (CreatedReceiptsFunc()
                    .getReceipts()
                    .isNotEmpty &&
                isOnline) {
              await returnReceiptProviderSingle()
                  .createReceiptsSync();
              await mainLocalLog(
                'Finished Syncing Created Receipts',
              );
              setSyncProgress(30);
            }
            if (UpdatedReceiptsFunc()
                    .getReceiptIds()
                    .isNotEmpty &&
                isOnline) {
              await returnReceiptProviderSingle()
                  .updateReceiptsSync();
              await mainLocalLog(
                'Finished Syncing Created Receipts',
              );
              setSyncProgress(31);
            }
            // if (CreatedRecordsFunc()
            //         .getRecords()
            //         .isNotEmpty &&
            //     isOnline) {
            //   await returnReceiptProviderSingle()
            //       .createRecordsSync();
            //   await mainLocalLog(
            //     'Finished Syncing Created Records Customers',
            //   );
            //   setSyncProgress(32);
            // }
            if (UpdatedShopFunc()
                    .getUpdatedShop()
                    .isNotEmpty &&
                isOnline) {
              await returnShopProvider().updateShopSync();
              await mainLocalLog(
                'Finished Syncing Created Receipts',
              );
              setSyncProgress(33);
            }
            if (CreatedShopLogosFunc().getCreatedLogo() !=
                    null &&
                isOnline) {
              await returnShopProvider()
                  .uploadShopLogoSync();
              await mainLocalLog(
                'Finished Syncing Created Logo',
              );
              setSyncProgress(34);
            }
            if (DocumentTemplatesFunc()
                    .getUpdatedQueue()
                    .isNotEmpty &&
                isOnline) {
              await returnDocumentTemplateProvider()
                  .updateDocumentTemplatesSync();
              await mainLocalLog(
                'Finished Syncing Document Templates',
              );
            }
            if (CreatedEventsLogFunc()
                    .getCreatedEventsLogs()
                    .isNotEmpty &&
                isOnline) {
              // await returnEventsLogProvider().eventsLogSync();
              await CreatedEventsLogFunc().clearEvents();
              await mainLocalLog(
                'Finished Syncing Created Events Log',
              );
              setSyncProgress(35);
            }
            if (CreatedInventoryUpdatesFunc()
                    .getCreatedInventoryUpdatess()
                    .isNotEmpty &&
                isOnline) {
              await returnInventoryUpdatesProvider()
                  .inventoryUpdatesSync();
              await mainLocalLog(
                'Finished Syncing Inventory Updates',
              );
              setSyncProgress(36);
            }
            if (CreatedPurchasesFunc()
                    .getPurchases()
                    .isNotEmpty &&
                isOnline) {
              await returnPurchaseProvider()
                  .createPurchasesSync();
              await mainLocalLog(
                'Finished Syncing Created Purchasess',
              );
              setSyncProgress(37);
            }
            if (UpdatedPurchasesFunc()
                    .getPurchaseIds()
                    .isNotEmpty &&
                isOnline) {
              await returnPurchaseProvider()
                  .updatePurchaseSync();
              await mainLocalLog(
                'Finished Syncing Updated Purchasess',
              );
              setSyncProgress(38);
            }
            if (DeletedPurchasesFunc()
                    .getPurchaseIds()
                    .isNotEmpty &&
                isOnline) {
              await returnPurchaseProvider()
                  .deletePurchasesSync();
              await mainLocalLog(
                'Finished Syncing Deleted Purchasess',
              );
              setSyncProgress(39);
            }
            // Expenses reference expense categories and purchases
            // (FKs), so they sync after both are created. Category
            // deletes run last so queued expenses can still insert.
            if (ExpenseCategoriesFunc()
                    .getCreatedQueue()
                    .isNotEmpty &&
                isOnline) {
              await returnExpensesProviderSingle()
                  .createExpenseCategoriesSync();
            }
            if (ExpenseCategoriesFunc()
                    .getUpdatedQueue()
                    .isNotEmpty &&
                isOnline) {
              await returnExpensesProviderSingle()
                  .updateExpenseCategoriesSync();
            }
            if (CreatedExpensesFunc()
                    .getExpenses()
                    .isNotEmpty &&
                isOnline) {
              await returnExpensesProviderSingle()
                  .createExpensesSync();
              await mainLocalLog(
                'Finished Syncing Created Expenses',
              );
              setSyncProgress(40);
            }
            if (UpdatedExpensesFunc()
                    .getExpenses()
                    .isNotEmpty &&
                isOnline) {
              await returnExpensesProviderSingle()
                  .updateExpensesSync();
              await mainLocalLog(
                'Finished Syncing Updated Expenses',
              );
              setSyncProgress(41);
            }
            if (DeletedExpensesFunc()
                    .getExpenseIds()
                    .isNotEmpty &&
                isOnline) {
              await returnExpensesProviderSingle()
                  .deleteExpensesSync();
              await mainLocalLog(
                'Finished Syncing Deleted Expenses',
              );
              setSyncProgress(42);
            }
            if (ExpenseCategoriesFunc()
                    .getDeletedQueue()
                    .isNotEmpty &&
                isOnline) {
              await returnExpensesProviderSingle()
                  .deleteExpenseCategoriesSync();
            }
            if (CreatedItemPurchaseFunc()
                .getRecords()
                .isNotEmpty) {
              await CreatedItemPurchaseFunc()
                  .clearRecords();
            }
            if (DeletedItemPurchaseFunc()
                .getItemPurchaseIds()
                .isNotEmpty) {
              await DeletedItemPurchaseFunc()
                  .clearDeletedItemRecords();
            }
            // if (CreatedWaybillsFunc()
            //         .getWaybills()
            //         .isNotEmpty &&
            //     isOnline) {
            //   await returnWaybillProvider()
            //       .createWaybillsSync();
            //   await mainLocalLog(
            //     'Finished Syncing Created Waybills',
            //   );
            //   setSyncProgress(42);
            // }
            // if (UpdatedWaybillsFunc()
            //         .getWaybillIds()
            //         .isNotEmpty &&
            //     isOnline) {
            //   await returnWaybillProvider()
            //       .updateWaybillSync();
            //   await mainLocalLog(
            //     'Finished Syncing Updated Waybills',
            //   );
            //   setSyncProgress(43);
            // }
            // if (DeletedWaybillsFunc()
            //         .getWaybillIds()
            //         .isNotEmpty &&
            //     isOnline) {
            //   await returnWaybillProvider()
            //       .deleteWaybillsSync();
            //   await mainLocalLog(
            //     'Finished Syncing Deleted Waybills',
            //   );
            //   setSyncProgress(44);
            // }
            if (CreatedItemHistoriesFunc()
                    .getCreatedItemHistoriess()
                    .isNotEmpty &&
                isOnline) {
              await returnItemHistoryProvider()
                  .itemHistoriesSync();
              await mainLocalLog(
                'Finished Syncing Item Histories',
              );
              setSyncProgress(45);
            }
            if (CreatedErrorLogFunc()
                    .getCreatedErrorLogs()
                    .isNotEmpty &&
                isOnline) {
              // await returnErrorLogProvider().errorsLogSync();
              await CreatedErrorLogFunc().clearError();
              await mainLocalLog(
                'Finished Syncing Created Error Logs',
              );
              // setSyncProgress(44);
            }
            if (CreatedMaterialsFunc()
                    .getMaterials()
                    .isNotEmpty &&
                isOnline) {
              await returnMaterialsProvider()
                  .createdMaterialsSync();
              await mainLocalLog(
                'Finished Syncing Created Materials',
              );
              setSyncProgress(46);
            }
            if (UpdatedMaterialsFunc()
                    .getMaterials()
                    .isNotEmpty &&
                isOnline) {
              await returnMaterialsProvider()
                  .updatedMaterialsSync();
              await mainLocalLog(
                'Finished Syncing Updated Materials',
              );
              setSyncProgress(47);
            }
            if (DeletedMaterialsFunc()
                    .getMaterialIds()
                    .isNotEmpty &&
                isOnline) {
              await returnMaterialsProvider()
                  .deletedMaterialsSync();
              await mainLocalLog(
                'Finished Syncing Deleted Materials',
              );
              setSyncProgress(48);
            }
            if (MaterialsQuantityUpdateFunc()
                    .getMaterialsQuantitiesUpdate()
                    .isNotEmpty &&
                isOnline) {
              await returnMaterialsQuantityUpdateProvider()
                  .materialsQuantityUpdateSync();
              await mainLocalLog(
                'Finished Syncing Materials Quantity Updates',
              );
              setSyncProgress(49);
            }
            if (CreatedMaterialsItemHistoriesFunc()
                    .getCreatedMaterialsItemHistoriess()
                    .isNotEmpty &&
                isOnline) {
              await returnMaterialsItemHistoryProvider()
                  .materialsItemHistoriesSync();
              await mainLocalLog(
                'Finished Syncing Materials Item Histories',
              );
              setSyncProgress(50);
            }
            if (CreatedProductionItemsFunc()
                    .getProductionItems()
                    .isNotEmpty &&
                isOnline) {
              await returnProductionItemsProvider()
                  .createdProductionItemsSync();
              await mainLocalLog(
                'Finished Syncing Created Production Items',
              );
              setSyncProgress(51);
            }
            if (UpdatedProductionItemsFunc()
                    .getProductionItems()
                    .isNotEmpty &&
                isOnline) {
              await returnProductionItemsProvider()
                  .updatedProductionItemsSync();
              await mainLocalLog(
                'Finished Syncing Updated Production Items',
              );
              setSyncProgress(52);
            }
            if (DeletedProductionItemsFunc()
                    .getProductionItemIds()
                    .isNotEmpty &&
                isOnline) {
              await returnProductionItemsProvider()
                  .deletedProductionItemsSync();
              await mainLocalLog(
                'Finished Syncing Deleted Production Items',
              );
              setSyncProgress(53);
            }
            if (ProductionItemsQuantityUpdateFunc()
                    .getProductionItemsQuantitiesUpdate()
                    .isNotEmpty &&
                isOnline) {
              await returnProductionItemsQuantityUpdateProvider()
                  .productionItemsQuantityUpdateSync();
              await mainLocalLog(
                'Finished Syncing ProductionItems Quantity Updates',
              );
              setSyncProgress(54);
            }
            if (CreatedProductionItemHistoriesFunc()
                    .getCreatedProductionItemHistoriess()
                    .isNotEmpty &&
                isOnline) {
              await returnProductionItemHistoryProvider()
                  .productionItemHistoriesSync();
              await mainLocalLog(
                'Finished Syncing Production Item Histories',
              );
              setSyncProgress(55);
            }
            if (CreatedProductionRecordsFunc()
                    .getProductions()
                    .isNotEmpty &&
                isOnline) {
              await returnProductionRecordsProvider()
                  .createProductionRecordSync();
              await mainLocalLog(
                'Finished Syncing Created Production Records',
              );
              setSyncProgress(56);
            }
            if (UpdatedProductionRecordsFunc()
                    .getProductionIds()
                    .isNotEmpty &&
                isOnline) {
              await returnProductionRecordsProvider()
                  .updateProductionRecordsSync();
              await mainLocalLog(
                'Finished Syncing Updated Production Records',
              );
              setSyncProgress(57);
            }
            if (DeletedProductionRecordsFunc()
                    .getProductionIds()
                    .isNotEmpty &&
                isOnline) {
              await returnProductionRecordsProvider()
                  .deleteProductionRecordsSync();
              await mainLocalLog(
                'Finished Syncing Deleted Production Records',
              );
              setSyncProgress(58);
            }

            if (CreatedProductionMaterialsUsageFunc()
                    .getProductionMaterialsUsage()
                    .isNotEmpty &&
                isOnline) {
              await returnMaterialsUsageProvider()
                  .createProductionMaterialsUsageSync();
              await mainLocalLog(
                'Finished Syncing Created Production Materials Usage',
              );
              setSyncProgress(59);
            }
            if (UpdatedProductionMaterialsUsageFunc()
                    .getProductionMaterialsUsageIds()
                    .isNotEmpty &&
                isOnline) {
              await returnMaterialsUsageProvider()
                  .updateProductionMaterialsUsageSync();
              await mainLocalLog(
                'Finished Syncing Updated Production Materials Usage',
              );
              setSyncProgress(60);
            }
            if (DeletedProductionMaterialsUsageFunc()
                    .getDeletedProductionMaterialsUsageIds()
                    .isNotEmpty &&
                isOnline) {
              await returnMaterialsUsageProvider()
                  .deleteProductionMaterialsUsageSync();
              await mainLocalLog(
                'Finished Syncing Deleted Production Materials Usage',
              );
              setSyncProgress(61);
            }
            if (CreatedCustomerAccountReceiptsFunc()
                    .getCustomerAccountReceipts()
                    .isNotEmpty &&
                isOnline) {
              await returnCustomerAccountReceiptsProvider()
                  .createCustomerAccountReceiptsSync();
              await mainLocalLog(
                'Finished Syncing Created Customer Account Receipts',
              );
              setSyncProgress(62);
            }
            if (UpdatedCustomerAccountReceiptsFunc()
                    .getCustomerAccountReceiptsIds()
                    .isNotEmpty &&
                isOnline) {
              await returnCustomerAccountReceiptsProvider()
                  .updateCustomerAccountReceiptsSync();
              await mainLocalLog(
                'Finished Syncing Updated Customer Account Receipts',
              );
              setSyncProgress(63);
            }
            if (DeletedCustomerAccountReceiptsFunc()
                    .getCustomerAccountReceiptsIds()
                    .isNotEmpty &&
                isOnline) {
              await returnCustomerAccountReceiptsProvider()
                  .deleteCustomerAccountReceiptsSync();
              await mainLocalLog(
                'Finished Syncing Deleted Customer Account Receipts',
              );
              setSyncProgress(64);
            }
            if (CustomerAccountUpdateFunc()
                    .getQuantitiesUpdate()
                    .isNotEmpty &&
                isOnline) {
              await returnCustomerAccountReceiptsProvider()
                  .customerAccountUpdateSync();
              await mainLocalLog(
                'Finished Syncing Customer Account Updates',
              );
              setSyncProgress(65);
            }
            if (DeletedOrdersFunc()
                    .getOrderIds()
                    .isNotEmpty &&
                isOnline) {
              await returnOrdersProvider()
                  .deleteOrdersSync();
              await mainLocalLog(
                'Finished Syncing Deleted Orders',
              );
              setSyncProgress(66);
            }
            if (CreatedOrdersFunc()
                    .getOrders()
                    .isNotEmpty &&
                isOnline) {
              await returnOrdersProvider()
                  .createOrdersSync();
              await mainLocalLog(
                'Finished Syncing Created Orders',
              );
              setSyncProgress(67);
            }
            if (UpdatedOrdersFunc()
                    .getOrderIds()
                    .isNotEmpty &&
                isOnline) {
              await returnOrdersProvider()
                  .updateOrdersSync();
              await mainLocalLog(
                'Finished Syncing Updated Orders',
              );
              setSyncProgress(68);
            }
            if (DeletedDraftsFunc()
                    .getDraftIds()
                    .isNotEmpty &&
                isOnline) {
              await returnDraftsProvider()
                  .deleteDraftsSync();
              await mainLocalLog(
                'Finished Syncing Deleted Drafts',
              );
              setSyncProgress(69);
            }
            if (CreatedDraftsFunc()
                    .getDrafts()
                    .isNotEmpty &&
                isOnline) {
              await returnDraftsProvider()
                  .createDraftsSync();
              await mainLocalLog(
                'Finished Syncing Created Drafts',
              );
              setSyncProgress(70);
            }
            if (UpdatedDraftsFunc()
                    .getDraftIds()
                    .isNotEmpty &&
                isOnline) {
              await returnDraftsProvider()
                  .updateDraftsSync();
              await mainLocalLog(
                'Finished Syncing Updated Drafts',
              );
              setSyncProgress(71);
            }
            if (CreatedStorageItemHistoriesFunc()
                    .getCreatedStorageItemHistoriess()
                    .isNotEmpty &&
                isOnline) {
              await returnStorageItemHistoryProvider()
                  .storageItemHistoriesSync();
              await mainLocalLog(
                'Finished Syncing Storage Item Histories',
              );
              setSyncProgress(72);
            }
            if ((CreatedStorageRecordsFunc().getAll().isNotEmpty ||
                    UpdatedStorageRecordsFunc().getAll().isNotEmpty ||
                    DeletedStorageRecordsFunc().getAll().isNotEmpty) &&
                isOnline) {
              await returnStorageRecordsProvider().syncData();
              await mainLocalLog(
                'Finished Syncing Storage Records',
              );
            }
            if ((CreatedRoomReportsFunc().getAll().isNotEmpty ||
                    UpdatedRoomReportsFunc().getAll().isNotEmpty ||
                    DeletedRoomReportsFunc().getAll().isNotEmpty) &&
                isOnline) {
              await returnRoomReportsProvider().syncData();
              await mainLocalLog(
                'Finished Syncing Room Reports',
              );
            }
            // Hotel: room categories, then rooms, then bookings.
            if (CreatedRoomCategoriesFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomCategoriesProvider().createRoomCategoriesSync();
              await mainLocalLog('Finished Syncing Created Room Categories');
              setSyncProgress(73);
            }
            if (UpdatedRoomCategoriesFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomCategoriesProvider().updateRoomCategoriesSync();
              await mainLocalLog('Finished Syncing Updated Room Categories');
              setSyncProgress(74);
            }
            if (DeletedRoomCategoriesFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomCategoriesProvider().deleteRoomCategoriesSync();
              await mainLocalLog('Finished Syncing Deleted Room Categories');
              setSyncProgress(75);
            }
            if (CreatedRoomAttendantsFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomAttendantsProvider().createRoomAttendantsSync();
              await mainLocalLog('Finished Syncing Created Room Attendants');
            }
            if (UpdatedRoomAttendantsFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomAttendantsProvider().updateRoomAttendantsSync();
              await mainLocalLog('Finished Syncing Updated Room Attendants');
            }
            if (DeletedRoomAttendantsFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomAttendantsProvider().deleteRoomAttendantsSync();
              await mainLocalLog('Finished Syncing Deleted Room Attendants');
            }
            if (isOnline) {
              await returnRoomsProvider().syncPendingRoomImages();
            }
            if (CreatedRoomsFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomsProvider().createRoomsSync();
              await mainLocalLog('Finished Syncing Created Rooms');
              setSyncProgress(76);
            }
            if (UpdatedRoomsFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomsProvider().updateRoomsSync();
              await mainLocalLog('Finished Syncing Updated Rooms');
              setSyncProgress(77);
            }
            if (DeletedRoomsFunc().getAll().isNotEmpty && isOnline) {
              await returnRoomsProvider().deleteRoomsSync();
              await mainLocalLog('Finished Syncing Deleted Rooms');
              setSyncProgress(78);
            }
            if (bookingsToRepair.isNotEmpty && isOnline) {
              await returnBookingRecordsProvider().repairAmountPaid(
                bookingsToRepair,
              );
              await mainLocalLog('Finished Checking Booking Amounts Paid');
            }
            if (CreatedBookingRecordsFunc().getAll().isNotEmpty && isOnline) {
              await returnBookingRecordsProvider().createBookingsSync();
              await mainLocalLog('Finished Syncing Created Bookings');
              setSyncProgress(79);
            }
            if (UpdatedBookingRecordsFunc().getAll().isNotEmpty && isOnline) {
              await returnBookingRecordsProvider().updateBookingsSync();
              await mainLocalLog('Finished Syncing Updated Bookings');
              setSyncProgress(80);
            }
            if (DeletedBookingRecordsFunc().getAll().isNotEmpty && isOnline) {
              await returnBookingRecordsProvider().deleteBookingsSync();
              await mainLocalLog('Finished Syncing Deleted Bookings');
              setSyncProgress(81);
            }
            if (CreatedRoomServiceRecordsFunc().getAll().isNotEmpty &&
                isOnline) {
              await returnRoomServiceRecordsProvider()
                  .createRoomServiceRecordsSync();
              await mainLocalLog('Finished Syncing Created Room Services');
            }
            if (UpdatedRoomServiceRecordsFunc().getAll().isNotEmpty &&
                isOnline) {
              await returnRoomServiceRecordsProvider()
                  .updateRoomServiceRecordsSync();
              await mainLocalLog('Finished Syncing Updated Room Services');
            }
            if (DeletedRoomServiceRecordsFunc().getAll().isNotEmpty &&
                isOnline) {
              await returnRoomServiceRecordsProvider()
                  .deleteRoomServiceRecordsSync();
              await mainLocalLog('Finished Syncing Deleted Room Services');
            }
            // Service attendants go before the services that list them.
            if (CreatedServiceAttendantsFunc().getAll().isNotEmpty &&
                isOnline) {
              await returnServiceAttendantsProvider()
                  .createServiceAttendantsSync();
              await mainLocalLog('Finished Syncing Created Service Attendants');
            }
            if (UpdatedServiceAttendantsFunc().getAll().isNotEmpty &&
                isOnline) {
              await returnServiceAttendantsProvider()
                  .updateServiceAttendantsSync();
              await mainLocalLog('Finished Syncing Updated Service Attendants');
            }
            if (DeletedServiceAttendantsFunc().getAll().isNotEmpty &&
                isOnline) {
              await returnServiceAttendantsProvider()
                  .deleteServiceAttendantsSync();
              await mainLocalLog('Finished Syncing Deleted Service Attendants');
            }
            // Services: replay the queued creates, updates and deletes.
            if (!ServicesFunc().isSynced() && isOnline) {
              await returnServicesProvider().syncPendingOperations();
              await mainLocalLog('Finished Syncing Services');
            }
            if (serviceRecordsToRepair.isNotEmpty && isOnline) {
              await returnServiceRecordsProvider().repairAmountPaid(
                serviceRecordsToRepair,
              );
              await mainLocalLog('Finished Checking Service Amounts Paid');
            }
            if (ServiceRecordsFunc().hasPendingChanges() && isOnline) {
              await returnServiceRecordsProvider().syncPending();
              await mainLocalLog('Finished Syncing Service Records');
            }
            if (ServiceCategoriesFunc().hasPendingChanges() && isOnline) {
              await returnServiceCategoriesProvider().syncPending();
              await mainLocalLog('Finished Syncing Service Categories');
            }
          } else {
            // await ShopFunc().clearShop();
          }
        } else {
          if (context != null && context.mounted) {
            showDialog(
              context: context,
              builder: (context) {
                return InfoAlert(
                  title: 'Syncing Error',
                  message:
                      'You have to turn on your data to sync.',
                  theme: returnTheme(
                    context,
                    listen: false,
                  ),
                  action: () {
                    // Navigator.of(context).pop();
                  },
                );
              },
            );
          }
        }
      } catch (e) {
        await mainLocalLog('Error during syncData: $e');
      } finally {
        toggleSyncing(false);
      }
      final currentShopId =
          returnShopProvider().userShop()?.shopId;
      if (currentShopId != null &&
          await connectivity.isOnline()) {
        await returnBusinessSessionProviderSingle()
            .loadSessions(currentShopId, forceRefresh: true);
        await returnOnlineCartsProviderSingle().syncPendingCarts();
        await returnReceiptProviderSingle().loadReceipts(
          currentShopId,
        );
        await returnInvoicesProvider().loadInvoices(
          currentShopId,
        );
        await returnOrdersProvider().loadOrders(
          currentShopId,
        );
        await returnDraftsProvider().loadDrafts(
          currentShopId,
        );
      }
    }
  }

  //
  //
  //
  //
  bool isSyncing = false;
  double syncProgress = 0;
  void setSyncProgress(int value) {
    syncProgress = (value / 81) * 100;
    notifyListeners();
  }

  bool isRefreshing = false;
  void toggleRefreshing(bool value) {
    isRefreshing = value;
    notifyListeners();
  }

  void toggleSyncing(bool value) {
    isSyncing = value;
    notifyListeners();
  }

  // [ignoreRejectedReceipts]: created receipts the server rejected
  // (23514) don't count as unsynced.
  int isSynced({bool ignoreRejectedReceipts = false}) {
    if (isSyncing) {
      return 2;
    } else {
      final createdReceipts = CreatedReceiptsFunc().getReceipts();
      final receiptsSynced =
          createdReceipts.isEmpty ||
          (ignoreRejectedReceipts &&
              onlyRejectedReceiptsQueued(
                queuedCreatedUuids: createdReceipts.map(
                  (c) => c.receipt.uuid,
                ),
                rejectedUuids: RejectedReceiptsFunc().getAll(),
              ));
      if (!ItemImageService().hasPendingImages &&
          CreatedProductFunc().getProducts().isEmpty &&
          DeletedProductsFunc().getProductIds().isEmpty &&
          UpdatedProductsFunc().getProducts().isEmpty &&
          CreatedInventoryUpdatesFunc()
              .getCreatedInventoryUpdatess()
              .isEmpty &&
          QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .isEmpty &&
          CreatedExpensesFunc().getExpenses().isEmpty &&
          DeletedExpensesFunc().getExpenseIds().isEmpty &&
          UpdatedExpensesFunc().getExpenses().isEmpty &&
          CreatedCustomersFunc().getCustomers().isEmpty &&
          UpdatedCustomersFunc().getCustomers().isEmpty &&
          DeletedCustomersFunc().getCustomerIds().isEmpty &&
          CreatedCustomerAccountReceiptsFunc()
              .getCustomerAccountReceipts()
              .isEmpty &&
          UpdatedCustomerAccountReceiptsFunc()
              .getCustomerAccountReceiptsIds()
              .isEmpty &&
          DeletedCustomerAccountReceiptsFunc()
              .getCustomerAccountReceiptsIds()
              .isEmpty &&
          CustomerAccountUpdateFunc()
              .getQuantitiesUpdate()
              .isEmpty &&
          receiptsSynced &&
          CreatedRecordsFunc().getRecords().isEmpty &&
          DeletedReceiptsFunc().getReceiptIds().isEmpty &&
          UpdatedReceiptsFunc().getReceiptIds().isEmpty &&
          UpdatedShopFunc().getUpdatedShop().isEmpty &&
          CreatedShopLogosFunc().getCreatedLogo() == null &&
          DocumentTemplatesFunc().getUpdatedQueue().isEmpty &&
          CreatedEventsLogFunc()
              .getCreatedEventsLogs()
              .isEmpty &&
          CreatedDepartmentsFunc()
              .getDepartment()
              .isEmpty &&
          UpdatedDepartmentFunc()
              .getDepartments()
              .isEmpty &&
          DeletedDepartmentsFunc()
              .getDepartmentIds()
              .isEmpty &&
          CreatedInvoicesFunc().getInvoices().isEmpty &&
          UpdatedInvoicesFunc().getInvoiceIds().isEmpty &&
          DeletedInvoicesFunc().getInvoiceIds().isEmpty &&
          CreatedSubStaffFunc().getSubStaffs().isEmpty &&
          UpdatedSubStaffFunc().getSubStaffs().isEmpty &&
          DeletedSubStaffFunc().getSubStaffIds().isEmpty &&
          CreatedCategoriesFunc()
              .getCreateCategories()
              .isEmpty &&
          UpdatedCategoriesFunc().getCategories().isEmpty &&
          DeletedCategoriesFunc()
              .getCategoryIds()
              .isEmpty &&
          CreatedSupplierFunc().getSuppliers().isEmpty &&
          UpdatedSupplierFunc().getSuppliers().isEmpty &&
          DeletedSupplierFunc().getSupplierIds().isEmpty &&
          CreatedPurchasesFunc().getPurchases().isEmpty &&
          DeletedPurchasesFunc().getPurchaseIds().isEmpty &&
          UpdatedPurchasesFunc().getPurchaseIds().isEmpty &&
          CreatedStorageProductsFunc()
              .getStorageProducts()
              .isEmpty &&
          UpdatedStorageProductsFunc()
              .getStorageProductIds()
              .isEmpty &&
          DeletedStorageProductsFunc()
              .getStorageProductIds()
              .isEmpty &&
          CreatedWaybillsFunc().getWaybills().isEmpty &&
          UpdatedWaybillsFunc().getWaybillIds().isEmpty &&
          DeletedWaybillsFunc().getWaybillIds().isEmpty &&
          CreatedItemHistoriesFunc()
              .getCreatedItemHistoriess()
              .isEmpty &&
          CreatedStorageItemHistoriesFunc()
              .getCreatedStorageItemHistoriess()
              .isEmpty &&
          CreatedStorageRecordsFunc().getAll().isEmpty &&
          UpdatedStorageRecordsFunc().getAll().isEmpty &&
          DeletedStorageRecordsFunc().getAll().isEmpty &&
          CreatedRoomReportsFunc().getAll().isEmpty &&
          UpdatedRoomReportsFunc().getAll().isEmpty &&
          DeletedRoomReportsFunc().getAll().isEmpty &&
          CreatedMaterialsFunc().getMaterials().isEmpty &&
          UpdatedMaterialsFunc().getMaterials().isEmpty &&
          DeletedMaterialsFunc().getMaterialIds().isEmpty &&
          MaterialsQuantityUpdateFunc()
              .getMaterialsQuantitiesUpdate()
              .isEmpty &&
          CreatedMaterialsItemHistoriesFunc()
              .getCreatedMaterialsItemHistoriess()
              .isEmpty &&
          CreatedProductionItemsFunc()
              .getProductionItems()
              .isEmpty &&
          UpdatedProductionItemsFunc()
              .getProductionItems()
              .isEmpty &&
          DeletedProductionItemsFunc()
              .getProductionItemIds()
              .isEmpty &&
          CreatedProductionItemHistoriesFunc()
              .getCreatedProductionItemHistoriess()
              .isEmpty &&
          ProductionItemsQuantityUpdateFunc()
              .getProductionItemsQuantitiesUpdate()
              .isEmpty &&
          CreatedProductionRecordsFunc()
              .getProductions()
              .isEmpty &&
          UpdatedProductionRecordsFunc()
              .getProductionIds()
              .isEmpty &&
          DeletedProductionRecordsFunc()
              .getProductionIds()
              .isEmpty &&
          CreatedProductionMaterialsUsageFunc()
              .getProductionMaterialsUsage()
              .isEmpty &&
          UpdatedProductionMaterialsUsageFunc()
              .getProductionMaterialsUsageIds()
              .isEmpty &&
          DeletedProductionMaterialsUsageFunc()
              .getDeletedProductionMaterialsUsageIds()
              .isEmpty &&
          CreatedOrdersFunc().getOrders().isEmpty &&
          UpdatedOrdersFunc().getOrderIds().isEmpty &&
          DeletedOrdersFunc().getOrderIds().isEmpty &&
          CreatedDraftsFunc().getDrafts().isEmpty &&
          UpdatedDraftsFunc().getDraftIds().isEmpty &&
          DeletedDraftsFunc().getDraftIds().isEmpty &&
          !RoomCategoriesFunc().hasPendingChanges() &&
          !RoomAttendantsFunc().hasPendingChanges() &&
          !RoomsFunc().hasPendingChanges() &&
          !BookingRecordsFunc().hasPendingChanges() &&
          !RoomServiceRecordsFunc().hasPendingChanges() &&
          ServicesFunc().isSynced() &&
          !ServiceRecordsFunc().hasPendingChanges() &&
          !ServiceCategoriesFunc().hasPendingChanges() &&
          !ServiceAttendantsFunc().hasPendingChanges()) {
        return 1;
      } else {
        return 0;
      }
    }
  }

  List<UnsyncedItems> unsyncedItems() {
    List<UnsyncedItems> tempItems = [];

    // Products
    final createdProducts =
        CreatedProductFunc().getProducts();
    if (createdProducts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Products',
          quantity: createdProducts.length.toDouble(),
        ),
      );
    }

    final deletedProducts =
        DeletedProductsFunc().getProductIds();
    if (deletedProducts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Products',
          quantity: deletedProducts.length.toDouble(),
        ),
      );
    }

    final updatedProducts =
        UpdatedProductsFunc().getProducts();
    if (updatedProducts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Products',
          quantity: updatedProducts.length.toDouble(),
        ),
      );
    }

    // Inventory
    final createdInventoryUpdates =
        CreatedInventoryUpdatesFunc()
            .getCreatedInventoryUpdatess();
    if (createdInventoryUpdates.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Inventory Updates',
          quantity:
              createdInventoryUpdates.length.toDouble(),
        ),
      );
    }

    final quantityUpdates =
        QuantityUpdateFunc().getQuantitiesUpdate();
    if (quantityUpdates.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Quantity Updates',
          quantity: quantityUpdates.length.toDouble(),
        ),
      );
    }

    // Expenses
    final createdExpenses =
        CreatedExpensesFunc().getExpenses();
    if (createdExpenses.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Expenses',
          quantity: createdExpenses.length.toDouble(),
        ),
      );
    }

    final deletedExpenses =
        DeletedExpensesFunc().getExpenseIds();
    if (deletedExpenses.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Expenses',
          quantity: deletedExpenses.length.toDouble(),
        ),
      );
    }

    final updatedExpenses =
        UpdatedExpensesFunc().getExpenses();
    if (updatedExpenses.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Expenses',
          quantity: updatedExpenses.length.toDouble(),
        ),
      );
    }

    // Customers
    final createdCustomers =
        CreatedCustomersFunc().getCustomers();
    if (createdCustomers.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Customers',
          quantity: createdCustomers.length.toDouble(),
        ),
      );
    }

    final deletedCustomers =
        DeletedCustomersFunc().getCustomerIds();
    if (deletedCustomers.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Customers',
          quantity: deletedCustomers.length.toDouble(),
        ),
      );
    }

    // Customer Account Receipts
    final createdCustomerAccountReceipts =
        CreatedCustomerAccountReceiptsFunc()
            .getCustomerAccountReceipts();
    if (createdCustomerAccountReceipts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Customer Account Receipts',
          quantity:
              createdCustomerAccountReceipts.length
                  .toDouble(),
        ),
      );
    }

    final updatedCustomerAccountReceipts =
        UpdatedCustomerAccountReceiptsFunc()
            .getCustomerAccountReceiptsIds();
    if (updatedCustomerAccountReceipts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Customer Account Receipts',
          quantity:
              updatedCustomerAccountReceipts.length
                  .toDouble(),
        ),
      );
    }

    final deletedCustomerAccountReceipts =
        DeletedCustomerAccountReceiptsFunc()
            .getCustomerAccountReceiptsIds();
    if (deletedCustomerAccountReceipts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Customer Account Receipts',
          quantity:
              deletedCustomerAccountReceipts.length
                  .toDouble(),
        ),
      );
    }

    final customerAccountUpdates =
        CustomerAccountUpdateFunc().getQuantitiesUpdate();
    if (customerAccountUpdates.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Customer Account Updates',
          quantity:
              customerAccountUpdates.length.toDouble(),
        ),
      );
    }

    // Receipts
    final createdReceipts =
        CreatedReceiptsFunc().getReceipts();
    if (createdReceipts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Receipts',
          quantity: createdReceipts.length.toDouble(),
        ),
      );
    }

    final createdRecords =
        CreatedRecordsFunc().getRecords();
    if (createdRecords.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Records',
          quantity: createdRecords.length.toDouble(),
        ),
      );
    }

    final deletedReceipts =
        DeletedReceiptsFunc().getReceiptIds();
    if (deletedReceipts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Receipts',
          quantity: deletedReceipts.length.toDouble(),
        ),
      );
    }

    final updatedReceipts =
        UpdatedReceiptsFunc().getReceiptIds();
    if (updatedReceipts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Receipts',
          quantity: updatedReceipts.length.toDouble(),
        ),
      );
    }

    // Shop
    final updatedShop = UpdatedShopFunc().getUpdatedShop();
    if (updatedShop.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Shop',
          quantity: updatedShop.length.toDouble(),
        ),
      );
    }

    final createdShopLogo =
        CreatedShopLogosFunc().getCreatedLogo();
    if (createdShopLogo != null) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Shop Logo',
          quantity: 1,
        ),
      );
    }

    final updatedDocumentTemplates =
        DocumentTemplatesFunc().getUpdatedQueue();
    if (updatedDocumentTemplates.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Document Templates',
          quantity: updatedDocumentTemplates.length.toDouble(),
        ),
      );
    }

    // Events
    final createdEventsLogs =
        CreatedEventsLogFunc().getCreatedEventsLogs();
    if (createdEventsLogs.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Events Logs',
          quantity: createdEventsLogs.length.toDouble(),
        ),
      );
    }

    // Departments
    final createdDepartments =
        CreatedDepartmentsFunc().getDepartment();
    if (createdDepartments.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Departments',
          quantity: createdDepartments.length.toDouble(),
        ),
      );
    }

    final updatedDepartments =
        UpdatedDepartmentFunc().getDepartments();
    if (updatedDepartments.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Departments',
          quantity: updatedDepartments.length.toDouble(),
        ),
      );
    }

    final deletedDepartments =
        DeletedDepartmentsFunc().getDepartmentIds();
    if (deletedDepartments.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Departments',
          quantity: deletedDepartments.length.toDouble(),
        ),
      );
    }

    // Invoices
    final createdInvoices =
        CreatedInvoicesFunc().getInvoices();
    if (createdInvoices.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Invoices',
          quantity: createdInvoices.length.toDouble(),
        ),
      );
    }

    final updatedInvoices =
        UpdatedInvoicesFunc().getInvoiceIds();
    if (updatedInvoices.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Invoices',
          quantity: updatedInvoices.length.toDouble(),
        ),
      );
    }

    final deletedInvoices =
        DeletedInvoicesFunc().getInvoiceIds();
    if (deletedInvoices.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Invoices',
          quantity: deletedInvoices.length.toDouble(),
        ),
      );
    }

    // Sub Staff
    final createdSubStaff =
        CreatedSubStaffFunc().getSubStaffs();
    if (createdSubStaff.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Sub Staff',
          quantity: createdSubStaff.length.toDouble(),
        ),
      );
    }

    final updatedSubStaff =
        UpdatedSubStaffFunc().getSubStaffs();
    if (updatedSubStaff.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Sub Staff',
          quantity: updatedSubStaff.length.toDouble(),
        ),
      );
    }

    final deletedSubStaff =
        DeletedSubStaffFunc().getSubStaffIds();
    if (deletedSubStaff.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Sub Staff',
          quantity: deletedSubStaff.length.toDouble(),
        ),
      );
    }

    // Categories
    final createdCategories =
        CreatedCategoriesFunc().getCreateCategories();
    if (createdCategories.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Categories',
          quantity: createdCategories.length.toDouble(),
        ),
      );
    }

    final updatedCategories =
        UpdatedCategoriesFunc().getCategories();
    if (updatedCategories.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Categories',
          quantity: updatedCategories.length.toDouble(),
        ),
      );
    }

    final deletedCategories =
        DeletedCategoriesFunc().getCategoryIds();
    if (deletedCategories.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Categories',
          quantity: deletedCategories.length.toDouble(),
        ),
      );
    }

    // Suppliers
    final createdSuppliers =
        CreatedSupplierFunc().getSuppliers();
    if (createdSuppliers.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Suppliers',
          quantity: createdSuppliers.length.toDouble(),
        ),
      );
    }

    final updatedSuppliers =
        UpdatedSupplierFunc().getSuppliers();
    if (updatedSuppliers.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Suppliers',
          quantity: updatedSuppliers.length.toDouble(),
        ),
      );
    }

    final deletedSuppliers =
        DeletedSupplierFunc().getSupplierIds();
    if (deletedSuppliers.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Suppliers',
          quantity: deletedSuppliers.length.toDouble(),
        ),
      );
    }

    // Purchases
    final createdPurchases =
        CreatedPurchasesFunc().getPurchases();
    if (createdPurchases.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Purchases',
          quantity: createdPurchases.length.toDouble(),
        ),
      );
    }

    final deletedPurchases =
        DeletedPurchasesFunc().getPurchaseIds();
    if (deletedPurchases.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Purchases',
          quantity: deletedPurchases.length.toDouble(),
        ),
      );
    }

    final updatedPurchases =
        UpdatedPurchasesFunc().getPurchaseIds();
    if (updatedPurchases.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Purchases',
          quantity: updatedPurchases.length.toDouble(),
        ),
      );
    }

    // Storage Products
    final createdStorageProducts =
        CreatedStorageProductsFunc().getStorageProducts();
    if (createdStorageProducts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Storage Products',
          quantity:
              createdStorageProducts.length.toDouble(),
        ),
      );
    }

    final updatedStorageProducts =
        UpdatedStorageProductsFunc().getStorageProductIds();
    if (updatedStorageProducts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Storage Products',
          quantity:
              updatedStorageProducts.length.toDouble(),
        ),
      );
    }

    final deletedStorageProducts =
        DeletedStorageProductsFunc().getStorageProductIds();
    if (deletedStorageProducts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Storage Products',
          quantity:
              deletedStorageProducts.length.toDouble(),
        ),
      );
    }

    // Waybills
    final createdWaybills =
        CreatedWaybillsFunc().getWaybills();
    if (createdWaybills.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Waybills',
          quantity: createdWaybills.length.toDouble(),
        ),
      );
    }

    final updatedWaybills =
        UpdatedWaybillsFunc().getWaybillIds();
    if (updatedWaybills.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Waybills',
          quantity: updatedWaybills.length.toDouble(),
        ),
      );
    }

    final deletedWaybills =
        DeletedWaybillsFunc().getWaybillIds();
    if (deletedWaybills.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Waybills',
          quantity: deletedWaybills.length.toDouble(),
        ),
      );
    }

    // Item Histories
    final createdItemHistories =
        CreatedItemHistoriesFunc()
            .getCreatedItemHistoriess();
    if (createdItemHistories.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Item Histories',
          quantity: createdItemHistories.length.toDouble(),
        ),
      );
    }

    // Storage Item Histories
    final createdStorageItemHistories =
        CreatedStorageItemHistoriesFunc()
            .getCreatedStorageItemHistoriess();
    if (createdStorageItemHistories.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Storage Item Histories',
          quantity:
              createdStorageItemHistories.length.toDouble(),
        ),
      );
    }

    // Storage Records
    final createdStorageRecords =
        CreatedStorageRecordsFunc().getAll();
    if (createdStorageRecords.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Storage Records',
          quantity: createdStorageRecords.length.toDouble(),
        ),
      );
    }
    final updatedStorageRecords =
        UpdatedStorageRecordsFunc().getAll();
    if (updatedStorageRecords.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Storage Records',
          quantity: updatedStorageRecords.length.toDouble(),
        ),
      );
    }
    final deletedStorageRecords =
        DeletedStorageRecordsFunc().getAll();
    if (deletedStorageRecords.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Storage Records',
          quantity: deletedStorageRecords.length.toDouble(),
        ),
      );
    }

    // Materials
    final createdMaterials =
        CreatedMaterialsFunc().getMaterials();
    if (createdMaterials.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Materials',
          quantity: createdMaterials.length.toDouble(),
        ),
      );
    }

    final updatedMaterials =
        UpdatedMaterialsFunc().getMaterials();
    if (updatedMaterials.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Materials',
          quantity: updatedMaterials.length.toDouble(),
        ),
      );
    }

    final deletedMaterials =
        DeletedMaterialsFunc().getMaterialIds();
    if (deletedMaterials.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Materials',
          quantity: deletedMaterials.length.toDouble(),
        ),
      );
    }

    final materialsQuantityUpdates =
        MaterialsQuantityUpdateFunc()
            .getMaterialsQuantitiesUpdate();
    if (materialsQuantityUpdates.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Materials Quantity Updates',
          quantity:
              materialsQuantityUpdates.length.toDouble(),
        ),
      );
    }

    final createdMaterialsItemHistories =
        CreatedMaterialsItemHistoriesFunc()
            .getCreatedMaterialsItemHistoriess();
    if (createdMaterialsItemHistories.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Materials Item Histories',
          quantity:
              createdMaterialsItemHistories.length
                  .toDouble(),
        ),
      );
    }

    // Production Items
    final createdProductionItems =
        CreatedProductionItemsFunc().getProductionItems();
    if (createdProductionItems.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Production Items',
          quantity:
              createdProductionItems.length.toDouble(),
        ),
      );
    }

    final updatedProductionItems =
        UpdatedProductionItemsFunc().getProductionItems();
    if (updatedProductionItems.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Production Items',
          quantity:
              updatedProductionItems.length.toDouble(),
        ),
      );
    }

    final deletedProductionItems =
        DeletedProductionItemsFunc().getProductionItemIds();
    if (deletedProductionItems.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Production Items',
          quantity:
              deletedProductionItems.length.toDouble(),
        ),
      );
    }

    final createdProductionItemHistories =
        CreatedProductionItemHistoriesFunc()
            .getCreatedProductionItemHistoriess();
    if (createdProductionItemHistories.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Production Item Histories',
          quantity:
              createdProductionItemHistories.length
                  .toDouble(),
        ),
      );
    }

    final productionItemsQuantityUpdates =
        ProductionItemsQuantityUpdateFunc()
            .getProductionItemsQuantitiesUpdate();
    if (productionItemsQuantityUpdates.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Production Items Quantity Updates',
          quantity:
              productionItemsQuantityUpdates.length
                  .toDouble(),
        ),
      );
    }

    // Production Records
    final createdProductionRecords =
        CreatedProductionRecordsFunc().getProductions();
    if (createdProductionRecords.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Production Records',
          quantity:
              createdProductionRecords.length.toDouble(),
        ),
      );
    }

    final updatedProductionRecords =
        UpdatedProductionRecordsFunc().getProductionIds();
    if (updatedProductionRecords.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Production Records',
          quantity:
              updatedProductionRecords.length.toDouble(),
        ),
      );
    }

    final deletedProductionRecords =
        DeletedProductionRecordsFunc().getProductionIds();
    if (deletedProductionRecords.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Production Records',
          quantity:
              deletedProductionRecords.length.toDouble(),
        ),
      );
    }

    // Production Materials Usage
    final createdProductionMaterialsUsage =
        CreatedProductionMaterialsUsageFunc()
            .getProductionMaterialsUsage();
    if (createdProductionMaterialsUsage.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Production Materials Usage',
          quantity:
              createdProductionMaterialsUsage.length
                  .toDouble(),
        ),
      );
    }

    final updatedProductionMaterialsUsage =
        UpdatedProductionMaterialsUsageFunc()
            .getProductionMaterialsUsageIds();
    if (updatedProductionMaterialsUsage.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Production Materials Usage',
          quantity:
              updatedProductionMaterialsUsage.length
                  .toDouble(),
        ),
      );
    }

    final deletedProductionMaterialsUsage =
        DeletedProductionMaterialsUsageFunc()
            .getDeletedProductionMaterialsUsageIds();
    if (deletedProductionMaterialsUsage.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Production Materials Usage',
          quantity:
              deletedProductionMaterialsUsage.length
                  .toDouble(),
        ),
      );
    }

    // Orders
    final createdOrders = CreatedOrdersFunc().getOrders();
    if (createdOrders.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Orders',
          quantity: createdOrders.length.toDouble(),
        ),
      );
    }

    final updatedOrders = UpdatedOrdersFunc().getOrderIds();
    if (updatedOrders.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Orders',
          quantity: updatedOrders.length.toDouble(),
        ),
      );
    }

    final deletedOrders = DeletedOrdersFunc().getOrderIds();
    if (deletedOrders.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Orders',
          quantity: deletedOrders.length.toDouble(),
        ),
      );
    }

    // Drafts
    final createdDrafts = CreatedDraftsFunc().getDrafts();
    if (createdDrafts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Created Drafts',
          quantity: createdDrafts.length.toDouble(),
        ),
      );
    }

    final updatedDrafts = UpdatedDraftsFunc().getDraftIds();
    if (updatedDrafts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Updated Drafts',
          quantity: updatedDrafts.length.toDouble(),
        ),
      );
    }

    final deletedDrafts = DeletedDraftsFunc().getDraftIds();
    if (deletedDrafts.isNotEmpty) {
      tempItems.add(
        UnsyncedItems(
          name: 'Deleted Drafts',
          quantity: deletedDrafts.length.toDouble(),
        ),
      );
    }

    // Hotel
    final hotelQueues = <String, int>{
      'Created Room Categories':
          CreatedRoomCategoriesFunc().getAll().length,
      'Updated Room Categories':
          UpdatedRoomCategoriesFunc().getAll().length,
      'Deleted Room Categories':
          DeletedRoomCategoriesFunc().getAll().length,
      'Created Room Attendants':
          CreatedRoomAttendantsFunc().getAll().length,
      'Updated Room Attendants':
          UpdatedRoomAttendantsFunc().getAll().length,
      'Deleted Room Attendants':
          DeletedRoomAttendantsFunc().getAll().length,
      'Created Rooms': CreatedRoomsFunc().getAll().length,
      'Updated Rooms': UpdatedRoomsFunc().getAll().length,
      'Deleted Rooms': DeletedRoomsFunc().getAll().length,
      'Created Bookings': CreatedBookingRecordsFunc().getAll().length,
      'Updated Bookings': UpdatedBookingRecordsFunc().getAll().length,
      'Deleted Bookings': DeletedBookingRecordsFunc().getAll().length,
      'Created Room Services':
          CreatedRoomServiceRecordsFunc().getAll().length,
      'Updated Room Services':
          UpdatedRoomServiceRecordsFunc().getAll().length,
      'Deleted Room Services':
          DeletedRoomServiceRecordsFunc().getAll().length,
      'Created Room Reports': CreatedRoomReportsFunc().getAll().length,
      'Updated Room Reports': UpdatedRoomReportsFunc().getAll().length,
      'Deleted Room Reports': DeletedRoomReportsFunc().getAll().length,
    };
    hotelQueues.forEach((name, count) {
      if (count > 0) {
        tempItems.add(
          UnsyncedItems(name: name, quantity: count.toDouble()),
        );
      }
    });

    // Services (catalogue, service records, and service categories)
    final pendingServices = ServicesFunc().pendingCount();
    if (pendingServices > 0) {
      tempItems.add(
        UnsyncedItems(
          name: 'Services',
          quantity: pendingServices.toDouble(),
        ),
      );
    }
    final serviceQueues = <String, int>{
      'Created Service Records':
          CreatedServiceRecordsFunc().getAll().length,
      'Updated Service Records':
          UpdatedServiceRecordsFunc().getAll().length,
      'Deleted Service Records':
          DeletedServiceRecordsFunc().getAll().length,
      'Created Service Categories':
          CreatedServiceCategoriesFunc().getAll().length,
      'Updated Service Categories':
          UpdatedServiceCategoriesFunc().getAll().length,
      'Deleted Service Categories':
          DeletedServiceCategoriesFunc().getAll().length,
      'Created Service Attendants':
          CreatedServiceAttendantsFunc().getAll().length,
      'Updated Service Attendants':
          UpdatedServiceAttendantsFunc().getAll().length,
      'Deleted Service Attendants':
          DeletedServiceAttendantsFunc().getAll().length,
    };
    serviceQueues.forEach((name, count) {
      if (count > 0) {
        tempItems.add(
          UnsyncedItems(name: name, quantity: count.toDouble()),
        );
      }
    });

    return tempItems;
  }

  String? departmentUuid;
  void setDepartment(String? uuid) {
    departmentUuid = uuid;

    notifyListeners();
  }

  void clearDepartment() {
    departmentUuid = null;
    notifyListeners();
  }

  DateTime? expiryDate;
  void setExpDate(DateTime date) {
    expiryDate = date;
    notifyListeners();
  }

  void clearExpDate() {
    expiryDate = null;
    notifyListeners();
  }

  List<TempProductClass> productListMain = [];

  List<ProductUnitsClass> unitsList() {
    List<ProductUnitsClass> tempUnits = [];
    for (var item in productListMain) {
      for (var unitItem in item.getUnitsList()) {
        tempUnits.add(unitItem);
      }
    }
    return tempUnits;
  }

  List<TempProductClass> productList() {
    return productListMain.where((cat) {
      return returnDepartmentProvider()
          .matchesCurrentDepartment(
            departmentUuid: cat.departmentUuid,
            departmentUuids: cat.departmentUuids,
            includeUnassignedWhenDeptSelected: true,
          );
    }).toList();
  }

  void clearProducts() {
    stopPeriodicIncrementalSync();
    productListMain.clear();
    mainLocalLog('Products Cleared');
    notifyListeners();
  }

  int? allowedRangeItems;

  void setAllowedRange({int? plan}) {
    allowedRangeItems =
        subPlans
            .where((sub) => sub.plan == plan)
            .firstOrNull
            ?.itemsAuth
            .numberOfItems;
    notifyListeners();
  }

  Future<List<TempProductClass>> _fetchPaginatedProductsForShop(
    int shopId,
  ) async {
    final fetchedList = <TempProductClass>[];
    const pageSize = 1000;
    var from = 0;
    while (true) {
      if (allowedRangeItems != null && from >= allowedRangeItems!) {
        break;
      }
      final to =
          allowedRangeItems != null
              ? (from + pageSize - 1).clamp(from, allowedRangeItems! - 1)
              : from + pageSize - 1;
      final data = await supabase
          .from('products')
          .select()
          .eq('shop_id', shopId)
          .order('name', ascending: true)
          .range(from, to);

      final pageItems =
          (data as List)
              .map((json) => TempProductClass.fromJson(json))
              .toList();
      fetchedList.addAll(pageItems);
      if (pageItems.length < pageSize) break;
      from += pageSize;
    }
    fetchedList.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return fetchedList;
  }

  Future<List<TempProductClass>> getProducts(
    int shopId, {
    bool fetchItemHistory = false,
  }) async {
    bool isOnline = await connectivity.isOnline();
    await getProductsOffline(shopId);
    if (isOnline && !isSyncing) {
      final fetchedList = await _fetchPaginatedProductsForShop(shopId);

      await mainLocalLog('Items gotten: ${fetchedList.length}');

      // If syncData() ran concurrently while we were fetching, do not
      // overwrite local Hive with a stale snapshot.
      if (isSyncing) {
        productListMain = ProductsFunc().getProducts();
        notifyListeners();
        return productListMain;
      }

      if (returnShopProvider()
              .userShop()
              ?.manageInventoryStorage ==
          true) {
        await returnStorageProductProvider()
            .getStorageProducts(shopId);
        await returnStorageRecordsProvider().getRecords();
      }
      if (fetchItemHistory &&
          ItemsAuthAction().trackItemHistoryAction(
            context: null,
          )) {
        returnItemHistoryProvider().getItemHistories();
      }

      if (isSyncing) {
        productListMain = ProductsFunc().getProducts();
        notifyListeners();
        return productListMain;
      }

      productListMain = fetchedList;

      final deletedUuids =
          DeletedProductsFunc()
              .getProductIds()
              .map((d) => d.productUuid)
              .toSet();
      productListMain.removeWhere(
        (p) => deletedUuids.contains(p.uuid),
      );

      for (final cp in CreatedProductFunc().getProducts()) {
        if (!productListMain.any(
          (p) => p.uuid == cp.product.uuid,
        )) {
          productListMain.add(cp.product);
        }
      }

      for (final up
          in UpdatedProductsFunc().getProducts()) {
        final idx = productListMain.indexWhere(
          (p) => p.uuid == up.product.uuid,
        );
        if (idx != -1) {
          productListMain[idx] = up.product;
        }
      }

      for (final qu
          in QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .where((q) => !q.isStorage)) {
        final idx = productListMain.indexWhere(
          (p) => p.uuid == qu.productUuid,
        );
        if (idx != -1) {
          final currentQ = productListMain[idx].quantity ?? 0;
          productListMain[idx].quantity =
              qu.isIncrement
                  ? currentQ + qu.quantity
                  : currentQ - qu.quantity;
        }
      }

      await ProductsFunc().insertAllProducts(
        productListMain,
      );
      await ProductsFunc().setLastSyncTime(
        DateTime.now().toUtc(),
      );
      startPeriodicIncrementalSync();
    } else {
      await mainLocalLog(
        "Offline Data Gotten: ${ProductsFunc().getProducts().length}",
      );
      productListMain = ProductsFunc().getProducts();
      notifyListeners();
      if (returnShopProvider()
              .userShop()
              ?.manageInventoryStorage ==
          true) {
        await returnStorageProductProvider()
            .getStorageProducts(shopId);
        await returnStorageRecordsProvider().getRecords();
      }
      // productListMain.clear();
    }

    notifyListeners();
    return productListMain;
  }

  Future<List<TempProductClass>> getProductsOffline(
    int shopId,
  ) async {
    productListMain = ProductsFunc().getProducts();
    notifyListeners();
    if (returnShopProvider()
            .userShop()
            ?.manageInventoryStorage ==
        true) {
      await returnStorageProductProvider()
          .getStorageProductsOffline(shopId);
      await returnStorageRecordsProvider()
          .getRecordsOffline();

      notifyListeners();
    }
    return productListMain;
  }

  bool _isIncrementalSyncing = false;
  Timer? _autoSyncTimer;

  void startPeriodicIncrementalSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(
      const Duration(seconds: 90),
      (_) {
        syncProductsIncremental();
      },
    );
  }

  void stopPeriodicIncrementalSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
  }

  Future<void> syncProductsIncremental({
    int? shopId,
  }) async {
    if (_isIncrementalSyncing) return;
    try {
      final targetShopId =
          shopId ?? returnShopProvider().userShop()?.shopId;
      if (targetShopId == null) return;

      bool isOnline = await connectivity.isOnline();
      if (!isOnline) return;

      _isIncrementalSyncing = true;

      DateTime? lastSync = ProductsFunc().getLastSyncTime();
      lastSync ??=
          ProductsFunc().getLatestProductUpdatedAt();

      if (lastSync == null || productListMain.isEmpty) {
        await getProducts(targetShopId);
        await ProductsFunc().setLastSyncTime(
          DateTime.now().toUtc(),
        );
        return;
      }

      final safeSince =
          lastSync
              .subtract(const Duration(seconds: 5))
              .toUtc();

      final res = await supabase
          .from('products')
          .select()
          .eq('shop_id', targetShopId)
          .gt('updated_at', safeSince.toIso8601String())
          .order('updated_at', ascending: true);

      if (res.isNotEmpty) {
        final List<TempProductClass> allUpdatedItems =
            (res as List)
                .map(
                  (json) => TempProductClass.fromJson(json),
                )
                .toList();

        // Do not overwrite items that have pending local updates or deletes
        final pendingUuids = {
          ...UpdatedProductsFunc().getProducts().map(
            (u) => u.product.uuid,
          ),
          ...CreatedProductFunc().getProducts().map(
            (c) => c.product.uuid,
          ),
          ...QuantityUpdateFunc()
              .getQuantitiesUpdate()
              .where((q) => !q.isStorage)
              .map((q) => q.productUuid),
          ...DeletedProductsFunc().getProductIds().map(
            (d) => d.productUuid,
          ),
        };
        final updatedItems =
            allUpdatedItems
                .where(
                  (item) =>
                      !pendingUuids.contains(item.uuid),
                )
                .toList();

        if (updatedItems.isNotEmpty) {
          await ProductsFunc().patchProducts(updatedItems);

          for (final item in updatedItems) {
            final idx = productListMain.indexWhere(
              (p) => p.uuid == item.uuid,
            );
            if (idx != -1) {
              productListMain[idx] = item;
            } else {
              productListMain.add(item);
            }
          }
          productListMain.sort(
            (a, b) => a.name.toLowerCase().compareTo(
              b.name.toLowerCase(),
            ),
          );

          await mainLocalLog(
            'Incremental Products Sync: updated ${updatedItems.length} products',
          );
          notifyListeners();
        }
      }

      await ProductsFunc().setLastSyncTime(
        DateTime.now().toUtc(),
      );
    } catch (e) {
      await mainLocalLog(
        'Incremental Products Sync error: ${e.toString()}',
      );
    } finally {
      _isIncrementalSyncing = false;
    }
  }

  Future<List<TempProductClass>> getProductsForOtherShops(
    int shopId,
  ) async {
    final tempProducts = await _fetchPaginatedProductsForShop(shopId);
    await mainLocalLog('Items gotten: ${tempProducts.length}');
    return tempProducts;
  }

  Future<TempProductClass?> updateProduct({
    required TempProductClass product,
    required bool isQuantityUpdate,
    required bool includeQuantity,
    required double? quantityChange,
    required bool? isIncrement,
    required ItemHistory? itemHistory,
    TempProductClass? oldProduct,
    bool? isMultipleUpdate,
  }) async {
    try {
      if (!includeQuantity &&
          !isQuantityUpdate &&
          product.uuid != null) {
        final live = ProductsFunc().getSingleProduct(
          uuid: product.uuid!,
        );
        if (live != null) {
          product.quantity = live.quantity;
        }
      }
      product.updatedAt = DateTime.now();
      var res = await ProductsFunc().updateProduct(product);
      if (res == 1) {
        if (isQuantityUpdate == false) {
          var containsCreated =
              CreatedProductFunc()
                  .getProducts()
                  .where(
                    (createdProduct) =>
                        createdProduct.product.uuid ==
                        product.uuid,
                  )
                  .toList();
          if (containsCreated.isEmpty) {
            await UpdatedProductsFunc()
                .createUpdatedProduct(
                  UpdatedProducts(
                    product: product,
                    includeQuantity: includeQuantity,
                  ),
                );
          } else {
            final preserveIncludeQty =
                (containsCreated.first.includeQuantity ?? true) ||
                includeQuantity;
            await CreatedProductFunc().updateProduct(
              CreatedProducts(
                product: product,
                includeQuantity: preserveIncludeQty,
              ),
            );
          }
          await returnEventsLogProvider().createLog(
            returnEventsLogProvider().productAdapter(
              product,
              2,
            ),
          );
        } else {
          QuantityUpdate quantityUpdate = QuantityUpdate(
            isStorage: false,
            quantity: (quantityChange ?? 0).abs(),
            productUuid: product.uuid!,
            isIncrement: isIncrement ?? true,
          );
          await returnQuantityUpdateProvider()
              .createQuantityUpdate(
                quantityUpdate: quantityUpdate,
              );
        }
        if ((isQuantityUpdate || includeQuantity) &&
            itemHistory != null) {
          itemHistory.itemName = product.name;
          itemHistory.itemUuid = product.uuid;
          await returnItemHistoryProvider()
              .createItemHistory(itemHistory);
        }
        await getProductsOffline(
          returnShopProvider().userShop()!.shopId!,
        );
        notifyListeners();
        if (isMultipleUpdate != true) {
          syncData();
        }
        return ProductsFunc().getSingleProduct(
          uuid: product.uuid!,
        );
      } else {
        notifyListeners();
        return null;
      }
    } catch (e) {
      notifyListeners();
      await mainLocalLog(
        "Error Updating Product: ${e.toString()}",
      );
      return null;
    }
  }

  Future<TempProductClass?> updateProductForOtherShops({
    required TempProductClass product,
    required ItemHistory? itemHistory,
    TempProductClass? oldProduct,
  }) async {
    try {
      product.updatedAt = DateTime.now().toUtc();
      var res =
          await supabase
              .from('products')
              .update(
                product.toJson(isIncludeQuantity: true),
              )
              .eq('uuid', product.uuid!)
              .select()
              .maybeSingle();
      if (res != null) {
        TempProductClass? resProduct =
            TempProductClass.fromJson(res);
        if (itemHistory != null) {
          itemHistory.itemName = product.name;
          itemHistory.itemUuid = product.uuid;
          await returnItemHistoryProvider()
              .createItemHistory(itemHistory);
        }
        return resProduct;
      } else {
        return null;
      }
    } catch (e) {
      notifyListeners();
      await mainLocalLog(
        "Error Updating Product: ${e.toString()}",
      );
      return null;
    }
  }

  Future<void> deleteProductMain({
    required TempProductClass product,
    bool? isMultipleDelete,
    required ItemHistory? itemHistory,
  }) async {
    await ProductsFunc().deleteProduct(product.uuid!);
    await ItemImageService().removeAllItemImages(
      itemUuid: product.uuid!,
      shopId: product.shopId,
      isStorage: false,
      urls: product.effectiveImageUrls,
    );
    var containsCreated =
        CreatedProductFunc()
            .getProducts()
            .where((pr) => pr.product.uuid == product.uuid)
            .toList();

    var containsUpdated =
        UpdatedProductsFunc()
            .getProducts()
            .where((pr) => pr.product.uuid == product.uuid)
            .toList();
    if (containsCreated.isNotEmpty) {
      await CreatedProductFunc().createdProductsBox.delete(
        product.uuid,
      );
    } else {
      await DeletedProductsFunc().createDeletedProduct(
        DeletedProducts(
          productUuid: product.uuid!,
          date: DateTime.now(),
        ),
      );
    }
    if (containsUpdated.isNotEmpty) {
      await UpdatedProductsFunc().deleteUpdatedProduct(
        containsUpdated.first.product.uuid!,
      );
      await mainLocalLog('Deleted Update Log');
    }
    await QuantityUpdateFunc()
        .deleteQuantityUpdatesByProductUuid(
          productUuid: product.uuid!,
        );
    await returnEventsLogProvider().createLog(
      returnEventsLogProvider(
        // ignore: use_build_context_synchronously
      ).productAdapter(product, 3),
      // ignore: use_build_context_synchronously
    );
    // }
    await getProductsOffline(
      returnShopProvider().userShop()!.shopId!,
    );
    if (itemHistory != null) {
      itemHistory.itemName = product.name;
      itemHistory.itemUuid = product.uuid;
      await returnItemHistoryProvider().createItemHistory(
        itemHistory,
      );
    }
    notifyListeners();
    if (isMultipleDelete != true) {
      syncData();
    }
  }

  String name = '';
  String desc = '';
  String brand = '';
  String category = '';
  String unit = '';
  bool isRefundable = false;
  bool setCustomPrice = false;
  bool isManaged = true;
  bool manageWastage = false;
  bool deriveQuantityFromPrice = false;
  bool useGroupUnit = false;
  String sizeType = '';
  String size = '';
  double costPrice = 0;
  double quantity = 0;
  double sellingPrice = 0;
  double? discount;
  String color = '';
  String barcode = '';
  // double heightDimension = 0;
  // double widthDimension = 0;
  // int quantityType = 1;

  void clearFields({bool? setIsManaged}) {
    isProductRefundable = false;
    setCustomPrice = false;
    isRefundable = false;
    selectedCategories.clear();
    selectedDepartments.clear();
    // selectedCategory = null;
    selectedColor = null;
    selectedSize = null;
    inStock = false;
    catValueSet = false;
    if (setIsManaged == null) {
      isManaged = true;
    }
    manageWastage = false;
    deriveQuantityFromPrice = false;
    useGroupUnit = false;
    isOpen = false;
    unitValueSet = false;
    colorValueSet = false;
    sizeValueSet = false;
    groupUnitValueSet = false;
    // heightDimension = 0;
    // widthDimension = 0;
    // quantityType = 1;
    clearGroupUnit();
    clearExpDate();
    clearDepartment();
    clearUnit();
    clearDimensionUnit();
    clearTempUnitsList();
    clearTempPricesList();
    useMultiplePrices = false;
    useMultipleUnits = false;
    notifyListeners();
  }

  bool isProductRefundable = false;
  void toggleRefundable() {
    isProductRefundable = !isProductRefundable;
    notifyListeners();
  }

  void toggleSetCustomPrice() {
    setCustomPrice = !setCustomPrice;
    notifyListeners();
  }

  void toggleUseGroupUnit() {
    useGroupUnit = !useGroupUnit;
    notifyListeners();
  }

  void toggleIsManaged({
    required BuildContext context,
    // required bool value,
  }) {
    if (isManaged == false) {
      ItemsAuthAction().allowStockallToManageItemAction(
        context: context,
        action: () {
          isManaged = true;
          notifyListeners();
        },
        failAction: () {
          isManaged = false;
          notifyListeners();
        },
      );
    } else {
      isManaged = false;
      notifyListeners();
    }
  }

  void toggleManageWastage() {
    manageWastage = !manageWastage;
    notifyListeners();
  }

  void toggleDeriveQuantityFromPrice() {
    deriveQuantityFromPrice = !deriveQuantityFromPrice;
    notifyListeners();
  }

  void toggleIsManagedTemp(bool value) {
    isManaged = value;
    notifyListeners();
  }

  bool inStock = false;
  void toggleStock() {
    inStock = !inStock;
    notifyListeners();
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
  // C A T E G O R Y  D A T A
  bool catValueSet = false;
  List<String> categories = [
    'Appliances',
    'Automotive',
    'Baby Items',
    'Beverages',
    'Books',
    'Clothing',
    'Computers',
    'Cosmetics',
    'Dairy',
    'Electronics',
    'Footwear',
    'Furniture',
    'Groceries',
    'Hardware',
    'Health',
    'Home Essentials',
    'Household Supplies',
    'Jewelry',
    'Kitchenware',
    'Length',
    'Meat & Seafood',
    'Medicines',
    'Mobile Phones',
    'Office Supplies',
    'Personal Care',
    'Pet Supplies',
    'Snacks',
    'Sports Equipment',
    'Stationery',
    'Toys',
    'Vegetables',
    'Others',
  ];

  List<String> selectedCategories = [];

  bool isOpen = false;

  void selectCategories(CategoryClass category) {
    if (selectedCategories.contains(category.uuid)) {
      selectedCategories.remove(category.uuid);
    } else {
      selectedCategories.add(category.uuid);
    }
    notifyListeners();
  }

  void initCategories({required List<String> categories}) {
    // A copy: this can be the edited item's own list, which clearing
    // the form would empty.
    selectedCategories = List<String>.from(categories);
    notifyListeners();
  }

  List<String> selectedDepartments = [];

  void selectDepartments(DepartmentClass dept) {
    if (selectedDepartments.contains(dept.uuid)) {
      selectedDepartments.remove(dept.uuid);
    } else {
      selectedDepartments.add(dept.uuid);
    }
    notifyListeners();
  }

  void initDepartments({
    required List<String> departments,
  }) {
    selectedDepartments = List<String>.from(departments);
    notifyListeners();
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
  // U N I T   D A T A

  bool unitValueSet = false;

  bool groupUnitValueSet = false;

  List<String> units = [
    'Ag(s)',
    'Barrel(s)',
    'Bag(s)',
    'Block(s)',
    'Bottle(s)',
    'Boxe(s)',
    'Bundle(s)',
    'Can(s)',
    'Carton(s)',
    'Centimeter(s)',
    'Cm²(s)',
    'Crate(s)',
    'Cup(s)',
    'Dozen(s)',
    'Foot(s)',
    'Foot²(s)',
    'Gallon(s)',
    'Inch(es)',
    'Inch²(s)',
    'Item(s)',
    'Jar(s)',
    'Kg(s)',
    'Kilometer(s)',
    'Km²(s)',
    'Lb(s)',
    'Liter(s)',
    'Meter(s)',
    'M²(s)',
    'Mg(s)',
    'Millimeter(s)',
    'Mm²(s)',
    'Mile(s)',
    'Mile²(s)',
    'Ml(s)',
    'Pack(s)',
    'Pair(s)',
    'Piece(s)',
    'Ream(s)',
    'Roll(s)',
    'Sachet(s)',
    'Scoop(s)',
    'Sheet(s)',
    'Set(s)',
    'Slab(s)',
    'Slate(s)',
    'Stick(s)',
    'Tin(s)',
    'Tray(s)',
    'Tube(s)',
    'Truck(s)',
    'Unit(s)',
    'Panel(s)',
    'Board(s)',
    'Tile(s)',
    'Plate(s)',
    'Pane(s)',
    'Coil(s)',
    'Plank(s)',
    'Shutter(s)',
    'Yard(s)',
    'Yard²(s)',
    'Other(s)',
  ];

  String? selectedDimensionUnit;
  double? selectedDimensionConversion;

  void clearDimensionUnit() {
    selectedDimensionUnit = null;
    selectedDimensionConversion = null;
    notifyListeners();
  }

  void selectDimensionUnit(
    String? unit, {
    double? conversion,
  }) {
    if (selectedDimensionUnit == unit &&
        conversion == null) {
      selectedDimensionUnit = null;
      selectedDimensionConversion = null;
    } else {
      selectedDimensionUnit = unit;
      if (conversion != null) {
        selectedDimensionConversion = conversion;
      }
    }
    notifyListeners();
  }

  String? selectedUnit;

  void addUnit(String unit) {
    final trimmed = unit.trim();
    if (trimmed.isEmpty) return;
    final exists = units.any(
      (u) => u.toLowerCase() == trimmed.toLowerCase(),
    );
    if (!exists) {
      units.add(trimmed);
      notifyListeners();
    }
  }

  void clearUnit() {
    selectedUnit = null;
    notifyListeners();
  }

  void selectUnit(String unit) {
    if (selectedUnit == null) {
      selectedUnit = unit;
      unitValueSet = true;
    } else if (selectedUnit != unit) {
      selectedUnit = unit;
      unitValueSet = true;
    } else {
      selectedUnit = null;
      unitValueSet = false;
    }
    notifyListeners();
  }

  String? selectedGroupUnit;

  void clearGroupUnit() {
    selectedGroupUnit = null;
    notifyListeners();
  }

  void selectGroupUnit({String? unit}) {
    if (selectedGroupUnit == null) {
      selectedGroupUnit = unit;
      groupUnitValueSet = true;
    } else if (selectedGroupUnit != unit) {
      selectedGroupUnit = unit;
      groupUnitValueSet = true;
    } else {
      selectedGroupUnit = null;
      groupUnitValueSet = false;
    }
    notifyListeners();
  }

  double returnGroupQuantityValue(
    TempProductClass product,
  ) {
    return product.quantity != null &&
            product.qttyPerGroup != null
        ? (product.getActualQuantity() ?? 0) /
            (product.qttyPerGroup ?? 0)
        : 0;
  }

  double returnTotalGroupQuantityValue(
    TempProductClass product,
    double totalValue,
  ) {
    return product.qttyPerGroup != null
        ? totalValue / (product.qttyPerGroup ?? 0)
        : 0;
  }
  //
  //
  //

  //
  //
  //
  //

  List<ProductUnitsClass> tempUnitsList = [];

  List<ProductUnitsClass> getTempUnitList() {
    return tempUnitsList
        .map((item) => item.copyWith())
        .toList();
  }

  List<ProductUnitsClass> tempUnitsListSorted() {
    tempUnitsList.sort(
      (a, b) => a.conversion.compareTo(b.conversion),
    );
    // if (tempUnitsList.length < 2) {
    return tempUnitsList;
    // } else {
    //   return [
    //     tempUnitsList.firstWhere((item) => item.isPrimary),
    //     ...tempUnitsList.where((item) => !item.isPrimary),
    //   ];
    // }
  }

  void clearTempUnitsList() {
    tempUnitsList.clear();
    notifyListeners();
  }

  bool isUnitListOpen = false;

  void createOrUpdateUnitList({
    required ProductUnitsClass unitListSingle,
  }) {
    if (tempUnitsList
        .where((item) => item.uuid == unitListSingle.uuid)
        .isNotEmpty) {
      tempUnitsList.removeWhere(
        (item) => item.uuid == unitListSingle.uuid,
      );
    }
    tempUnitsList.add(unitListSingle);
    notifyListeners();
  }

  void deleteProductUnit({
    required ProductUnitsClass unitListSingle,
  }) {
    if (tempUnitsList.length > 1) {
      tempUnitsList.removeWhere(
        (item) => item.uuid == unitListSingle.uuid,
      );
      if (unitListSingle.isPrimary) {
        selectPrimaryUnit(
          unitListSingle: tempUnitsList.first,
        );
      }
    }
    notifyListeners();
  }

  void initUnitsList({
    required List<ProductUnitsClass> unitsListNew,
    required String? productUuid,
  }) {
    tempUnitsList.clear();
    tempUnitsList.addAll(
      unitsListNew.map((item) {
        if (productUuid == null) {
          return item.copyWith();
        } else {
          return item.copyWith(productUuid: productUuid);
        }
      }),
    );
    print(
      'Temp Units: ${tempUnitsList.length} | New Units: ${unitsListNew.length}',
    );
    notifyListeners();
  }

  void selectPrimaryUnit({
    required ProductUnitsClass unitListSingle,
  }) {
    for (var item in tempUnitsList) {
      if (item.uuid == unitListSingle.uuid) {
        item.isPrimary = true;
      } else {
        item.isPrimary = false;
      }
    }
    notifyListeners();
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

  List<ProductPricesClass> tempPricesList = [];

  List<ProductPricesClass> getTempPriceList() {
    return tempPricesList
        .map((item) => item.copyWith())
        .toList();
  }

  List<ProductPricesClass> tempPricesListSorted() {
    tempPricesList.sort(
      (a, b) => a.priceValue.compareTo(b.priceValue),
    );
    // if (tempPricesList.length < 2) {
    return tempPricesList;
    // } else {
    //   return [
    //     tempPricesList.firstWhere((item) => item.isPrimary),
    //     ...tempPricesList.where((item) => !item.isPrimary),
    //   ];
    // }
  }

  void clearTempPricesList() {
    tempPricesList.clear();
    notifyListeners();
  }

  bool isPriceListOpen = false;

  void createOrUpdatePriceList({
    required ProductPricesClass priceListSingle,
  }) {
    if (tempPricesList
        .where((item) => item.uuid == priceListSingle.uuid)
        .isNotEmpty) {
      tempPricesList.removeWhere(
        (item) => item.uuid == priceListSingle.uuid,
      );
    }
    tempPricesList.add(priceListSingle);
    notifyListeners();
  }

  void deleteProductPrice({
    required ProductPricesClass priceListSingle,
  }) {
    var items = tempPricesList.where(
      (item) => item.uuid == priceListSingle.uuid,
    );
    if (items.isNotEmpty) {
      tempPricesList.removeWhere(
        (item) => item.uuid == priceListSingle.uuid,
      );

      if (priceListSingle.isPrimary &&
          tempPricesList.isNotEmpty) {
        selectPrimaryPrice(
          priceListSingle: tempPricesList.first,
        );
      }
    }
    // else {
    //   var products = productListMain.where(
    //     (item) => item.uuid == priceListSingle.itemUuid,
    //   );
    //   if (products.isNotEmpty) {

    //   }
    // }
    notifyListeners();
  }

  void initPricesList({
    required List<ProductPricesClass> pricesListNew,
    required String? productUuid,
  }) {
    tempPricesList.clear();
    tempPricesList.addAll(
      pricesListNew.map((item) {
        if (productUuid == null) {
          return item.copyWith();
        } else {
          return item.copyWith(itemUuid: productUuid);
        }
      }),
    );
    print(
      'Temp Prices: ${tempPricesList.length} | New Prices: ${pricesListNew.length}',
    );
    notifyListeners();
  }

  void selectPrimaryPrice({
    required ProductPricesClass priceListSingle,
  }) {
    for (var item in tempPricesList) {
      if (item.uuid == priceListSingle.uuid) {
        item.isPrimary = true;
      } else {
        item.isPrimary = false;
      }
    }
    notifyListeners();
  }

  //
  //
  //
  // S I N G L E  /  M U L T I P L E  P R I C E S  &  U N I T S

  // Not stored on the product: derived from the temp lists
  // when an item is opened (more than one entry = multiple).
  bool useMultiplePrices = false;
  bool useMultipleUnits = false;

  void initPriceUnitModes() {
    useMultiplePrices = ProductPricesClass.hasMultiple(
      tempPricesList,
    );
    useMultipleUnits = ProductUnitsClass.hasMultiple(
      tempUnitsList,
    );
    notifyListeners();
  }

  void setUseMultiplePrices(bool value) {
    useMultiplePrices = value;
    notifyListeners();
  }

  void setUseMultipleUnits(bool value) {
    useMultipleUnits = value;
    notifyListeners();
  }

  ProductPricesClass newPrimaryPrice(String productUuid) {
    return ProductPricesClass(
      uuid: uuidGen(),
      staffUuid: currentUser().userId,
      createdAt: DateTime.now(),
      staffName: currentUser().name,
      priceValue: 0,
      name: 'Price',
      isPrimary: true,
      itemUuid: productUuid,
      priceType: 1,
    );
  }

  ProductUnitsClass newPrimaryUnit({
    required String productUuid,
    required bool isDimensional,
    String? name,
  }) {
    final bool isArea =
        isDimensional &&
        (name != null
            ? ProductUnitsClass.isAreaUnitName(name)
            : false);
    return ProductUnitsClass(
      uuid: uuidGen(),
      staffUuid: currentUser().userId,
      createdAt: DateTime.now(),
      staffName: currentUser().name,
      conversion: 1,
      name:
          name ??
          (isDimensional ? 'Square Meter' : 'Unit(s)'),
      isPrimary: true,
      productUuid: productUuid,
      dimensionType:
          isDimensional
              ? (isArea
                  ? ProductUnitsClass.areaUnit
                  : ProductUnitsClass.sheetUnit)
              : null,
    );
  }

  // Writes the single price field into the primary price
  // and keeps the other prices (used when switching to
  // multiple prices).
  void setPrimaryPriceValue({
    required String productUuid,
    required double priceValue,
  }) {
    var newList = ProductPricesClass.withPrimaryValue(
      prices: tempPricesList,
      priceValue: priceValue,
      newPrice: () => newPrimaryPrice(productUuid),
    );
    tempPricesList
      ..clear()
      ..addAll(newList);
    notifyListeners();
  }

  // Single unit mode: renames the one unit (same uuid).
  void setSinglePrimaryUnit({
    required String name,
    required String productUuid,
    required bool isDimensional,
  }) {
    final int? dimType =
        isDimensional
            ? (ProductUnitsClass.isAreaUnitName(name)
                ? ProductUnitsClass.areaUnit
                : ProductUnitsClass.sheetUnit)
            : null;
    var newList = ProductUnitsClass.withPrimaryName(
      units: tempUnitsList,
      name: name,
      dimensionType: dimType,
      newUnit:
          () => newPrimaryUnit(
            productUuid: productUuid,
            isDimensional: isDimensional,
            name: name,
          ),
    );
    tempUnitsList
      ..clear()
      ..addAll(newList);
    notifyListeners();
  }

  String? singleUnitName() {
    return ProductUnitsClass.primaryOf(tempUnitsList)?.name;
  }

  List<ProductPricesClass> getFinalPriceList({
    required String productUuid,
    required String sellingText,
  }) {
    if (useMultiplePrices) {
      return getTempPriceList();
    }
    return ProductPricesClass.singlePriceList(
      prices: tempPricesList,
      priceValue: double.tryParse(
        sellingText.replaceAll(',', '').trim(),
      ),
      newPrice: () => newPrimaryPrice(productUuid),
    );
  }

  List<ProductUnitsClass> getFinalUnitList() {
    if (useMultipleUnits) {
      return getTempUnitList();
    }
    return ProductUnitsClass.singleUnitList(tempUnitsList);
  }

  //
  //
  //
  //
  //
  //
  // C O L O R S  D A T A

  bool colorValueSet = false;

  List<String> colors = [
    'Red',
    'Yellow',
    'Blue',
    'Green',
    'Purple',
    'Pink',
    'Brown',
    'Indigo',
    'Violet',
    'Orange',
    'Others',
  ];

  String? selectedColor;

  void selectColor(String color) {
    if (selectedColor == null) {
      selectedColor = color;
      colorValueSet = true;
    } else if (selectedColor != color) {
      selectedColor = color;
      colorValueSet = true;
    } else {
      selectedColor = null;
      colorValueSet = false;
    }
    notifyListeners();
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
  // C O L O R S  D A T A

  bool sizeValueSet = false;

  List<String> sizes = [
    'XX Small',
    'X Small',
    'Small',
    'Medium Small',
    'Medium',
    'Medium Large',
    'Large',
    'X Large',
    'XX Large',
    'XXX Large',
    'Others',
  ];

  String? selectedSize;

  void selectSize(String size) {
    if (selectedSize == null) {
      selectedSize = size;
      sizeValueSet = true;
    } else if (selectedSize != size) {
      selectedSize = size;
      sizeValueSet = true;
    } else {
      selectedSize = null;
      sizeValueSet = false;
    }
    notifyListeners();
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
  // F L O A T I N G   A C T I O N   B U T T O N

  bool isFloatingButtonVisible = true;

  void hideFloatingActionButtonWithDelay() {
    Future.delayed(Duration(seconds: 5), () {
      isFloatingButtonVisible = false;
      notifyListeners();
    });
  }

  void showFloatingActionButton() {
    isFloatingButtonVisible = true;
    notifyListeners();
  }

  void toggleFloatingAction(BuildContext context) {
    Future.microtask(() {
      if (!context.mounted) return;

      if (!isFloatingButtonVisible) {
        showFloatingActionButton();
        hideFloatingActionButtonWithDelay();
      } else {
        hideFloatingActionButtonWithDelay();
      }
    });
  }

  // List<ProductBarcode> productBarcode = [];
  int barcodeGeneratingIndex = 0;

  void selectBarcodeGeneratingINdex(int value) {
    barcodeGeneratingIndex = value;
    notifyListeners();
  }

  List<ProductBarcode> barcodeGenerationList = [];

  void addToBarcodeGenerationList(
    ProductBarcode productBarcode,
  ) {
    barcodeGenerationList.add(productBarcode);
    notifyListeners();
  }

  void removeFromBarcodeGenerationList(
    ProductBarcode productBarcode,
  ) {
    barcodeGenerationList.removeWhere(
      (pr) =>
          pr.product.uuid == productBarcode.product.uuid,
    );
    notifyListeners();
  }

  void clearBarcodeGenerationList() {
    barcodeGenerationList.clear();
    notifyListeners();
  }

  void initProductBarcode(List<ProductBarcode> data) {
    barcodeGenerationList.addAll(data);
    notifyListeners();
  }

  // void clearProductBarcode() {
  //   productBarcode.clear();
  //   notifyListeners();
  // }

  void setBarcodeNumber(
    int number,
    ProductBarcode pBarcode,
  ) {
    barcodeGenerationList
        .firstWhere(
          (br) => br.product.uuid == pBarcode.product.uuid,
        )
        .number = number;
    notifyListeners();
  }

  void editNumber(bool isAdd, ProductBarcode pBarcode) {
    if (isAdd) {
      barcodeGenerationList
          .firstWhere(
            (br) =>
                br.product.uuid == pBarcode.product.uuid,
          )
          .number += 1;
      // numberC.text = '$barcodeNumber';
    } else {
      if (barcodeGenerationList
              .firstWhere(
                (br) =>
                    br.product.uuid ==
                    pBarcode.product.uuid,
              )
              .number >
          1) {
        barcodeGenerationList
            .firstWhere(
              (br) =>
                  br.product.uuid == pBarcode.product.uuid,
            )
            .number -= 1;
        // numberC.text = '$pBarcode.number';
      } else {
        barcodeGenerationList
            .firstWhere(
              (br) =>
                  br.product.uuid == pBarcode.product.uuid,
            )
            .number = 1;
        // numberC.text = '$barcodeNumber';
      }
    }
    notifyListeners();
  }

  // double getTotalWholeSalePrice({
  //   List<TempProductClass>? products,
  // }) {
  //   double tempTotal = 0;

  //   // if (returnShopProvider()
  //   //         .userShop()
  //   //         ?.manageInventoryStorage ==
  //   //     true) {
  //   //   for (var item in (products ?? productListMain)) {
  //   //     tempTotal +=
  //   //         ((item.wholeSalePrice ?? 0) *
  //   //             ((item.quantity ?? 0) +
  //   //                 (item.totalQttyInStorageDouble ?? 0)));
  //   //   }
  //   // } else {
  //   for (var item in (products ?? productListMain)) {
  //     tempTotal +=
  //         ((item.wholeSalePrice ?? 0) *
  //             (item.quantity ?? 0));
  //     // }
  //   }
  //   return tempTotal;
  // }

  double getTotalSellingPrice({
    List<TempProductClass>? products,
  }) {
    double tempTotal = 0;

    // if (returnShopProvider()
    //         .userShop()
    //         ?.manageInventoryStorage ==
    //     true) {
    //   var storageProducts =
    //       returnStorageProductProvider()
    //           .storageProductListMain;
    //   for (var item in (products ?? productListMain)) {
    //     tempTotal +=
    //         (item.sellingPrice ?? 0) * (item.quantity ?? 0);
    //   }
    //   for (var item in storageProducts) {
    //     tempTotal +=
    //         (item.sellingPrice ?? 0) * (item.quantity ?? 0);
    //   }
    // } else {
    for (var item in (products ?? productListMain)) {
      tempTotal +=
          ((item.getPrimaryPrice().priceValue) *
              (item.getActualQuantity() ?? 0));
      // }
    }
    return tempTotal;
  }

  double getTotalCostPrice({
    List<TempProductClass>? products,
  }) {
    double tempTotal = 0;
    // if (returnShopProvider()
    //         .userShop()
    //         ?.manageInventoryStorage ==
    //     true) {
    //   var storageProducts =
    //       returnStorageProductProvider()
    //           .storageProductListMain;
    //   for (var item in (products ?? productListMain)) {
    //     tempTotal += item.costPrice * (item.quantity ?? 0);
    //   }
    //   for (var item in storageProducts) {
    //     tempTotal +=
    //         (item.costPrice ?? 0) * (item.quantity ?? 0);
    //   }
    // } else {
    for (var item in (products ?? productListMain)) {
      tempTotal +=
          item.costPrice * (item.getActualQuantity() ?? 0);
      // }
    }
    return tempTotal;
  }

  double getTotalQuantity({
    List<TempProductClass>? products,
  }) {
    double tempTotal = 0;
    for (var item in (products ?? productListMain)) {
      tempTotal += item.getActualQuantity() ?? 0;
    }
    return tempTotal;
  }

  double getTotalQuantityInStorage({
    List<TempProductClass>? products,
  }) {
    double tempTotal = 0;
    for (var item in (products ?? productListMain)) {
      tempTotal += item.totalQttyInStorageDouble ?? 0;
    }
    return tempTotal;
  }

  double getTotalOverallQuantity({
    List<TempProductClass>? products,
  }) {
    return getTotalQuantity(products: products) +
        getTotalQuantityInStorage(products: products);
  }

  bool isSelectProducts = false;
  List<TempProductClass> selectedProducts = [];

  void toggleIsSelectProduct(bool value) {
    isSelectProducts = value;
    if (!value) {
      selectedProducts.clear();
    }
    notifyListeners();
  }

  void selectProduct(TempProductClass newProduct) {
    if (selectedProducts.contains(newProduct)) {
      selectedProducts.remove(newProduct);
    } else {
      selectedProducts.add(newProduct);
    }
    notifyListeners();
  }

  void selectProductsBulk(Iterable<TempProductClass> products) {
    final existingUuids =
        selectedProducts.map((p) => p.uuid).whereType<String>().toSet();
    for (final p in products) {
      if (p.uuid != null && !existingUuids.contains(p.uuid)) {
        selectedProducts.add(p);
        existingUuids.add(p.uuid!);
      }
    }
    notifyListeners();
  }

  void deselectProductsBulk(Iterable<TempProductClass> products) {
    final toRemove = products.map((p) => p.uuid).whereType<String>().toSet();
    selectedProducts.removeWhere((p) => toRemove.contains(p.uuid));
    notifyListeners();
  }

  Future<int> deleteSelectedProducts() async {
    try {
      final selectedUuids =
          selectedProducts.map((s) => s.uuid).whereType<String>().toSet();
      for (var pr in ProductsFunc().getProducts().where(
        (prr) => selectedUuids.contains(prr.uuid),
      )) {
        ItemHistory itemHistory = ItemHistory(
          event: ItemHistoryEventClass.itemDeleted,
          isManaged: pr.isManaged,
          source: ItemHistoryEventClass.productSource,
          destination:
              ItemHistoryEventClass.deletedDestination,
          shopId: shopId(),
          title: 'Item Deleted',
          quantityChange: 0,
          desc: 'Item Deleted Now',
          isIncreased: false,
          unit: pr.getPrimaryUnit().name,
          primaryUnit: pr.getPrimaryUnit().name,
          oldValue: formatLargeNumberDouble(
            pr.getProductUnit().getQuantityEquivDivided(
              index: 1,
            ),
          ),
          newValue: formatLargeNumberDouble(
            pr.getProductUnit().getQuantityEquivDivided(
              index: 1,
            ),
          ),
        );
        await deleteProductMain(
          itemHistory: itemHistory,
          product: pr,
          isMultipleDelete: true,
        );
      }
      toggleIsSelectProduct(false);
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        "Error Deleting Multiple Products: ${e.toString()}",
      );
      return 0;
    }
  }

  Future<int> duplicateSelectedProducts({
    DuplicationQuantityMode quantityMode =
        DuplicationQuantityMode.existingQuantity,
    Map<String, double>? customQuantities,
  }) async {
    try {
      for (var pr in selectedProducts) {
        String newUuid = uuidGen();
        double? newQty;
        if (quantityMode ==
            DuplicationQuantityMode.existingQuantity) {
          newQty = pr.quantity;
        } else if (quantityMode ==
            DuplicationQuantityMode.zeroQuantity) {
          newQty = 0;
        } else if (quantityMode ==
            DuplicationQuantityMode.customQuantity) {
          newQty = customQuantities?[pr.uuid] ?? 0;
        }

        final newProduct = pr.copyWith(
          uuid: newUuid,
          name: '${pr.name} Copy ${randomCode()}',
          createdAt: DateTime.now(),
          quantity: newQty,
          globalProductId: uuidGen(),
        )
          ..imageUrl = null
          ..imageUrls = const [];

        List<ProductUnitsClass> tempItems =
            (newProduct.unitsList ?? [])
                .map((item) => item.copyWith())
                .toList();

        for (ProductUnitsClass item in tempItems) {
          item.uuid = uuidGen();
          item.productUuid = newUuid;
          item.createdAt = DateTime.now();
        }

        newProduct.unitsList = tempItems;

        final tempPrices =
            (newProduct.pricesList ?? [])
                .map((p) => p.copyWith())
                .toList();
        for (final price in tempPrices) {
          price.uuid = uuidGen();
          price.itemUuid = newUuid;
          price.createdAt = DateTime.now();
        }
        newProduct.pricesList = tempPrices;

        ItemHistory itemHistory = ItemHistory(
          event: ItemHistoryEventClass.itemDuplicated,
          isManaged: pr.isManaged,
          source: ItemHistoryEventClass.productSource,
          destination:
              ItemHistoryEventClass.productDestination,
          shopId: shopId(),
          title: 'Item Created',
          quantityChange: 0,
          desc: 'Item Created From Duplicate (${pr.name})',
          isIncreased: false,
          unit: pr.getPrimaryUnit().name,
          primaryUnit: pr.getPrimaryUnit().name,
          oldValue: formatLargeNumberDouble(
            pr.getProductUnit().getQuantityEquivDivided(
              index: 1,
            ),
          ),
          newValue: formatLargeNumberDouble(
            pr.getProductUnit().getQuantityEquivDivided(
              index: 1,
            ),
          ),
        );
        await createProduct(
          isMultiple: true,
          product: newProduct,
          itemHistory: itemHistory,
        );
      }
      await getProductsOffline(shopId());
      toggleIsSelectProduct(false);
      syncData();
      return 1;
      // }
    } catch (e) {
      await mainLocalLog(
        "Error Duplicating Multiple Products: ${e.toString()}",
      );
      return 0;
    }
  }

  Future<int> duplicateSelectedProductsForShops({
    DuplicationQuantityMode quantityMode =
        DuplicationQuantityMode.existingQuantity,
    Map<String, double>? customQuantities,
  }) async {
    try {
      for (var pr in selectedProducts) {
        for (var shop
            in returnShopProvider().multipleSelectedShops) {
          String newUuid = uuidGen();
          double? newQty;
          if (quantityMode ==
              DuplicationQuantityMode.existingQuantity) {
            newQty = pr.quantity;
          } else if (quantityMode ==
              DuplicationQuantityMode.zeroQuantity) {
            newQty = 0;
          } else if (quantityMode ==
              DuplicationQuantityMode.customQuantity) {
            newQty = customQuantities?[pr.uuid] ?? 0;
          }

          final clusterId =
              pr.globalProductId ?? pr.uuid ?? uuidGen();
          if (pr.globalProductId != clusterId) {
            pr.globalProductId = clusterId;
            await updateProduct(
              product: pr,
              isQuantityUpdate: false,
              includeQuantity: false,
              quantityChange: null,
              isIncrement: null,
              itemHistory: null,
            );
          }

          final newProduct = pr.copyWith(
            uuid: newUuid,
            shopId: shop.shopId,
            name: pr.name,
            createdAt: DateTime.now(),
            quantity: newQty,
            globalProductId: clusterId,
            globalDepartmentProductId: uuidGen(),
          )
            ..imageUrl = null
            ..imageUrls = const [];
          List<ProductUnitsClass> tempItems =
              (newProduct.unitsList ?? [])
                  .map((item) => item.copyWith())
                  .toList();

          for (ProductUnitsClass item in tempItems) {
            item.uuid = uuidGen();
            item.productUuid = newUuid;
            item.createdAt = DateTime.now();
          }

          final tempPrices =
              (newProduct.pricesList ?? [])
                  .map((p) => p.copyWith())
                  .toList();
          for (final price in tempPrices) {
            price.uuid = uuidGen();
            price.itemUuid = newUuid;
            price.createdAt = DateTime.now();
          }

          newProduct.unitsList = tempItems;
          newProduct.pricesList = tempPrices;
          newProduct.departmentName = null;
          newProduct.departmentUuid = null;
          newProduct.departmentUuids = [];
          newProduct.updatedAt = DateTime.now();
          newProduct.category = null;
          newProduct.categoryUuid = null;
          newProduct.categories = [];
          newProduct.storageUuid = null;
          newProduct.totalQttyInStorage = 0;
          newProduct.totalQttyInStorageDouble = 0.0;

          if (await connectivity.isOnline()) {
            await supabase
                .from('products')
                .upsert(
                  newProduct.toJson(isIncludeQuantity: true),
                  onConflict: 'uuid',
                );
          } else {
            await CreatedProductFunc().createProduct(
              CreatedProducts(
                product: newProduct,
                includeQuantity: true,
              ),
            );
          }
        }
      }
      await getProductsOffline(shopId());
      toggleIsSelectProduct(false);
      returnShopProvider().clearMulitpleSelectedShops();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        "Error Duplicating Multiple Products To Selected Shops: ${e.toString()}",
      );
      return 0;
    }
  }

  Future<int> duplicateSelectedProductsForDepartments({
    DuplicationQuantityMode quantityMode =
        DuplicationQuantityMode.existingQuantity,
    Map<String, double>? customQuantities,
  }) async {
    try {
      for (var pr in selectedProducts) {
        for (var depart
            in returnDepartmentProvider()
                .multipleSelectedDepartments) {
          String newUuid = uuidGen();
          double? newQty;
          if (quantityMode ==
              DuplicationQuantityMode.existingQuantity) {
            newQty = pr.quantity;
          } else if (quantityMode ==
              DuplicationQuantityMode.zeroQuantity) {
            newQty = 0;
          } else if (quantityMode ==
              DuplicationQuantityMode.customQuantity) {
            newQty = customQuantities?[pr.uuid] ?? 0;
          }

          final deptClusterId =
              pr.globalDepartmentProductId ??
              pr.uuid ??
              uuidGen();
          if (pr.globalDepartmentProductId !=
              deptClusterId) {
            pr.globalDepartmentProductId = deptClusterId;
            await updateProduct(
              product: pr,
              isQuantityUpdate: false,
              includeQuantity: false,
              quantityChange: null,
              isIncrement: null,
              itemHistory: null,
            );
          }

          final newProduct = pr.copyWith(
            uuid: newUuid,
            departmentUuid: depart.uuid,
            departmentName: depart.name,
            name: pr.name,
            createdAt: DateTime.now(),
            quantity: newQty,
            globalDepartmentProductId: deptClusterId,
            globalProductId: uuidGen(),
          )
            ..departmentUuids = [depart.uuid]
            ..imageUrl = null
            ..imageUrls = const [];

          List<ProductUnitsClass> tempItems =
              (newProduct.unitsList ?? [])
                  .map((item) => item.copyWith())
                  .toList();

          for (ProductUnitsClass item in tempItems) {
            item.uuid = uuidGen();
            item.productUuid = newUuid;
            item.createdAt = DateTime.now();
          }

          final tempPrices =
              (newProduct.pricesList ?? [])
                  .map((p) => p.copyWith())
                  .toList();
          for (final price in tempPrices) {
            price.uuid = uuidGen();
            price.itemUuid = newUuid;
            price.createdAt = DateTime.now();
          }
          newProduct.unitsList = tempItems;
          newProduct.pricesList = tempPrices;

          ItemHistory itemHistory = ItemHistory(
            event: ItemHistoryEventClass.itemDuplicated,
            isManaged: pr.isManaged,
            source: ItemHistoryEventClass.productSource,
            destination:
                ItemHistoryEventClass.departmentDestination,
            shopId: shopId(),
            title: 'Item Created',
            quantityChange: 0,
            desc:
                'Item Created From Duplicate; Item Name: ${pr.name} | Department Name: ${depart.name}',
            isIncreased: false,
            departmentUuid: depart.uuid,
            departmentName: depart.name,
            unit: pr.getPrimaryUnit().name,
            primaryUnit: pr.getPrimaryUnit().name,
            oldValue: formatLargeNumberDouble(
              pr.getProductUnit().getQuantityEquivDivided(
                index: 1,
              ),
            ),
            newValue: formatLargeNumberDouble(
              pr.getProductUnit().getQuantityEquivDivided(
                index: 1,
              ),
            ),
          );
          await createProduct(
            isMultiple: true,
            product: newProduct,
            itemHistory: itemHistory,
          );
        }
      }
      toggleIsSelectProduct(false);
      returnDepartmentProvider()
          .clearMulitpleSelectedDepartments();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        "Error Duplicating Multiple Products To Selected Departments: ${e.toString()}",
      );
      return 0;
    }
  }

  Future<int> generateStorageSelectedProducts() async {
    try {
      for (var pr in selectedProducts) {
        var newUuid = uuidGen();
        TempStorageProducts newProduct =
            TempStorageProducts(
              unitsList: [],
              useGroupUnit: pr.useGroupUnit,
              name: pr.name,
              shopId: pr.shopId,
              groupUnit: pr.groupUnit,
              unit: pr.unit,
              createdAt: DateTime.now(),
              uuid: newUuid,
              updatedAt: DateTime.now(),
              qttyPerGroup: pr.qttyPerGroup,
              costPrice: pr.costPrice,
              sellingPrice: pr.getPrimaryPrice().priceValue,
              // Same dimension type and sheet size as the
              // sales item it will manage.
              quantityType: pr.quantityType ?? 1,
              widthDimension: pr.widthDimension,
              heightDimension: pr.heightDimension,
              dimensionUnit: pr.dimensionUnit,
              dimensionUnitConversion:
                  pr.dimensionUnitConversion,
            );
        List<ProductUnitsClass> tempItems =
            (pr.unitsList ?? [])
                .map((item) => item.copyWith())
                .toList();

        for (ProductUnitsClass item in tempItems) {
          item.uuid = uuidGen();
          item.productUuid = newUuid;
          item.createdAt = DateTime.now();
        }

        newProduct.unitsList = tempItems;

        StorageItemHistory itemHistory = StorageItemHistory(
          event:
              StorageItemHistoryEventClass.itemDuplicated,
          source:
              StorageItemHistoryEventClass.productSource,
          destination:
              StorageItemHistoryEventClass
                  .storageDestination,
          shopId: shopId(),
          title: 'Item Created',
          quantityChange: 0,
          desc:
              'Item Created From Duplicate; Item Name: ${pr.name} | Department Name: ${pr.departmentName ?? 'Not Set'}',
          isIncreased: false,
          storageUnit: pr.getPrimaryUnit().name,
          storagePrimaryUnit: pr.getPrimaryUnit().name,
          storageItemOldValue: formatLargeNumberDouble(
            pr.getProductUnit().getQuantityEquivDivided(
              index: 1,
            ),
          ),
          storageItemNewValue: formatLargeNumberDouble(
            pr.getProductUnit().getQuantityEquivDivided(
              index: 1,
            ),
          ),
        );
        await returnStorageProductProvider()
            .createStorageProduct(
              isMultiple: true,
              product: newProduct,
              itemHistory: itemHistory,
            );

        var product = pr.copyWith(storageUuid: newUuid);

        await updateProduct(
          itemHistory: null,
          includeQuantity: true,
          product: product,
          isMultipleUpdate: true,
          isIncrement: null,
          isQuantityUpdate: false,
          quantityChange: null,
        );
      }
      await getProductsOffline(shopId());
      toggleIsSelectProduct(false);
      syncData();
      return 1;
      // }
    } catch (e) {
      await mainLocalLog(
        "Error Generating Multiple Storage Products: ${e.toString()}",
      );
      return 0;
    }
  }

  /// Bulk stock adjustment from the All Items selection. Each line
  /// is written exactly like one "Edit Unit Qtty" edit (same
  /// QuantityUpdate and item history), after being rechecked
  /// against the live item. A failed item does not stop the others.
  Future<StockAdjustmentResult> adjustProductsQuantity(
    List<StockAdjustmentLine> lines, {
    String? comment,
  }) async {
    final plan = planStockAdjustments(
      lines: lines,
      findLive:
          (uuid) =>
              ProductsFunc().getSingleProduct(uuid: uuid),
      isLinkedToStorage:
          (product) => product.isPartOfStorage(),
    );
    final adjusted = <String>[];
    final failed = <String>[...plan.failed];

    for (final planned in plan.toApply) {
      final live = planned.product;
      final adjustment = planned.adjustment;
      try {
        final itemHistory = buildQuantityAdjustmentHistory(
          product: live,
          unitUuid: planned.line.unitUuid,
          adjustment: adjustment,
          comment: comment,
          shopId: shopId(),
        );
        final res = await updateProduct(
          product: live.copyWith(
            quantity: adjustment.newStoredQuantity,
          ),
          isQuantityUpdate: true,
          includeQuantity: false,
          quantityChange: adjustment.rpcQuantityChange,
          isIncrement: adjustment.isIncrement,
          itemHistory: itemHistory,
          isMultipleUpdate: true,
        );
        if (res == null) {
          failed.add(
            '${live.name}: could not save the new quantity',
          );
        } else {
          adjusted.add(live.name);
        }
      } catch (e) {
        await mainLocalLog(
          "Error Adjusting Stock For ${live.name}: ${e.toString()}",
        );
        failed.add('${live.name}: ${e.toString()}');
      }
    }

    await getProductsOffline(shopId());
    toggleIsSelectProduct(false);
    syncData();

    return StockAdjustmentResult(
      adjusted: adjusted,
      skipped: plan.skipped,
      failed: failed,
    );
  }
}

class ProductBarcodeCounter extends StatefulWidget {
  final ProductBarcode pBarcode;
  const ProductBarcodeCounter({
    super.key,
    required this.pBarcode,
  });

  @override
  State<ProductBarcodeCounter> createState() =>
      _ProductBarcodeCounterState();
}

class _ProductBarcodeCounterState
    extends State<ProductBarcodeCounter> {
  TextEditingController numberC = TextEditingController();

  void editNumberLocal(bool isAdd) {
    returnData().editNumber(isAdd, widget.pBarcode);
    numberC.text = '${widget.pBarcode.number}';
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    numberC.text = '${widget.pBarcode.number}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 0.0),
      child: Container(
        width: numberC.text.length > 2 ? 35 : 32,
        padding: EdgeInsets.symmetric(
          horizontal: 5,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          color: Colors.grey.shade100,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 3,
          children: [
            Material(
              color: Colors.transparent,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: Colors.grey.shade300,
                ),
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  borderRadius: BorderRadius.circular(2),
                  onTap: () {
                    editNumberLocal(true);
                  },
                  child: Container(
                    padding: EdgeInsets.all(2),

                    child: Center(
                      child: Icon(
                        size: 12,
                        color: Colors.grey.shade700,
                        Icons.add,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 25,
              child: TextField(
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  border: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: Colors.grey.shade400,
                      width: 0.5,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: Colors.grey.shade400,
                      width: 0.5,
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(
                      color: Colors.grey.shade800,
                      width: 0.5,
                    ),
                  ),
                  contentPadding: EdgeInsets.symmetric(
                    vertical: 0,
                    horizontal: 0,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                ),
                controller: numberC,
                keyboardType:
                    TextInputType.numberWithOptions(
                      decimal: false,
                    ),
                onChanged: (value) {
                  if (value.isEmpty || value == '0') {
                    returnData().setBarcodeNumber(
                      1,
                      widget.pBarcode,
                    );
                    numberC.text = '1';
                  } else {
                    returnData().setBarcodeNumber(
                      int.parse(value),
                      widget.pBarcode,
                    );
                  }
                  setState(() {});
                },
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                autofocus: false,
              ),
            ),
            Material(
              color: Colors.transparent,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: Colors.grey.shade300,
                ),
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  borderRadius: BorderRadius.circular(2),
                  onTap: () {
                    editNumberLocal(false);
                  },
                  child: Container(
                    padding: EdgeInsets.all(2),

                    child: Center(
                      child: Icon(
                        size: 12,
                        color: Colors.grey.shade700,
                        Icons.remove,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProductBarcode {
  final TempProductClass product;
  int number;

  ProductBarcode({
    required this.product,
    required this.number,
  });
}
