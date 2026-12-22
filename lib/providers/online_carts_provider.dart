import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:stockall/classes/online_cart/online_cart.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OnlineCartsProvider extends ChangeNotifier {
  static final OnlineCartsProvider _instance = OnlineCartsProvider._internal();
  factory OnlineCartsProvider() => _instance;
  OnlineCartsProvider._internal();

  static const String _cacheBoxName = 'onlineCartsCacheBoxStockall';
  static const String _upsertQueueBoxName = 'onlineCartsUpsertQueueBoxStockall';
  static const String _deleteQueueBoxName = 'onlineCartsDeleteQueueBoxStockall';
  static const String _knownRemoteBoxName = 'onlineCartsKnownRemoteBoxStockall';

  final SupabaseClient _supabase = Supabase.instance.client;
  final String tableName = 'online_carts';

  Box<String>? _cacheBox;
  Box<String>? _upsertBox;
  Box<String>? _deleteBox;
  Box<String>? _knownRemoteBox;

  List<OnlineCart> _onlineCarts = [];
  List<OnlineCart> get onlineCarts => List.unmodifiable(_onlineCarts);

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  static bool suppressSync = false;

  bool _isSyncing = false;
  // The sync in progress, so syncAllBeforeLeaving can wait for it.
  Future<void>? _syncInFlight;
  final Map<String, Timer> _debounceTimers = {};
  final Map<String, TempCart> _pendingDebouncedCarts = {};
  final Map<String, String> _lastKnownFingerprints = {};

  String _contentFingerprint(TempCart cart) {
    final json = cart.toJson()..remove('edited_by');
    return jsonEncode(json);
  }

  /// Stores a baseline fingerprint for [cart] when opened or fetched so
  /// simply viewing another staff's cart does not record the viewer as an editor.
  void rememberCartSnapshot(TempCart cart) {
    final cartId = cart.id;
    if (cartId == null || cartId.isEmpty) return;
    _lastKnownFingerprints[cartId] = _contentFingerprint(cart);
  }

  bool get hasUnsyncedOnlineCarts =>
      (_upsertBox?.isNotEmpty ?? false) ||
      (_deleteBox?.isNotEmpty ?? false) ||
      _pendingDebouncedCarts.isNotEmpty;

  /// Flushes any debounced online-cart saves immediately into Hive & syncs.
  Future<void> flushPendingDebounces() async {
    if (_pendingDebouncedCarts.isEmpty) return;
    final pending = Map<String, TempCart>.from(_pendingDebouncedCarts);
    for (final timer in _debounceTimers.values) {
      timer.cancel();
    }
    _debounceTimers.clear();
    _pendingDebouncedCarts.clear();
    for (final cart in pending.values) {
      await upsertCartOfflineFirst(cart);
    }
  }

  bool get isFeatureEnabled {
    final shop = returnShopProvider().userShop();
    if (shop == null || shop.shopId == null) return false;
    if (shop.manageOnlineCart != true) return false;
    return GeneralSettingsAuthAction().manageOnlineCartAction(context: null);
  }

  Future<void> _ensureBoxes() async {
    _cacheBox ??= await Hive.openBox<String>(_cacheBoxName);
    _upsertBox ??= await Hive.openBox<String>(_upsertQueueBoxName);
    _deleteBox ??= await Hive.openBox<String>(_deleteQueueBoxName);
    _knownRemoteBox ??= await Hive.openBox<String>(_knownRemoteBoxName);
  }

  Future<void> init() async {
    try {
      await _ensureBoxes();
      _loadFromLocalCache();
    } catch (e) {
      await mainLocalLog('Error initializing OnlineCartsProvider: $e');
    }
  }

  void _loadFromLocalCache() {
    if (_cacheBox == null) return;
    final list = <OnlineCart>[];
    for (final raw in _cacheBox!.values) {
      try {
        list.add(OnlineCart.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    _onlineCarts = list;
  }

  bool isKnownRemoteCart(String uuid) {
    return _knownRemoteBox?.containsKey(uuid) == true ||
        _onlineCarts.any((c) => c.uuid == uuid);
  }

  /// Schedules an offline-first upsert (or delete if emptied) for [cart].
  void scheduleCartSync(TempCart cart) {
    if (!isFeatureEnabled) return;
    final cartId = cart.id;
    if (cartId == null || cartId.isEmpty) return;
    // Booking carts and edit-mode carts stay local to avoid conflicts.
    if (cart.bookingUuid != null ||
        cart.isReceiptEdit ||
        cart.invoiceUuidEdit != null ||
        cart.orderUuidEdit != null) {
      return;
    }

    final fp = _contentFingerprint(cart);
    final prevFp = _lastKnownFingerprints[cartId];
    if (prevFp != null && prevFp == fp) {
      return;
    }
    if (prevFp != null && cart.getCartItemsAll().isNotEmpty) {
      final actor = returnUserProviderSingle().currentUserMain;
      final actorUuid = actor?.userId;
      if (actorUuid != null && actorUuid.isNotEmpty) {
        if (actorUuid != cart.staffId || cart.editedByList.isNotEmpty) {
          final actorName =
              '${actor!.name} ${actor.lastName ?? ''}'.trim();
          cart.recordEditor(
            staffUuid: actorUuid,
            staffName: actorName,
          );
        }
      }
    }
    _lastKnownFingerprints[cartId] = fp;

    _debounceTimers[cartId]?.cancel();
    _pendingDebouncedCarts[cartId] = cart;
    _debounceTimers[cartId] = Timer(const Duration(milliseconds: 1200), () async {
      _debounceTimers.remove(cartId);
      _pendingDebouncedCarts.remove(cartId);
      await upsertCartOfflineFirst(cart);
    });
  }

  Future<void> upsertCartOfflineFirst(TempCart cart) async {
    if (!isFeatureEnabled) return;
    final shopId = returnShopProvider().userShop()?.shopId;
    final cartId = cart.id;
    if (shopId == null || cartId == null || cartId.isEmpty) return;

    if (cart.getCartItemsAll().isEmpty) {
      if (isKnownRemoteCart(cartId) || _upsertBox?.containsKey(cartId) == true) {
        await enqueueDeleteCart(cartId);
      }
      return;
    }

    await _ensureBoxes();
    final onlineCart = OnlineCart.fromTempCart(cart, shopId: shopId);
    final encoded = jsonEncode(onlineCart.toJson());
    await _cacheBox!.put(cartId, encoded);
    await _upsertBox!.put(cartId, encoded);
    await _deleteBox!.delete(cartId);
    _loadFromLocalCache();
    notifyListeners();

    await syncPendingCarts();
  }

  Future<void> enqueueDeleteCart(String cartUuid) async {
    _debounceTimers[cartUuid]?.cancel();
    _debounceTimers.remove(cartUuid);
    _pendingDebouncedCarts.remove(cartUuid);
    await _ensureBoxes();
    await _cacheBox!.delete(cartUuid);
    await _upsertBox!.delete(cartUuid);
    await _deleteBox!.put(cartUuid, cartUuid);
    _loadFromLocalCache();
    notifyListeners();

    if (isFeatureEnabled) {
      await syncPendingCarts();
    }
  }

  bool _resyncRequested = false;

  Future<void> syncPendingCarts() async {
    if (!isFeatureEnabled) return;
    if (_isSyncing) {
      _resyncRequested = true;
      final running = _syncInFlight;
      if (running != null) await running;
      return;
    }
    _isSyncing = true;
    final done = Completer<void>();
    _syncInFlight = done.future;
    try {
      await _ensureBoxes();
      final isOnline = await ConnectivityProvider().isOnline();
      if (!isOnline) return;

      // 1. Process deletes
      final deleteIds = _deleteBox!.keys.cast<String>().toList();
      for (final uuid in deleteIds) {
        try {
          await _supabase.from(tableName).delete().eq('uuid', uuid);
          await _deleteBox!.delete(uuid);
          await _knownRemoteBox!.delete(uuid);
        } catch (e) {
          await mainLocalLog('Failed deleting online cart $uuid: $e');
        }
      }

      // 2. Process upserts
      final upsertEntries = _upsertBox!.toMap();
      for (final entry in upsertEntries.entries) {
        final uuid = entry.key as String;
        try {
          final map = jsonDecode(entry.value) as Map<String, dynamic>;
          await _supabase.from(tableName).upsert(map);
          await _upsertBox!.delete(uuid);
          await _knownRemoteBox!.put(uuid, uuid);
        } catch (e) {
          await mainLocalLog('Failed upserting online cart $uuid: $e');
        }
      }
    } finally {
      _isSyncing = false;
      _syncInFlight = null;
      done.complete();
      if (_resyncRequested) {
        _resyncRequested = false;
        await syncPendingCarts();
      }
    }
  }

  static const String unsyncedCartsTitle = 'Carts Not Synced';

  // [action]: what is blocked, e.g. 'logging out'.
  static String unsyncedCartsMessage(String action) =>
      'Some carts haven\'t synced yet. Connect to the internet and wait for them to sync before $action.';

  /// Before logout or a shop switch, which clear every cart on this device:
  /// saves debounced edits, waits for a sync already running, then syncs
  /// once more (nothing is sent while offline). True when no cart change
  /// is left queued.
  Future<bool> syncAllBeforeLeaving() async {
    await flushPendingDebounces();
    final running = _syncInFlight;
    if (running != null) await running;
    await syncPendingCarts();
    return !hasUnsyncedOnlineCarts;
  }

  /// Fetches all active (un-checked-out) online carts for [shopId] and reconciles
  /// any locally held carts that were already checked out on another device.
  Future<List<OnlineCart>> fetchOnlineCarts(int shopId) async {
    if (!isFeatureEnabled) return [];
    _isLoading = true;
    notifyListeners();
    try {
      await _ensureBoxes();
      await syncPendingCarts();

      final isOnline = await ConnectivityProvider().isOnline();
      if (!isOnline) {
        _loadFromLocalCache();
        return _onlineCarts;
      }

      final rows = await _supabase
          .from(tableName)
          .select()
          .eq('shop_id', shopId)
          .order('updated_at', ascending: false);

      final fetched =
          (rows as List)
              .map((r) => OnlineCart.fromJson(Map<String, dynamic>.from(r as Map)))
              .toList();

      final pendingUpserts = _upsertBox!.keys.cast<String>().toSet();
      final pendingDeletes = _deleteBox!.keys.cast<String>().toSet();
      final visibleFetched =
          fetched
              .where((c) => !pendingDeletes.contains(c.uuid))
              .toList();
      final serverIds = visibleFetched.map((c) => c.uuid).toSet();

      // Identify previously-synced local carts that no longer exist on the server
      // (meaning they were checked out or deleted on another device).
      final previouslyKnown = _knownRemoteBox!.keys.cast<String>().toSet();
      final checkedOutElsewhere =
          previouslyKnown
              .difference(serverIds)
              .difference(pendingUpserts)
              .difference(pendingDeletes);

      // Rebuild cache from fetched (excluding pending deletes) + still-pending local upserts
      await _cacheBox!.clear();
      for (final cart in visibleFetched) {
        await _cacheBox!.put(cart.uuid, jsonEncode(cart.toJson()));
        await _knownRemoteBox!.put(cart.uuid, cart.uuid);
      }
      for (final pendingUuid in pendingUpserts) {
        final raw = _upsertBox!.get(pendingUuid);
        if (raw != null) {
          await _cacheBox!.put(pendingUuid, raw);
        }
      }
      for (final removedUuid in checkedOutElsewhere) {
        await _knownRemoteBox!.delete(removedUuid);
      }

      _loadFromLocalCache();

      if (checkedOutElsewhere.isNotEmpty) {
        await returnSalesProvider().removeCheckedOutOnlineCarts(
          checkedOutElsewhere,
        );
      }

      return _onlineCarts;
    } catch (e) {
      await mainLocalLog('Failed fetching online carts: $e');
      _loadFromLocalCache();
      return _onlineCarts;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Checks online whether a known remote cart has already been checked out
  /// on another device before allowing checkout.
  Future<bool> isCartAlreadyCheckedOutRemotely(String cartUuid) async {
    if (!isFeatureEnabled) return false;
    if (!isKnownRemoteCart(cartUuid)) return false;
    final isOnline = await ConnectivityProvider().isOnline();
    if (!isOnline) return false;
    try {
      final row =
          await _supabase
              .from(tableName)
              .select('uuid')
              .eq('uuid', cartUuid)
              .maybeSingle();
      if (row == null) {
        await _ensureBoxes();
        await _cacheBox!.delete(cartUuid);
        await _knownRemoteBox!.delete(cartUuid);
        await _upsertBox!.delete(cartUuid);
        _loadFromLocalCache();
        notifyListeners();
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearAll() async {
    for (final t in _debounceTimers.values) {
      t.cancel();
    }
    _debounceTimers.clear();
    _pendingDebouncedCarts.clear();
    _lastKnownFingerprints.clear();
    _onlineCarts = [];
    await _cacheBox?.clear();
    await _upsertBox?.clear();
    await _deleteBox?.clear();
    await _knownRemoteBox?.clear();
    notifyListeners();
  }
}
