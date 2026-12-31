import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_categories/category_class.dart';
import 'package:stockall/classes/temp_categories/unsynced/created_category/created_category.dart';
import 'package:stockall/classes/temp_categories/unsynced/deleted_category/deleted_category.dart';
import 'package:stockall/classes/temp_categories/unsynced/updated/updated_category.dart';
import 'package:stockall/local_database/category/category_func.dart';
import 'package:stockall/local_database/category/unsync_funcs/created_categories/created_categories_func.dart';
import 'package:stockall/local_database/category/unsync_funcs/deleted_categories/deleted_categories_func.dart';
import 'package:stockall/local_database/category/unsync_funcs/updated_categories/updated_categories_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CategoriesProvider extends ChangeNotifier {
  static final CategoriesProvider _instance =
      CategoriesProvider._internal();
  factory CategoriesProvider() => _instance;
  CategoriesProvider._internal();
  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity =
      ConnectivityProvider();

  List<CategoryClass> categoriesMain = [];

  List<CategoryClass> categories() {
    return categoriesMain.where((cat) {
      return returnDepartmentProvider()
          .matchesCurrentDepartment(
            departmentUuid: cat.departmentId,
            includeUnassignedWhenDeptSelected: true,
          );
    }).toList();
  }

  final String tableName = 'categories';
  DateTime? _lastSyncAt;
  int? _lastSyncShopId;

  void clearCategories() {
    categoriesMain.clear();
    _lastSyncAt = null;
    _lastSyncShopId = null;
    mainLocalLog('Categories Cleared');
    notifyListeners();
  }

  Future<int> addCategory({
    required CategoryClass category,
  }) async {
    category.updatedAt = DateTime.now();
    try {
      category.createdAt ??= DateTime.now();
      await CategoryFunc().createCategory(category);
      await CreatedCategoriesFunc().createCategory(
        CreatedCategory(category: category),
      );
      // }
      await mainLocalLog('Category Created');
      await getCategoriesOffline(shopId());
      notifyListeners();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Creating Category: ${e.toString()}',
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

  Future<List<CategoryClass>> getCategories(
    int shopId, {
    bool forceRefresh = false,
  }) async {
    bool isOnline = await connectivity.isOnline();
    await getCategoriesOffline(shopId);
    if (isOnline) {
      try {
        if (forceRefresh) {
          if (CreatedCategoriesFunc()
              .getCreateCategories()
              .isNotEmpty) {
            await createCategoriesSync();
          }
          if (UpdatedCategoriesFunc()
              .getCategories()
              .isNotEmpty) {
            await updateCategoriesSync();
          }
          if (DeletedCategoriesFunc()
              .getCategoryIds()
              .isNotEmpty) {
            await deleteCategoriesSync();
          }
        }

        if (!forceRefresh &&
            CategoryFunc().isSynced() &&
            _lastSyncAt != null &&
            _lastSyncShopId == shopId &&
            categoriesMain.isNotEmpty) {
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
              ...UpdatedCategoriesFunc()
                  .getCategories()
                  .map((u) => u.category.uuid),
              ...CreatedCategoriesFunc()
                  .getCreateCategories()
                  .map((c) => c.category.uuid),
            };
            final updated = <CategoryClass>[];
            for (final raw in (res as List)) {
              if (raw is! Map) continue;
              try {
                final cat = CategoryClass.fromJson(
                  Map<String, dynamic>.from(raw),
                );
                if (cat.uuid.isNotEmpty &&
                    !pendingUuids.contains(cat.uuid)) {
                  updated.add(cat);
                }
              } catch (e) {
                await mainLocalLog(
                  'Skipped malformed category row: $e',
                );
              }
            }
            for (final item in updated) {
              final idx = categoriesMain.indexWhere(
                (c) => c.uuid == item.uuid,
              );
              if (idx != -1) {
                categoriesMain[idx] = item;
              } else {
                categoriesMain.add(item);
              }
            }
            categoriesMain.sort(
              (a, b) => a.name.toLowerCase().compareTo(
                b.name.toLowerCase(),
              ),
            );
            await CategoryFunc().insertAllCategories(
              categoriesMain,
            );
            notifyListeners();
          }
          _lastSyncAt = DateTime.now().toUtc();
          return categoriesMain;
        }

        final response = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId)
            .order('name', ascending: true);

        final fetched = <CategoryClass>[];
        for (final raw in (response as List)) {
          if (raw is! Map) continue;
          try {
            final cat = CategoryClass.fromJson(
              Map<String, dynamic>.from(raw),
            );
            if (cat.uuid.isNotEmpty) {
              fetched.add(cat);
            }
          } catch (e) {
            await mainLocalLog(
              'Skipped malformed category row: $e',
            );
          }
        }

        // Preserve any still-pending local creates/updates and exclude
        // pending local deletes so unsynced changes are never lost.
        final pendingCreates = {
          for (final c in CreatedCategoriesFunc()
              .getCreateCategories())
            c.category.uuid: c.category,
        };
        final pendingUpdates = {
          for (final u in UpdatedCategoriesFunc()
              .getCategories())
            u.category.uuid: u.category,
        };
        final pendingDeletes =
            DeletedCategoriesFunc()
                .getCategoryIds()
                .map((d) => d.categoryUuid)
                .toSet();

        final mergedByUuid = <String, CategoryClass>{};
        for (final cat in fetched) {
          if (pendingDeletes.contains(cat.uuid)) continue;
          mergedByUuid[cat.uuid] =
              pendingUpdates[cat.uuid] ?? cat;
        }
        for (final entry in pendingCreates.entries) {
          if (pendingDeletes.contains(entry.key)) continue;
          mergedByUuid[entry.key] = entry.value;
        }
        for (final entry in pendingUpdates.entries) {
          if (pendingDeletes.contains(entry.key)) continue;
          mergedByUuid[entry.key] = entry.value;
        }

        categoriesMain =
            mergedByUuid.values.toList()..sort(
              (a, b) => a.name.toLowerCase().compareTo(
                b.name.toLowerCase(),
              ),
            );

        await CategoryFunc().insertAllCategories(
          categoriesMain,
        );
        _lastSyncAt = DateTime.now().toUtc();
        _lastSyncShopId = shopId;
        await mainLocalLog(
          'Categories Gotten: ${categoriesMain.length} (visible: ${categories().length})',
        );
        notifyListeners();
        return categoriesMain;
      } catch (e) {
        await mainLocalLog(
          'Error Getting Categories Online: ${e.toString()}',
        );
        notifyListeners();
        return categoriesMain;
      }
    } else {
      try {
        categoriesMain = CategoryFunc().getCategories();

        notifyListeners();
        return categoriesMain;
      } catch (e) {
        await mainLocalLog(
          'Error Getting Categories Offline: ${e.toString()}',
        );
        notifyListeners();
        return [];
      }
    }
  }

  Future<List<CategoryClass>> getCategoriesOffline(
    int shopId,
  ) async {
    try {
      categoriesMain = CategoryFunc().getCategories();

      notifyListeners();
      return categoriesMain;
    } catch (e) {
      await mainLocalLog(
        'Error Getting Categories Offline: ${e.toString()}',
      );
      notifyListeners();
      return [];
    }
  }

  //
  //
  //
  //
  //
  //
  //
  Future<int> updateCategory(CategoryClass category) async {
    // bool isOnline = await connectivity.isOnline();
    try {
      category.updatedAt = DateTime.now();
      await mainLocalLog(category.uuid);
      await CategoryFunc().updateCategory(category);
      var containsCreated =
          CreatedCategoriesFunc()
              .getCreateCategories()
              .where(
                (cat) => cat.category.uuid == category.uuid,
              )
              .toList();
      if (containsCreated.isEmpty) {
        await UpdatedCategoriesFunc().createUpdatedCategory(
          UpdatedCategory(category: category),
        );
      } else {
        await CreatedCategoriesFunc().updateCategory(
          CreatedCategory(category: category),
        );
      }
      await getCategoriesOffline(shopId());
      notifyListeners();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Updating Category: ${e.toString()}',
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

  Future<int> deleteCategory({
    required CategoryClass category,
  }) async {
    try {
      var containsCreated =
          CreatedCategoriesFunc()
              .getCreateCategories()
              .where(
                (cat) => cat.category.uuid == category.uuid,
              )
              .toList();
      var containsUpdated =
          UpdatedCategoriesFunc()
              .getCategories()
              .where(
                (cat) => cat.category.uuid == category.uuid,
              )
              .toList();
      await CategoryFunc().deleteCategory(category.uuid);

      if (containsCreated.isNotEmpty) {
        CreatedCategoriesFunc().deleteCategory(
          category.uuid,
        );
      } else {
        await DeletedCategoriesFunc().createDeletedCategory(
          DeletedCategory(
            categoryUuid: category.uuid,
            shopId:
                returnShopProvider().userShop()!.shopId!,
          ),
        );
      }
      if (containsUpdated.isNotEmpty) {
        UpdatedCategoriesFunc().deleteUpdatedCategory(
          category.uuid,
        );
      }
      await getCategoriesOffline(shopId());
      notifyListeners();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Deleting Category: ${e.toString()}',
      );
      return 0;
    }
  }

  //
  //
  //
  //
  //

  Future<void> createCategoriesSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      // Prepare batch payload
      if (CreatedCategoriesFunc()
              .getCreateCategories()
              .isNotEmpty &&
          isOnline) {
        final tempCategories =
            CreatedCategoriesFunc()
                .getCreateCategories()
                .toList();
        for (var cat in tempCategories) {
          await mainLocalLog(
            'Updated Time: ${cat.category.updatedAt?.toString()}',
          );
        }
        final payload =
            tempCategories
                .map((p) => p.category.toJson())
                .toList();

        // Upsert all at once so already-inserted UUIDs don't jam the queue
        final data = await supabase
            .from(tableName)
            .upsert(payload, onConflict: 'uuid')
            .select('uuid');

        await mainLocalLog(
          '${data.length} items added successfully ✅',
        );
        await CreatedCategoriesFunc().clearCategories();
        await mainLocalLog('Unsynced Categories Cleared');
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Categories insert failed ❌: $e',
      );
    }
  }

  //
  //
  //
  //
  //

  Future<void> deleteCategoriesSync() async {
    try {
      bool isOnline = await connectivity.isOnline();

      if (DeletedCategoriesFunc()
              .getCategoryIds()
              .isNotEmpty &&
          isOnline) {
        final uuids =
            DeletedCategoriesFunc()
                .getCategoryIds()
                .map((p) => p.categoryUuid)
                .toList();

        final data = await supabase
            .from(tableName)
            .delete()
            .inFilter(
              'uuid',
              uuids,
            ) // delete where id is in the list
            .select('uuid');

        await mainLocalLog(
          '${data.length} items deleted successfully ✅',
        );

        await DeletedCategoriesFunc()
            .clearDeletedCategories();
        await mainLocalLog(
          'Unsynced deleted Categories cleared',
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Categories delete failed ❌: $e',
      );
    }
  }

  //
  //
  //

  Future<void> updateCategoriesSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      await mainLocalLog(
        UpdatedCategoriesFunc()
            .getCategories()
            .length
            .toString(),
      );

      if (UpdatedCategoriesFunc()
              .getCategories()
              .isNotEmpty &&
          isOnline) {
        final updatedCategory =
            UpdatedCategoriesFunc().getCategories();

        for (final updated in updatedCategory) {
          final localCategories = updated.category;

          localCategories.updatedAt ??=
              DateTime.now().toLocal();

          final remoteData =
              await supabase
                  .from(tableName)
                  .select('uuid, updated_at')
                  .eq('uuid', localCategories.uuid)
                  .maybeSingle();

          if (remoteData == null) {
            await supabase
                .from(tableName)
                .insert(localCategories.toJson());
            await mainLocalLog(
              'Inserted Category with uuid ${localCategories.uuid}',
            );
            await UpdatedCategoriesFunc()
                .deleteUpdatedCategory(
                  localCategories.uuid,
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

            localCategories.updatedAt =
                (localCategories.updatedAt ??
                        DateTime.now())
                    .toUtc();
            await mainLocalLog(
              "Local updatedAt: ${localCategories.updatedAt}",
            );
            await mainLocalLog(
              "Remote updatedAt: $remoteUpdatedAt",
            );

            if (remoteUpdatedAt == null ||
                localCategories.updatedAt!.isAfter(
                  remoteUpdatedAt,
                )) {
              await supabase
                  .from(tableName)
                  .update(localCategories.toJson())
                  .eq('uuid', localCategories.uuid);
              await mainLocalLog(
                'Updated Category with uuid ${localCategories.uuid}',
              );
              await UpdatedCategoriesFunc()
                  .deleteUpdatedCategory(
                    localCategories.uuid,
                  );
            } else {
              await mainLocalLog(
                'Skipped Category ${localCategories.uuid}, remote is newer ✅',
              );
            }
          }
        }

        await UpdatedCategoriesFunc()
            .clearUpdatedCategory();
        await mainLocalLog(
          'Unsynced updated Categories cleared',
        );
        await mainLocalLog(
          'Mounted, refreshing Categories ✅',
        );
        await getCategories(
          returnShopProvider().userShop()!.shopId!,
        );
      }
    } catch (e) {
      await mainLocalLog(
        'Batch Categories update failed ❌: $e',
      );
    }
  }

  //
  //
  //
  //
}
