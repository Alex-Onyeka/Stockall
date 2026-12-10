import 'package:flutter/widgets.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/shop/shop_func.dart';
import 'package:stockall/local_database/users/user_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/auth_service.dart';
// import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class UserProvider extends ChangeNotifier {
  //
  //
  //

  // final SupabaseClient _supabase = Supabase.instance.client;
  final AuthService _supabase = AuthService();

  static final UserProvider _instance = UserProvider._internal();
  factory UserProvider() => _instance;
  UserProvider._internal();

  List<TempUserClass> _users = [];
  List<TempUserClass> get usersMain => _users;

  void clearUsers() {
    usersMain.clear();
    _currentUser = null;
    _lastCurrentUserFetchedAt = null;
    mainLocalLog('📍📍📍Users Cleared');
    notifyListeners();
  }

  bool isLoading = false;

  Future<List<TempUserClass>> fetchUsersByShop(
    // BuildContext context,
  ) async {
    try {
      // final authUser = _supabase.currentUser;

      isLoading = true;
      bool isOnline = await ConnectivityProvider().isOnline();
      _users = UserFunc().getUsers();
      notifyListeners();
      if (isOnline) {
        final shopProvider = returnShopProvider();
        if (shopProvider.userShop() == null) {
          await shopProvider.getUserShops();
        }
        var employees = shopProvider.userShop()?.employees ?? [];
        final data = await _supabase.client
            .from('users')
            .select()
            .inFilter('user_id', employees);
        await mainLocalLog('Users Gotten from Supabase: ${data.length}');

        _users =
            data
                .map<TempUserClass>((json) => TempUserClass.fromJson(json))
                .toList();
        notifyListeners();
        await UserFunc().insertAllUsers(_users);
      } else {
        _users = UserFunc().getUsers();
        notifyListeners();
      }

      _users.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      notifyListeners();
      isLoading = false;
      return _users;
    } catch (e) {
      await mainLocalLog('Error Fetching Users: ${e.toString()}');
      isLoading = false;
      notifyListeners();
      return [];
    }
  }

  Future<List<TempUserClass>> fetchUsersByShopOffline(
    // BuildContext context,
  ) async {
    try {
      _users = UserFunc().getUsers();
      notifyListeners();

      _users.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      notifyListeners();
      isLoading = false;
      return _users;
    } catch (e) {
      await mainLocalLog('Error Fetching Users Offline: ${e.toString()}');
      return [];
    }
  }

  TempUserClass? _currentUser;
  TempUserClass? get currentUserMain => _currentUser;
  DateTime? _lastCurrentUserFetchedAt;

  Future<TempUserClass?> fetchCurrentUser(
    BuildContext context, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _lastCurrentUserFetchedAt != null &&
        DateTime.now().difference(_lastCurrentUserFetchedAt!) <
            const Duration(minutes: 2) &&
        _currentUser != null) {
      return _currentUser;
    }
    _currentUser = LoggedInUserFunc().getLoggedInUser()?.loggedInUser;
    bool isOnline = await ConnectivityProvider().isOnline();
    if (isOnline) {
      if (returnData().isSynced() == 0) {
        returnData(
          // ignore: use_build_context_synchronously
        ).syncData(context: context);
        final authUser = _supabase.currentUser;
        if (authUser == null) {
          _currentUser = null;
          await mainLocalLog('No User Found');
          return null;
        }
        final data =
            await _supabase.client
                .from('users')
                .select()
                .eq('user_id', authUser)
                .single();

        _currentUser = TempUserClass.fromJson(data);
        if (!_currentUser!.isActive) {
          await mainLocalLog('⚠️ Suspended staff account detected; signing out.');
          await _supabase.client.auth.signOut();
          await LoggedInUserFunc().logOut();
          _currentUser = null;
          _lastCurrentUserFetchedAt = null;
          return null;
        }
        // notifyListeners();
        await mainLocalLog('User Found: ${_currentUser?.name}');
        await UserFunc().insertUser(_currentUser!);
        await LoggedInUserFunc().insertLoggedInUser(
          LoggedInUser(loggedInUser: _currentUser),
        );
        _lastCurrentUserFetchedAt = DateTime.now();
      } else {
        final authUser = _supabase.currentUser;
        if (authUser == null) {
          _currentUser = null;
          await mainLocalLog('No User Found');
          return null;
        }
        final data =
            await _supabase.client
                .from('users')
                .select()
                .eq('user_id', authUser)
                .single();
        _currentUser = TempUserClass.fromJson(data);
        if (!_currentUser!.isActive) {
          await mainLocalLog('⚠️ Suspended staff account detected; signing out.');
          await _supabase.client.auth.signOut();
          await LoggedInUserFunc().logOut();
          _currentUser = null;
          _lastCurrentUserFetchedAt = null;
          return null;
        }
        await mainLocalLog('User Found: ${_currentUser?.name}');
        await UserFunc().insertUser(_currentUser!);
        await LoggedInUserFunc().insertLoggedInUser(
          LoggedInUser(loggedInUser: _currentUser),
        );
        _lastCurrentUserFetchedAt = DateTime.now();
      }
    } else {
      _currentUser = LoggedInUserFunc().getLoggedInUser()?.loggedInUser;
      await mainLocalLog('Current Logged In User: ${_currentUser?.name}');
    }

    notifyListeners();
    return _currentUser;
  }

  Future<TempUserClass?> fetchCurrentUserOffline() async {
    _currentUser = LoggedInUserFunc().getLoggedInUser()?.loggedInUser;
    await mainLocalLog('Current Logged In User: ${_currentUser?.name}');

    notifyListeners();
    return _currentUser;
  }

  Future<TempUserClass> fetchUserById(String userId) async {
    bool isOnline = await ConnectivityProvider().isOnline();
    if (isOnline) {
      final data =
          await _supabase.client
              .from('users')
              .select()
              .eq('user_id', userId)
              .single();

      var user = TempUserClass.fromJson(data);
      notifyListeners();
      return user;
    } else {
      return UserFunc().getUser(userId)!;
    }
  }

  Future<void> updatePasswordInSupabase({
    required String userId,
    required String newPassword,
  }) async {
    try {
      await _supabase.client
          .from('users')
          .update({'password': newPassword})
          .eq('user_id', userId);

      await mainLocalLog("✅ Password updated on Supabase");
    } catch (e) {
      await mainLocalLog("❌ Failed to update password: $e");
    }
  }

  Future<bool> updatePinInSupabase({
    required String userId,
    required String newPin,
    int? shopId,
  }) async {
    try {
      final isStaffTarget =
          (_currentUser?.userId == userId && _currentUser?.isStaffAccount == true) ||
          _users.any((u) => u.userId == userId && u.isStaffAccount) ||
          shopId != null;

      if (isStaffTarget) {
        final fnRes = await _supabase.client.functions.invoke(
          'manage-staff-account',
          body: {
            'action': 'change_pin',
            'target_user_id': userId,
            'new_pin': newPin.trim(),
            if (shopId != null) 'shop_id': shopId,
          },
        );
        final data = fnRes.data is Map<String, dynamic>
            ? fnRes.data as Map<String, dynamic>
            : <String, dynamic>{};
        if (fnRes.status != 200 || data['ok'] != true) {
          await mainLocalLog("❌ Failed to update staff PIN: ${data['error']}");
          return false;
        }
      } else {
        await _supabase.client
            .from('users')
            .update({'pin': newPin})
            .eq('user_id', userId);
      }

      if (_currentUser != null && _currentUser!.userId == userId) {
        _currentUser!.pin = newPin;
        await UserFunc().insertUser(_currentUser!);
        await LoggedInUserFunc().insertLoggedInUser(
          LoggedInUser(loggedInUser: _currentUser),
        );
      }
      final idx = _users.indexWhere((u) => u.userId == userId);
      if (idx != -1) {
        _users[idx].pin = newPin;
        await UserFunc().insertUser(_users[idx]);
      }
      _lastCurrentUserFetchedAt = null;
      notifyListeners();
      await mainLocalLog("✅ PIN updated on Supabase");
      return true;
    } catch (e) {
      await mainLocalLog("❌ Failed to update PIN: $e");
      return false;
    }
  }

  Future<TempUserClass?> fetchUserByEmailAndAuthId(
    String email,
    String userId,
  ) async {
    bool isOnline = await ConnectivityProvider().isOnline();
    if (isOnline) {
      try {
        final data =
            await _supabase.client
                .from('users')
                .select()
                .eq('email', email.toLowerCase())
                .eq('user_id', userId)
                .maybeSingle();

        if (data == null) {
          await mainLocalLog('User not found');
          return null;
        }

        var user = TempUserClass.fromJson(data);
        notifyListeners();
        await mainLocalLog('User found');
        return user;
      } catch (e) {
        return null;
      }
    } else {
      return UserFunc().getUserByEmailandPassword(userId, email);
    }
  }

  Future<TempUserClass> updateUser(
    TempUserClass user,
    BuildContext context,
  ) async {
    if (user.userId == null) {
      throw Exception('User ID is required for update.');
    }

    final updatedRows =
        await _supabase.client
            .from('users')
            .update({
              'name': user.name,
              'email': user.email,
              'phone': user.phone,
              'role': user.role,
              'password': user.password,
            })
            .eq('user_id', user.userId!)
            .select()
            .single();
    final updatedUser = TempUserClass.fromJson(updatedRows);

    await fetchUsersByShop();

    return updatedUser;
  }

  Future<int> updateStaffAccess({
    required TempUserClass user,
    required List<String> newAccess,
  }) async {
    try {
      final updatedAccess = newAccess.toSet().toList();

      await _supabase.client
          .from('users')
          .update({'access': updatedAccess})
          .eq('user_id', user.userId!);
      await fetchUsersByShop();
      return 1;
    } catch (e) {
      await mainLocalLog('Failed to update user access: ${e.toString()}');
      return 0;
    }
  }

  Future<int> updateStaffDepartments({
    required TempUserClass user,
    required List<String> newDepartments,
  }) async {
    try {
      final updatedDepartments = newDepartments.toSet().toList();

      await _supabase.client
          .from('users')
          .update({'department_uuids': updatedDepartments})
          .eq('user_id', user.userId!);
      await fetchUsersByShop();
      return 1;
    } catch (e) {
      await mainLocalLog('Failed to update user Departments: ${e.toString()}');
      return 0;
    }
  }

  Future<String?> updateEmployeeRole({
    required String userId,
    required String newRole,
    required String authUserId,
  }) async {
    try {
      // Check if authUserId is a valid UUID
      final isValidUuid = Uuid.parse(authUserId).isNotEmpty;
      if (!isValidUuid) {
        return '121';
      }

      // Check if auth user exists
      final authUserResponse =
          await _supabase.client
              .from('users')
              .select('user_id')
              .eq('user_id', userId)
              .maybeSingle();

      if (authUserResponse == null) {
        await mainLocalLog("Auth Response is Null");
        return '131';
      }

      // Proceed with updating the role
      await _supabase.client
          .from('users')
          .update({'role': newRole, 'auth_user_id': authUserId})
          .eq('user_id', userId);

      var user = usersMain.where((user) => user.userId == userId);
      if (user.isEmpty) {
        await mainLocalLog('User Not Found');
      } else {
        user.first.role = newRole;
      }

      if (newRole == 'Owner') {
        final response =
            await _supabase.client
                .from('shops')
                .select('employees')
                .eq('shop_id', returnShopProvider().userShop()?.shopId! ?? 0)
                .maybeSingle();

        if (response == null) {
          await mainLocalLog('Shop not found');
          return 'Shop not found';
        }

        List<String> currentEmployees = [];

        if (response['employees'] != null) {
          currentEmployees = List<String>.from(response['employees']);
        }

        if (currentEmployees.contains(userId)) {
          currentEmployees.remove(userId);
        } else {
          await mainLocalLog('Error Removing User Id From Shop Employees');
        }

        // Step 3: Update the shop's employees field
        final updateResponse = await _supabase.client
            .from('shops')
            .update({'employees': currentEmployees})
            .eq('shop_id', returnShopProvider().userShop()?.shopId! ?? 0);

        if (updateResponse != null) {
          await mainLocalLog('Failed to update shop: $updateResponse');
        } else {
          await mainLocalLog('Staff added successfully.');
        }
      }
      notifyListeners();
      await fetchUsersByShop();
      return null; // success
    } catch (e) {
      await mainLocalLog('❌❌ Error updating Staff role: $e');
      return 'Error: ${e.toString()}';
    }
  }

  Future<bool> deleteUser(String userId) async {
    try {
      await _supabase.client
          .from('users')
          .delete()
          .eq('user_id', userId);
      _users.removeWhere((u) => u.userId == userId);
      await UserFunc().insertAllUsers(_users);
      notifyListeners();
      await mainLocalLog('User Row Deleted Successfully');
      return true;
    } catch (e) {
      await mainLocalLog("User Row Deletiong Failed: ${e.toString()}");
      return false;
    }
  }

  /// Checks global username availability via `is_username_available` RPC.
  Future<bool> isUsernameAvailable(String username) async {
    final clean = username.trim().toLowerCase();
    if (clean.length < 3) return false;
    try {
      final res = await _supabase.client.rpc(
        'is_username_available',
        params: {'p_username': clean},
      );
      return res == true;
    } catch (e) {
      await mainLocalLog('Username availability check failed: $e');
      return false;
    }
  }

  /// Creates a PIN-authenticated staff account and adds them to [shopId].
  Future<({bool ok, String message, TempUserClass? user})> createStaffAccount({
    required int shopId,
    required String name,
    String? lastName,
    required String username,
    required String pin,
    required String role,
    String? phone,
    List<String> access = const [],
    List<String> departmentUuids = const [],
  }) async {
    try {
      final fnRes = await _supabase.client.functions.invoke(
        'create-staff-account',
        body: {
          'shop_id': shopId,
          'name': name.trim(),
          if (lastName != null && lastName.trim().isNotEmpty)
            'last_name': lastName.trim(),
          'username': username.trim().toLowerCase(),
          'pin': pin.trim(),
          'role': role,
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          'access': access,
          'department_uuids': departmentUuids,
        },
      );

      final data = fnRes.data is Map<String, dynamic>
          ? fnRes.data as Map<String, dynamic>
          : <String, dynamic>{};

      if (fnRes.status != 200 || data['ok'] != true || data['user'] == null) {
        return (
          ok: false,
          message:
              (data['error'] as String?) ??
              'Could not create staff account. Please try again.',
          user: null,
        );
      }

      final createdUser = TempUserClass.fromJson(
        data['user'] as Map<String, dynamic>,
      );

      final shopProvider = returnShopProvider();
      final shop = shopProvider.userShop();
      if (shop != null && createdUser.userId != null) {
        shop.employees ??= [];
        if (!shop.employees!.contains(createdUser.userId!)) {
          shop.employees!.add(createdUser.userId!);
          await ShopFunc().updateShop(shop);
        }
      }
      await fetchUsersByShop();
      notifyListeners();

      return (
        ok: true,
        message: 'Staff account created successfully.',
        user: createdUser,
      );
    } catch (e) {
      await mainLocalLog('❌ createStaffAccount error: $e');
      String msg = 'Could not create staff account. Please try again.';
      final errStr = e.toString();
      if (errStr.contains('already taken')) {
        msg = 'That username is already taken. Please choose another.';
      }
      return (ok: false, message: msg, user: null);
    }
  }

  /// Suspends or reactivates a staff account.
  Future<({bool ok, String message})> setStaffActive({
    required int shopId,
    required String targetUserId,
    required bool isActive,
  }) async {
    try {
      final fnRes = await _supabase.client.functions.invoke(
        'manage-staff-account',
        body: {
          'action': 'set_active',
          'shop_id': shopId,
          'target_user_id': targetUserId,
          'is_active': isActive,
        },
      );

      final data = fnRes.data is Map<String, dynamic>
          ? fnRes.data as Map<String, dynamic>
          : <String, dynamic>{};

      if (fnRes.status != 200 || data['ok'] != true) {
        return (
          ok: false,
          message:
              (data['error'] as String?) ?? 'Failed to update staff status.',
        );
      }

      final idx = _users.indexWhere((u) => u.userId == targetUserId);
      if (idx != -1) {
        _users[idx].isActive = isActive;
        await UserFunc().insertUser(_users[idx]);
      }
      notifyListeners();

      return (
        ok: true,
        message:
            isActive
                ? 'Staff account reactivated.'
                : 'Staff account suspended.',
      );
    } catch (e) {
      await mainLocalLog('❌ setStaffActive error: $e');
      return (ok: false, message: 'Failed to update staff status.');
    }
  }

  /// Removes a staff from the shop and deletes their PIN-only auth account.
  Future<({bool ok, String message})> deleteStaffAccount({
    required int shopId,
    required String targetUserId,
  }) async {
    try {
      final fnRes = await _supabase.client.functions.invoke(
        'manage-staff-account',
        body: {
          'action': 'delete_staff',
          'shop_id': shopId,
          'target_user_id': targetUserId,
        },
      );

      final data = fnRes.data is Map<String, dynamic>
          ? fnRes.data as Map<String, dynamic>
          : <String, dynamic>{};

      if (fnRes.status != 200 || data['ok'] != true) {
        return (
          ok: false,
          message:
              (data['error'] as String?) ?? 'Could not delete staff account.',
        );
      }

      final shopProvider = returnShopProvider();
      final shop = shopProvider.userShop();
      if (shop != null) {
        shop.employees?.remove(targetUserId);
        await ShopFunc().updateShop(shop);
      }
      _users.removeWhere((u) => u.userId == targetUserId);
      await UserFunc().insertAllUsers(_users);
      notifyListeners();

      return (ok: true, message: 'Staff removed successfully.');
    } catch (e) {
      await mainLocalLog('❌ deleteStaffAccount error: $e');
      return (ok: false, message: 'Could not delete staff account.');
    }
  }

  //
  //
  //
  //
}
