import 'package:hive/hive.dart';
import 'package:stockall/local_database/users/user_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Device-local configuration linking this POS/device to a specific shop
/// so PIN staff can pick their name on the login screen.
class EasyStaffLoginConfig {
  final String ownerEmail;
  final String ownerUserId;
  final int shopId;
  final String? shopName;

  const EasyStaffLoginConfig({
    required this.ownerEmail,
    required this.ownerUserId,
    required this.shopId,
    this.shopName,
  });

  Map<String, dynamic> toMap() => {
    'owner_email': ownerEmail,
    'owner_user_id': ownerUserId,
    'shop_id': shopId,
    'shop_name': shopName,
  };

  factory EasyStaffLoginConfig.fromMap(Map<dynamic, dynamic> map) {
    return EasyStaffLoginConfig(
      ownerEmail: (map['owner_email'] ?? '').toString(),
      ownerUserId: (map['owner_user_id'] ?? '').toString(),
      shopId: (map['shop_id'] as num).toInt(),
      shopName: map['shop_name']?.toString(),
    );
  }
}

/// Lightweight staff entry displayed in the Easy Staff Login list.
class EasyStaffItem {
  final String userId;
  final String name;
  final String? lastName;
  final String username;
  final String role;

  const EasyStaffItem({
    required this.userId,
    required this.name,
    this.lastName,
    required this.username,
    required this.role,
  });

  String get fullName {
    final first = name.trim();
    final last = (lastName ?? '').trim();
    if (last.isEmpty) return first;
    return '$first $last';
  }

