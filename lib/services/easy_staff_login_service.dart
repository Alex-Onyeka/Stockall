import 'package:hive/hive.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/main.dart';

/// Lightweight staff entry saved locally on this device for Easy Staff PIN Login.
class EasyStaffItem {
  final String userId;
  final String name;
  final String? lastName;
  final String username;
  final String role;
  final int? shopId;
  final String? shopName;

  const EasyStaffItem({
    required this.userId,
    required this.name,
    this.lastName,
    required this.username,
    required this.role,
    this.shopId,
    this.shopName,
  });

  factory EasyStaffItem.fromUser(
    TempUserClass user, {
    int? shopId,
    String? shopName,
  }) {
    return EasyStaffItem(
      userId: user.userId ?? '',
      name: user.name,
      lastName: user.lastName,
      username: (user.username ?? '').trim(),
      role: user.role,
      shopId: shopId,
      shopName: shopName,
    );
  }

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
    'shop_id': shopId,
    'shop_name': shopName,
  };

  factory EasyStaffItem.fromMap(Map<dynamic, dynamic> map) {
    return EasyStaffItem(
      userId: (map['user_id'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      lastName: map['last_name']?.toString(),
      username: (map['username'] ?? '').toString(),
      role: (map['role'] ?? '').toString(),
      shopId: (map['shop_id'] as num?)?.toInt(),
      shopName: map['shop_name']?.toString(),
    );
  }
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

/// Manages the device-local Easy Staff Login list (staffs explicitly added
/// from General Settings) and 5-attempt / 15-minute PIN lockout tracking.
class EasyStaffLoginService {
  static final EasyStaffLoginService _instance =
      EasyStaffLoginService._internal();
  factory EasyStaffLoginService() => _instance;
  EasyStaffLoginService._internal();

  static const String _boxName = 'easy_staff_login_box';
  static const String _savedStaffsKey = 'saved_staffs';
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

  static bool isPinCreatedStaff(TempUserClass user) {
    final username = (user.username ?? '').trim();
    if (username.isEmpty) return false;
    if (!user.isActive) return false;
    if (user.isStaffAccount) return true;
    return (user.email ?? '').trim().isEmpty;
  }

  /// Fetches all active username+PIN staffs in the currently active shop.
  Future<List<EasyStaffItem>> fetchCurrentShopPinStaffs() async {
    final shop = returnShopProvider().userShop();
    final users = await returnUserProviderSingle().fetchUsersByShop();
    final list =
        users
            .where(isPinCreatedStaff)
            .map(
              (u) => EasyStaffItem.fromUser(
                u,
                shopId: shop?.shopId,
                shopName: shop?.name,
              ),
            )
            .toList()
          ..sort(
            (a, b) => a.fullName.toLowerCase().compareTo(
              b.fullName.toLowerCase(),
            ),
          );
    return list;
  }

  /// Returns all staffs saved to the local Easy Staff Login list on this device.
  Future<List<EasyStaffItem>> getSavedStaffs() async {
    try {
      final box = await _ensureBox();
      final raw = box.get(_savedStaffsKey);
      if (raw is List) {
        final items =
            raw
                .whereType<Map>()
                .map((m) => EasyStaffItem.fromMap(m))
                .where((s) => s.username.trim().isNotEmpty)
                .toList()
              ..sort(
                (a, b) => a.fullName.toLowerCase().compareTo(
                  b.fullName.toLowerCase(),
                ),
              );
        return items;
      }
    } catch (e) {
      await mainLocalLog('EasyStaffLoginService.getSavedStaffs error: $e');
    }
    return const [];
  }

  Future<bool> isConfigured() async {
    return (await getSavedStaffs()).isNotEmpty;
  }

  /// Replaces the locally saved Easy Staff Login list.
  Future<void> saveStaffs(List<EasyStaffItem> staffs) async {
    final box = await _ensureBox();
    final uniqueByKey = <String, EasyStaffItem>{};
    for (final s in staffs) {
      final key =
          s.userId.isNotEmpty ? s.userId : s.username.trim().toLowerCase();
      uniqueByKey[key] = s;
    }
    final sorted =
        uniqueByKey.values.toList()..sort(
          (a, b) => a.fullName.toLowerCase().compareTo(
            b.fullName.toLowerCase(),
          ),
        );
    await box.put(_savedStaffsKey, sorted.map((s) => s.toMap()).toList());
  }

  Future<void> clearStaffs() async {
    final box = await _ensureBox();
    await box.delete(_savedStaffsKey);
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
