import 'package:flutter/widgets.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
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
  }) async {
    try {
      await _supabase.client
          .from('users')
          .update({'pin': newPin})
          .eq('user_id', userId);

      if (_currentUser != null && _currentUser!.userId == userId) {
        _currentUser!.pin = newPin;
        await UserFunc().insertUser(_currentUser!);
        await LoggedInUserFunc().insertLoggedInUser(
          LoggedInUser(loggedInUser: _currentUser),
        );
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

  //
  //
  //
  //
}