  String get initials {
    final parts =
        fullName
            .split(RegExp(r'\s+'))
            .where((p) => p.isNotEmpty)
            .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toMap() => {
    'user_id': userId,
    'name': name,
    'last_name': lastName,
    'username': username,
    'role': role,
  };

  factory EasyStaffItem.fromMap(Map<dynamic, dynamic> map) {
    return EasyStaffItem(
      userId: (map['user_id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      lastName: map['last_name']?.toString(),
      username: (map['username'] ?? '').toString(),
      role: (map['role'] ?? '').toString(),
    );
  }
}

class EasyStaffLinkResult {
  final bool ok;
  final String message;
  final EasyStaffLoginConfig? config;

  const EasyStaffLinkResult({
    required this.ok,
    required this.message,
    this.config,
  });
}

class EasyStaffFetchResult {
  final bool ok;
  final List<EasyStaffItem> staffs;
  final String? shopName;
  final String? errorMessage;
  final bool fromCache;

  const EasyStaffFetchResult({
    required this.ok,
    required this.staffs,
    this.shopName,
    this.errorMessage,
    this.fromCache = false,
  });
}

class PinAttemptStatus {
  final bool isLocked;
  final int failedAttempts;
  final int remainingAttempts;
  final Duration? remainingLockout;

  const PinAttemptStatus({
    required this.isLocked,
    required this.failedAttempts,
    required this.remainingAttempts,
    this.remainingLockout,
  });
}

/// Manages device-local Easy Staff Login settings, PIN staff fetching,
/// and 5-attempt / 15-minute PIN lockout tracking.
class EasyStaffLoginService {
  static final EasyStaffLoginService _instance =
      EasyStaffLoginService._internal();
  factory EasyStaffLoginService() => _instance;
  EasyStaffLoginService._internal();

  static const String _boxName = 'easy_staff_login_box';
  static const String _configKey = 'config';
  static const String _cachedStaffsKey = 'cached_staffs';
  static const String _failedAttemptsKey = 'failed_pin_attempts';
  static const String _lockedUntilMsKey = 'pin_locked_until_ms';

  static const int maxPinAttempts = 5;
  static const Duration lockoutDuration = Duration(minutes: 15);

  Box<dynamic>? _box;

  Future<Box<dynamic>> _ensureBox() async {
    if (_box != null && _box!.isOpen) return _box!;
    if (Hive.isBoxOpen(_boxName)) {
      _box = Hive.box<dynamic>(_boxName);
      return _box!;
    }
    _box = await Hive.openBox<dynamic>(_boxName);
    return _box!;
  }

  /// Strips leading zeros from a Shop Code (e.g. "00232" -> 232).
  static int? parseShopCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final stripped = trimmed.replaceFirst(RegExp(r'^0+'), '');
    if (stripped.isEmpty) return null;
    final parsed = int.tryParse(stripped);
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  Future<EasyStaffLoginConfig?> getConfig() async {
    try {
      final box = await _ensureBox();
      final raw = box.get(_configKey);
      if (raw is Map) {
        final cfg = EasyStaffLoginConfig.fromMap(raw);
        if (cfg.ownerEmail.isNotEmpty &&
            cfg.ownerUserId.isNotEmpty &&
            cfg.shopId > 0) {
          return cfg;
        }
      }
    } catch (e) {
      await mainLocalLog('EasyStaffLoginService.getConfig error: $e');
    }
    return null;
  }

  Future<bool> isConfigured() async {
    return (await getConfig()) != null;
  }

  Future<void> clearConfig() async {
    final box = await _ensureBox();
    await box.delete(_configKey);
    await box.delete(_cachedStaffsKey);
  }

  /// Verifies the shop owner's [ownerEmail] and [rawShopCode] against
  /// Supabase (`users` + `shops`), then saves the link locally on this device.
  Future<EasyStaffLinkResult> linkShop({
    required String ownerEmail,
    required String rawShopCode,
  }) async {
    final cleanEmail = ownerEmail.trim().toLowerCase();
    final parsedShopId = parseShopCode(rawShopCode);

    if (cleanEmail.isEmpty) {
      return const EasyStaffLinkResult(
        ok: false,
        message: 'Please enter the official shop owner email.',
      );
    }
    if (parsedShopId == null) {
      return const EasyStaffLinkResult(
        ok: false,
        message:
            'Please enter a valid numeric Shop Code without leading zeros (e.g. 232).',
      );
    }

    final isOnline = await ConnectivityProvider().isOnline();
    if (!isOnline) {
      return const EasyStaffLinkResult(
        ok: false,
        message:
            'An internet connection is required to verify and link this shop.',
      );
    }

    try {
      final client = Supabase.instance.client;

      // 1. Find the shop owner's user_id by official email.
      final ownerRow =
          await client
              .from('users')
              .select('user_id, email')
              .ilike('email', cleanEmail)
              .maybeSingle();

      if (ownerRow == null || ownerRow['user_id'] == null) {
        return const EasyStaffLinkResult(
          ok: false,
          message:
              'No shop owner account was found with that email address.',
        );
      }

      final ownerUserId = ownerRow['user_id'].toString();

      // 2. Verify that the shop exists and belongs to that owner.
      final shopRow =
          await client
              .from('shops')
              .select('shop_id, user_id, name, employees')
              .eq('shop_id', parsedShopId)
              .eq('user_id', ownerUserId)
              .maybeSingle();

      if (shopRow == null) {
        return const EasyStaffLinkResult(
          ok: false,
          message:
              'No shop matched that Owner Email and Shop Code. Remember to remove any leading zeros from the Shop Code (e.g. 00232 → 232).',
        );
      }

      final config = EasyStaffLoginConfig(
        ownerEmail: cleanEmail,
        ownerUserId: ownerUserId,
        shopId: parsedShopId,
        shopName: shopRow['name']?.toString(),
      );

      final box = await _ensureBox();
      await box.put(_configKey, config.toMap());

      // Pre-fetch & cache PIN staffs so login screen is ready immediately.
      await fetchPinStaffs();

      return EasyStaffLinkResult(
        ok: true,
        message:
            'Easy Staff Login linked to ${config.shopName ?? 'Shop #$parsedShopId'}.',
        config: config,
      );
    } catch (e) {
      await mainLocalLog('EasyStaffLoginService.linkShop error: $e');
      return const EasyStaffLinkResult(
        ok: false,
        message:
            'Could not verify shop details right now. Please check your connection and try again.',
      );
    }
  }

  /// Fetches PIN-created staffs (`is_staff_account == true`, with username)
  /// belonging to the locally linked shop (`shop.user_id == ownerUserId`
  /// and `shop.shop_id == shopId`).
  Future<EasyStaffFetchResult> fetchPinStaffs() async {
    final config = await getConfig();
    if (config == null) {
      return const EasyStaffFetchResult(
        ok: false,
        staffs: [],
        errorMessage: 'Easy Staff Login is not configured on this device.',
      );
    }

    final isOnline = await ConnectivityProvider().isOnline();
    if (isOnline) {
      try {
        final client = Supabase.instance.client;
        final shopRow =
            await client
                .from('shops')
                .select('shop_id, user_id, name, employees')
                .eq('shop_id', config.shopId)
                .eq('user_id', config.ownerUserId)
                .maybeSingle();

        if (shopRow == null) {
          return EasyStaffFetchResult(
            ok: false,
            staffs: await _getCachedStaffs(),
            shopName: config.shopName,
            errorMessage:
                'Linked shop could not be found. Please check your Easy Staff Login settings.',
          );
        }

        final shopName = shopRow['name']?.toString() ?? config.shopName;
        if (shopName != config.shopName) {
          final updated = EasyStaffLoginConfig(
            ownerEmail: config.ownerEmail,
            ownerUserId: config.ownerUserId,
            shopId: config.shopId,
            shopName: shopName,
          );
          final box = await _ensureBox();
          await box.put(_configKey, updated.toMap());
        }

        final employeeIds =
            ((shopRow['employees'] as List<dynamic>?) ?? const [])
                .map((e) => e.toString())
                .where((id) => id.isNotEmpty)
                .toList();

        if (employeeIds.isEmpty) {
          await _saveCachedStaffs(const []);
          return EasyStaffFetchResult(
            ok: true,
            staffs: const [],
            shopName: shopName,
          );
        }

        final rows = await client
            .from('users')
            .select(
              'user_id, name, last_name, username, role, is_staff_account, is_active',
            )
            .inFilter('user_id', employeeIds)
            .eq('is_staff_account', true);

        final staffs = <EasyStaffItem>[];
        for (final raw in (rows as List<dynamic>)) {
          final map = Map<String, dynamic>.from(raw as Map);
          final isActive = map['is_active'] as bool? ?? true;
          final username = (map['username'] ?? '').toString().trim();
          if (!isActive || username.isEmpty) continue;
          staffs.add(
            EasyStaffItem(
              userId: (map['user_id'] ?? '').toString(),
              name: (map['name'] ?? '').toString(),
              lastName: map['last_name']?.toString(),
              username: username,
              role: (map['role'] ?? 'Staff').toString(),
            ),
          );
        }

        staffs.sort(
          (a, b) => a.fullName.toLowerCase().compareTo(
            b.fullName.toLowerCase(),
          ),
        );

        await _saveCachedStaffs(staffs);

        return EasyStaffFetchResult(
          ok: true,
          staffs: staffs,
          shopName: shopName,
        );
      } catch (e) {
        await mainLocalLog(
          'EasyStaffLoginService.fetchPinStaffs online error: $e',
        );
        final cached = await _getCachedStaffs();
        if (cached.isNotEmpty) {
          return EasyStaffFetchResult(
            ok: true,
            staffs: cached,
            shopName: config.shopName,
            fromCache: true,
          );
        }
        return EasyStaffFetchResult(
          ok: false,
          staffs: const [],
          shopName: config.shopName,
          errorMessage:
              'Failed to load staffs. Please check your internet connection and try again.',
        );
      }
    }

    // Offline fallback: use cached staff list, or Hive UserFunc cache.
    final cached = await _getCachedStaffs();
    if (cached.isNotEmpty) {
      return EasyStaffFetchResult(
        ok: true,
        staffs: cached,
        shopName: config.shopName,
        fromCache: true,
      );
    }

    try {
      final offlineUsers =
          UserFunc()
              .getUsers()
              .where(
                (u) =>
                    u.isStaffAccount &&
                    u.isActive &&
                    (u.username ?? '').trim().isNotEmpty,
              )
              .map(
                (u) => EasyStaffItem(
                  userId: u.userId ?? '',
                  name: u.name,
                  lastName: u.lastName,
                  username: u.username!.trim(),
                  role: u.role,
                ),
              )
              .toList()
            ..sort(
              (a, b) => a.fullName.toLowerCase().compareTo(
                b.fullName.toLowerCase(),
              ),
            );
      if (offlineUsers.isNotEmpty) {
        return EasyStaffFetchResult(
          ok: true,
          staffs: offlineUsers,
          shopName: config.shopName,
          fromCache: true,
        );
      }
    } catch (_) {}

    return EasyStaffFetchResult(
      ok: false,
      staffs: const [],
      shopName: config.shopName,
      errorMessage: 'No internet connection and no cached staffs on this device.',
    );
  }

  Future<void> _saveCachedStaffs(List<EasyStaffItem> staffs) async {
    final box = await _ensureBox();
    await box.put(
      _cachedStaffsKey,
      staffs.map((s) => s.toMap()).toList(),
    );
  }

  Future<List<EasyStaffItem>> _getCachedStaffs() async {
    try {
      final box = await _ensureBox();
      final raw = box.get(_cachedStaffsKey);
      if (raw is List) {
        return raw
            .whereType<Map>()
            .map((m) => EasyStaffItem.fromMap(m))
            .toList();
      }
    } catch (_) {}
    return const [];
  }

  // ---------------------------------------------------------------------------
  // PIN Login Rate Limiting (max 5 attempts, 15-minute lockout)
  // ---------------------------------------------------------------------------

  Future<PinAttemptStatus> getAttemptStatus() async {
    final box = await _ensureBox();
    final lockedUntilMs = box.get(_lockedUntilMsKey) as int?;
    final nowMs = DateTime.now().millisecondsSinceEpoch;

    if (lockedUntilMs != null) {
      if (lockedUntilMs > nowMs) {
        return PinAttemptStatus(
          isLocked: true,
          failedAttempts: maxPinAttempts,
          remainingAttempts: 0,
          remainingLockout: Duration(milliseconds: lockedUntilMs - nowMs),
        );
      } else {
        // Cooldown expired — reset attempts.
        await resetAttempts();
      }
    }

    final attempts = (box.get(_failedAttemptsKey) as int?) ?? 0;
    final remaining = (maxPinAttempts - attempts).clamp(0, maxPinAttempts);
    return PinAttemptStatus(
      isLocked: false,
      failedAttempts: attempts,
      remainingAttempts: remaining,
    );
  }

  Future<PinAttemptStatus> recordFailedAttempt() async {
    final current = await getAttemptStatus();
    if (current.isLocked) return current;

    final box = await _ensureBox();
    final nextAttempts = current.failedAttempts + 1;

    if (nextAttempts >= maxPinAttempts) {
      final lockedUntil = DateTime.now().add(lockoutDuration);
      await box.put(_failedAttemptsKey, maxPinAttempts);
      await box.put(_lockedUntilMsKey, lockedUntil.millisecondsSinceEpoch);
      return const PinAttemptStatus(
        isLocked: true,
        failedAttempts: maxPinAttempts,
        remainingAttempts: 0,
        remainingLockout: lockoutDuration,
      );
    }

    await box.put(_failedAttemptsKey, nextAttempts);
    return PinAttemptStatus(
      isLocked: false,
      failedAttempts: nextAttempts,
      remainingAttempts: maxPinAttempts - nextAttempts,
    );
  }

  Future<void> resetAttempts() async {
    final box = await _ensureBox();
    await box.delete(_failedAttemptsKey);
    await box.delete(_lockedUntilMsKey);
  }

  static String formatLockoutRemaining(Duration duration) {
    final totalSeconds = duration.inSeconds.clamp(0, 86400);
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    if (minutes > 0) {
      return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
    }
    return '${seconds}s';
  }
}
