import 'package:hive/hive.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_orders/unsynced/updated/updated_orders.dart';
import 'package:stockall/main.dart';

class UpdatedOrdersFunc {
  static final UpdatedOrdersFunc instance =
      UpdatedOrdersFunc._internal();
  factory UpdatedOrdersFunc() => instance;
  UpdatedOrdersFunc._internal();

  Box<UpdatedOrders>? _updatedOrdersBox;
  final String updatedOrdersBoxName =
      'updatedOrdersBoxStockall';

  /// Initialize Hive box + adapter safely
  Future<void> init() async {
    // Check if adapter is already registered
    if (!Hive.isAdapterRegistered(
      UpdatedOrdersAdapter().typeId,
    )) {
      Hive.registerAdapter(UpdatedOrdersAdapter());
      await mainLocalLog(
        'Updated Orders Adapter registered ✅',
      );
    }

_updatedOrdersBox = await openBoxSafely<UpdatedOrders>(updatedOrdersBoxName);
  }

  /// Safe getter for the box
  Box<UpdatedOrders> get updatedOrdersBox {
    if (_updatedOrdersBox == null) {
      throw Exception(
        "Updated Orders Func not initialized. Call await updated Orders Func.instance.init() first.",
      );
    }
    return _updatedOrdersBox!;
  }

  List<UpdatedOrders> getOrderIds() {
    return updatedOrdersBox.values.toList();
  }

  Future<int> createUpdatedOrder(Orders order) async {
    try {
      final uuid = order.uuid;
      if (uuid != null && uuid.isNotEmpty) {
        await updatedOrdersBox.put(uuid, UpdatedOrders(order: order));
      } else {
        await updatedOrdersBox.add(UpdatedOrders(order: order));
      }
      await mainLocalLog(
        'Offline Updated Order inserted successfully ✅',
      );
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline Updated Order insertion failed ❌: $e',
      );
      return 0;
    }
  }

  Future<int> deleteUpdatedOrder(String uuid) async {
    try {
      await updatedOrdersBox.delete(uuid);
      final keysToDelete = <dynamic>[];
      for (final key in updatedOrdersBox.keys) {
        final val = updatedOrdersBox.get(key);
        if (val != null && val.order.uuid == uuid) {
          keysToDelete.add(key);
        }
      }
      for (final key in keysToDelete) {
        await updatedOrdersBox.delete(key);
      }
      await mainLocalLog('Updated Order Deleted');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Order Delete Failed: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> clearUpdatedOrders() async {
    try {
      await updatedOrdersBox.clear();
      await mainLocalLog('All updated Orders cleared ✅');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error while clearing updated Orders ❌: $e',
      );
      return 0;
    }
  }
}
