import 'dart:async';

import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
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
  int? _loadedShopId;
  Timer? _scheduleTimer;
  bool _evaluatingSchedules = false;

  List<BusinessSession> get sessions => List.unmodifiable(_sessions);

  TempShopClass? get _shop {
    try {
      return returnShopProvider().userShop();
    } catch (_) {
      return null;
    }
  }

  bool get isFeatureEnabled => _shop?.isBusinessSessionsEnabled ?? false;

  bool isRecordTypeControlled(String recordType) {
    final shop = _shop;
    if (shop == null) return false;
    return shop.isRecordTypeControlled(recordType);
  }

  /// Normalizes departmentUuid so Main Shop (null or empty) is consistent.
  String? _normDept(String? departmentUuid) {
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

  void clearSessions() {
    _sessions = [];
    _loadedShopId = null;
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
    isLoading = true;
    notifyListeners();

    // 1. Load offline cache immediately
    _sessions = BusinessSessionFunc().getSessions(shopId);
    _loadedShopId = shopId;
    notifyListeners();

    try {
      final online = await connectivity.isOnline();
      if (online) {
        await syncUnsyncedSessions();
        if (forceRefresh || _loadedShopId == shopId) {
          final rows = await supabase
              .from(tableName)
              .select()
              .eq('shop_id', shopId)
              .order('opened_at', ascending: false)
              .limit(300);

          final remote =
              (rows as List)
                  .map(
                    (e) => BusinessSession.fromJson(
                      Map<String, dynamic>.from(e as Map),
                    ),
                  )
                  .toList();

          // Merge any still-unsynced local sessions so nothing is lost
          final unsyncedIds =
              BusinessSessionFunc()
                  .getUnsynced()
                  .map((u) => u.session.uuid)
                  .toSet();
          final merged = <String, BusinessSession>{
            for (final s in remote) s.uuid: s,
          };
          for (final local in _sessions) {
            if (unsyncedIds.contains(local.uuid)) {
              merged[local.uuid] = local;
            }
          }
          _sessions = merged.values.toList()
            ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
          await BusinessSessionFunc().insertAllForShop(shopId, _sessions);
        }
      }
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
        final fullName = '${user.name} ${user.lastName}'.trim();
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

    final (userId, userName) = _currentActor();
    final now = openedAtOverride ?? DateTime.now();
    final session = BusinessSession(
      uuid: const Uuid().v4(),
      shopId: shopId,
      departmentUuid: normDept,
      departmentName:
          normDept == null ? 'Main Shop' : (departmentName ?? 'Department'),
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
        shop.effectiveBusinessOpenRule == BusinessOpenRule.autoImmediate) {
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
        departmentName: dept?.name ?? 'Main Shop',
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
    if (shop == null || shop.shopId == null || !shop.isBusinessSessionsEnabled) {
      return;
    }

    _evaluatingSchedules = true;
    try {
      final now = DateTime.now();

      // 1. Auto-close scheduled sessions
      if (shop.effectiveBusinessCloseRule == BusinessCloseRule.autoScheduled &&
          shop.autoCloseTimeString != null) {
        final closeTime = _parseTime(shop.autoCloseTimeString!);
        if (closeTime != null) {
          final mostRecentScheduledClose = _mostRecentOccurrence(now, closeTime);
          for (final session in List<BusinessSession>.from(openSessions)) {
            if (session.openedAt.isBefore(mostRecentScheduledClose)) {
              await closeSession(
                session: session,
                closeMode: BusinessCloseRule.autoScheduled,
                closedAtOverride: mostRecentScheduledClose,
                actorNameOverride: 'Auto (Scheduled)',
                actorIdOverride: null,
              );
            }
          }
        }
      }

      // 2. Auto-open scheduled sessions
      if (shop.effectiveBusinessOpenRule == BusinessOpenRule.autoScheduled &&
          shop.autoOpenTimeString != null) {
        final openTime = _parseTime(shop.autoOpenTimeString!);
        if (openTime != null) {
          final mostRecentScheduledOpen = _mostRecentOccurrence(now, openTime);

          // Determine target scopes: departments if managed, else Main Shop
          final List<(String?, String)> scopes = [];
          if (shop.manageDepartments == true) {
            try {
              final depts = returnDepartmentProvider().departments;
              if (depts.isNotEmpty) {
                for (final d in depts) {
                  scopes.add((d.uuid, d.name));
                }
              } else {
                scopes.add((null, 'Main Shop'));
              }
            } catch (_) {
              scopes.add((null, 'Main Shop'));
            }
          } else {
            scopes.add((null, 'Main Shop'));
          }

          for (final (deptUuid, deptName) in scopes) {
            final active = activeSessionForDepartment(deptUuid);
            if (active != null) continue;

            // Only auto-open if no session has already been opened at/after
            // the most recent scheduled open time (prevents re-opening if
            // a manager manually closed after today's auto-open).
            final alreadyOpenedSince = _sessions.any(
              (s) =>
                  _sameDept(s.departmentUuid, deptUuid) &&
                  !s.openedAt.isBefore(mostRecentScheduledOpen),
            );
            if (!alreadyOpenedSince) {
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
        }
      }
    } finally {
      _evaluatingSchedules = false;
    }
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
