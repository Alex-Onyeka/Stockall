import 'package:hive/hive.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/online_carts_provider.dart';

class CartFunc {
  static final CartFunc instance = CartFunc._internal();
  factory CartFunc() => instance;
  CartFunc._internal();
  late Box<TempMainCart> cartBox;
  final String cartBoxName = 'cartBoxStockall';

  Future<void> init() async {
    safeRegisterAdapter(TempMainCartAdapter());
    safeRegisterAdapter(TempCartAdapter());
    safeRegisterAdapter(TempCartItemAdapter());
    safeRegisterAdapter(PaymentEntryAdapter());
    safeRegisterAdapter(PaymentMethodAdapter());
    cartBox = await openBoxSafely<TempMainCart>(
      cartBoxName,
    );
    await mainLocalLog('MainCart Box Initialized');
  }

  List<TempMainCart> getMainCart() {
    try {
      List<TempMainCart> carts = cartBox.values.toList();
      return carts;
    } catch (e, s) {
      mainLocalLog(
        'Error reading main cart: $e',
        error: e,
        stackTrace: s,
      );
      return [];
    }
  }

  // Future<int> insertAllMainCart(
  //   List<TempMainCart> mainCart,
  // ) async {
  //   await clearMainCart();
  //   try {
  // 
  //         await cartBox.put(mainCart., mainCart);
  //       await mainLocalLog('Offline MainCarts Insert Success');
  //       return 1;
  //   } catch (e) {
  //     await mainLocalLog(
  //       'Offline MainCarts Insert Failed: ${e.toString()}',
  //     );
  //     return 0;
  //   }
  // }

  Future<int> createMainCart(TempMainCart mainCart) async {
    try {
      await cartBox.put(mainCart.mainCartId, mainCart);
      await mainLocalLog('Offline MainCart Created');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline MainCart Creation Failed: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> updateMainCart(TempMainCart mainCart) async {
    try {
      await cartBox.put(mainCart.mainCartId, mainCart);
      if (mainCart.bookingUuid == null &&
          !OnlineCartsProvider.suppressSync) {
        final online = OnlineCartsProvider();
        if (online.isFeatureEnabled) {
          final currentDept = returnDepartmentProvider().currentDepartment();
          for (final cart in mainCart.cartQueue) {
            if (cart.getCartItemsAll().isNotEmpty &&
                cart.departmentUuid == null &&
                currentDept != null) {
              cart.departmentUuid = currentDept.uuid;
              cart.departmentName = currentDept.name;
            }
            online.scheduleCartSync(cart);
          }
        }
      }
      await mainLocalLog('Offline MainCart Updated');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline MainCart Update Failed: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> deleteMainCart(String uuid) async {
    try {
      await cartBox.delete(uuid);
      await mainLocalLog('Offline MainCart Deleted');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Offline MainCart Delete Failed: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> clearMainCart() async {
    try {
      await cartBox.clear();
      await mainLocalLog('Offline MainCart Cleared');
      return 1;
    } catch (e) {
      await mainLocalLog(
        'MainCart Clear Failed: ${e.toString()}',
      );
      return 0;
    }
  }
}
