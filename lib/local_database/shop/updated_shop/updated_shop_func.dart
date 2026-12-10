import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_shop/unsynced/updated_shop.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class UpdatedShopFunc {
  static final UpdatedShopFunc instance =
      UpdatedShopFunc._internal();
  factory UpdatedShopFunc() => instance;
  UpdatedShopFunc._internal();

  Box<UpdatedShop>? _updatedShopBox;
  final String updatedShopBoxName =
      'updatedShopBoxStockall';

  /// Initialize Hive box + adapter safely
  Future<void> init() async {
    // Check if adapter is already registered
    if (!Hive.isAdapterRegistered(
      UpdatedShopAdapter().typeId,
    )) {
      Hive.registerAdapter(UpdatedShopAdapter());
      await mainLocalLog(
        'Updated Shop Adapter registered ✅',
      );
    }

    // Reuses the box if it is already open. A box that cannot be read
    // (e.g. shops saved by an adapter with a wrong field count) is wiped
    // and reopened empty.
    _updatedShopBox = await openBoxSafely<UpdatedShop>(
      updatedShopBoxName,
    );
    await mainLocalLog('Updated Shop Box opened ✅');
  }

  /// Safe getter for the box
  Box<UpdatedShop> get updatedShopBox {
    if (_updatedShopBox == null) {
      throw Exception(
        "Updated Shop Func not initialized. Call await updated Shop Func.instance.init() first.",
      );
    }
    return _updatedShopBox!;
  }

  List<UpdatedShop> getUpdatedShop() {
    return updatedShopBox.values.toList();
  }

  Future<int> createUpdatedShop(
    UpdatedShop updatedShop,
  ) async {
    try {
      updatedShop.shop.updatedAt = DateTime.now()
          .toUtc()
          .add(const Duration(hours: 1));
      await updatedShopBox.put(
        updatedShop.shop.shopId,
        updatedShop,
      );
      await mainLocalLog(
        'Offline updated Shop inserted successfully ✅',
      );
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline updated Shop insertion failed ❌: $e',
      );
      return 0;
    }
  }

  // Future<int> updateUpdatedShop(
  //   UpdatedShop updatedShop,
  // ) async {
  //   try {
  //     updatedShop.shop.updatedAt = DateTime.now()
  //         .toUtc()
  //         .add(const Duration(hours: 1));
  //     await updatedShopBox.put(
  //       updatedShop.shop.shopId,
  //       updatedShop,
  //     );
  //     await mainLocalLog('Offline updated Shop inserted successfully ✅');
  //     return 1;
  //   } catch (e) {
  //     await mainLocalLog('Offline updated Shop insertion failed ❌: $e');
  //     return 0;
  //   }
  // }

  Future<int> deleteUpdatedShop(int shopId) async {
    try {
      await mainLocalLog(
        updatedShopBox.containsKey(shopId).toString(),
      );
      await updatedShopBox.delete(shopId);
      await mainLocalLog('Updated Shop Deleted');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Shop Delete Failed: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> clearUpdatedShop() async {
    try {
      await updatedShopBox.clear();
      await mainLocalLog('All updated Shop cleared ✅');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error while clearing updated Shop ❌: $e',
      );
      return 0;
    }
  }
}
