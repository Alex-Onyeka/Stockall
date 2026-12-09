import 'dart:async';
import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/unsynced/quantity_update/quantity_update.dart';
import 'package:stockall/classes/temp_storage_item_history/storage_item_history.dart';
import 'package:stockall/classes/temp_storage_product/temp_storage_products.dart';
import 'package:stockall/classes/temp_storage_product/unsynced/created_storage_products/created_storage_products.dart';
import 'package:stockall/classes/temp_storage_product/unsynced/deleted_storage_products/deleted_storage_product.dart';
import 'package:stockall/classes/temp_storage_product/unsynced/updated/updated_storage_product.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/quantity_update/quantity_update_func.dart';
import 'package:stockall/local_database/storage_product/storage_products_func.dart';
import 'package:stockall/local_database/storage_product/unsync_funcs/created/created_storage_products_func.dart';
import 'package:stockall/local_database/storage_product/unsync_funcs/deleted/deleted_storage_products_func.dart';
import 'package:stockall/local_database/storage_product/unsync_funcs/updated/updated_storage_products_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/item_image_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class StorageProductProvider extends ChangeNotifier {
  static final StorageProductProvider _instance =
      StorageProductProvider._internal();
  factory StorageProductProvider() => _instance;
  StorageProductProvider._internal();

  bool isLoading = false;
  ConnectivityProvider connectivity =
      ConnectivityProvider();

  void toggleIsLoading(bool value) {
    isLoading = value;
    mainLocalLog('Loading: ${value.toString()}');
    notifyListeners();
  }

  String unitText({
    required TempStorageProducts storageProduct,
  }) {
    return isGroupUnit
        ? storageProduct.groupUnit ?? 'Group'
        : storageProduct.unit ?? 'Unit';
  }

  bool isGroupUnit = false;

  void toggleGroupUnit({required bool value}) {
    isGroupUnit = value;
    notifyListeners();
  }

  final String tableName = 'storage_products';

  final supabase = Supabase.instance.client;

  Future<void> createStorageProduct({
    required TempStorageProducts product,
    required StorageItemHistory? itemHistory,
    bool? isMultiple,
  }) async {
    product.updatedAt = DateTime.now();
    product.createdAt ??= DateTime.now();

    await StorageProductsFunc().createStorageProduct(
      product,
    );
    await CreatedStorageProductsFunc().createStorageProduct(
      CreatedStorageProducts(storageProduct: product),
    );
    await mainLocalLog('Offline Success');
    await mainLocalLog(
      'Offline Storage Product inserted Successfully',
    );
    // }
    if (itemHistory != null) {
      itemHistory.storageItemName = product.name;
      itemHistory.storageItemUuid = product.uuid;
      await returnStorageItemHistoryProvider()
          .createStorageItemHistory(itemHistory);
    }

    await getStorageProductsOffline(
      returnShopProvider().userShop()!.shopId!,
    );
    if (isMultiple != true) {
      syncData();
    }
  }

  Future<void> syncPendingStorageProductImages() async {
    await ItemImageService().syncPendingImages(
      isStorage: true,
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

        final local = StorageProductsFunc()
            .storageProductsBox
            .get(itemUuid);
        if (local != null) {
          final merged = mergeUrls(
            local.effectiveImageUrls,
            newPrimaryUrl,
          );
          local.imageUrls = merged;
          local.imageUrl = merged.isNotEmpty ? merged.first : null;
          await StorageProductsFunc().updateStorageProduct(local);
        }

        final createdMatch =
            CreatedStorageProductsFunc()
                .getStorageProducts()
                .where((c) => c.storageProduct.uuid == itemUuid)
                .toList();
        if (createdMatch.isNotEmpty) {
          final merged = mergeUrls(
            createdMatch.first.storageProduct.effectiveImageUrls,
            newPrimaryUrl,
          );
          createdMatch.first.storageProduct.imageUrls = merged;
          createdMatch.first.storageProduct.imageUrl =
              merged.isNotEmpty ? merged.first : null;
          await CreatedStorageProductsFunc()
              .updateCreatedStorageProduct(createdMatch.first);
          return;
        }

        final updatedMatch =
            UpdatedStorageProductsFunc()
                .getStorageProductIds()
                .where(
                  (u) =>
                      u.updatedStorageProduct.uuid == itemUuid,
                )
                .toList();
        if (updatedMatch.isNotEmpty) {
          final merged = mergeUrls(
            updatedMatch
                .first
                .updatedStorageProduct
                .effectiveImageUrls,
            newPrimaryUrl,
          );
          updatedMatch.first.updatedStorageProduct.imageUrls =
              merged;
          updatedMatch.first.updatedStorageProduct.imageUrl =
              merged.isNotEmpty ? merged.first : null;
          updatedMatch.first.updatedStorageProduct.updatedAt =
              DateTime.now().toUtc();
          await UpdatedStorageProductsFunc()
              .updateUpdatedStorageProduct(updatedMatch.first);
        }

        final merged =
            local != null
                ? local.effectiveImageUrls
                : mergeUrls(const [], newPrimaryUrl);
        await supabase
            .from(tableName)
            .update({
              'image_url': merged.isNotEmpty ? merged.first : null,
              'image_urls': merged,
            })
            .eq('uuid', itemUuid);
      },
    );
  }

  Future<void> createStorageProductsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (CreatedStorageProductsFunc()
              .getStorageProducts()
              .isNotEmpty &&
          isOnline) {
        final tempProducts =
            CreatedStorageProductsFunc()
                .getStorageProducts()
                .toList();
        // final payload =
        //     tempProducts
        //         .map((p) => p.storageProduct.toJson())
        //         .toList();

        // Insert all at once
        int count = 0;
        for (var item in tempProducts) {
          try {
            // Insert all at once
            await supabase
                .from(tableName)
                .insert(item.storageProduct.toJson());
            count++;
            await CreatedStorageProductsFunc()
                .deleteCreatedStorageProduct(
                  item.storageProduct.uuid!,
                );
          } on PostgrestException catch (e) {
            if (e.code == '23505') {
              await CreatedStorageProductsFunc()
                  .deleteCreatedStorageProduct(
                    item.storageProduct.uuid!,
                  );
            }
            await mainLocalLog(
              'Error Synchronizing Storage Product ${item.storageProduct.name}: $e',
            );
          }
        }

        await mainLocalLog(
          '$count items added successfully ✅',
        );
        await mainLocalLog(
          'Unsynced Storage Products Cleared',
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Storage Products Insert failed ❌: $e',
      );
    }
  }

  Future<void> deleteStorageProductsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();

      if (DeletedStorageProductsFunc()
              .getStorageProductIds()
              .isNotEmpty &&
          isOnline) {
        final uuids =
            DeletedStorageProductsFunc()
                .getStorageProductIds()
                .map((p) => p.storageProducteUuid)
                .toList();

        try {
          final data = await supabase
              .from(tableName)
              .delete()
              .inFilter('uuid', uuids)
              .select('uuid');

          await mainLocalLog(
            '${data.length} items deleted successfully ✅',
          );

          for (final row in (data as List)) {
            final deletedUuid = row['uuid'] as String?;
            if (deletedUuid != null) {
              await DeletedStorageProductsFunc()
                  .deletedDeletedStorageProduct(
                    deletedUuid,
                  );
            }
          }
        } catch (batchError) {
          await mainLocalLog(
            'Batch Storage Delete failed, falling back to per-item: $batchError',
          );
          for (final uuid in uuids) {
            try {
              await supabase
                  .from(tableName)
                  .delete()
                  .eq('uuid', uuid);
              await DeletedStorageProductsFunc()
                  .deletedDeletedStorageProduct(uuid);
            } catch (itemError) {
              await mainLocalLog(
                'Storage product delete failed for $uuid: $itemError',
              );
            }
          }
        }
        await mainLocalLog(
          'Unsynced deleted Storage products cleared',
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Storage Products Delete failed ❌: $e',
      );
    }
  }

  Future<void> updateStorageProductsSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      await mainLocalLog(
        UpdatedStorageProductsFunc()
            .getStorageProductIds()
            .length
            .toString(),
      );

      if (UpdatedStorageProductsFunc()
              .getStorageProductIds()
              .isNotEmpty &&
          isOnline) {
        final updatedProducts =
            UpdatedStorageProductsFunc()
                .getStorageProductIds();

        for (final updated in updatedProducts) {
          try {
            final localProduct =
                updated.updatedStorageProduct;

            localProduct.updatedAt ??=
                DateTime.now().toLocal();

            if (localProduct.uuid == null) {
              await mainLocalLog(
                'Local Storage Product Uuid is Null',
              );
              continue;
            }
            final remoteData =
                await supabase
                    .from(tableName)
                    .select('uuid, updated_at')
                    .eq('uuid', localProduct.uuid!)
                    .maybeSingle();

            if (remoteData == null) {
              await supabase
                  .from(tableName)
                  .insert(localProduct.toJson());
              await mainLocalLog(
                'Inserted Storage product with uuid ${localProduct.uuid}',
              );
              await UpdatedStorageProductsFunc()
                  .deleteUpdatedStorageProduct(
                    localProduct.uuid ?? '',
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

              localProduct.updatedAt =
                  (localProduct.updatedAt ?? DateTime.now())
                      .toUtc();
              await mainLocalLog(
                "Local updatedAt: ${localProduct.updatedAt}",
              );
              await mainLocalLog(
                "Remote updatedAt: $remoteUpdatedAt",
              );

              if (remoteUpdatedAt == null ||
                  localProduct.updatedAt!.isAfter(
                    remoteUpdatedAt,
                  )) {
                await supabase
                    .from(tableName)
                    .update(localProduct.toJson())
                    .eq('uuid', localProduct.uuid!);
                await mainLocalLog(
                  'Updated product with uuid ${localProduct.uuid}',
                );
                await UpdatedStorageProductsFunc()
                    .deleteUpdatedStorageProduct(
                      localProduct.uuid ?? '',
                    );
              } else {
                await mainLocalLog(
                  'Skipped Storage product ${localProduct.uuid}, remote is newer ✅',
                );
                await UpdatedStorageProductsFunc()
                    .deleteUpdatedStorageProduct(
                      localProduct.uuid ?? '',
                    );
              }
            }
          } catch (itemError) {
            await mainLocalLog(
              'Storage product update failed for ${updated.updatedStorageProduct.uuid}: $itemError',
            );
          }
        }

        await mainLocalLog(
          'Mounted, refreshing products ✅',
        );
        final currentShopId =
            returnShopProvider().userShop()?.shopId;
        if (currentShopId != null) {
          await getStorageProducts(
            currentShopId,
            forceRefresh: true,
            ignoreSyncing: true,
          );
        }
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Storage Products Update failed ❌: $e',
      );
    }
  }

  //
  //
  //
  //
  //
  //

  List<TempStorageProducts> storageProductListMain = [];
  DateTime? _lastSyncAt;
  int? _lastSyncShopId;

  void insertSingleStorageItemIntoCache({
    required TempStorageProducts newItem,
  }) {
    var items = storageProductListMain.where(
      (item) => item.uuid == newItem.uuid,
    );
    if (items.isNotEmpty) {
      var itemTemp = items.first;
      itemTemp.replaceWith(newItem: newItem);
    } else {
      storageProductListMain.add(newItem);
    }
    notifyListeners();
  }

  void clearProducts() {
    storageProductListMain.clear();
    _lastSyncAt = null;
    _lastSyncShopId = null;
    mainLocalLog('Products Cleared');
    notifyListeners();
  }

  int? allowedRangeItems;

  void setAllowedRange({
    int? plan,
    required BuildContext context,
  }) {
    allowedRangeItems =
        plan == 3
            ? null
            : subPlans
                .firstWhere((sub) => sub.plan == plan)
                .itemsAuth
                .numberOfItems;
    notifyListeners();
  }

  Future<List<TempStorageProducts>> getStorageProducts(
    int shopId, {
    bool forceRefresh = false,
    bool ignoreSyncing = false,
  }) async {
    await getStorageProductsOffline(shopId);
    bool isOnline = await connectivity.isOnline();
    if (isOnline &&
        StorageProductsFunc().isSynced(
          ignoreSyncing: ignoreSyncing,
        )) {
      if (!forceRefresh &&
          _lastSyncAt != null &&
          _lastSyncShopId == shopId &&
          storageProductListMain.isNotEmpty) {
        try {
          final safeSince =
              _lastSyncAt!
                  .subtract(const Duration(seconds: 5))
                  .toUtc();
          final res = await supabase
              .from(tableName)
              .select()
              .eq('shop_id', shopId)
              .gt('updated_at', safeSince.toIso8601String())
              .order('updated_at', ascending: true);
          if (res.isNotEmpty) {
            final pendingUuids = {
              ...UpdatedStorageProductsFunc()
                  .getStorageProductIds()
                  .map((u) => u.updatedStorageProduct.uuid),
              ...CreatedStorageProductsFunc()
                  .getStorageProducts()
                  .map((c) => c.storageProduct.uuid),
            };
            final updated =
                (res as List)
                    .map(
                      (j) =>
                          TempStorageProducts.fromJson(j),
                    )
                    .where(
                      (p) => !pendingUuids.contains(p.uuid),
                    )
                    .toList();
            for (final item in updated) {
              final idx = storageProductListMain.indexWhere(
                (p) => p.uuid == item.uuid,
              );
              if (idx != -1) {
                storageProductListMain[idx] = item;
              } else {
                storageProductListMain.add(item);
              }
            }
            storageProductListMain.sort(
              (a, b) => a.name.toLowerCase().compareTo(
                b.name.toLowerCase(),
              ),
            );
            await StorageProductsFunc()
                .insertAllStorageProducts(
                  storageProductListMain,
                );
            notifyListeners();
          }
          _lastSyncAt = DateTime.now().toUtc();
          return storageProductListMain;
        } catch (e) {
          await mainLocalLog(
            'Incremental Storage Products Sync error: $e',
          );
        }
      }

      try {
        final firstPageEnd =
            allowedRangeItems != null && allowedRangeItems! > 0
                ? allowedRangeItems! - 1
                : 999;
        final data = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId)
            .order('name', ascending: true)
            .range(0, firstPageEnd);

        await mainLocalLog('Items gotten: ${data.length}');

        storageProductListMain =
            (data as List)
                .map(
                  (json) =>
                      TempStorageProducts.fromJson(json),
                )
                .toList();
        storageProductListMain.sort(
          (a, b) => a.name.toLowerCase().compareTo(
            b.name.toLowerCase(),
          ),
        );
        await mainLocalLog(
          'Product List Set: ${storageProductListMain.length}',
        );
        if (data.length >= 1000) {
          final secondPageEnd =
              allowedRangeItems != null &&
                      allowedRangeItems! > 1000
                  ? allowedRangeItems! - 1
                  : 1999;
          final data2 = await supabase
              .from(tableName)
              .select()
              .eq('shop_id', shopId)
              .order('name', ascending: true)
              .range(1000, secondPageEnd);
          await mainLocalLog(
            'Items 2 gotten: ${data2.length}',
          );
          storageProductListMain.addAll(
            (data2 as List)
                .map(
                  (stuff) =>
                      TempStorageProducts.fromJson(stuff),
                )
                .toList(),
          );
          storageProductListMain.sort(
            (a, b) => a.name.toLowerCase().compareTo(
              b.name.toLowerCase(),
            ),
          );
          await mainLocalLog(
            'Product List 2 Set: ${storageProductListMain.length}',
          );

          if (storageProductListMain.length >= 2000) {
            final data3 = await supabase
                .from(tableName)
                .select()
                .eq('shop_id', shopId)
                .order('name', ascending: true)
                .range(2000, allowedRangeItems ?? 2999);
            await mainLocalLog(
              'Items 3 gotten: ${data3.length}',
            );
            storageProductListMain.addAll(
              (data3 as List)
                  .map(
                    (stuff) =>
                        TempStorageProducts.fromJson(stuff),
                  )
                  .toList(),
            );
            storageProductListMain.sort(
              (a, b) => a.name.toLowerCase().compareTo(
                b.name.toLowerCase(),
              ),
            );
            await mainLocalLog(
              'Product List 3 Set: ${storageProductListMain.length}',
            );
          }
          notifyListeners();
        }
        notifyListeners();
        await returnInventoryUpdatesProvider()
            .getInventoryUpdates();

        final deletedUuids =
            DeletedStorageProductsFunc()
                .getStorageProductIds()
                .map((d) => d.storageProducteUuid)
                .toSet();
        storageProductListMain.removeWhere(
          (p) => deletedUuids.contains(p.uuid),
        );

        for (final cp
            in CreatedStorageProductsFunc()
                .getStorageProducts()) {
          if (!storageProductListMain.any(
            (p) => p.uuid == cp.storageProduct.uuid,
          )) {
            storageProductListMain.add(cp.storageProduct);
          }
        }

        for (final up
            in UpdatedStorageProductsFunc()
                .getStorageProductIds()) {
          final idx = storageProductListMain.indexWhere(
            (p) => p.uuid == up.updatedStorageProduct.uuid,
          );
          if (idx != -1) {
            storageProductListMain[idx] =
                up.updatedStorageProduct;
          }
        }

        for (final qu
            in QuantityUpdateFunc()
                .getQuantitiesUpdate()
                .where((q) => q.isStorage)) {
          final idx = storageProductListMain.indexWhere(
            (p) => p.uuid == qu.productUuid,
          );
          if (idx != -1) {
            final currentQ =
                storageProductListMain[idx].quantity ?? 0;
            storageProductListMain[idx].quantity =
                qu.isIncrement
                    ? currentQ + qu.quantity
                    : currentQ - qu.quantity;
          }
        }

        await StorageProductsFunc()
            .insertAllStorageProducts(
              storageProductListMain,
            );
        _lastSyncAt = DateTime.now().toUtc();
        _lastSyncShopId = shopId;
      } catch (e) {
        await mainLocalLog(
          'Full Storage Products fetch error: $e',
        );
      }
    } else {
      await mainLocalLog(
        "Offline Data Gotten: ${StorageProductsFunc().getStorageProducts().length}",
      );
      storageProductListMain =
          StorageProductsFunc()
              .getStorageProducts()
              .where((item) => item.shopId == shopId)
              .toList();
      notifyListeners();
      await returnInventoryUpdatesProvider()
          .getInventoryUpdatesOffline();
    }

    notifyListeners();
    return storageProductListMain;
  }

  //
  //
  //
  //
  Future<TempStorageProducts?>
  getSingleStorageProductItemOnline({
    required String itemUuid,
  }) async {
    try {
      bool isOnline = await connectivity.isOnline();
      await mainLocalLog(
        '✅✅ Getting Single Storage Product Item',
      );
      if (isOnline && StorageProductsFunc().isSynced()) {
        final data =
            await supabase
                .from(tableName)
                .select()
                .eq('uuid', itemUuid)
                .maybeSingle();

        if (data == null) {
          mainLocalLog(
            'Error Getting Single Storage Product item',
          );
          return null;
        }

        TempStorageProducts tempItem =
            TempStorageProducts.fromJson(data);
        mainLocalLog(
          'Single Storage Product item Gotten Successfully: ${tempItem.name}',
        );
        await StorageProductsFunc().createStorageProduct(
          tempItem,
        );
        insertSingleStorageItemIntoCache(newItem: tempItem);
        notifyListeners();
        return tempItem;
      } else {
        returnData().syncData();
        await mainLocalLog(
          "Offline Data Gotten: ${StorageProductsFunc().getStorageProducts().length}",
        );
        final currentShopId =
            returnShopProvider().userShop()?.shopId;
        storageProductListMain =
            currentShopId == null
                ? StorageProductsFunc().getStorageProducts()
                : StorageProductsFunc()
                    .getStorageProducts()
                    .where(
                      (item) => item.shopId == currentShopId,
                    )
                    .toList();
        notifyListeners();
        return storageProductListMain
            .where((item) => item.uuid == itemUuid)
            .firstOrNull;
      }
    } catch (e) {
      await mainLocalLog(
        "Error Getting Storage Product Items Online: ${e.toString()}",
      );
      return null;
    }
  }

  //
  //
  //

  Future<List<TempStorageProducts>>
  getStorageProductsOffline(int shopId) async {
    await mainLocalLog(
      "Offline Data Gotten: ${StorageProductsFunc().getStorageProducts().length}",
    );
    storageProductListMain =
        StorageProductsFunc()
            .getStorageProducts()
            .where((item) => item.shopId == shopId)
            .toList();
    notifyListeners();
    await returnInventoryUpdatesProvider()
        .getInventoryUpdatesOffline();

    notifyListeners();
    return storageProductListMain;
  }

  Future<int> updateProduct({
    required TempStorageProducts product,
    StorageItemHistory? storageItemHistory,
    required bool isQuantityUpdate,
    required double? quantityChange,
    required bool? isIncrement,
    TempStorageProducts? oldProduct,
  }) async {
    try {
      if (product.uuid == null) return 0;
      product.updatedAt = DateTime.now().toUtc();
      var res = await StorageProductsFunc()
          .updateStorageProduct(product);
      if (res == 1) {
        List<CreatedStorageProducts> containsCreated =
            CreatedStorageProductsFunc()
                .getStorageProducts()
                .where(
                  (createdProduct) =>
                      createdProduct.storageProduct.uuid ==
                      product.uuid,
                )
                .toList();
        if (containsCreated.isEmpty) {
          if (isQuantityUpdate &&
              quantityChange != null &&
              isIncrement != null) {
            final quantityUpdate = QuantityUpdate(
              isStorage: true,
              quantity: quantityChange.abs(),
              productUuid: product.uuid!,
              isIncrement: isIncrement,
            );
            await returnQuantityUpdateProvider()
                .createQuantityUpdate(
                  quantityUpdate: quantityUpdate,
                );
          } else {
            await UpdatedStorageProductsFunc()
                .createUpdatedStorageProduct(
                  UpdatedStorageProduct(
                    updatedStorageProduct: product,
                  ),
                );
          }
        } else {
          await CreatedStorageProductsFunc()
              .updateCreatedStorageProduct(
                CreatedStorageProducts(
                  storageProduct: product,
                ),
              );
        }
        await getStorageProductsOffline(
          returnShopProvider().userShop()!.shopId!,
        );
        if (storageItemHistory != null) {
          storageItemHistory.storageItemName = product.name;
          storageItemHistory.storageItemUuid = product.uuid;
          await returnStorageItemHistoryProvider()
              .createStorageItemHistory(storageItemHistory);
        }
        notifyListeners();
        syncData();
        return 1;
      } else {
        notifyListeners();
        return 0;
      }
      // }
    } catch (e) {
      notifyListeners();
      await mainLocalLog(
        "Error Updating Product: ${e.toString()}",
      );
      return 0;
    }
  }

  Future<void> deleteProductMain({
    required TempStorageProducts product,
    required StorageItemHistory? itemHistory,
  }) async {
    await StorageProductsFunc().deleteStorageProduct(
      product.uuid!,
    );
    await ItemImageService().removeAllItemImages(
      itemUuid: product.uuid!,
      shopId: product.shopId,
      isStorage: true,
      urls: product.effectiveImageUrls,
    );
    var containsCreated =
        CreatedStorageProductsFunc()
            .getStorageProducts()
            .where(
              (cp) => cp.storageProduct.uuid == product.uuid,
            )
            .toList();

    var containsUpdated =
        UpdatedStorageProductsFunc()
            .getStorageProductIds()
            .where(
              (up) =>
                  up.updatedStorageProduct.uuid == product.uuid,
            )
            .toList();
    await mainLocalLog(
      'Updated: ${containsCreated.length.toString()}',
    );
    await mainLocalLog(
      'Updated: ${containsUpdated.length.toString()}',
    );
    if (containsCreated.isNotEmpty) {
      await CreatedStorageProductsFunc()
          .deleteCreatedStorageProduct(product.uuid!);
    } else {
      await DeletedStorageProductsFunc()
          .createDeletedStorageProduct(
            DeletedStorageProduct(
              storageProducteUuid: product.uuid!,
            ),
          );
    }
    if (containsUpdated.isNotEmpty) {
      await UpdatedStorageProductsFunc()
          .deleteUpdatedStorageProduct(
            containsUpdated
                .first
                .updatedStorageProduct
                .uuid!,
          );
      await mainLocalLog('Deleted Update Log');
    }
    if (itemHistory != null) {
      itemHistory.storageItemName = product.name;
      itemHistory.storageItemUuid = product.uuid;
      await returnStorageItemHistoryProvider()
          .createStorageItemHistory(itemHistory);
    }
    await getStorageProductsOffline(
      returnShopProvider().userShop()!.shopId!,
    );
    // Clear dangling storageUuid on any linked sales products
    final linkedProducts =
        returnData().productListMain
            .where((p) => p.storageUuid == product.uuid)
            .toList();
    for (final linked in linkedProducts) {
      linked.storageUuid = null;
      await returnData().updateProduct(
        product: linked,
        isQuantityUpdate: false,
        includeQuantity: false,
        quantityChange: null,
        isIncrement: null,
        itemHistory: null,
        isMultipleUpdate: true,
      );
    }
    notifyListeners();
    syncData();
  }

  //
  //
  //
  //
  //
  //
  //
  //
  double getTotalSellingPrice() {
    double tempTotal = 0;
    var products = returnData().productListMain;
    for (var item in products) {
      tempTotal +=
          ((item.getPrimaryPrice().priceValue) *
              (item.getActualQuantity() ?? 0));
    }
    for (var item in storageProductListMain) {
      tempTotal +=
          ((item.sellingPrice ?? 0) *
              (item.getActualQuantity() ?? 0));
    }
    return tempTotal;
  }

  double getTotalCostPrice() {
    double tempTotal = 0;
    var products = returnData().productListMain;
    for (var item in products) {
      tempTotal +=
          (item.costPrice *
              (item.getActualQuantity() ?? 0));
    }
    for (var item in storageProductListMain) {
      tempTotal +=
          ((item.costPrice ?? 0) *
              (item.getActualQuantity() ?? 0));
    }
    return tempTotal;
  }
}

class StorageProductInput {
  final String name;
  final int shopId;
  final String productUuid;
  final String? singleUnit;
  final String? groupUnit;

  StorageProductInput({
    required this.name,
    required this.shopId,
    required this.productUuid,
    this.singleUnit,
    this.groupUnit,
  });

  /// Convert object → JSON (for Supabase RPC)
  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'shop_id': shopId,
      'product_uuid': productUuid,
      'single_unit': singleUnit,
      'group_unit': groupUnit,
    };
  }

  /// Optional: create object from JSON
  factory StorageProductInput.fromJson(
    Map<String, dynamic> json,
  ) {
    return StorageProductInput(
      name: json['name'] as String,
      shopId: json['shop_id'] as int,
      productUuid: json['product_uuid'] as String,
      singleUnit: json['single_unit'] as String?,
      groupUnit: json['group_unit'] as String?,
    );
  }
}
