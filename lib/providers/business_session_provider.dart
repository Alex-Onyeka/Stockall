import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/local_database/business_session/business_session_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class BusinessSessionProvider extends ChangeNotifier {
  static final BusinessSessionProvider _instance =
      BusinessSessionProvider._internal();
  factory BusinessSessionProvider() => _instance;
  BusinessSessionProvider._internal();

  final SupabaseClient supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity = ConnectivityProvider();
  final String tableName = 'business_sessions';

  List<BusinessSession> _sessions = [];
  bool isLoading = false;
  Timer? _scheduleTimer;
  bool _evaluatingSchedules = false;
  int? _hasLoadedForShopId;
  DateTime? _lastLoadSessionsAt;

  List<BusinessSession> get sessions => List.unmodifiable(_sessions);

  TempShopClass? get _shop {
    try {
      return returnShopProvider().userShop();
    } catch (_) {
      return null;
    }
  }

  bool get isFeatureEnabled => _shop?.isBusinessSessionsEnabled ?? false;

  bool get isPerDepartmentSessions => _shop?.isPerDepartmentSessions ?? false;

  bool isRecordTypeControlled(String recordType) {
    final shop = _shop;
    if (shop == null) return false;
    return shop.isRecordTypeControlled(recordType);
  }

  /// Normalizes departmentUuid so Shop-Wide / Main Shop (null or empty) is consistent.
  String? _normDept(String? departmentUuid) {
    if (!isPerDepartmentSessions) return null;
    if (departmentUuid == null || departmentUuid.trim().isEmpty) {
      return null;
    }
    return departmentUuid;
  }

  bool _sameDept(String? a, String? b) => _normDept(a) == _normDept(b);

  /// Currently open session for [departmentUuid] (null = Main Shop).
  BusinessSession? activeSessionForDepartment(String? departmentUuid) {
    final norm = _normDept(departmentUuid);
    for (final s in _sessions) {
      if (_sameDept(s.departmentUuid, norm) && s.isOpen) {
        return s;
      }
    }
    return null;
  }

  /// Most recent closed session for [departmentUuid].
  BusinessSession? lastClosedSessionForDepartment(String? departmentUuid) {
    final norm = _normDept(departmentUuid);
    final closed =
        _sessions
            .where((s) => _sameDept(s.departmentUuid, norm) && s.isClosed)
            .toList();
    if (closed.isEmpty) return null;
    closed.sort(
      (a, b) =>
          (b.closedAt ?? b.openedAt).compareTo(a.closedAt ?? a.openedAt),
    );
    return closed.first;
  }

  /// Session that Dashboard / "Today" should display:
  /// - Active open session if one exists
  /// - Otherwise the most recently closed session
  BusinessSession? effectiveSessionForDashboard(String? departmentUuid) {
    return activeSessionForDepartment(departmentUuid) ??
        lastClosedSessionForDepartment(departmentUuid);
  }

  /// Whether a new record of [recordType] can be created in [departmentUuid].
  bool canCreateRecord(String recordType, String? departmentUuid) {
    if (!isRecordTypeControlled(recordType)) return true;
    return activeSessionForDepartment(departmentUuid) != null;
  }

  /// Returns the active session's UUID if [recordType] is governed by sessions,
  /// or null if governed by the standard calendar day.
  String? activeSessionUuidForNewRecord(
    String recordType,
    String? departmentUuid,
  ) {
    if (!isRecordTypeControlled(recordType)) return null;
    return activeSessionForDepartment(departmentUuid)?.uuid;
  }

  List<BusinessSession> get openSessions =>
      _sessions.where((s) => s.isOpen).toList();

  final Set<String> _fetchedDateKeys = {};
  int? _fetchedShopId;

  String _dateKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  bool _isRangeFetched(int shopId, DateTime start, DateTime end) {
    if (_fetchedShopId != shopId) return false;
    var cursor = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!cursor.isAfter(last)) {
      if (!_fetchedDateKeys.contains(_dateKey(cursor))) return false;
      cursor = cursor.add(const Duration(days: 1));
    }
    return true;
  }

  void _markRangeFetched(int shopId, DateTime start, DateTime end) {
    if (_fetchedShopId != shopId) {
      _fetchedDateKeys.clear();
      _fetchedShopId = shopId;
    }
    var cursor = DateTime(start.year, start.month, start.day);
    final last = DateTime(end.year, end.month, end.day);
    while (!cursor.isAfter(last)) {
      _fetchedDateKeys.add(_dateKey(cursor));
      cursor = cursor.add(const Duration(days: 1));
    }
  }

  void clearSessions() {
    _sessions = [];
    _fetchedDateKeys.clear();
    _fetchedShopId = null;
    _hasLoadedForShopId = null;
    _lastLoadSessionsAt = null;
    _scheduleTimer?.cancel();
    _scheduleTimer = null;
    notifyListeners();
  }

  void startScheduleMonitor() {
    _scheduleTimer?.cancel();
    _scheduleTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => evaluateSchedules(),
    );
  }

  Future<List<BusinessSession>> loadSessions(
    int shopId, {
    bool forceRefresh = false,
  }) async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final twoDaysAgo = todayStart.subtract(const Duration(days: 2));
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    isLoading = true;
    notifyListeners();

    // 1. Merge offline cache without clobbering newer in-memory state
    final cached = BusinessSessionFunc().getSessions(shopId);
    if (_sessions.isEmpty || _hasLoadedForShopId != shopId) {
      _sessions = cached;
    } else {
      _mergeRemoteSessions(shopId, cached);
    }
    notifyListeners();

    try {
      final online = await connectivity.isOnline();
      final recentlyFetched =
          !forceRefresh &&
          _hasLoadedForShopId == shopId &&
          _lastLoadSessionsAt != null &&
          now.difference(_lastLoadSessionsAt!).inSeconds < 30;
      if (online) {
        await syncUnsyncedSessions();
        if (!recentlyFetched) {
          // Fetch all currently open sessions + last 48h sessions (so yesterday's
          // closed sessions are available for dashboard & schedule checks)
          final openRows = await supabase
              .from(tableName)
              .select()
              .eq('shop_id', shopId)
              .eq('status', BusinessSessionStatus.open);

          final twoDaysAgoIso = twoDaysAgo.toUtc().toIso8601String();
          final recentRows = await supabase
              .from(tableName)
              .select()
              .eq('shop_id', shopId)
              .or('opened_at.gte.$twoDaysAgoIso,closed_at.gte.$twoDaysAgoIso')
              .order('opened_at', ascending: false);

          final remote = <BusinessSession>[
            ...(openRows as List).map(
              (e) => BusinessSession.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            ),
            ...(recentRows as List).map(
              (e) => BusinessSession.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            ),
          ];

          // Reconcile any locally cached open sessions missing from the
          // server's open/48h lists (e.g., closed >48h ago on another device).
          final remoteUuids = remote.map((s) => s.uuid).toSet();
          final pendingUuids =
              BusinessSessionFunc()
                  .getUnsynced()
                  .map((u) => u.session.uuid)
                  .toSet();
          final staleOpenUuids =
              _sessions
                  .where(
                    (s) =>
                        s.shopId == shopId &&
                        s.isOpen &&
                        !remoteUuids.contains(s.uuid) &&
                        !pendingUuids.contains(s.uuid),
                  )
                  .map((s) => s.uuid)
                  .toList();
          if (staleOpenUuids.isNotEmpty) {
            final reconciledRows = await supabase
                .from(tableName)
                .select()
                .eq('shop_id', shopId)
                .inFilter('uuid', staleOpenUuids);
            remote.addAll(
              (reconciledRows as List).map(
                (e) => BusinessSession.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              ),
            );
          }

          _mergeRemoteSessions(shopId, remote);
          _markRangeFetched(shopId, twoDaysAgo, todayEnd);
          _lastLoadSessionsAt = DateTime.now();
          await BusinessSessionFunc().insertAllForShop(shopId, _sessions);
        }
      }
      _hasLoadedForShopId = shopId;
    } catch (e, s) {
      await mainLocalLog(
        'Error loading business sessions: $e',
        error: e,
        stackTrace: s,
      );
    } finally {
      isLoading = false;
      notifyListeners();
    }

    startScheduleMonitor();
    await evaluateSchedules();
    return _sessions;
  }

  /// Fetches sessions for [startDate]..[endDate], using per-day cache so
  /// already-fetched dates do not re-query Supabase unless [forceRefresh] is true.
  Future<List<BusinessSession>> loadSessionsForDateRange(
    int shopId, {
    required DateTime startDate,
    required DateTime endDate,
    bool forceRefresh = false,
  }) async {
    final rangeStart = DateTime(startDate.year, startDate.month, startDate.day);
    final rangeEnd = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
      999,
    );

    if (!forceRefresh && _isRangeFetched(shopId, rangeStart, rangeEnd)) {
      return sessionsForDateRange(rangeStart, rangeEnd);
    }

    isLoading = true;
    notifyListeners();

    try {
      final online = await connectivity.isOnline();
      if (online) {
        await syncUnsyncedSessions();
        // Query 1 day prior to catch overnight sessions that closed within range
        final queryStart = rangeStart.subtract(const Duration(days: 1));
        final rows = await supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId)
            .gte('opened_at', queryStart.toUtc().toIso8601String())
            .lte('opened_at', rangeEnd.toUtc().toIso8601String())
            .order('opened_at', ascending: false);

        final remote =
            (rows as List)
                .map(
                  (e) => BusinessSession.fromJson(
                    Map<String, dynamic>.from(e as Map),
                  ),
                )
                .toList();
        _mergeRemoteSessions(shopId, remote);
        _markRangeFetched(shopId, rangeStart, rangeEnd);
        await BusinessSessionFunc().insertAllForShop(shopId, _sessions);
      }
    } catch (e, s) {
      await mainLocalLog(
        'Error loading sessions for range: $e',
        error: e,
        stackTrace: s,
      );
    } finally {
      isLoading = false;
      notifyListeners();
    }

    return sessionsForDateRange(rangeStart, rangeEnd);
  }

  void _mergeRemoteSessions(int shopId, List<BusinessSession> remote) {
    final unsyncedIds =
        BusinessSessionFunc()
            .getUnsynced()
            .map((u) => u.session.uuid)
            .toSet();
    final merged = <String, BusinessSession>{
      for (final existing in _sessions) existing.uuid: existing,
      for (final s in remote) s.uuid: s,
    };
    for (final local in _sessions) {
      if (unsyncedIds.contains(local.uuid)) {
        merged[local.uuid] = local;
      }
    }
    _sessions = merged.values.toList()
      ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
  }

  List<BusinessSession> sessionsForDateRange(
    DateTime startDate,
    DateTime endDate,
  ) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(
      endDate.year,
      endDate.month,
      endDate.day,
      23,
      59,
      59,
      999,
    );
    return _sessions.where((s) {
      final opened = s.openedAt.toLocal();
      final closed = s.closedAt?.toLocal();
      return !opened.isAfter(end) &&
          (closed == null || !closed.isBefore(start));
    }).toList();
  }

  Future<void> syncUnsyncedSessions() async {
    final online = await connectivity.isOnline();
    if (!online) return;
    final unsynced = BusinessSessionFunc().getUnsynced();
    for (final item in unsynced) {
      try {
        await supabase.from(tableName).upsert(item.session.toJson());
        await BusinessSessionFunc().removeUnsynced(item.session.uuid);
      } catch (e, s) {
        await mainLocalLog(
          'Failed syncing business session ${item.session.uuid}: $e',
          error: e,
          stackTrace: s,
        );
      }
    }
  }

  (String?, String) _currentActor() {
    try {
      final user = returnUserProviderSingle().currentUserMain;
      if (user != null) {
        final fullName = serviceStaffFullName(user.name, user.lastName);
        return (
          user.userId,
          fullName.isNotEmpty ? fullName : (user.email ?? 'Staff'),
        );
      }
    } catch (_) {}
    return (null, 'Staff');
  }

  Future<void> _persistSession(BusinessSession session) async {
    final idx = _sessions.indexWhere((s) => s.uuid == session.uuid);
    if (idx != -1) {
      _sessions[idx] = session;
    } else {
      _sessions.insert(0, session);
    }
    _sessions.sort((a, b) => b.openedAt.compareTo(a.openedAt));
    await BusinessSessionFunc().upsertSession(session);
    notifyListeners();

    final online = await connectivity.isOnline();
    if (online) {
      try {
        await supabase.from(tableName).upsert(session.toJson());
        await BusinessSessionFunc().removeUnsynced(session.uuid);
      } catch (e, s) {
        await mainLocalLog(
          'Queuing business session ${session.uuid} after remote error: $e',
          error: e,
          stackTrace: s,
        );
        await BusinessSessionFunc().queueUnsynced(session);
      }
    } else {
      await BusinessSessionFunc().queueUnsynced(session);
    }
  }

  Future<BusinessSession?> openSession({
    required int shopId,
    String? departmentUuid,
    String? departmentName,
    String openMode = BusinessOpenRule.manual,
    DateTime? openedAtOverride,
    String? actorNameOverride,
    String? actorIdOverride,
  }) async {
    final normDept = _normDept(departmentUuid);
    final existing = activeSessionForDepartment(normDept);
    if (existing != null) {
      return existing;
    }

    // Prevent multi-device duplicate open sessions when online
    try {
      if (await connectivity.isOnline()) {
        var query = supabase
            .from(tableName)
            .select()
            .eq('shop_id', shopId)
            .eq('status', BusinessSessionStatus.open);
        if (normDept == null) {
          query = query.isFilter('department_uuid', null);
        } else {
          query = query.eq('department_uuid', normDept);
        }
        final remoteOpen = await query.limit(1);
        if ((remoteOpen as List).isNotEmpty) {
          final remoteSession = BusinessSession.fromJson(
            Map<String, dynamic>.from(remoteOpen.first as Map),
          );
          _mergeRemoteSessions(shopId, [remoteSession]);
          await BusinessSessionFunc().insertAllForShop(shopId, [remoteSession]);
          notifyListeners();
          return remoteSession;
        }
      }
    } catch (_) {}

    final (userId, userName) = _currentActor();
    final now = openedAtOverride ?? DateTime.now();
    final session = BusinessSession(
      uuid: const Uuid().v4(),
      shopId: shopId,
      departmentUuid: normDept,
      departmentName: sessionScopeDisplayName(
        departmentUuid: normDept,
        departmentName: departmentName,
        manageDepartments: _shop?.manageDepartments,
      ),
      openedAt: now,
      openedByUserId: actorIdOverride ?? userId,
      openedByName: actorNameOverride ?? userName,
      status: BusinessSessionStatus.open,
      openMode: openMode,
      updatedAt: DateTime.now(),
    );

    await _persistSession(session);
    return session;
  }

  Future<BusinessSession?> closeSession({
    required BusinessSession session,
    String closeMode = BusinessCloseRule.manual,
    DateTime? closedAtOverride,
    String? actorNameOverride,
    String? actorIdOverride,
    bool allowAutoImmediateOpen = true,
  }) async {
    if (session.isClosed) return session;

    final (userId, userName) = _currentActor();
    final closedAt = closedAtOverride ?? DateTime.now();
    final closed = session.copyWith(
      closedAt: closedAt,
      closedByUserId: actorIdOverride ?? userId,
      closedByName: actorNameOverride ?? userName,
      status: BusinessSessionStatus.closed,
      closeMode: closeMode,
      updatedAt: DateTime.now(),
    );

    await _persistSession(closed);

    final shop = _shop;
    if (allowAutoImmediateOpen &&
        shop != null &&
        shop.isBusinessSessionsEnabled &&
        shop.effectiveOpenRuleFor(session.departmentUuid) ==
            BusinessOpenRule.autoImmediate) {
      await openSession(
        shopId: session.shopId,
        departmentUuid: session.departmentUuid,
        departmentName: session.departmentName,
        openMode: BusinessOpenRule.autoImmediate,
        openedAtOverride: closedAt.add(const Duration(seconds: 1)),
        actorNameOverride: 'Auto (Immediate)',
        actorIdOverride: userId,
      );
    }

    return closed;
  }

  Future<void> openMultipleDepartments({
    required int shopId,
    required List<DepartmentClass?> targets,
  }) async {
    for (final dept in targets) {
      await openSession(
        shopId: shopId,
        departmentUuid: dept?.uuid,
        departmentName: sessionScopeDisplayName(
          departmentUuid: dept?.uuid,
          departmentName: dept?.name,
          manageDepartments: _shop?.isPerDepartmentSessions,
        ),
        openMode: BusinessOpenRule.manual,
      );
    }
  }

  Future<void> closeMultipleDepartments({
    required List<BusinessSession> targets,
  }) async {
    for (final session in targets) {
      await closeSession(
        session: session,
        closeMode: BusinessCloseRule.manual,
      );
    }
  }

  /// Evaluates scheduled auto-close and auto-open rules against current time.
  Future<void> evaluateSchedules() async {
    if (_evaluatingSchedules) return;
    final shop = _shop;
    if (shop == null ||
        shop.shopId == null ||
        !shop.isBusinessSessionsEnabled ||
        _hasLoadedForShopId != shop.shopId) {
      return;
    }

    _evaluatingSchedules = true;
    try {
      final now = DateTime.now();

      // 1. Auto-close scheduled sessions (supports per-department overrides)
      for (final session in List<BusinessSession>.from(openSessions)) {
        if (shop.effectiveCloseRuleFor(session.departmentUuid) !=
            BusinessCloseRule.autoScheduled) {
          continue;
        }
        final closeRaw = shop.effectiveAutoCloseTimeFor(session.departmentUuid);
        if (closeRaw == null) continue;
        final closeTime = _parseTime(closeRaw);
        if (closeTime == null) continue;
        final mostRecentScheduledClose = _mostRecentOccurrence(now, closeTime);
        if (session.openedAt.isBefore(mostRecentScheduledClose)) {
          // Respect "Allow Closing with Unchecked-Out Carts" on auto-close:
          // defer closing while open carts exist for this scope.
          if (shop.allowCloseWithOpenCarts != true &&
              _hasLocalOpenCartsForScope(
                session.departmentUuid,
                perDepartment: shop.isPerDepartmentSessions,
              )) {
            continue;
          }
          await closeSession(
            session: session,
            closeMode: BusinessCloseRule.autoScheduled,
            closedAtOverride: now,
            actorNameOverride: 'Auto (Scheduled)',
            actorIdOverride: null,
          );
        }
      }

      // 2. Auto-open scheduled sessions (Shop-Wide/No Department + each department when per-dept)
      final List<(String?, String)> scopes = [
        (
          null,
          sessionScopeDisplayName(
            manageDepartments: shop.isPerDepartmentSessions,
          ),
        ),
      ];
      if (shop.isPerDepartmentSessions) {
        try {
          for (final d in returnDepartmentProvider().departments) {
            scopes.add((d.uuid, d.name));
          }
        } catch (_) {}
      }

      for (final (deptUuid, deptName) in scopes) {
        if (shop.effectiveOpenRuleFor(deptUuid) !=
            BusinessOpenRule.autoScheduled) {
          continue;
        }
        final openRaw = shop.effectiveAutoOpenTimeFor(deptUuid);
        if (openRaw == null) continue;
        final openTime = _parseTime(openRaw);
        if (openTime == null) continue;
        final mostRecentScheduledOpen = _mostRecentOccurrence(now, openTime);

        // If auto-close is also scheduled and has already passed since
        // mostRecentScheduledOpen, do not fabricate a backdated session.
        if (shop.effectiveCloseRuleFor(deptUuid) ==
            BusinessCloseRule.autoScheduled) {
          final closeRaw = shop.effectiveAutoCloseTimeFor(deptUuid);
          final closeTime = closeRaw != null ? _parseTime(closeRaw) : null;
          if (closeTime != null) {
            final mostRecentScheduledClose = _mostRecentOccurrence(
              now,
              closeTime,
            );
            if (!mostRecentScheduledClose.isBefore(mostRecentScheduledOpen)) {
              continue;
            }
          }
        }

        final active = activeSessionForDepartment(deptUuid);
        if (active != null) continue;

        // Only auto-open if no session for this scope has already been
        // opened or closed at/after the most recent scheduled open time
        // (prevents re-opening after an early shift was manually closed).
        final alreadyHandledSince = _sessions.any(
          (s) =>
              _sameDept(s.departmentUuid, deptUuid) &&
              (!s.openedAt.toLocal().isBefore(mostRecentScheduledOpen) ||
                  (s.closedAt != null &&
                      !s.closedAt!.toLocal().isBefore(
                        mostRecentScheduledOpen,
                      ))),
        );
        if (!alreadyHandledSince) {
          await openSession(
            shopId: shop.shopId!,
            departmentUuid: deptUuid,
            departmentName: deptName,
            openMode: BusinessOpenRule.autoScheduled,
            openedAtOverride: mostRecentScheduledOpen,
            actorNameOverride: 'Auto (Scheduled)',
            actorIdOverride: null,
          );
        }
      }
    } finally {
      _evaluatingSchedules = false;
    }
  }

  bool _hasLocalOpenCartsForScope(
    String? sessionDeptUuid, {
    required bool perDepartment,
  }) {
    try {
      final sales = returnSalesProvider();
      bool matchesDept(String? cartDept) {
        if (!perDepartment) return true;
        final a = (sessionDeptUuid ?? '').trim();
        final b = (cartDept ?? '').trim();
        return a == b;
      }

      for (final mc in sales.mainCartQueue) {
        for (final c in mc.cartQueue) {
          if (c.cartItems.isNotEmpty && matchesDept(c.departmentUuid)) {
            return true;
          }
        }
      }
      for (final mc in sales.bookingMainCarts) {
        for (final c in mc.cartQueue) {
          if (c.cartItems.isNotEmpty && matchesDept(c.departmentUuid)) {
            return true;
          }
        }
      }
    } catch (_) {}
    return false;
  }

  TimeOfDay? _parseTime(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return TimeOfDay(hour: h, minute: m);
  }

  DateTime _mostRecentOccurrence(DateTime now, TimeOfDay tod) {
    final todayOcc = DateTime(
      now.year,
      now.month,
      now.day,
      tod.hour,
      tod.minute,
    );
    if (!now.isBefore(todayOcc)) {
      return todayOcc;
    }
    return todayOcc.subtract(const Duration(days: 1));
  }
}
