import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/local_database/products/unsync_funcs/quantity_update/quantity_update_func.dart';
// import 'package:stockall/local_database/products/unsync_funcs/sales_products/sales_product_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/created_products/created_product_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/deleted_products/deleted_products_func.dart';
import 'package:stockall/local_database/products/unsync_funcs/updated_products/updated_products_func.dart';
import 'package:stockall/main.dart';

class ProductsFunc {
  static final ProductsFunc instance =
      ProductsFunc._internal();
  factory ProductsFunc() => instance;
  ProductsFunc._internal();
  late Box<TempProductClass> productBox;
  final String productBoxName = 'productBoxStockall';
  Box? syncMetaBox;
  final String syncMetaBoxName =
      'productSyncMetaBoxStockall';

  Future<void> init() async {
    try {
      safeRegisterAdapter(TempProductClassAdapter());
      safeRegisterAdapter(ProductUnitsClassAdapter());
      safeRegisterAdapter(ProductPricesClassAdapter());
      productBox = await openBoxSafely<TempProductClass>(
        productBoxName,
      );
      syncMetaBox = await openBoxSafely(syncMetaBoxName);
      try {
        await CreatedProductFunc().init();
      } catch (e, s) {
        await mainLocalLog(
          'Error initializing CreatedProductFunc: $e',
          error: e,
          stackTrace: s,
        );
      }
      try {
        await DeletedProductsFunc().init();
      } catch (e, s) {
        await mainLocalLog(
          'Error initializing DeletedProductsFunc: $e',
          error: e,
          stackTrace: s,
        );
      }
      try {
        await UpdatedProductsFunc().init();
      } catch (e, s) {
        await mainLocalLog(
          'Error initializing UpdatedProductsFunc: $e',
          error: e,
          stackTrace: s,
        );
      }
      try {
        await QuantityUpdateFunc().init();
      } catch (e, s) {
        await mainLocalLog(
          'Error initializing QuantityUpdateFunc: $e',
          error: e,
          stackTrace: s,
        );
      }
      await mainLocalLog('Product Box Initialized');
    } catch (e, s) {
      await mainLocalLog(
        'Error Initializing Products Func: ${e.toString()}',
        error: e,
        stackTrace: s,
      );
    }
  }

  DateTime? getLastSyncTime() {
    try {
      final str = syncMetaBox?.get(
        'last_product_sync_time',
      );
      if (str != null && str is String) {
        return DateTime.tryParse(str);
      }
    } catch (e) {
      // ignore
    }
    return null;
  }

  Future<void> setLastSyncTime(DateTime time) async {
    try {
      if (syncMetaBox == null) {
        syncMetaBox = await openBoxSafely(syncMetaBoxName);
      }
      await syncMetaBox?.put(
        'last_product_sync_time',
        time.toUtc().toIso8601String(),
      );
    } catch (e) {
      // ignore
    }
  }

  Future<void> clearLastSyncTime() async {
    try {
      await syncMetaBox?.delete('last_product_sync_time');
    } catch (e) {
      // ignore
    }
  }

  DateTime? getLatestProductUpdatedAt() {
    try {
      DateTime? latest;
      for (final p in productBox.values) {
        if (p.updatedAt != null) {
          if (latest == null ||
              p.updatedAt!.isAfter(latest)) {
            latest = p.updatedAt;
          }
        }
      }
      return latest;
    } catch (e) {
      return null;
    }
  }

  Future<int> patchProducts(
    List<TempProductClass> products,
  ) async {
    try {
      for (var product in products) {
        await productBox.put(product.uuid, product);
      }
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline Products Patch Failed: ${e.toString()}',
      );
      return 0;
    }
  }

  List<TempProductClass> getProducts() {
    try {
      List<TempProductClass> products =
          productBox.values.toList();
      products.sort(
        (a, b) => a.name.toLowerCase().compareTo(
          b.name.toLowerCase(),
        ),
      );
      return products;
    } catch (e, s) {
      mainLocalLog(
        'Error reading products: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  TempProductClass? getSingleProduct({
    required String uuid,
  }) {
    try {
      List<TempProductClass> products =
          productBox.values
              .where((pro) => pro.uuid == uuid)
              .toList();
      if (products.isNotEmpty) {
        return products.first;
      } else {
        return null;
      }
    } catch (e, s) {
      mainLocalLog(
        'Error reading single product $uuid: $e',
        error: e,
        stackTrace: s,
      );
      return null;
    }
  }

  Future<int> insertAllProducts(
    List<TempProductClass> products,
  ) async {
    try {
      final deletedIds =
          DeletedProductsFunc()
              .getProductIds()
              .map((d) => d.productUuid)
              .toSet();
      final Map<String, TempProductClass> merged = {};
      for (var product in products) {
        final key = product.uuid;
        if (key != null && !deletedIds.contains(key)) {
          merged[key] = product;
        }
      }
      for (var created in CreatedProductFunc().getProducts()) {
        final key = created.product.uuid;
        if (key != null &&
            !deletedIds.contains(key) &&
            !merged.containsKey(key)) {
          merged[key] = created.product;
        }
      }
      for (var updated in UpdatedProductsFunc().getProducts()) {
        final key = updated.product.uuid;
        if (key != null &&
            !deletedIds.contains(key) &&
            !merged.containsKey(key)) {
          merged[key] = updated.product;
        }
      }
      await clearProducts();
      await productBox.putAll(merged);
      await mainLocalLog(
        "Offline Products inserted: ${merged.length}",
      );
      await mainLocalLog(getProducts().length.toString());
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline Products Insertion failed: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> createProduct(
    TempProductClass product,
  ) async {
    try {
      await productBox.put(product.uuid, product);
      await mainLocalLog(
        'Offline Product inserted Successfully',
      );

      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline Product Insertion Failed: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> updateProduct(
    TempProductClass product,
  ) async {
    try {
      product.updatedAt = DateTime.now();
      await productBox.put(product.uuid, product);
      await mainLocalLog(
        'Offline Product Update Successful',
      );
      return 1;
    } catch (e) {
      await mainLocalLog(
        '❌❌ Update Error: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> deleteProduct(String uuid) async {
    try {
      await productBox.delete(uuid);
      await mainLocalLog('Offline Product Deleted Success');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline Product Delete Failed: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> clearProducts() async {
    try {
      if (productBox.values.isNotEmpty) {
        await productBox.clear();
        await mainLocalLog('Offline Products Cleared');
      }
      await clearLastSyncTime();
      return 1;
    } catch (e) {
      await mainLocalLog(
        '❌❌ Offline Products Clear Error: ${e.toString()}',
      );
      return 0;
    }
  }

  bool isSynced() {
    if (CreatedProductFunc().getProducts().isEmpty &&
        UpdatedProductsFunc().getProducts().isEmpty &&
        DeletedProductsFunc().getProductIds().isEmpty &&
        QuantityUpdateFunc()
            .getQuantitiesUpdate()
            .isEmpty &&
        returnData().isSyncing == false) {
      return true;
    } else {
      return false;
    }
  }
}
