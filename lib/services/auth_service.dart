import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/pages/sales/make_sales/page1/make_sales_page.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/shop_current/current_shop_func.dart';
import 'package:stockall/local_database/users/user_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/authentication/auth_screens/auth_screens_page.dart';
import 'package:stockall/pages/authentication/login/login_page.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/nav_provider.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AuthResult {
  final bool ok;
  final String code;
  final String message;
  final String? userId;

  const AuthResult({
    required this.ok,
    required this.code,
    this.message = '',
    this.userId,
  });
}

class AuthService extends ChangeNotifier {
  bool isLoading = false;
  bool isSuccessLoading = false;
  void toggleIsLoading(bool value) {
    isLoading = value;
    notifyListeners();
  }

  final SupabaseClient _client = Supabase.instance.client;

  Stream<AuthState> get authStateChanges =>
      _client.auth.onAuthStateChange;

  SupabaseClient get client => _client;

  Future<AuthResult> signUpWithResult({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    try {
      final account =
          await client
              .from('users')
              .select('user_id')
              .eq('email', cleanEmail)
              .maybeSingle();
      if (account != null) {
        return const AuthResult(
          ok: false,
          code: 'exists',
          message:
              'This email is already associated with an existing account. Please log in instead.',
        );
      }

      final signUpRes = await _client.auth.signUp(
        email: cleanEmail,
        password: password,
      );

      final user = signUpRes.user;
      final userId = user?.id;

      if (userId == null) {
        await mainLocalLog('Failed to sign up user.');
        return const AuthResult(
          ok: false,
          code: 'signup_failed',
          message: 'Failed to create user account. Please try again.',
        );
      }

      // Supabase returns a user with empty identities when the email already
      // exists in auth.users (e.g. an abandoned unconfirmed signup).
      if (user?.identities != null && user!.identities!.isEmpty) {
        try {
          await _client.auth.resend(
            type: OtpType.signup,
            email: cleanEmail,
          );
          return AuthResult(
            ok: true,
            code: 'unconfirmed_resent',
            userId: userId,
            message:
                'A verification code has been resent to your email.',
          );
        } catch (_) {
          return const AuthResult(
            ok: false,
            code: 'exists',
            message:
                'This email is already registered. Please log in to continue.',
          );
        }
      }

      return AuthResult(
        ok: true,
        code: 'ok',
        userId: userId,
      );
    } on AuthException catch (e) {
      await mainLocalLog('AuthException Creating User Account: ${e.message}');
      final msg = e.message.toLowerCase();
      if (e.statusCode == '422' || msg.contains('already registered')) {
        try {
          await _client.auth.resend(
            type: OtpType.signup,
            email: cleanEmail,
          );
          return const AuthResult(
            ok: false,
            code: 'unconfirmed_exists',
            message:
                'This email was already registered but not verified. A new verification code has been sent — please check your email or try logging in.',
          );
        } catch (_) {
          return const AuthResult(
            ok: false,
            code: 'exists',
            message:
                'User already exists. Please use a different email, or try to login.',
          );
        }
      }
      if (e.statusCode == null) {
        return const AuthResult(
          ok: false,
          code: 'network',
          message:
              'No internet connection. Please check your network and try again.',
        );
      }
      return AuthResult(
        ok: false,
        code: e.statusCode ?? 'auth_error',
        message: e.message.isNotEmpty
            ? e.message
            : 'An error occurred. Please try again later.',
      );
    } on SocketException catch (_) {
      return const AuthResult(
        ok: false,
        code: 'network',
        message:
            'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      await mainLocalLog('Error Creating User Account: ${e.toString()}');
      return const AuthResult(
        ok: false,
        code: 'unknown',
        message:
            'An error occurred while creating your account. Please try again.',
      );
    }
  }

  Future<String?> signUpAndCreateUser({
    required BuildContext context,
    required String email,
    required String password,
  }) async {
    final res = await signUpWithResult(email: email, password: password);
    if (res.ok) {
      if (context.mounted) {
        returnNavProvider(context, listen: false).offLoading();
      }
      return res.userId;
    }
    if (res.code == 'exists') return 'exists';
    if (context.mounted) {
      showDialog(
        context: context,
        builder: (context) {
          return InfoAlert(
            theme: returnTheme(context),
            message: res.message,
            title: 'An Error Occurred',
          );
        },
      );
    }
    return null;
  }

  Future<AuthResult> resendVerificationLinkWithResult(
    String email,
  ) async {
    try {
      await _client.auth.resend(
        type: OtpType.signup,
        email: email.trim().toLowerCase(),
      );
      await mainLocalLog('Success');
      return const AuthResult(ok: true, code: 'ok');
    } on AuthException catch (e) {
      await mainLocalLog('Error: ${e.message}');
      return AuthResult(
        ok: false,
        code: e.statusCode ?? 'auth_error',
        message: e.message.isNotEmpty
            ? e.message
            : 'Could not resend verification code. Please try again.',
      );
    } on SocketException catch (_) {
      return const AuthResult(
        ok: false,
        code: 'network',
        message:
            'No internet connection. Please check your network and try again.',
      );
    } catch (e) {
      await mainLocalLog('Error: ${e.toString()}');
      return const AuthResult(
        ok: false,
        code: 'unknown',
        message: 'Could not resend verification code. Please try again.',
      );
    }
  }

  Future<void> resendVerificationLink(
    String email,
    String password,
  ) async {
    await resendVerificationLinkWithResult(email);
  }

  Future<AuthResult> verifyOtpWithResult({
    required String otp,
    required TempUserClass user,
    required BuildContext context,
    required String userId,
    String? newEmail,
  }) async {
    try {
      final cleanEmail = (newEmail ?? user.email ?? '').trim().toLowerCase();
      await _client.auth.verifyOTP(
        type:
            newEmail == null
                ? OtpType.signup
                : OtpType.emailChange,
        email: cleanEmail,
        token: otp.trim(),
      );

      // Build user row
      final userRow = TempUserClass(
        userId: userId,
        createdAt: user.createdAt,
        name: user.name,
        lastName: user.lastName,
        email: cleanEmail,
        pin: user.pin,
        phone: user.phone,
        role: user.role,
        authUserId: userId,
        password: user.password,
        departmentUuids: [],
        access: user.access,
      );

      if (newEmail == null) {
        // Insert into Supabase
        await _client
            .from('users')
            .upsert(userRow.toJson());
      } else {
        await _client
            .from('users')
            .update({'email': newEmail.trim().toLowerCase()})
            .eq('user_id', userId);
      }

      if (context.mounted) {
        returnNavProvider(context, listen: false).verify();
      }
      await mainLocalLog(
        newEmail != null
            ? 'Email Changed Successfully'
            : 'Email Verified Successfully',
      );
      return AuthResult(ok: true, code: 'ok', userId: userId);
    } on AuthException catch (e) {
      await mainLocalLog('OTP AuthException: ${e.message}');
      final msg = e.message.toLowerCase();
      final isInvalidOtp =
          msg.contains('expired') ||
          msg.contains('invalid') ||
          msg.contains('token') ||
          e.statusCode == '400' ||
          e.statusCode == '401' ||
          e.statusCode == '403';
      return AuthResult(
        ok: false,
        code: isInvalidOtp ? 'invalid_otp' : (e.statusCode ?? 'auth_error'),
        message:
            isInvalidOtp
                ? 'The PIN you entered is incorrect or expired. Please request a new code and try again.'
                : (e.message.isNotEmpty
                    ? e.message
                    : 'Verification failed. Please try again.'),
      );
    } on SocketException catch (_) {
      return const AuthResult(
        ok: false,
        code: 'network',
        message:
            'No internet connection. Please check your network and try again.',
      );
    } on PostgrestException catch (e) {
      await mainLocalLog('OTP PostgrestException: ${e.message}');
      return const AuthResult(
        ok: false,
        code: 'database',
        message:
            'Your email was verified, but saving your profile failed. Please try logging in or contact support.',
      );
    } catch (e) {
      await mainLocalLog('Error: ${e.toString()}');
      return const AuthResult(
        ok: false,
        code: 'unknown',
        message: 'Verification failed. Please try again.',
      );
    }
  }

  Future<int> verifyOtp({
    required String otp,
    required TempUserClass user,
    required BuildContext context,
    required String userId,
    String? newEmail,
  }) async {
    final res = await verifyOtpWithResult(
      otp: otp,
      user: user,
      context: context,
      userId: userId,
      newEmail: newEmail,
    );
    return res.ok ? 1 : 0;
  }

  bool checkEmailVerified() {
    // await Supabase.instance.client.auth.refreshSession();

    final user = Supabase.instance.client.auth.currentUser;

    return user?.emailConfirmedAt != null;
  }

  Future<void> sendEmailResetOtp(String emaill) async {
    try {
      await Supabase.instance.client.auth.updateUser(
        UserAttributes(email: emaill),
      );
      await mainLocalLog('Email reset OTP sent.');
    } catch (e) {
      await mainLocalLog('Error sending OTP to email: $e');
    }
  }

  Future<void> resendEmailChangeVerificationOTP(
    String email,
  ) async {
    try {
      await _client.auth.resend(
        type: OtpType.emailChange,
        email: email,
        // emailRedirectTo:
        //     "https://www.stockallapp.com/#/check-verification",
      );
      await mainLocalLog('Email Change OTP Resent Success');
    } catch (e) {
      await mainLocalLog('Error: ${e.toString()}');
    }
  }

  Future<AuthResult> signInWithResult(
    String email,
    String password,
  ) async {
    final cleanEmail = email.trim().toLowerCase();
    final navProvider = NavProvider();

    Future<AuthResult> tryOfflineSignIn({
      String? networkErrorMessage,
    }) async {
      try {
        TempUserClass? user = UserFunc().offlineLoginByEmailandPassword(
          password,
          cleanEmail,
        );
        await mainLocalLog(user?.name);

        if (user != null) {
          await mainLocalLog('Offline User Found');
          await LoggedInUserFunc().insertLoggedInUser(
            LoggedInUser(loggedInUser: user),
          );
          await mainLocalLog('Offline User Logged In');
          navProvider.verify();
          navProvider.offLoading();
          return AuthResult(ok: true, code: 'ok', userId: user.userId);
        } else {
          await mainLocalLog('Offline User Not Found');
          return AuthResult(
            ok: false,
            code: 'offline_not_found',
            message:
                networkErrorMessage ??
                'No internet connection, and no matching offline account was found on this device.',
          );
        }
      } catch (e) {
        await mainLocalLog('❌❌Offline Login Error: ${e.toString()}');
        return const AuthResult(
          ok: false,
          code: 'offline_error',
          message: 'Offline login failed. Please try again.',
        );
      }
    }

    // Always attempt online sign-in directly (do not block on connectivity_plus,
    // which can report false negatives on Windows) and fall back to offline
    // login only when a network/timeout error actually occurs.
    try {
      final authResponse = await _client.auth
          .signInWithPassword(
            email: cleanEmail,
            password: password,
          )
          .timeout(const Duration(seconds: 15));

      ConnectivityProvider().checkConnection(true);

      final user = authResponse.user;
      if (user == null) {
        return const AuthResult(
          ok: false,
          code: 'no_user',
          message: 'No user returned from sign-in.',
        );
      }

      final userId = user.id;

      final response =
          await _client
              .from('users')
              .select()
              .eq('user_id', userId)
              .maybeSingle();

      if (response == null) {
        return AuthResult(
          ok: false,
          code: 'missing_profile',
          userId: userId,
          message:
              'Your account profile was not found. Please complete registration or contact support.',
        );
      }

      final tempUser = TempUserClass.fromJson({
        ...response,
        'password': password,
      });

      await LoggedInUserFunc().insertLoggedInUser(
        LoggedInUser(loggedInUser: tempUser),
      );
      await mainLocalLog('Offline User Logged In');

      await UserFunc().insertUser(tempUser);
      await mainLocalLog('Offline User Insertted');

      navProvider.verify();
      navProvider.offLoading();

      await mainLocalLog(
        "✅ User signed in and saved locally: ${tempUser.email}",
      );

      return AuthResult(ok: true, code: 'ok', userId: userId);
    } on AuthException catch (e) {
      await mainLocalLog("❌ Sign-in AuthException: ${e.message}");
      final msg = e.message.toLowerCase();
      if (msg.contains('email not confirmed')) {
        return const AuthResult(
          ok: false,
          code: 'email_not_confirmed',
          message:
              'Your email has not been verified yet. We can resend a verification code to your email.',
        );
      }
      if (e.statusCode == '400' || e.statusCode == '401') {
        return const AuthResult(
          ok: false,
          code: 'invalid_credentials',
          message: 'Invalid email or password.',
        );
      }
      if (e.statusCode == '404') {
        return const AuthResult(
          ok: false,
          code: 'not_found',
          message:
              'User not found. Please check your email and try again.',
        );
      }
      if (e.statusCode == '500') {
        return const AuthResult(
          ok: false,
          code: 'server',
          message: 'An error occurred on the server. Please try again later.',
        );
      }
      if (e.statusCode == null) {
        return tryOfflineSignIn(
          networkErrorMessage:
              'Could not reach the server. Please check your internet connection or firewall/antivirus settings and try again.',
        );
      }
      return AuthResult(
        ok: false,
        code: e.statusCode ?? 'auth_error',
        message:
            e.message.isNotEmpty
                ? e.message
                : 'Login failed. Please check your credentials and try again.',
      );
    } on SocketException catch (e) {
      await mainLocalLog('❌ Sign-in SocketException: $e');
      return tryOfflineSignIn(
        networkErrorMessage:
            'No internet connection or blocked by firewall/antivirus. Please check your network and try again.',
      );
    } on TimeoutException catch (e) {
      await mainLocalLog('❌ Sign-in TimeoutException: $e');
      return tryOfflineSignIn(
        networkErrorMessage:
            'Connection timed out while reaching the server. Please check your network and try again.',
      );
    } catch (e) {
      await mainLocalLog("❌ Sign-in failed: ${e.toString()}");
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('socketexception') ||
          errStr.contains('clientexception') ||
          errStr.contains('failed host lookup') ||
          errStr.contains('connection refused') ||
          errStr.contains('timed out')) {
        return tryOfflineSignIn(
          networkErrorMessage:
              'Could not connect to the server. Please check your internet connection or firewall settings and try again.',
        );
      }
      return const AuthResult(
        ok: false,
        code: 'unknown',
        message:
            'Login failed. Please check your email, password, and internet connection.',
      );
    }
  }

  Future<int> signIn(
    String email,
    String password,
  ) async {
    final res = await signInWithResult(email, password);
    return res.ok ? 1 : 0;
  }

  /// Signs in a PIN-created staff account using [username] + 4-digit [pin].
  /// Online: calls the `staff-login` Edge Function and sets the returned
  /// Supabase session via `setSession`.
  /// Offline: falls back to matching cached staff in Hive (`UserFunc`).
  Future<AuthResult> signInStaffWithPin({
    required String username,
    required String pin,
  }) async {
    final cleanUsername = username.trim().toLowerCase();
    final cleanPin = pin.trim();
    final navProvider = NavProvider();

    Future<AuthResult> tryOfflinePinSignIn({
      String? networkErrorMessage,
    }) async {
      try {
        final cachedUsers = UserFunc().getUsers();
        TempUserClass? matched;
        for (final u in cachedUsers) {
          if ((u.username ?? '').trim().toLowerCase() == cleanUsername &&
              (u.pin ?? '').trim() == cleanPin) {
            matched = u;
            break;
          }
        }

        if (matched == null) {
          return AuthResult(
            ok: false,
            code: 'offline_not_found',
            message:
                networkErrorMessage ??
                'No internet connection, and no matching offline staff account was found on this device.',
          );
        }

        if (!matched.isActive) {
          return const AuthResult(
            ok: false,
            code: 'account_suspended',
            message:
                'Your staff account has been suspended. Please contact your manager.',
          );
        }

        await LoggedInUserFunc().insertLoggedInUser(
          LoggedInUser(loggedInUser: matched),
        );
        navProvider.verify();
        navProvider.offLoading();
        return AuthResult(ok: true, code: 'ok', userId: matched.userId);
      } catch (e) {
        await mainLocalLog('❌ Offline Staff Login Error: $e');
        return const AuthResult(
          ok: false,
          code: 'offline_error',
          message: 'Offline login failed. Please try again.',
        );
      }
    }

    // Always attempt online PIN sign-in first (avoid blocking on
    // connectivity_plus false negatives on Windows) and fall back to offline
    // login only when a network/timeout error actually occurs.
    try {
      final fnRes = await _client.functions
          .invoke(
            'staff-login',
            body: {
              'username': cleanUsername,
              'pin': cleanPin,
            },
          )
          .timeout(const Duration(seconds: 15));

      ConnectivityProvider().checkConnection(true);

      final data =
          fnRes.data is Map<String, dynamic>
              ? fnRes.data as Map<String, dynamic>
              : <String, dynamic>{};

      if (fnRes.status != 200 || data['ok'] != true) {
        return AuthResult(
          ok: false,
          code: (data['code'] as String?) ?? 'login_failed',
          message: (data['error'] as String?) ?? 'Invalid username or PIN.',
        );
      }

      final sessionMap = data['session'] as Map<String, dynamic>?;
      final userMap = data['user'] as Map<String, dynamic>?;
      final refreshToken = sessionMap?['refresh_token'] as String?;

      if (refreshToken == null || refreshToken.isEmpty || userMap == null) {
        return const AuthResult(
          ok: false,
          code: 'invalid_session',
          message: 'Login succeeded but session data was incomplete.',
        );
      }

      await _client.auth.setSession(refreshToken);
      final tempUser = TempUserClass.fromJson(userMap);

      await LoggedInUserFunc().insertLoggedInUser(
        LoggedInUser(loggedInUser: tempUser),
      );
      await UserFunc().insertUser(tempUser);

      navProvider.verify();
      navProvider.offLoading();

      await mainLocalLog(
        '✅ Staff signed in with PIN: @${tempUser.username}',
      );
      return AuthResult(
        ok: true,
        code: 'ok',
        userId: tempUser.userId,
      );
    } on FunctionException catch (e) {
      final details = e.details;
      String? serverMsg;
      String? serverCode;
      if (details is Map) {
        serverMsg = details['error']?.toString();
        serverCode = details['code']?.toString();
      }
      return AuthResult(
        ok: false,
        code: serverCode ?? 'login_failed',
        message: serverMsg ?? 'Invalid username or PIN.',
      );
    } on SocketException catch (e) {
      await mainLocalLog('❌ Staff PIN SocketException: $e');
      return tryOfflinePinSignIn(
        networkErrorMessage:
            'No internet connection or blocked by firewall/antivirus. Please check your network and try again.',
      );
    } on TimeoutException catch (e) {
      await mainLocalLog('❌ Staff PIN TimeoutException: $e');
      return tryOfflinePinSignIn(
        networkErrorMessage:
            'Connection timed out while reaching the server. Please check your network and try again.',
      );
    } catch (e) {
      await mainLocalLog('❌ Staff PIN sign-in failed: $e');
      final errStr = e.toString().toLowerCase();
      if (errStr.contains('socketexception') ||
          errStr.contains('clientexception') ||
          errStr.contains('failed host lookup') ||
          errStr.contains('connection refused') ||
          errStr.contains('timed out')) {
        return tryOfflinePinSignIn(
          networkErrorMessage:
              'Could not connect to the server. Please check your internet connection or firewall settings and try again.',
        );
      }
      return const AuthResult(
        ok: false,
        code: 'unknown',
        message:
            'Login failed. Please check your username, PIN, and internet connection.',
      );
    }
  }

  // The booking whose New Order cart has items not checked out, for the
  // logout check. A cart whose booking no longer exists can't be opened,
  // so it doesn't block.
  @visibleForTesting
  BookingRecord? bookingWithUncheckedOrder() {
    for (final mainCart in returnSalesProvider().bookingMainCarts) {
      final bookingUuid = mainCart.bookingUuid;
      if (bookingUuid == null ||
          !mainCart.cartQueue.any((c) => c.getCartItems().isNotEmpty)) {
        continue;
      }
      final booking = returnBookingRecordsProvider().bookingByUuid(
        bookingUuid,
      );
      if (booking != null) return booking;
    }
    return null;
  }

  // Whether Make Sales' carts block logout as "Cart Not Empty". Without
  // online carts, any cart with items does. With them, only a cart that
  // never goes online (booking, receipt/invoice/order edit) does; the
  // others only have to be synced (syncAllBeforeLeaving).
  @visibleForTesting
  static bool cartBlocksLogout({
    required bool onlineCartsOn,
    required bool cartsEmpty,
    required List<TempMainCart> mainCarts,
  }) {
    if (cartsEmpty) return false;
    if (!onlineCartsOn) return true;
    return mainCarts
        .expand((m) => m.cartQueue)
        .any(
          (cart) =>
              cart.getCartItemsAll().isNotEmpty &&
              (cart.bookingUuid != null ||
                  cart.isReceiptEdit ||
                  cart.invoiceUuidEdit != null ||
                  cart.orderUuidEdit != null),
        );
  }

  Future<int> signOut({
    required BuildContext context,
    required bool allowLogout,
  }) async {
    try {
      if (returnData().isSynced() == 0 && !allowLogout) {
        showDialog(
          context: context,
          builder: (errorContext) {
            return InfoAlert(
              theme: returnTheme(context, listen: false),
              message:
                  'You currently have some records that have not been backed up to the cloud. Please Proceed to Synchronize, before Logging out.',
              title: 'Unsyned Records Detected',
            );
          },
        );
        return 0;
      } else if (!allowLogout &&
          cartBlocksLogout(
            onlineCartsOn: OnlineCartsProvider().isFeatureEnabled,
            cartsEmpty: returnSalesProvider().isEmptyCart(),
            mainCarts: returnSalesProvider().mainCartQueue,
          )) {
        final sales = returnSalesProvider();
        final blocking = sales.firstNonEmptyCart()!;
        final cartNumber =
            blocking.mainCart.cartQueue.indexOf(
              blocking.cart,
            ) +
            1;
        showDialog(
          context: context,
          builder: (errorContext) {
            return ConfirmationAlert(
              theme: returnTheme(context, listen: false),
              message:
                  'You currently have some Items in "${sales.mainCartLabel(blocking.mainCart)}" (Cart $cartNumber) that you have not checked out. Please complete the sale or clear the cart, before Logging out.',
              title: 'Cart Not Empty',
              actionButtonText: 'Go to Cart',
              action: () async {
                Navigator.of(errorContext).pop();
                await sales.jumpToCart(
                  mainCartId: blocking.mainCart.mainCartId!,
                  cartId: blocking.cart.id!,
                );
                if (context.mounted) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MakeSalesPage(),
                    ),
                  );
                }
              },
            );
          },
        );
        return 0;
      } else if (!allowLogout &&
          OnlineCartsProvider().isFeatureEnabled &&
          !await OnlineCartsProvider().syncAllBeforeLeaving()) {
        // Logout clears the cart queue: a change not yet online (even an
        // emptied cart's delete) would be lost.
        if (context.mounted) {
          showDialog(
            context: context,
            builder: (errorContext) {
              return InfoAlert(
                theme: returnTheme(context, listen: false),
                message: OnlineCartsProvider.unsyncedCartsMessage(
                  'logging out',
                ),
                title: OnlineCartsProvider.unsyncedCartsTitle,
              );
            },
          );
        }
        return 0;
      } else if (bookingWithUncheckedOrder() != null && !allowLogout) {
        // Like a Make Sales tab: a booking's New Order with items.
        final booking = bookingWithUncheckedOrder()!;
        showDialog(
          context: context,
          builder: (errorContext) {
            return ConfirmationAlert(
              theme: returnTheme(context, listen: false),
              message:
                  'You currently have some Items in a New Order for the booking of ${booking.roomName} that you have not checked out. Please check it out or clear it, before Logging out.',
              title: 'Order Not Empty',
              actionButtonText: 'Go to Booking',
              action: () {
                Navigator.of(errorContext).pop();
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder:
                        (context) =>
                            BookingDetailsPage(bookingUuid: booking.uuid),
                  ),
                );
              },
            );
          },
        );
        return 0;
      } else if (!returnProductionsActionProvider()
              .isCartEmpty() &&
          !allowLogout) {
        showDialog(
          context: context,
          builder: (errorContext) {
            return InfoAlert(
              theme: returnTheme(context, listen: false),
              message:
                  'You currently have some Items in your Productions cart. Please Proceed to complete the The Process clear all the carts, before Logging out.',
              title: 'Production Cart Not Empty',
            );
          },
        );
        return 0;
      } else if (!returnMaterialsUsageActionProvider()
              .isCartEmpty() &&
          !allowLogout) {
        showDialog(
          context: context,
          builder: (errorContext) {
            return InfoAlert(
              theme: returnTheme(context, listen: false),
              message:
                  'You currently have some Items in your Materials Usage cart. Please Proceed to complete the The Process clear all the carts, before Logging out.',
              title: 'Materials Usage Cart Not Empty',
            );
          },
        );
        return 0;
      } else {
        final loggedInUser =
            LoggedInUserFunc().getLoggedInUser()?.loggedInUser;
        final bool wasPinStaff =
            loggedInUser != null &&
            (loggedInUser.isStaffAccount ||
                ((loggedInUser.username ?? '').trim().isNotEmpty &&
                    (loggedInUser.email ?? '').trim().isEmpty));
        final bool openPinLogin = wasPinStaff || isWaitressRole();
        final rootNav = Navigator.of(
          context,
          rootNavigator: true,
        );
        final navContext = rootNav.context;
        final nav = returnNavProvider(
          navContext,
          listen: false,
        );
        nav.navigateAuth(1);
        nav.navigate(0);
        nav.resetSessionValidation();

        // Unmount Home immediately with a neutral loading screen so
        // ShopBannerScreen never flashes during cleanup, and only push
        // LoginPage after cleanup finishes so a fast PIN login cannot race.
        rootNav.pushAndRemoveUntil(
          MaterialPageRoute(
            builder:
                (_) => const Scaffold(
                  backgroundColor: Colors.white,
                  body: Center(
                    child: CircularProgressIndicator(),
                  ),
                ),
          ),
          (_) => false,
        );

        await returnShopProvider().clearAll(
          navContext,
          includeAuthAndShop: true,
        );
        await CurrentShopFunc().clearCurrentShop();
        await returnMultiDisplayProvider()
            .closeAllWindows();
        bool isOnline = await ConnectivityProvider().isOnline();

        if (isOnline) {
          await _client.auth.signOut();
          await LoggedInUserFunc().logOut();
        } else {
          await LoggedInUserFunc().logOut();
        }
        returnShopProvider().clearShop();
        returnUserProviderSingle().clearUsers();

        rootNav.pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (context) {
              return const AuthScreensPage();
            },
          ),
          (_) => false,
        );
        rootNav.push(
          MaterialPageRoute(
            builder: (context) {
              return LoginPage(
                useDemoLogin: false,
                initialIsPinLogin: openPinLogin,
              );
            },
          ),
        );

        notifyListeners();
        return 1;
      }
    } catch (e) {
      mainLocalLog('Error Logging Out: ${e.toString()}');
      return 0;
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await Supabase.instance.client.auth
          .resetPasswordForEmail(
            email,
            redirectTo:
                'https://www.stockallapp.com/#/reset-password',
          );
      await mainLocalLog('Password reset email sent.');
    } catch (e) {
      await mainLocalLog('Error sending reset email: $e');
    }
  }

  Future<String> changePasswordAndUpdateLocal({
    required String newPassword,
    required BuildContext context,
  }) async {
    try {
      final response = await _client.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      final user = response.user;
      if (user == null) {
        throw Exception(
          "Password update failed: No user returned.",
        );
      }

      await mainLocalLog(
        "🔐 Password successfully updated in Supabase Auth for ${user.email}",
      );

      await mainLocalLog(
        "Updating user with ID: ${user.id}",
      );

      // ✅ Step 2: Update password in your 'users' table
      await _client
          .from('users')
          .update({'password': newPassword})
          .eq('user_id', user.id);

      // 4. Store the user in local DB
      await mainLocalLog(
        "context.mounted = ${context.mounted}",
      );
      if (context.mounted) {
        await mainLocalLog(
          "✅ Inserting Users into the Local",
        );
        await returnUserProvider(
          context,
          listen: false,
        ).fetchCurrentUser(context, forceRefresh: true);
        return 'Success';
      } else {
        await mainLocalLog(
          "⚠️ Context no longer mounted, skipping local insert",
        );
      }

      await mainLocalLog(
        "✅ Password updated in 'users' table",
      );
      return 'Success';
    } on AuthException catch (e) {
      await mainLocalLog('Error Changing Password: $e');
      return e.statusCode!;
    } catch (e) {
      await mainLocalLog(e.toString());
      return e.toString();
    }
  }

  User? get currentUserAuth => _client.auth.currentUser;

  TempUserClass? get currentUserOffline =>
      LoggedInUserFunc().getLoggedInUser()?.loggedInUser;

  String? get currentUser =>
      _client.auth.currentUser?.id ??
      LoggedInUserFunc()
          .getLoggedInUser()
          ?.loggedInUser
          ?.userId;

  String? get currentUserEmail {
    final offline = currentUserOffline;
    if (offline != null && offline.isStaffAccount) {
      return (offline.email != null && offline.email!.trim().isNotEmpty)
          ? offline.email
          : null;
    }
    return _client.auth.currentUser?.email ?? offline?.email;
  }

  Future<String?> checkAuth() async {
    bool isOnline = await ConnectivityProvider().isOnline();
    if (isOnline) {
      await mainLocalLog('Online Auth Validated');
      return currentUserAuth?.id;
    } else {
      await mainLocalLog('Offline Auth Validated');
      return LoggedInUserFunc()
          .getLoggedInUser()
          ?.loggedInUser
          ?.userId;
    }
  }

  Future<int> deleteUserAccount(
    BuildContext context,
  ) async {
    try {
      // 1. Get the current user
      final user = _client.auth.currentUser;

      if (user == null) {
        await mainLocalLog(
          "No user is currently signed in.",
        );
        return 0;
      }

      final userProvider = returnUserProvider(
        context,
        listen: false,
      );
      final employeeId =
          userProvider.currentUserMain?.userId ?? user.id;

      // 2. Remove from shop employees & delete public.users row WHILE still authenticated
      final shopProvider = returnShopProvider();
      if (shopProvider.userShop()?.shopId != null) {
        try {
          await shopProvider.removeEmployeeFromShop(
            employeeIdToRemove: employeeId,
            context: context,
          );
        } catch (e) {
          await mainLocalLog(
            "Error removing employee from shop during account deletion: $e",
          );
        }
      }

      final deletedRow = await userProvider.deleteUser(user.id);
      if (!deletedRow) {
        await mainLocalLog(
          "Failed to delete public.users row before auth deletion.",
        );
        return 0;
      }

      // 3. Delete the auth.users account via Edge Function
      final response = await _client.functions.invoke(
        'delete-user',
        body: {'userId': user.id},
      );

      if (response.status == 200) {
        await mainLocalLog(
          "User deleted successfully: ${response.data}",
        );
        if (context.mounted) {
          await signOut(context: context, allowLogout: true);
        }
        return 1;
      } else {
        await mainLocalLog(
          "Error Deleting User Account: ${response.data}",
        );
        return 0;
      }
    } catch (e) {
      await mainLocalLog(
        "Error Deleting User Account: ${e.toString()}",
      );
      return 0;
    }
  }
}
