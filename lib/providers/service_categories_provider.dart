import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_category_class.dart';
import 'package:stockall/classes/services/unsynced/created_service_category.dart';
import 'package:stockall/classes/services/unsynced/deleted_service_category.dart';
import 'package:stockall/classes/services/unsynced/updated_service_category.dart';
import 'package:stockall/local_database/service_categories/service_categories_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Service categories (separate from item categories, mirroring RoomCategoriesProvider).
class ServiceCategoriesProvider extends ChangeNotifier {
  static final ServiceCategoriesProvider _instance =
      ServiceCategoriesProvider._internal();
  factory ServiceCategoriesProvider() => _instance;
  ServiceCategoriesProvider._internal();

  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'service_categories';

  List<ServiceCategoryClass> categoriesMain = [];

  List<ServiceCategoryClass> categories() {
    return categoriesMain.where((cat) {
      return returnDepartmentProvider().matchesCurrentDepartment(
        departmentUuid: cat.departmentId,
        includeUnassignedWhenDeptSelected: true,
      );
    }).toList();
  }

  ServiceCategoryClass? categoryByUuid(String uuid) {
    for (final cat in categoriesMain) {
      if (cat.uuid == uuid) return cat;
    }
    return null;
  }

  void clearCategories() {
    categoriesMain.clear();
    notifyListeners();
  }

  Future<void> getCategoriesOffline() async {
    categoriesMain = ServiceCategoriesFunc().getAll();
    notifyListeners();
  }

  Future<void> fetchCategories({int? shopIdOverride}) async {
    final activeShopId = shopIdOverride ?? shopId();
    if (activeShopId == 0) return;
    final online = await connectivity.isOnline();
    if (!online) {
      await getCategoriesOffline();
      return;
    }
    try {
      final res = await supabase
          .from(tableName)
          .select()
          .eq('shop_id', activeShopId)
          .order('name', ascending: true);
      final fetched =
          (res as List)
              .whereType<Map>()
              .map(
                (m) =>
                    ServiceCategoryClass.fromJson(Map<String, dynamic>.from(m)),
              )
              .toList();

      final pendingCreates = {
        for (final c in CreatedServiceCategoriesFunc().getAll())
          c.category.uuid: c.category,
      };
      final pendingUpdates = {
        for (final u in UpdatedServiceCategoriesFunc().getAll())
          u.category.uuid: u.category,
      };
      final pendingDeletes = {
        for (final d in DeletedServiceCategoriesFunc().getAll()) d.categoryUuid,
      };

      final merged = <String, ServiceCategoryClass>{};
      for (final c in fetched) {
        if (pendingDeletes.contains(c.uuid)) continue;
        merged[c.uuid] = pendingUpdates[c.uuid] ?? c;
      }
      for (final entry in pendingCreates.entries) {
        if (!pendingDeletes.contains(entry.key)) {
          merged[entry.key] = pendingUpdates[entry.key] ?? entry.value;
        }
      }

      await ServiceCategoriesFunc().insertAll(merged.values.toList());
      categoriesMain = ServiceCategoriesFunc().getAll();
      notifyListeners();
    } catch (e) {
      await mainLocalLog('Error fetching service categories: $e');
      await getCategoriesOffline();
    }
  }

  Future<int> createCategory(ServiceCategoryClass category) async {
    try {
      category.createdAt ??= DateTime.now();
      category.updatedAt = DateTime.now();
      await ServiceCategoriesFunc().put(category);
      await CreatedServiceCategoriesFunc().put(
        CreatedServiceCategory(category: category),
      );
      await getCategoriesOffline();
      syncPending();
      return 1;
    } catch (e) {
      await mainLocalLog('Error creating service category: $e');
      return 0;
    }
  }

  Future<int> updateCategory(ServiceCategoryClass category) async {
    try {
      category.updatedAt = DateTime.now();
      await ServiceCategoriesFunc().put(category);
      if (CreatedServiceCategoriesFunc().contains(category.uuid)) {
        await CreatedServiceCategoriesFunc().put(
          CreatedServiceCategory(category: category),
        );
      } else {
        await UpdatedServiceCategoriesFunc().put(
          UpdatedServiceCategory(category: category),
        );
      }
      await getCategoriesOffline();
      syncPending();
      return 1;
    } catch (e) {
      await mainLocalLog('Error updating service category: $e');
      return 0;
    }
  }

  bool _syncing = false;

  Future<int> deleteCategory(ServiceCategoryClass category) async {
    try {
      await ServiceCategoriesFunc().delete(category.uuid);
      await UpdatedServiceCategoriesFunc().delete(category.uuid);
      if (CreatedServiceCategoriesFunc().contains(category.uuid)) {
        await CreatedServiceCategoriesFunc().delete(category.uuid);
      } else {
        await DeletedServiceCategoriesFunc().put(
          DeletedServiceCategory(
            categoryUuid: category.uuid,
            shopId: category.shopId,
          ),
        );
      }
      // Strip the deleted category UUID from any services referencing it so
      // no orphan category IDs remain.
      final svcProvider = returnServicesProvider();
      for (final svc in List.of(svcProvider.services)) {
        if (svc.categories?.contains(category.uuid) == true) {
          final updatedCats =
              svc.categories!.where((c) => c != category.uuid).toList();
          await svcProvider.updateService(
            svc.copyWith(categories: updatedCats),
          );
        }
      }
      await getCategoriesOffline();
      syncPending();
      return 1;
    } catch (e) {
      await mainLocalLog('Error deleting service category: $e');
      return 0;
    }
  }

  Future<void> syncPending() async {
    if (_syncing) return;
    _syncing = true;
    try {
      final online = await connectivity.isOnline();
      if (!online) return;

      for (final c in CreatedServiceCategoriesFunc().getAll()) {
        try {
          await supabase
              .from(tableName)
              .upsert(c.category.toJson(), onConflict: 'uuid');
          final latest = CreatedServiceCategoriesFunc().get(c.category.uuid);
          if (latest != null &&
              latest.category.updatedAt == c.category.updatedAt) {
            await CreatedServiceCategoriesFunc().delete(c.category.uuid);
          }
        } catch (e) {
          await mainLocalLog('Error syncing created service category: $e');
        }
      }

      for (final u in UpdatedServiceCategoriesFunc().getAll()) {
        try {
          await supabase
              .from(tableName)
              .upsert(u.category.toJson(), onConflict: 'uuid');
          final latest = UpdatedServiceCategoriesFunc().get(u.category.uuid);
          if (latest != null &&
              latest.category.updatedAt == u.category.updatedAt) {
            await UpdatedServiceCategoriesFunc().delete(u.category.uuid);
          }
        } catch (e) {
          await mainLocalLog('Error syncing updated service category: $e');
        }
      }

      for (final d in DeletedServiceCategoriesFunc().getAll()) {
        try {
          await supabase
              .from(tableName)
              .delete()
              .eq('uuid', d.categoryUuid)
              .eq('shop_id', d.shopId);
          await DeletedServiceCategoriesFunc().delete(d.categoryUuid);
        } catch (e) {
          await mainLocalLog('Error syncing deleted service category: $e');
        }
      }
    } finally {
      _syncing = false;
    }
  }
}
