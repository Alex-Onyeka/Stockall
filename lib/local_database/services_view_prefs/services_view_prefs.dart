import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

/// Remembers, per shop and on this device only, whether the Items/Services
/// and Receipts/Services switches were last on Services. Never synced.
///
/// - The items choice is shared by the Items page, the Add Item picker
///   and the desktop item pane.
/// - The sales choice is the Sales page's Receipts/Services switch.
///
/// An unset choice reads as Items/Receipts. With Services off for the
/// shop (or not on its plan) every getter returns false, but the stored
/// choice is kept for when Services is turned back on.
class ServicesViewPrefs extends ChangeNotifier {
  static final ServicesViewPrefs _instance =
      ServicesViewPrefs._internal();

  factory ServicesViewPrefs() => _instance;

  ServicesViewPrefs._internal();

  static const String boxName = 'servicesViewPrefsBoxStockall';
  static const int itemsOrReceipts = 0;
  static const int services = 1;

  Box<int>? _box;

  static String itemsKey(int shopId) => 'items_view_$shopId';
  static String salesKey(int shopId) => 'sales_view_$shopId';

  Future<void> init() async {
    try {
      _box = await openBoxSafely<int>(boxName);
    } catch (e, s) {
      await mainLocalLog(
        'Error Initializing Services View Prefs Box: ${e.toString()}',
        error: e,
        stackTrace: s,
      );
    }
  }

  bool _isServices(String key) {
    final box = _box;
    if (box == null || !box.isOpen) return false;
    return box.get(key, defaultValue: itemsOrReceipts) == services;
  }

  Future<void> _set(String key, bool showServices) async {
    if (_box == null || !_box!.isOpen) await init();
    await _box?.put(key, showServices ? services : itemsOrReceipts);
    notifyListeners();
  }

  // ------------------- Items / Services -------------------
  bool itemsShowsServices({
    required int shopId,
    required bool servicesOn,
  }) {
    return servicesOn && _isServices(itemsKey(shopId));
  }

  Future<void> setItemsShowsServices(int shopId, bool value) =>
      _set(itemsKey(shopId), value);

  // ------------------- Receipts / Services -------------------
  bool salesShowsServices({
    required int shopId,
    required bool servicesOn,
  }) {
    return servicesOn && _isServices(salesKey(shopId));
  }

  Future<void> setSalesShowsServices(int shopId, bool value) =>
      _set(salesKey(shopId), value);

  // ------------------- Current shop -------------------
  /// For the Add Item picker and the desktop item pane.
  bool itemsShowsServicesNow() => itemsShowsServices(
    shopId: shopId(),
    servicesOn: returnShopProvider().isServicesOn(),
  );

  /// For the Sales page.
  bool salesShowsServicesNow() => salesShowsServices(
    shopId: shopId(),
    servicesOn: returnShopProvider().isServicesOn(),
  );
}
