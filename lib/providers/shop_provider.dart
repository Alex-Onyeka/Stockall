import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/receipt_printer_class/receipt_printer_class.dart';
import 'package:stockall/classes/temp_generated_prints/custom_label_printer_class/custom_label_printer_local.dart';
import 'package:stockall/classes/temp_generated_prints/custom_label_printer_class/custom_label_printer_settings/custom_label_printer_settings.dart';
import 'package:stockall/classes/temp_generated_prints/temp_barcode_printer_class/barcode_printer_local.dart';
import 'package:stockall/classes/temp_generated_prints/temp_barcode_printer_class/printer_settings/printer_settings.dart';
import 'package:stockall/classes/temp_generated_prints/temp_barcode_printer_class/temp_barcode_printer_class/temp_barcode_printer_class.dart';
import 'package:stockall/classes/temp_current_shop/temp_current_shop.dart';
import 'package:stockall/classes/temp_generated_prints/temp_price_and_barcode_printer_class%20copy/price_and_barcode_printer_local.dart';
import 'package:stockall/classes/temp_generated_prints/temp_price_and_barcode_printer_class%20copy/price_and_barcode_printer_settings/price_and_barcode_printer_settings.dart';
import 'package:stockall/classes/temp_generated_prints/temp_price_tag_printer_class/price_tag_printer_local.dart';
import 'package:stockall/classes/temp_generated_prints/temp_price_tag_printer_class/price_tag_printer_settings/price_tag_printer_settings.dart';
import 'package:stockall/classes/temp_logged_in_user/logged_in_user.dart';
import 'package:stockall/local_database/logged_in_user/logged_in_user_func.dart';
import 'package:stockall/local_database/users/user_func.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/temp_shop/unsynced/updated_shop.dart';
import 'package:stockall/classes/temp_shop_logos/temp_shop_logos.dart';
import 'package:stockall/classes/temp_shop_owner/shop_owner.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/barcode_printer_func/barcode_printer_local_func.dart';
import 'package:stockall/local_database/main_database.dart';
import 'package:stockall/local_database/barcode_printer_func/custom_label_printer_func.dart';
import 'package:stockall/local_database/barcode_printer_func/price_and_barcode_local_func.dart';
import 'package:stockall/local_database/barcode_printer_func/price_tag_printer_func.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:stockall/local_database/on_screen_keyboard_pin/on_screen_keyboard_pin_func.dart';
import 'package:stockall/local_database/receipt_printer_func/receipt_printer_func.dart';
import 'package:stockall/local_database/shop/shop_func.dart';
import 'package:stockall/local_database/shop/updated_shop/updated_shop_func.dart';
import 'package:stockall/local_database/shop_current/current_shop_func.dart';
import 'package:stockall/local_database/shop_logos/created_shop_logo/created_shop_logos_func.dart';
import 'package:stockall/local_database/shop_logos/shop_logos_func.dart';
import 'package:stockall/local_database/shop_owner/shop_owner_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/authentication/base_page/base_page.dart';
import 'package:stockall/pages/home/home.dart';
import 'package:stockall/pages/shop_setup/banner_screen/shop_banner_screen.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:stockall/constants/subscription/general_settings_auth.dart';

class ShopProvider extends ChangeNotifier {
  final supabase = Supabase.instance.client;
  final ConnectivityProvider connectivity =
      ConnectivityProvider();
  static final ShopProvider _instance =
      ShopProvider._internal();
  factory ShopProvider() => _instance;
  ShopProvider._internal();

  List<TempShopClass> multipleSelectedShops = [];

  void clearMulitpleSelectedShops() {
    multipleSelectedShops.clear();
    notifyListeners();
  }

  void selectMultipleShop(TempShopClass newShop) {
    if (multipleSelectedShops.contains(newShop)) {
      multipleSelectedShops.remove(newShop);
    } else {
      multipleSelectedShops.add(newShop);
    }
    notifyListeners();
  }

  Future<bool> createShop(
    TempShopClass shop,
    BuildContext context,
  ) async {
    shop.manageInventoryStorage = false;
    shop.bulkSale = false;
    shop.useItemImages = false;
    shop.updatedAt = DateTime.now();
    shop.employees = [];
    shop.refCode = shop.refCode?.toLowerCase();
    try {
      await mainLocalLog('Starting Creating Shop');
      await getUserShops();
      if (userShops.isEmpty) {
        await returnSubcsription(
          // ignore: use_build_context_synchronously
          context,
          listen: false,
          // ignore: use_build_context_synchronously
        ).createSubscription(context);
        shop.isHeadQuarters = true;
        await supabase.from('shops').insert(shop.toJson());
        final targetUserId =
            AuthService().currentUser ??
            returnUserProviderSingle()
                .currentUserMain
                ?.userId ??
            '';
        await supabase
            .from('users')
            .update({'role': tempRole})
            .eq('user_id', targetUserId);

        // Keep local user role in sync before fetching shops
        final localUser =
            LoggedInUserFunc().getLoggedInUser()?.loggedInUser ??
            returnUserProviderSingle().currentUserMain;
        if (localUser != null) {
          localUser.role = tempRole;
          await UserFunc().insertUser(localUser);
          await LoggedInUserFunc().insertLoggedInUser(
            LoggedInUser(loggedInUser: localUser),
          );
          if (context.mounted) {
            await returnUserProviderSingle().fetchCurrentUser(
              context,
              forceRefresh: true,
            );
          }
        }

        if (context.mounted) {
          await returnUserProviderSingle().fetchCurrentUser(
            context,
            forceRefresh: true,
          );
        } else {
          returnUserProviderSingle().currentUserMain?.role =
              tempRole;
        }

        // Fetch All Shops
        final response = await getUserShops(
          forceRefresh: true,
        );

        if (response.isNotEmpty) {
          setShops(response);
        }
      } else {
        await returnSubcsription(
          // ignore: use_build_context_synchronously
          context,
          listen: false,
          // ignore: use_build_context_synchronously
        ).getSubscription(context);
        if (currentUser().role != 'Owner') {
          shop.employees!.add(
            AuthService().currentUser ??
                returnUserProviderSingle()
                    .currentUserMain
                    ?.userId ??
                '',
          );
          shop.userId = userShops.first.userId;
          shop.isHeadQuarters = false;
        }
        await supabase.from('shops').insert(shop.toJson());
        final response = await getUserShops(
          forceRefresh: true,
        );
        if (response.isNotEmpty) {
          setShops(response);
        }
      }
      return true;
    } catch (e) {
      await mainLocalLog(
        'Error Creating Shop: ${e.toString()}',
      );
      return false;
    }
  }

  Future<int> deleteShop({
    required BuildContext context,
  }) async {
    final deletedShop = userShop();
    final deletedShopId = deletedShop?.shopId;
    if (deletedShopId == null) {
      return 0;
    }
    final wasHeadQuarters =
        deletedShop?.isHeadQuarters == true;

    bool isOnline = await connectivity.isOnline();
    if (!isOnline) {
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) {
            return InfoAlert(
              theme: returnTheme(context, listen: false),
              message:
                  'You must be connected to the internet to be able to delete a shop.',
              title: 'No internet Connection',
            );
          },
        );
      }
      return 0;
    }

    try {
      var res =
          await supabase
              .from('shops')
              .delete()
              .eq('shop_id', deletedShopId)
              .select('shop_id')
              .maybeSingle();
      if (res == null) {
        return 0;
      }

      userShops.removeWhere(
        (s) => s.shopId == deletedShopId,
      );

      if (wasHeadQuarters && userShops.isNotEmpty) {
        final nextHq = userShops.first;
        if (nextHq.shopId != null) {
          await supabase
              .from('shops')
              .update({'is_head_quarters': true})
              .eq('shop_id', nextHq.shopId!);
          nextHq.isHeadQuarters = true;
        }
      }

      if (context.mounted) {
        await clearAll(context);
      }
      await ShopFunc().insertShops(userShops);
      _lastShopsFetchedAt = null;

      if (userShops.isEmpty) {
        await CurrentShopFunc().clearCurrentShop();
      } else {
        await CurrentShopFunc().createCurrentShop(
          TempCurrentShop(
            currentShopId: userShops.first.shopId!,
          ),
        );
      }
      notifyListeners();

      if (context.mounted) {
        returnNavProvider(
          context,
          listen: false,
        ).navigate(0);
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) {
              return userShops.isEmpty
                  ? const ShopBannerScreen()
                  : const Home();
            },
          ),
          (route) => false,
        );
      }
      return 1;
    } catch (e) {
      await mainLocalLog(
        "Error Deleting Shop: ${e.toString()}",
      );
      return 0;
    }
  }

  TempUserClass? shopOwnerUser;
  DateTime? _lastShopsFetchedAt;

  Future<List<TempShopClass>> getUserShops({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _lastShopsFetchedAt != null &&
        DateTime.now().difference(_lastShopsFetchedAt!) <
            const Duration(minutes: 2) &&
        userShops.isNotEmpty) {
      return userShops;
    }
    bool isOnline = await connectivity.isOnline();

    try {
      if (isOnline) {
        List<dynamic> response = [];

        if (currentUser().role == 'Owner') {
          response = await supabase
              .from('shops')
              .select()
              .eq('user_id', currentUser().userId ?? '')
              .eq('is_allowed_by_subscription', true);
        } else if (authorization(
          authorized: Authorizations().viewAllShops,
        )) {
          List<Map<String, dynamic>> tempBeans =
              await supabase
                  .from('shops')
                  .select()
                  .contains('employees', [
                    AuthService().currentUser ?? '',
                  ])
                  .eq('is_allowed_by_subscription', true)
                  .limit(1);
          if (tempBeans.isNotEmpty) {
            var newTemp = TempShopClass.fromJson(
              tempBeans.first,
            );
            response = await supabase
                .from('shops')
                .select()
                .eq('user_id', newTemp.userId)
                .eq('is_allowed_by_subscription', true);
          } else {
            return [];
          }
        } else {
          response = await supabase
              .from('shops')
              .select()
              .contains('employees', [
                AuthService().currentUser ?? '',
              ])
              .eq('is_allowed_by_subscription', true);
        }

        if (response.isEmpty) {
          return [];
        }

        final shops =
            response
                .map((res) => TempShopClass.fromJson(res))
                .toList();

        shops.sort((a, b) {
          final aHQ = a.isHeadQuarters ?? false;
          final bHQ = b.isHeadQuarters ?? false;
          return (bHQ ? 1 : 0).compareTo(aHQ ? 1 : 0);
        });

        await ShopFunc().insertShops(shops);

        setShops(shops);
        if (userShop()?.shopId != null) {
          unawaited(
            returnBusinessSessionProviderSingle().loadSessions(
              userShop()!.shopId!,
            ),
          );
        }
        _lastShopsFetchedAt = DateTime.now();
        notifyListeners();

        var res =
            await supabase
                .from('users')
                .select()
                .eq('user_id', userShop()?.userId ?? '')
                .maybeSingle();

        if (res == null) {
          await mainLocalLog('Shop Owner not gotten');
        } else {
          shopOwnerUser = TempUserClass.fromJson(res);
          await ShopOwnerFunc().insertShopOwner(
            ShopOwner(shopOwner: shopOwnerUser!),
          );
          notifyListeners();
        }
      } else {
        /// Offline mode
        await mainLocalLog('Gettiing Stores Offline');
        final shops = ShopFunc().getShops();

        shops.sort((a, b) {
          final aHQ = a.isHeadQuarters ?? false;
          final bHQ = b.isHeadQuarters ?? false;
          return (bHQ ? 1 : 0).compareTo(aHQ ? 1 : 0);
        });

        setShops(shops);
        if (userShop()?.shopId != null) {
          unawaited(
            returnBusinessSessionProviderSingle().loadSessions(
              userShop()!.shopId!,
            ),
          );
        }
        shopOwnerUser =
            ShopOwnerFunc().getShopOwnerUser()?.shopOwner;
      }
      await returnCategoriesProvider().getCategories(
        userShop()!.shopId!,
      );
      notifyListeners();
      return userShops;
    } catch (e) {
      await mainLocalLog(
        'Error Getting Stores: ${e.toString()}',
      );
      return [];
    }
  }

  Future<void> setHeadQuarters(TempShopClass shop) async {
    bool isOnline = await connectivity.isOnline();
    if (isOnline) {
      try {
        await supabase
            .from('shops')
            .update({'is_head_quarters': true})
            .eq('shop_id', shop.shopId!)
            .maybeSingle();
        // await mainLocalLog('Shop Payment Plan Set: $plan');

        final response = await getUserShops(
          // AuthService().currentUser!,
        );
        if (response.isNotEmpty) {
          setShops(response);
          notifyListeners();
        }
      } catch (e) {
        await mainLocalLog(
          '❌ Error Setting Company as head quarter Online: ${e.toString()}',
        );
      }
    } else {
      // List<TempShopClass> shop = ShopFunc().getShops();
      try {
        shop.isHeadQuarters = true;
        shop.updatedAt = DateTime.now();

        ShopFunc().setHeadQuarters(shop);
        UpdatedShopFunc().createUpdatedShop(
          UpdatedShop(shop: shop),
        );
        await getUserShops();
        // setShops(shop);
        notifyListeners();
      } catch (e) {
        await mainLocalLog(
          '❌ Error Setting Company as head quarter Offline: ${e.toString()}',
        );
      }
    }
  }

  Future<void> updatePrintType({
    required int shopId,
    required int? type,
  }) async {
    try {
      bool isOnline = await connectivity.isOnline();
      if (isOnline) {
        await supabase
            .from('shops')
            .update({'print_type': type})
            .eq('shop_id', shopId)
            .maybeSingle();

        final response = await getUserShops();
        if (response.isNotEmpty) {
          setShops(response);
          notifyListeners();
        }
      } else {
        // TempShopClass? shop = ShopFunc().getShops()[currentIndex];
        userShop()!.printType = type;
        userShop()!.updatedAt = DateTime.now();
        ShopFunc().updateShop(userShop()!);
        UpdatedShopFunc().createUpdatedShop(
          UpdatedShop(shop: userShop()!),
        );
        // setShops(shop);
        notifyListeners();
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to update print type: $e",
      );
    }
  }

  Future<void> updateShopContactDetails({
    required int shopId,
    required String name,
    String? email,
    required String? phoneNumber,
  }) async {
    bool isOnline = await connectivity.isOnline();

    if (isOnline) {
      try {
        await supabase
            .from('shops')
            .update({
              'name': name,
              'email': email,
              'phone_number': phoneNumber,
              'updated_at':
                  DateTime.now().toIso8601String(),
            })
            .eq('shop_id', shopId)
            .maybeSingle();

        final response = await getUserShops();

        if (response.isNotEmpty) {
          setShops(response);
          notifyListeners();
        }
      } catch (e) {
        await mainLocalLog(
          "❌ Failed to update contact details: $e",
        );
      }
    } else {
      // TempShopClass? shop = ShopFunc().getShop();
      userShop()!.updatedAt = DateTime.now();
      userShop()!.email = email;
      userShop()!.phoneNumber = phoneNumber;
      userShop()!.name = name;
      await ShopFunc().updateShop(userShop()!);
      userShop() != null
          ? await UpdatedShopFunc().createUpdatedShop(
            UpdatedShop(shop: userShop()!),
          )
          : {};
    }
  }

  Future<void> updateShopCurrency({
    required int shopId,
    required String currency,
  }) async {
    bool isOnline = await connectivity.isOnline();
    if (isOnline) {
      try {
        await supabase
            .from('shops')
            .update({
              'currency': currency,
              'updated_at':
                  DateTime.now().toIso8601String(),
            })
            .eq('shop_id', shopId)
            .maybeSingle();

        final response = await getUserShops();

        if (response.isNotEmpty) {
          setShops(response);
          notifyListeners();
        }
      } catch (e) {
        await mainLocalLog(
          "❌ Failed to update contact details: $e",
        );
      }
    } else {
      // TempShopClass? shop = ShopFunc().getShop();
      userShop()!.updatedAt = DateTime.now();
      userShop()!.currency = currency;
      await ShopFunc().updateShop(userShop()!);

      if (userShop() != null) {
        await UpdatedShopFunc().createUpdatedShop(
          UpdatedShop(shop: userShop()!),
        );
        // setShop(shop);
        notifyListeners();
      }
    }
  }

  Future<void> updateShopLocation({
    // required int shopId,
    required String country,
    required String state,
    required String city,
    required String? address,
  }) async {
    bool isOnline = await connectivity.isOnline();
    if (isOnline) {
      await mainLocalLog("userShop(): ${userShop()?.name}");
      await mainLocalLog("shopId: ${userShop()?.shopId}");
      try {
        final response =
            await supabase
                .from('shops')
                .update({
                  'country': country,
                  'state': state,
                  'city': city,
                  'shop_address': address,
                  'updated_at':
                      DateTime.now().toIso8601String(),
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        await mainLocalLog("✅ Shop location updated");

        if (response != null && response.isNotEmpty) {
          await _applyUpdatedShopResponse(response);
        } else {
          await mainLocalLog('No Shop Found');
        }
      } catch (e, stack) {
        await mainLocalLog(
          "❌ Failed to update location: $e",
        );
        await mainLocalLog(stack.toString());
      }
    } else {
      // TempShopClass? shop = ShopFunc().getShop();
      userShop()!.updatedAt = DateTime.now();
      userShop()!.country = country;
      userShop()!.state = state;
      userShop()!.city = city;
      userShop()!.shopAddress = address;
      await ShopFunc().updateShop(userShop()!);
      if (userShop() != null) {
        await UpdatedShopFunc().createUpdatedShop(
          UpdatedShop(shop: userShop()!),
        );
        // setShop(shop);
        notifyListeners();
      }
    }
  }

  Future<bool> addEmployeeToShop({
    required String newEmployeeId,
    required String role,
    required BuildContext context,
  }) async {
    try {
      if (role != 'Owner') {
        final response =
            await supabase
                .from('shops')
                .select('employees')
                .eq('shop_id', userShop()!.shopId!)
                .maybeSingle();

        if (response == null) {
          await mainLocalLog('Shop not found');
          return false;
        }

        List<String> currentEmployees = [];

        if (response['employees'] != null) {
          currentEmployees = List<String>.from(
            response['employees'],
          );
        }

        // Step 2: Add the new employee only if it's not already in the list
        if (!currentEmployees.contains(newEmployeeId)) {
          currentEmployees.add(newEmployeeId);
        } else {
          return true;
        }

        // Step 3: Update the shop's employees field
        await supabase
            .from('shops')
            .update({'employees': currentEmployees})
            .eq('shop_id', userShop()!.shopId!);

        userShop()?.employees = currentEmployees;
        if (userShop() != null) {
          await ShopFunc().updateShop(userShop()!);
        }
        await returnUserProviderSingle().fetchUsersByShop();
        notifyListeners();
        await mainLocalLog('Staff added successfully.');
        return true;
      } else {
        var res =
            await supabase
                .from('shops')
                .update({'user_id': newEmployeeId})
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();

        if (res == null) {
          await mainLocalLog('Shop not found');
          return false;
        }
        await _applyUpdatedShopResponse(res);
        await mainLocalLog('Shop Owner Added Successfully');

        var userRes =
            await supabase
                .from('users')
                .select()
                .eq('user_id', newEmployeeId)
                .maybeSingle();
        if (userRes == null) {
          await mainLocalLog('User not found');
          return false;
        }
        var currUser = TempUserClass.fromJson(userRes);

        Map<String, dynamic>? subRes =
            await supabase
                .from('subscription')
                .update({
                  'user_id': newEmployeeId,
                  'user_name':
                      '${currUser.name} ${currUser.lastName ?? ''}',
                })
                .eq(
                  'subscription_id',
                  returnSubcsription(
                    context,
                    listen: false,
                  ).subscription!.subscriptionId!,
                )
                .select()
                .maybeSingle();
        if (subRes == null) {
          await mainLocalLog('Subscription User Id Failed');
          return false;
        }
        await mainLocalLog('Subscription Update Success');
        return true;
      }
    } catch (e) {
      await mainLocalLog('An Error occurred: $e');
      return false;
    }
  }

  Future<bool> removeEmployeeFromShop({
    required String employeeIdToRemove,
    required BuildContext context,
  }) async {
    try {
      // Step 1: Get the current list of employees
      final response =
          await supabase
              .from('shops')
              .select('employees')
              .eq('shop_id', userShop()!.shopId!)
              .maybeSingle();

      if (response == null) {
        await mainLocalLog('Shop not found');
        return false;
      }

      List<String> currentEmployees = [];

      if (response['employees'] != null) {
        currentEmployees = List<String>.from(
          response['employees'],
        );
      }

      // Step 2: Remove the employee if they exist in the list
      if (currentEmployees.contains(employeeIdToRemove)) {
        currentEmployees.remove(employeeIdToRemove);
      } else {
        await mainLocalLog('Staff not found in the shop');
        return false;
      }

      // Step 3: Update the shop's employees field
      await supabase
          .from('shops')
          .update({'employees': currentEmployees})
          .eq('shop_id', userShop()!.shopId!);

      userShop()?.employees = currentEmployees;
      if (userShop() != null) {
        await ShopFunc().updateShop(userShop()!);
      }
      await mainLocalLog('Staff removed successfully.');

      try {
        await supabase
            .from('users')
            .update({
              'department_uuids': <String>[],
              'role': '',
              'access': <String>[],
              'auth_user_id': null,
            })
            .eq('user_id', employeeIdToRemove);
      } catch (e) {
        await mainLocalLog(
          'Staff Department Updated Failed: ${e.toString()}',
        );
      }

      await returnUserProviderSingle().fetchUsersByShop();
      notifyListeners();
      return true;
    } catch (e) {
      await mainLocalLog('Exception occurred: $e');
      return false;
    }
  }

  List<TempShopClass> userShops = [];

  Future<void> selectShop(
    BuildContext context,
    TempShopClass shopC,
  ) async {
    var isOnline = await connectivity.isOnline();
    // Receipts the server rejected (23514) don't block the switch: they
    // stay queued on this device and are sent again on the next sync.
    final blocked =
        returnData().isSynced(
          ignoreRejectedReceipts: true,
        ) ==
        0;
    // ignore: use_build_context_synchronously
    if (blocked && isOnline) {
      showDialog(
        // ignore: use_build_context_synchronously
        context: context,
        builder: (context) {
          return InfoAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced data. Synchronize data to proceed.',
            title: 'Unsynced Records Detected.',
          );
        },
      );
      // ignore: use_build_context_synchronously
      returnData().syncData();
    } else if (OnlineCartsProvider().isFeatureEnabled &&
        !await OnlineCartsProvider().syncAllBeforeLeaving()) {
      // Switching clears the cart queue: a change not yet online (even an
      // emptied cart's delete) would be lost.
      if (context.mounted) {
        showDialog(
          context: context,
          builder: (context) {
            return InfoAlert(
              theme: returnTheme(context, listen: false),
              message: OnlineCartsProvider.unsyncedCartsMessage(
                'switching shops',
              ),
              title: OnlineCartsProvider.unsyncedCartsTitle,
            );
          },
        );
      }
    } else {
      final rejected =
          returnReceiptProviderSingle()
              .rejectedReceipts()
              .length;
      if (rejected > 0 && context.mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            duration: const Duration(seconds: 8),
            content: Text(
              '${rejected == 1 ? 'A receipt' : '$rejected receipts'} rejected by the server ${rejected == 1 ? 'is' : 'are'} still on this device and will be sent again on the next sync.',
            ),
          ),
        );
      }
      try {
        var safeContext = context;
        await mainLocalLog('Shop Selection Started');
        var res = await CurrentShopFunc().createCurrentShop(
          TempCurrentShop(currentShopId: shopC.shopId!),
        );
        if (res == 1) {
          await mainLocalLog(
            'Current Shop set: ${CurrentShopFunc().getCurrentShop()?.currentShopId}',
          );
          // ignore: use_build_context_synchronously
          await clearAll(safeContext);
          Navigator.pushReplacement(
            // ignore: use_build_context_synchronously
            safeContext,
            MaterialPageRoute(
              builder: (context) {
                return BasePage();
              },
            ),
          );
          await mainLocalLog('Navigated');
          notifyListeners();
        } else {
          await mainLocalLog('Shop Selection Failed');
          notifyListeners();
        }
      } catch (e) {
        await mainLocalLog(
          '❌❌ Select Shop Error: ${e.toString()}',
        );
      }
    }
  }

  Future<void> clearAll(
    BuildContext context, {
    bool includeAuthAndShop = false,
  }) async {
    returnCustomers(
      context,
      listen: false,
    ).clearCustomers();
    returnCustomerAccountReceiptsProvider()
        .clearCustomerAccountReceipts();
    returnCategoriesProvider().clearCategories();
    returnDepartmentProvider()
        .clearMulitpleSelectedDepartments();
    await returnDepartmentProvider().clearDepartments();
    SubscriptionProvider().subscription = null;
    returnMaterialsProvider().clearMaterials();
    returnMaterialsItemHistoryProvider()
        .clearMaterialsItemHistories();
    returnMaterialsQuantityUpdateProvider()
        .clearMaterialQuantityUpdates();
    returnMaterialsUsageActionProvider()
        .clearMaterialsUsageMainCart();
    returnMaterialsUsageProvider()
        .clearProductionMaterialsUsage();
    returnProductionItemsProvider().clearProductionItems();
    returnProductionItemHistoryProvider()
        .clearProductionItemHistories();
    returnProductionsActionProvider()
        .clearProductionMainCart();
    returnProductionRecordsProvider()
        .clearProductionRecords();
    returnData().toggleRefreshing(false);
    returnData().isSyncing = false;
    returnData().clearProducts();
    returnData().clearDepartment();
    returnQuantityUpdateProvider().clearQuantityUpdates();
    returnStorageProductProvider().clearProducts();
    returnStorageItemHistoryProvider().clearStorageItemHistories();
    returnExpensesProvider(
      context,
      listen: false,
    ).clearExpenses();
    returnNotificationProvider(
      context,
      listen: false,
    ).clearNotifications();
    returnReceiptProvider(
      context,
      listen: false,
    ).clearReceipts();
    returnBusinessSessionProviderSingle().clearSessions();
    returnReceiptProvider(
      context,
      listen: false,
    ).load(false);
    returnInvoicesProvider().clearinvoices();
    returnOrdersProvider().clearOrders();
    returnDraftsProvider().clearDrafts();
    returnPurchaseProvider().clearPurchases();
    returnPurchaseActionProvider().clearAll();
    returnSubStaffProvider().clearSubStaffs();
    returnSuppliersProvider().clearSuppliers();
    returnPermissionProvider().clearPermissions();
    returnRoomCategoriesProvider().clearCategories();
    returnRoomsProvider().clearRooms();
    returnBookingRecordsProvider().clearBookings();
    returnRoomServiceRecordsProvider().clearRecords();
    if (OnlineCartsProvider().isFeatureEnabled) {
      await OnlineCartsProvider().flushPendingDebounces();
      await OnlineCartsProvider().syncPendingCarts();
    }
    OnlineCartsProvider.suppressSync = true;
    try {
      await returnSalesProvider().clearCart();
    } finally {
      OnlineCartsProvider.suppressSync = false;
    }
    await OnlineCartsProvider().clearAll();
    clearImage();
    if (includeAuthAndShop) {
      returnShopProvider().clearShop();
    }
    returnUserProvider(context, listen: false).clearUsers();
    await returnData().clearTotalCache();
    await MainDatabase().clearAllShopData(
      includeAuthAndShop: includeAuthAndShop,
    );
  }

  TempShopClass? userShop() {
    var offlineShop = CurrentShopFunc().getCurrentShop();
    if (offlineShop != null) {
      try {
        var shops = userShops.where(
          (shop) =>
              shop.shopId == offlineShop.currentShopId,
        );
        return shops.isEmpty ? null : shops.first;
      } catch (e) {
        mainLocalLog(
          'Error With Shop First: ${e.toString()}',
        );
        return null;
      }
    } else {
      if (userShops.isNotEmpty) {
        try {
          CurrentShopFunc().createCurrentShop(
            TempCurrentShop(
              currentShopId:
                  userShops
                      .where(
                        (shop) =>
                            shop.isHeadQuarters == true,
                      )
                      .first
                      .shopId!,
            ),
          );
          var shops = userShops.where(
            (shop) => shop.isHeadQuarters == true,
          );
          return shops.isEmpty ? null : shops.first;
        } catch (e) {
          mainLocalLog(
            'Error With Shop Second: ${e.toString()}',
          );
          return null;
        }
      } else {
        return null;
      }
    }
  }

  double getVat() {
    if (userShop()?.applyVAT == true) {
      return vat;
    } else {
      return 0;
    }
  }

  double getServiceChargePercent() {
    return userShop()?.effectiveServiceChargePercent ?? 0.0;
  }

  bool isServiceChargeLoading = false;

  Future<int> updateServiceCharge({
    required bool useServiceCharge,
    double? serviceChargePercent,
  }) async {
    final current = userShop();
    if (current == null || current.shopId == null) return 0;

    isServiceChargeLoading = true;
    notifyListeners();

    final pct =
        serviceChargePercent ?? current.serviceChargePercent ?? 0.0;

    try {
      final isOnline = await connectivity.isOnline();
      if (isOnline) {
        final Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'use_service_charge': useServiceCharge,
                  'service_charge_percent': pct,
                })
                .eq('shop_id', current.shopId!)
                .select()
                .maybeSingle();
        if (res != null) {
          await _applyUpdatedShopResponse(res);
          isServiceChargeLoading = false;
          notifyListeners();
          return 1;
        }
      }

      final updated = current.copyWith(
        updatedAt: DateTime.now(),
        useServiceCharge: useServiceCharge,
        serviceChargePercent: pct,
      );
      final idx = userShops.indexWhere((s) => s.shopId == updated.shopId);
      if (idx != -1) {
        userShops[idx] = updated;
      }
      await ShopFunc().updateShop(updated);
      await UpdatedShopFunc().createUpdatedShop(UpdatedShop(shop: updated));
      setShops(userShops);
      isServiceChargeLoading = false;
      notifyListeners();
      return 1;
    } catch (e, s) {
      await mainLocalLog(
        '❌ Failed to update service charge: $e',
        error: e,
        stackTrace: s,
      );
      isServiceChargeLoading = false;
      notifyListeners();
      return 0;
    }
  }

  void clearShop() {
    userShops.clear();
    _lastShopsFetchedAt = null;
    clearImage();
    notifyListeners();
  }

  void setState() {
    notifyListeners();
  }

  void setShops(List<TempShopClass> shops) {
    userShops = shops;
    var localShop = CurrentShopFunc().getCurrentShop();
    if (shops
        .where(
          (sh) => sh.shopId == localShop?.currentShopId,
        )
        .toList()
        .isEmpty) {
      CurrentShopFunc().createCurrentShop(
        TempCurrentShop(currentShopId: shops.first.shopId!),
      );
    }
    notifyListeners();
  }

  Future<void> _applyUpdatedShopResponse(
    Map<String, dynamic> res,
  ) async {
    final updated = TempShopClass.fromJson(res);
    final idx = userShops.indexWhere(
      (s) => s.shopId == updated.shopId,
    );
    if (idx != -1) {
      userShops[idx] = updated;
    } else {
      userShops.add(updated);
    }
    await ShopFunc().updateShop(updated);
    setShops(userShops);
  }

  bool isVatLoading = false;

  Future<int> toggleApplyVAT() async {
    bool isOnline = await connectivity.isOnline();
    isVatLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'apply_vat': !userShop()!.applyVAT!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog('VAT Update Failed');
          isVatLoading = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        isVatLoading = false;
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.applyVAT = !userShop()!.applyVAT!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            // setShops(shop);
            notifyListeners();
          }
          isVatLoading = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Apply VAT Offline: ${e.toString()}",
          );
          isVatLoading = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Apply VAT: ${e.toString()}",
      );
      isVatLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool isWholeSaleLoading = false;

  Future<int> toggleWholeSale() async {
    bool isOnline = await connectivity.isOnline();
    isWholeSaleLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'whole_sale': !userShop()!.wholeSale!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog('Whole Sale Update Failed');
          isWholeSaleLoading = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        isWholeSaleLoading = false;
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.wholeSale = !userShop()!.wholeSale!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            notifyListeners();
          }
          isWholeSaleLoading = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Toggle Whole Sale Offline: ${e.toString()}",
          );
          isWholeSaleLoading = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Toggle Whole Sale: ${e.toString()}",
      );
      isWholeSaleLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool ismanageInventoryStorageLoading = false;

  Future<int> togglemanageInventoryStorage() async {
    bool isOnline = await connectivity.isOnline();
    ismanageInventoryStorageLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'manage_inventory_storage':
                      !userShop()!.manageInventoryStorage!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Manage Inventory Storage Update Failed',
          );
          ismanageInventoryStorageLoading = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        ismanageInventoryStorageLoading = false;
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.manageInventoryStorage =
              !userShop()!.manageInventoryStorage!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            // setShops(shop);
            notifyListeners();
          }
          ismanageInventoryStorageLoading = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Manage Inventory Storage Offline: ${e.toString()}",
          );
          ismanageInventoryStorageLoading = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Manage Inventory Storage: ${e.toString()}",
      );
      ismanageInventoryStorageLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool isUpdatePin = false;

  Future<int> generateNewShopPin() async {
    final random = Random.secure();
    final newPin = random
        .nextInt(10000)
        .toString()
        .padLeft(4, '0');
    final expiresAt = DateTime.now().add(
      const Duration(minutes: 4),
    );
    return updateShopPin(
      newPin: newPin,
      expiresAt: expiresAt,
    );
  }

  Future<void> refreshShopAccessPin() async {
    final shop = userShop();
    if (shop?.shopId == null) return;
    try {
      bool isOnline = await connectivity.isOnline();
      if (!isOnline) return;
      final res =
          await supabase
              .from('shops')
              .select()
              .eq('shop_id', shop!.shopId!)
              .maybeSingle();
      if (res != null) {
        await _applyUpdatedShopResponse(res);
        notifyListeners();
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Refresh Access Pin: ${e.toString()}",
      );
    }
  }

  Future<int> updateShopPin({
    required String newPin,
    DateTime? expiresAt,
  }) async {
    bool isOnline = await connectivity.isOnline();
    isUpdatePin = true;
    notifyListeners();
    final effectiveExpiresAt =
        expiresAt ??
        DateTime.now().add(const Duration(minutes: 4));
    final accessPinPayload = TempShopClass.accessPinToJson(
      newPin,
      effectiveExpiresAt,
    );
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'access_pin': newPin,
                  'access_pin_data': accessPinPayload,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog('Access Pin Update Failed');
          isUpdatePin = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        isUpdatePin = false;
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.accessPin = newPin;
          userShop()!.accessPinExpiresAt =
              effectiveExpiresAt;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            // setShops(shop);
            notifyListeners();
          }
          isUpdatePin = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Access Pin Offline: ${e.toString()}",
          );
          isUpdatePin = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Access Pin: ${e.toString()}",
      );
      isUpdatePin = false;
      notifyListeners();
      return 0;
    }
  }

  // bool isUseGroupUnitLoading = false;

  // Future<int> toggleUseGroupUnit() async {
  //   bool isOnline = await connectivity.isOnline();
  //   isUseGroupUnitLoading = true;
  //   notifyListeners();
  //   try {
  //     if (isOnline) {
  //       Map<String, dynamic>? res =
  //           await supabase
  //               .from('shops')
  //               .update({
  //                 'use_group_unit':
  //                     !userShop()!.useGroupUnit!,
  //               })
  //               .eq('shop_id', userShop()!.shopId!)
  //               .select()
  //               .maybeSingle();
  //       if (res == null) {
  //         await mainLocalLog(
  //           'Use Group Unit Update Failed',
  //         );
  //         isUseGroupUnitLoading = false;
  //         notifyListeners();
  //         return 0;
  //       }

  //       var shops = await getUserShops();
  //       setShops(shops);
  //       isUseGroupUnitLoading = false;
  //       notifyListeners();
  //       return 1;
  //     } else {
  //       try {
  //         userShop()!.updatedAt = DateTime.now();
  //         userShop()!.useGroupUnit =
  //             !userShop()!.useGroupUnit!;
  //         await ShopFunc().updateShop(userShop()!);
  //         if (userShop() != null) {
  //           await UpdatedShopFunc().createUpdatedShop(
  //             UpdatedShop(shop: userShop()!),
  //           );
  //           // setShops(shop);
  //           notifyListeners();
  //         }
  //         isUseGroupUnitLoading = false;
  //         notifyListeners();
  //         return 1;
  //       } catch (e) {
  //         await mainLocalLog(
  //           "❌ Failed to Update Use Group Unit Offline: ${e.toString()}",
  //         );
  //         isUseGroupUnitLoading = false;
  //         notifyListeners();
  //         return 0;
  //       }
  //     }
  //   } catch (e) {
  //     await mainLocalLog(
  //       "❌ Failed to Update Use Group Unit: ${e.toString()}",
  //     );
  //     isUseGroupUnitLoading = false;
  //     notifyListeners();
  //     return 0;
  //   }
  // }

  bool isTrackCartLoading = false;
  bool isManageOnlineCartLoading = false;

  Future<int> toggleManageOnlineCart() async {
    final current = userShop();
    if (current == null || current.shopId == null) return 0;
    final nextVal = !(current.manageOnlineCart ?? false);
    final isOnline = await connectivity.isOnline();
    isManageOnlineCartLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        final Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({'manage_online_cart': nextVal})
                .eq('shop_id', current.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog('Manage Online Cart Update Failed');
          isManageOnlineCartLoading = false;
          notifyListeners();
          return 0;
        }
        await _applyUpdatedShopResponse(res);
        isManageOnlineCartLoading = false;
        notifyListeners();
        return 1;
      } else {
        current.updatedAt = DateTime.now();
        current.manageOnlineCart = nextVal;
        await ShopFunc().updateShop(current);
        await UpdatedShopFunc().createUpdatedShop(UpdatedShop(shop: current));
        isManageOnlineCartLoading = false;
        notifyListeners();
        return 1;
      }
    } catch (e) {
      await mainLocalLog(
        '❌ Failed to Update Manage Online Cart: ${e.toString()}',
      );
      isManageOnlineCartLoading = false;
      notifyListeners();
      return 0;
    }
  }

  Future<int> toggleTrackCart() async {
    bool isOnline = await connectivity.isOnline();
    isTrackCartLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'track_cart': !userShop()!.trackCart!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog('Track Cart Update Failed');
          isTrackCartLoading = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        isTrackCartLoading = false;
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.trackCart = !userShop()!.trackCart!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            // setShops(shop);
            notifyListeners();
          }
          isTrackCartLoading = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Track Cart Offline: ${e.toString()}",
          );
          isTrackCartLoading = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Track Cart: ${e.toString()}",
      );
      isTrackCartLoading = false;
      notifyListeners();
      return 0;
    }
  }

  Future<int> updateTrackCartSettings({
    required bool trackCart,
    required Map<String, String> cartPinRules,
  }) async {
    final shop = userShop();
    if (shop == null || shop.shopId == null) return 0;
    final isOnline = await connectivity.isOnline();
    isTrackCartLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        final res =
            await supabase
                .from('shops')
                .update({
                  'track_cart': trackCart,
                  'cart_pin_rules': cartPinRules,
                })
                .eq('shop_id', shop.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog('Track Cart Settings Update Failed');
          isTrackCartLoading = false;
          notifyListeners();
          return 0;
        }
        await _applyUpdatedShopResponse(res);
        isTrackCartLoading = false;
        notifyListeners();
        return 1;
      } else {
        shop.updatedAt = DateTime.now();
        shop.trackCart = trackCart;
        shop.cartPinRules = Map<String, String>.from(cartPinRules);
        await ShopFunc().updateShop(shop);
        await UpdatedShopFunc().createUpdatedShop(UpdatedShop(shop: shop));
        isTrackCartLoading = false;
        notifyListeners();
        return 1;
      }
    } catch (e) {
      await mainLocalLog(
        '❌ Failed to Update Track Cart Settings: ${e.toString()}',
      );
      isTrackCartLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool isUseItemImagesLoading = false;

  bool isUseItemImagesEnabled() {
    return userShop()?.useItemImages == true;
  }

  Future<int> toggleUseItemImages() async {
    bool isOnline = await connectivity.isOnline();
    isUseItemImagesLoading = true;
    notifyListeners();
    final currentValue = userShop()?.useItemImages ?? false;
    final newValue = !currentValue;
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({'use_item_images': newValue})
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Use Item Images Update Failed',
          );
          isUseItemImagesLoading = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        isUseItemImagesLoading = false;
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.useItemImages = newValue;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            notifyListeners();
          }
          isUseItemImagesLoading = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Use Item Images Offline: ${e.toString()}",
          );
          isUseItemImagesLoading = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Use Item Images: ${e.toString()}",
      );
      isUseItemImagesLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool isOnScreenKeyboardLoading = false;

  bool isOnScreenKeyboardOn() {
    return OnScreenKeyboardPinFunc()
            .getOnScreenKeyboardPinClass()
            ?.isOn ??
        false;
  }

  Future<int> toggleOnScreenKeyboard() async {
    isOnScreenKeyboardLoading = true;
    notifyListeners();
    try {
      var res =
          await OnScreenKeyboardPinFunc()
              .toggleOnScreenKeyboard();
      notifyListeners();
      isOnScreenKeyboardLoading = false;
      return res;
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Use on Screen Keyboard: ${e.toString()}",
      );
      isOnScreenKeyboardLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool allowBulkSale = false;

  Future<int> toggleAllowBulkSale() async {
    bool isOnline = await connectivity.isOnline();
    allowBulkSale = true;
    notifyListeners();
    final nextBulkSale = !(userShop()?.bulkSale ?? false);
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({'bulk_sale': nextBulkSale})
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Bulk Sale Update Failed',
          );
          allowBulkSale = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        allowBulkSale = false;
        returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.bulkSale = nextBulkSale;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            // setShops(shop);
            notifyListeners();
          }
          allowBulkSale = false;
          returnSalesProvider().selectFistMainCart();
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Toggle Bulk Sale Offline: ${e.toString()}",
          );
          allowBulkSale = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Bulk Sale: ${e.toString()}",
      );
      allowBulkSale = false;
      notifyListeners();
      return 0;
    }
  }

  bool manageProductions = false;

  Future<int> toggleManageProductions() async {
    bool isOnline = await connectivity.isOnline();
    manageProductions = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'manage_productions':
                      !userShop()!.manageProductions!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Manage Productions Update Failed',
          );
          manageProductions = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        manageProductions = false;
        returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.manageProductions =
              !userShop()!.manageProductions!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            notifyListeners();
          }
          manageProductions = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Toggle Manage Productions Offline: ${e.toString()}",
          );
          manageProductions = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Manage Productions: ${e.toString()}",
      );
      manageProductions = false;
      notifyListeners();
      return 0;
    }
  }

  bool manageServices = false;

  Future<int> toggleManageServices() async {
    final shop = userShop();
    if (shop == null || shop.shopId == null) return 0;
    final nextValue = !(shop.manageServices ?? false);
    bool isOnline = await connectivity.isOnline();
    manageServices = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'manage_services': nextValue,
                })
                .eq('shop_id', shop.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Manage Services Update Failed',
          );
          manageServices = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        await returnServicesProvider().toggleManageService(
          value: nextValue,
        );
        if (nextValue) {
          await returnServicesProvider().fetchServices(
            shopId: shop.shopId!,
          );
        }
        manageServices = false;
        returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          shop.updatedAt = DateTime.now();
          shop.manageServices = nextValue;
          await ShopFunc().updateShop(shop);
          await UpdatedShopFunc().createUpdatedShop(
            UpdatedShop(shop: shop),
          );
          await returnServicesProvider().toggleManageService(
            value: nextValue,
          );
          if (nextValue) {
            await returnServicesProvider().loadServicesOffline(
              shop.shopId!,
            );
          }
          manageServices = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Toggle Manage Services Offline: ${e.toString()}",
          );
          manageServices = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Manage Services: ${e.toString()}",
      );
      manageServices = false;
      notifyListeners();
      return 0;
    }
  }

  bool manageProductionsStorage = false;

  Future<int> toggleManageProductionsStorage() async {
    bool isOnline = await connectivity.isOnline();
    manageProductionsStorage = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'manage_productions_storage':
                      !userShop()!
                          .manageProductionsStorage!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Manage Productions Storage Update Failed',
          );
          manageProductionsStorage = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        manageProductionsStorage = false;
        returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.manageProductionsStorage =
              !userShop()!.manageProductionsStorage!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            notifyListeners();
          }
          manageProductionsStorage = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Toggle Manage Productions Storage Offline: ${e.toString()}",
          );
          manageProductionsStorage = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Manage Productions Storage: ${e.toString()}",
      );
      manageProductionsStorage = false;
      notifyListeners();
      return 0;
    }
  }

  bool manageProductionItems = false;

  Future<int> toggleManageProductionItems() async {
    bool isOnline = await connectivity.isOnline();
    manageProductionItems = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'manage_production_items':
                      !userShop()!.manageProductionItems!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Manage Production Items Update Failed',
          );
          manageProductionItems = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        manageProductionItems = false;
        returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.manageProductionItems =
              !userShop()!.manageProductionItems!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            notifyListeners();
          }
          manageProductionItems = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Toggle Manage Production Items Offline: ${e.toString()}",
          );
          manageProductionItems = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Manage Production Items: ${e.toString()}",
      );
      manageProductionItems = false;
      notifyListeners();
      return 0;
    }
  }

  // Manage Hotel is on for this shop and the plan allows it
  // (Basic and above).
  bool isHotelOn() {
    return userShop()?.manageHotel == true &&
        GeneralSettingsAuthAction().manageHotel(
          context: null,
        );
  }

  // Manage Services is on for this shop and the plan allows it
  // (every paid plan).
  bool isServicesOn() {
    return userShop()?.manageServices == true &&
        GeneralSettingsAuthAction().manageServices(
          context: null,
        );
  }

  bool manageHotelLoading = false;

  bool roomSettingsLoading = false;

  Future<int> updateRoomSettings({
    String? bookingStartTimeString,
    String? bookingEndTimeString,
    required int? roomCleaningMinutes,
    int? overstayGraceMinutes,
    // Null leaves the setting as it is.
    bool? manageBookingsUnderDepartment,
    int? defaultEarlyCheckInBillingMode,
    double? defaultEarlyCheckInCustomAmount,
    int? defaultLateCheckOutBillingMode,
    double? defaultLateCheckOutCustomAmount,
    int? roomChangeBillingPolicy,
  }) async {
    final shop = userShop();
    if (shop == null || shop.shopId == null) return 0;
    final isOnline = await connectivity.isOnline();
    roomSettingsLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        final res =
            await supabase
                .from('shops')
                .update({
                  'booking_start_time': bookingStartTimeString,
                  'booking_end_time': bookingEndTimeString,
                  'room_cleaning_minutes': roomCleaningMinutes,
                  'overstay_grace_minutes': overstayGraceMinutes,
                  if (manageBookingsUnderDepartment != null)
                    'manage_bookings_under_department':
                        manageBookingsUnderDepartment,
                  'default_early_check_in_billing_mode':
                      defaultEarlyCheckInBillingMode ?? 0,
                  'default_early_check_in_custom_amount':
                      defaultEarlyCheckInCustomAmount,
                  'default_late_check_out_billing_mode':
                      defaultLateCheckOutBillingMode ?? 0,
                  'default_late_check_out_custom_amount':
                      defaultLateCheckOutCustomAmount,
                  if (roomChangeBillingPolicy != null)
                    'room_change_billing_policy': roomChangeBillingPolicy,
                })
                .eq('shop_id', shop.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          roomSettingsLoading = false;
          notifyListeners();
          return 0;
        }
        await _applyUpdatedShopResponse(res);
      } else {
        shop.updatedAt = DateTime.now();
        shop.bookingStartTimeString = bookingStartTimeString;
        shop.bookingEndTimeString = bookingEndTimeString;
        shop.roomCleaningMinutes = roomCleaningMinutes;
        shop.overstayGraceMinutes = overstayGraceMinutes;
        if (manageBookingsUnderDepartment != null) {
          shop.manageBookingsUnderDepartment = manageBookingsUnderDepartment;
        }
        shop.defaultEarlyCheckInBillingMode =
            defaultEarlyCheckInBillingMode ?? 0;
        shop.defaultEarlyCheckInCustomAmount =
            defaultEarlyCheckInCustomAmount;
        shop.defaultLateCheckOutBillingMode =
            defaultLateCheckOutBillingMode ?? 0;
        shop.defaultLateCheckOutCustomAmount =
            defaultLateCheckOutCustomAmount;
        if (roomChangeBillingPolicy != null) {
          shop.roomChangeBillingPolicy = roomChangeBillingPolicy;
        }
        await ShopFunc().updateShop(shop);
        await UpdatedShopFunc().createUpdatedShop(UpdatedShop(shop: shop));
      }
      roomSettingsLoading = false;
      notifyListeners();
      return 1;
    } catch (e) {
      await mainLocalLog('Failed to update room settings: $e');
      roomSettingsLoading = false;
      notifyListeners();
      return 0;
    }
  }

  Future<int> toggleManageHotel() async {
    final turnOn = !(userShop()?.manageHotel ?? false);
    bool isOnline = await connectivity.isOnline();
    manageHotelLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({'manage_hotel': turnOn})
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Manage Hotel Update Failed',
          );
          return 0;
        }
        await _applyUpdatedShopResponse(res);
      } else {
        userShop()!.updatedAt = DateTime.now();
        userShop()!.manageHotel = turnOn;
        await ShopFunc().updateShop(userShop()!);
        await UpdatedShopFunc().createUpdatedShop(
          UpdatedShop(shop: userShop()!),
        );
      }
      if (turnOn) {
        await returnRoomCategoriesProvider()
            .getCategories();
        await returnRoomsProvider().getRooms();
        await returnBookingRecordsProvider().getBookings();
        await returnRoomServiceRecordsProvider().getRecords();
      }
      return 1;
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Manage Hotel: ${e.toString()}",
      );
      return 0;
    } finally {
      manageHotelLoading = false;
      notifyListeners();
    }
  }

  bool manageCustomerReward = false;

  Future<int> toggleManageCustomerReward() async {
    bool isOnline = await connectivity.isOnline();
    manageCustomerReward = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'manage_customer_reward':
                      !(userShop()!.manageCustomerReward ??
                          true),
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Manage Customer Reward Update Failed',
          );
          manageCustomerReward = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        manageCustomerReward = false;
        returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.manageCustomerReward =
              !(userShop()!.manageCustomerReward ?? false);
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            notifyListeners();
          }
          manageCustomerReward = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Toggle Manage Customer Reward Offline: ${e.toString()}",
          );
          manageCustomerReward = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Manage Customer Reward: ${e.toString()}",
      );
      manageCustomerReward = false;
      notifyListeners();
      return 0;
    }
  }

  bool manageCustomerAccount = false;

  bool manageCustomersUnderDepartmentLoading = false;

  Future<int> toggleManageCustomersUnderDepartment() async {
    final shop = userShop();
    if (shop == null || shop.shopId == null) return 0;
    final nextValue = !(shop.manageCustomersUnderDepartment ?? true);
    final isOnline = await connectivity.isOnline();
    manageCustomersUnderDepartmentLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        final res =
            await supabase
                .from('shops')
                .update({
                  'manage_customers_under_department': nextValue,
                })
                .eq('shop_id', shop.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Manage Customers Under Department Update Failed',
          );
          manageCustomersUnderDepartmentLoading = false;
          notifyListeners();
          return 0;
        }
        await _applyUpdatedShopResponse(res);
      } else {
        shop.updatedAt = DateTime.now();
        shop.manageCustomersUnderDepartment = nextValue;
        await ShopFunc().updateShop(shop);
        await UpdatedShopFunc().createUpdatedShop(UpdatedShop(shop: shop));
      }
      manageCustomersUnderDepartmentLoading = false;
      returnCustomersSingle().notifyListeners();
      notifyListeners();
      return 1;
    } catch (e) {
      await mainLocalLog(
        'Error Toggling Manage Customers Under Department: $e',
      );
      manageCustomersUnderDepartmentLoading = false;
      notifyListeners();
      return 0;
    }
  }

  Future<int> toggleManageCustomerAccount() async {
    bool isOnline = await connectivity.isOnline();
    manageCustomerAccount = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'manage_customer_account':
                      !userShop()!.manageCustomerAccount!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Toggle Manage Customer Account Update Failed',
          );
          manageCustomerAccount = false;
          notifyListeners();
          return 0;
        }

        await _applyUpdatedShopResponse(res);
        manageCustomerAccount = false;
        returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          userShop()!.updatedAt = DateTime.now();
          userShop()!.manageCustomerAccount =
              !userShop()!.manageCustomerAccount!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            notifyListeners();
          }
          manageCustomerAccount = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Toggle Manage Customer Account Offline: ${e.toString()}",
          );
          manageCustomerAccount = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Manage Customer Account: ${e.toString()}",
      );
      manageCustomerAccount = false;
      notifyListeners();
      return 0;
    }
  }

  bool setCustomersRewardPercent = false;

  Future<int> setCustomersRewardPercentAction({
    required double amount,
  }) async {
    setCustomersRewardPercent = true;
    try {
      userShop()!.updatedAt = DateTime.now();
      userShop()!.customerPercentageReward = amount;
      await ShopFunc().updateShop(userShop()!);
      if (userShop() != null) {
        await UpdatedShopFunc().createUpdatedShop(
          UpdatedShop(shop: userShop()!),
        );
        notifyListeners();
      }
      setCustomersRewardPercent = false;
      notifyListeners();
      syncData();
      return 1;
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Toggle Manage Customer Account Offline: ${e.toString()}",
      );
      setCustomersRewardPercent = false;
      notifyListeners();
      return 0;
    }
  }

  bool manageDepartmentsLoading = false;

  Future<int> toggleManageDepartments() async {
    bool isOnline = await connectivity.isOnline();
    manageDepartmentsLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'manage_departments':
                      !userShop()!.manageDepartments!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Manage Departments Update Failed',
          );
          manageDepartmentsLoading = false;
          notifyListeners();
          return 0;
        }

        if (userShop()!.manageDepartments!) {
          await returnDepartmentProvider()
              .clearDepartments();
        }
        await _applyUpdatedShopResponse(res);
        manageDepartmentsLoading = false;
        // returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          if (userShop()!.manageDepartments!) {
            await returnDepartmentProvider()
                .clearDepartments();
          }
          userShop()!.updatedAt = DateTime.now();
          userShop()!.manageDepartments =
              !userShop()!.manageDepartments!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            // setShops(shop);
            notifyListeners();
          }
          manageDepartmentsLoading = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Manage Departments Offline: ${e.toString()}",
          );
          manageDepartmentsLoading = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Manage Departments: ${e.toString()}",
      );
      manageDepartmentsLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool isSetCloseSaleTimeLoading = false;

  Future<int> setCloseSaleTime({TimeOfDay? time}) async {
    bool isOnline = await connectivity.isOnline();
    isSetCloseSaleTimeLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'close_sale_time': timeOfDayToPostgres(
                    time,
                  ),
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog('Close Sale Update Failed');
          isSetCloseSaleTimeLoading = false;
          notifyListeners();
          return 0;
        }

        // if (userShop()!.useCloseSale!) {
        //   returnDepartmentProvider().selectDepartment();
        // }
        await _applyUpdatedShopResponse(res);
        isSetCloseSaleTimeLoading = false;
        // returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          // if (userShop()!.useCloseSale!) {
          //   returnDepartmentProvider().selectDepartment();
          // }
          userShop()!.updatedAt = DateTime.now();
          userShop()!.closeSaleTimeString =
              time != null
                  ? timeOfDayToPostgres(time)
                  : null;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            // setShops(shop);
            notifyListeners();
          }
          isSetCloseSaleTimeLoading = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Close Sale Offline: ${e.toString()}",
          );
          isSetCloseSaleTimeLoading = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Close Sale: ${e.toString()}",
      );
      isSetCloseSaleTimeLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool isBusinessSessionSettingsLoading = false;

  Future<int> updateBusinessSessionSettings({
    bool? enableBusinessSessions,
    String? businessOpenRule,
    String? businessCloseRule,
    String? autoOpenTimeString,
    String? autoCloseTimeString,
    bool clearAutoOpenTime = false,
    bool clearAutoCloseTime = false,
    List<String>? sessionControlledRecords,
    Map<String, dynamic>? departmentSessionSchedules,
    bool updateDepartmentSchedules = false,
    bool? allowCloseWithOpenCarts,
    bool? sessionPerDepartment,
  }) async {
    final current = userShop();
    if (current == null || current.shopId == null) return 0;

    isBusinessSessionSettingsLoading = true;
    notifyListeners();

    final newEnabled =
        enableBusinessSessions ?? current.enableBusinessSessions ?? false;
    final newOpenRule =
        businessOpenRule ?? current.businessOpenRule ?? 'manual';
    final newCloseRule =
        businessCloseRule ?? current.businessCloseRule ?? 'manual';
    final newAutoOpen =
        clearAutoOpenTime
            ? null
            : (autoOpenTimeString ?? current.autoOpenTimeString);
    final newAutoClose =
        clearAutoCloseTime
            ? null
            : (autoCloseTimeString ?? current.autoCloseTimeString);
    final newControlled =
        sessionControlledRecords ?? current.sessionControlledRecords;
    final newDeptSchedules =
        updateDepartmentSchedules
            ? departmentSessionSchedules
            : current.departmentSessionSchedules;
    final newAllowCloseWithOpenCarts =
        allowCloseWithOpenCarts ?? current.allowCloseWithOpenCarts ?? false;
    final newSessionPerDepartment =
        sessionPerDepartment ?? current.sessionPerDepartment ?? true;

    try {
      final isOnline = await connectivity.isOnline();
      if (isOnline) {
        final Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'enable_business_sessions': newEnabled,
                  'business_open_rule': newOpenRule,
                  'business_close_rule': newCloseRule,
                  'auto_open_time': newAutoOpen,
                  'auto_close_time': newAutoClose,
                  'session_controlled_records': newControlled,
                  if (updateDepartmentSchedules)
                    'department_session_schedules': newDeptSchedules,
                  'allow_close_with_open_carts': newAllowCloseWithOpenCarts,
                  'session_per_department': newSessionPerDepartment,
                })
                .eq('shop_id', current.shopId!)
                .select()
                .maybeSingle();
        if (res != null) {
          await _applyUpdatedShopResponse(res);
          isBusinessSessionSettingsLoading = false;
          notifyListeners();
          return 1;
        }
      }

      // Offline or fallback: update locally & queue UpdatedShop
      final updated = current.copyWith(
        updatedAt: DateTime.now(),
        enableBusinessSessions: newEnabled,
        businessOpenRule: newOpenRule,
        businessCloseRule: newCloseRule,
        autoOpenTimeString: newAutoOpen,
        clearAutoOpenTime: clearAutoOpenTime,
        autoCloseTimeString: newAutoClose,
        clearAutoCloseTime: clearAutoCloseTime,
        sessionControlledRecords: newControlled,
        departmentSessionSchedules: newDeptSchedules,
        clearDepartmentSessionSchedules:
            updateDepartmentSchedules && newDeptSchedules == null,
        allowCloseWithOpenCarts: newAllowCloseWithOpenCarts,
        sessionPerDepartment: newSessionPerDepartment,
      );
      final idx = userShops.indexWhere((s) => s.shopId == updated.shopId);
      if (idx != -1) {
        userShops[idx] = updated;
      }
      await ShopFunc().updateShop(updated);
      await UpdatedShopFunc().createUpdatedShop(UpdatedShop(shop: updated));
      setShops(userShops);
      isBusinessSessionSettingsLoading = false;
      notifyListeners();
      return 1;
    } catch (e, s) {
      await mainLocalLog(
        '❌ Failed to update business session settings: $e',
        error: e,
        stackTrace: s,
      );
      isBusinessSessionSettingsLoading = false;
      notifyListeners();
      return 0;
    }
  }

  bool printSalesDocketLoading = false;

  Future<int> togglePrintSalesDocket() async {
    bool isOnline = await connectivity.isOnline();
    printSalesDocketLoading = true;
    notifyListeners();
    try {
      if (isOnline) {
        Map<String, dynamic>? res =
            await supabase
                .from('shops')
                .update({
                  'print_sales_docket':
                      !userShop()!.printSalesDocket!,
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res == null) {
          await mainLocalLog(
            'Print Sales Docket Update Failed',
          );
          printSalesDocketLoading = false;
          notifyListeners();
          return 0;
        }

        // if (userShop()!.printSalesDocket!) {
        //   returnDepartmentProvider().selectDepartment();
        // }
        await _applyUpdatedShopResponse(res);
        printSalesDocketLoading = false;
        // returnSalesProvider().selectFistMainCart();
        notifyListeners();
        return 1;
      } else {
        try {
          // if (userShop()!.manageDepartments!) {
          //   returnDepartmentProvider().selectDepartment();
          // }
          userShop()!.updatedAt = DateTime.now();
          userShop()!.printSalesDocket =
              !userShop()!.printSalesDocket!;
          await ShopFunc().updateShop(userShop()!);
          if (userShop() != null) {
            await UpdatedShopFunc().createUpdatedShop(
              UpdatedShop(shop: userShop()!),
            );
            // setShops(shop);
            notifyListeners();
          }
          printSalesDocketLoading = false;
          notifyListeners();
          return 1;
        } catch (e) {
          await mainLocalLog(
            "❌ Failed to Update Print Sales Docket Offline: ${e.toString()}",
          );
          printSalesDocketLoading = false;
          notifyListeners();
          return 0;
        }
      }
    } catch (e) {
      await mainLocalLog(
        "❌ Failed to Update Print Sales Docket: ${e.toString()}",
      );
      printSalesDocketLoading = false;
      notifyListeners();
      return 0;
    }
  }

  String name = '';
  String country = '';
  String? email;
  String? phone;
  String state = '';
  String city = '';
  String address = '';
  String tempRole = 'Owner';

  void setRole(String newRole) {
    tempRole = newRole;
    notifyListeners();
  }

  // List<String> roles = ['Owner', 'General Manager'];

  double? generalPercentDiscount;
  double? generalFixedDiscount;

  int discountIndex = 0;

  double? currentDiscount() {
    return userShop()!.fixedDiscount ??
        userShop()!.percentDiscount;
  }

  void switchDiscountIndex(int index) {
    discountIndex = index;
    notifyListeners();
  }

  void clearDiscountsCache() {
    generalPercentDiscount = null;
    generalFixedDiscount = null;
    notifyListeners();
  }

  void setGeneralPercentageDiscountCache(double? discount) {
    generalPercentDiscount = discount;
    generalFixedDiscount = null;
    notifyListeners();
  }

  void setGeneralFixedDiscountCache(double? discount) {
    generalPercentDiscount = null;
    generalFixedDiscount = discount;
    notifyListeners();
  }

  Future<void> setFixedDiscount({double? discount}) async {
    var isOnline = await connectivity.isOnline();
    if (isOnline) {
      try {
        var res =
            await supabase
                .from('shops')
                .update({
                  'fixed_discount': discount?.toDouble(),
                  'percent_discount': null,
                  'updated_at':
                      DateTime.now().toIso8601String(),
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res != null) {
          await _applyUpdatedShopResponse(res);
        }
      } catch (e) {
        await mainLocalLog(
          '❌❌ Error Updating Fixed Discount Online: ${e.toString()}',
        );
      }
    } else {
      try {
        // TempShopClass? shop = ShopFunc().getShop();
        userShop()!.updatedAt = DateTime.now();
        userShop()!.fixedDiscount = discount?.toDouble();
        userShop()!.percentDiscount = null;
        await ShopFunc().updateShop(userShop()!);
        if (userShop() != null) {
          await UpdatedShopFunc().createUpdatedShop(
            UpdatedShop(shop: userShop()!),
          );
          // setShops(shop);
          notifyListeners();
        }
      } catch (e) {
        await mainLocalLog(
          "❌ Failed to Set Fixed Discount Offline: ${e.toString()}",
        );
      }
    }
  }

  Future<void> setPercentDiscount({
    double? discount,
  }) async {
    var isOnline = await connectivity.isOnline();
    if (isOnline) {
      try {
        var res =
            await supabase
                .from('shops')
                .update({
                  'fixed_discount': null,
                  'percent_discount': discount?.toDouble(),
                  'updated_at':
                      DateTime.now().toIso8601String(),
                })
                .eq('shop_id', userShop()!.shopId!)
                .select()
                .maybeSingle();
        if (res != null) {
          await _applyUpdatedShopResponse(res);
        }
        clearDiscountsCache();
      } catch (e) {
        await mainLocalLog(
          '❌❌ Error Updating Percentage Discount Online: ${e.toString()}',
        );
      }
    } else {
      try {
        // TempShopClass? shop = ShopFunc().getShop();
        userShop()!.updatedAt = DateTime.now();
        userShop()!.fixedDiscount = null;
        userShop()!.percentDiscount = discount?.toDouble();
        await ShopFunc().updateShop(userShop()!);
        if (userShop() != null) {
          await UpdatedShopFunc().createUpdatedShop(
            UpdatedShop(shop: userShop()!),
          );
          // setShops(shop);
          notifyListeners();
        }
        clearDiscountsCache();
      } catch (e) {
        await mainLocalLog(
          "❌ Failed to Set Percentage Discount Offline: ${e.toString()}",
        );
      }
    }
  }

  //
  //
  //
  //
  //
  //
  //
  //

  //
  //
  //
  //

  Future<void> updateShopSync() async {
    try {
      bool isOnline = await connectivity.isOnline();
      await mainLocalLog(
        UpdatedShopFunc()
            .getUpdatedShop()
            .length
            .toString(),
      );

      if (UpdatedShopFunc().getUpdatedShop().isNotEmpty &&
          isOnline) {
        final updatedShop =
            UpdatedShopFunc().getUpdatedShop();

        for (final updated in updatedShop) {
          final localShop = updated.shop;

          localShop.updatedAt ??= DateTime.now().toUtc();

          if (localShop.shopId == null) {
            await mainLocalLog(
              '⚠️ Local shopId is null, skipping',
            );
            continue;
          }
          final remoteData =
              await supabase
                  .from('shops')
                  .select('shop_id, updated_at')
                  .eq('shop_id', localShop.shopId!)
                  .maybeSingle();

          if (remoteData == null) {
            await supabase
                .from('shops')
                .insert(localShop.toJson());
            await mainLocalLog(
              'Inserted Shop with Shop Id ${localShop.shopId}',
            );
            await UpdatedShopFunc().deleteUpdatedShop(
              localShop.shopId!,
            );
          } else {
            final remoteUpdatedAtRaw =
                remoteData['updated_at'];
            final remoteUpdatedAt =
                remoteUpdatedAtRaw == null
                    ? null
                    : DateTime.parse(
                      remoteUpdatedAtRaw,
                    ).toUtc();

            localShop.updatedAt =
                (localShop.updatedAt ?? DateTime.now())
                    .toUtc();
            await mainLocalLog(
              "Local updatedAt: ${localShop.updatedAt}",
            );
            await mainLocalLog(
              "Remote updatedAt: $remoteUpdatedAt",
            );

            if (remoteUpdatedAt == null ||
                localShop.updatedAt!.isAfter(
                  remoteUpdatedAt,
                )) {
              await supabase
                  .from('shops')
                  .update(localShop.toJson())
                  .eq('shop_id', localShop.shopId!);
              await mainLocalLog(
                'Updated Shop with shopId ${localShop.shopId}',
              );
              await UpdatedShopFunc().deleteUpdatedShop(
                localShop.shopId!,
              );
            } else {
              await mainLocalLog(
                'Skipped Shop ${localShop.shopId}, remote is newer ✅',
              );
            }
          }
        }

        await UpdatedShopFunc().clearUpdatedShop();
        await mainLocalLog('Unsynced updated Shop cleared');
        await mainLocalLog('Mounted, refreshing Shop ✅');
        await getUserShops();
      }
    } catch (e) {
      await mainLocalLog('Shop Update failed ❌: $e');
    }
  }

  //
  //
  //

  Future<void> uploadShopLogoSync(
    // BuildContext context,
  ) async {
    try {
      bool isOnline = await connectivity.isOnline();
      await mainLocalLog(
        CreatedShopLogosFunc().getCreatedLogo().toString(),
      );

      final currentShopId = userShop()?.shopId;
      final createdLogo = CreatedShopLogosFunc()
          .getCreatedLogo(shopId: currentShopId);
      if (createdLogo != null &&
          currentShopId != null &&
          isOnline) {
        final previousLogoUrl = userShop()?.logoUrl;
        var filePath = createdLogo.imageName;
        var imageBytes = base64Decode(createdLogo.logoPath);
        var mimeType = "image/${filePath.split('.').last}";

        try {
          await supabase.storage
              .from('logos')
              .uploadBinary(
                filePath,
                imageBytes,
                fileOptions: FileOptions(
                  contentType: mimeType,
                ),
              );

          final String publicUrl = supabase.storage
              .from('logos')
              .getPublicUrl(filePath);

          await supabase
              .from('shops')
              .update({
                'logo_url': publicUrl,
                'image_height': createdLogo.imageHeight,
                'image_width': createdLogo.imageWidth,
              })
              .eq('shop_id', currentShopId);
          userShop()!.logoUrl = publicUrl;
          userShop()!.imageHeight = createdLogo.imageHeight;
          userShop()!.imageWidth = createdLogo.imageWidth;
          selectedLogo = imageBytes;
          _selectedLogoUrl = publicUrl;
          imageHeight = createdLogo.imageHeight;
          imageWidth = createdLogo.imageWidth;
          notifyListeners();
          await _deleteOldLogoFromStorage(previousLogoUrl);
          await mainLocalLog(
            '✅  Online Logo uploaded and saved successfully!',
          );
          await ShopLogosFunc().createLogo(
            TempShopLogos(
              logoPath: base64Encode(imageBytes),
              imageName: filePath,
              imageHeight: createdLogo.imageHeight,
              imageWidth: createdLogo.imageWidth,
            ),
            // ignore: use_build_context_synchronously
          );
        } catch (e) {
          await mainLocalLog('❌ Error Syncing logo: $e');
        }

        await CreatedShopLogosFunc().clearCreatedLogos();
        await mainLocalLog(
          'Unsynced updated Shop Logo cleared',
        );
        await mainLocalLog('Mounted, refreshing Shop ✅');
        await getUserShops();
      }
    } catch (e) {
      await mainLocalLog('Logo Sync failed ❌: $e');
    }
  }

  //
  //
  //
  //

  Future<int> updateShopSocials({
    required String? face,
    required String? insta,
  }) async {
    bool isOnline = await connectivity.isOnline();
    if (isOnline) {
      try {
        final response =
            await supabase
                .from('shops')
                .update({
                  'insta_handle': insta,
                  'facebook_handle': face,
                  'updated_at':
                      DateTime.now().toIso8601String(),
                })
                .eq('shop_id', userShop()!.shopId!)
                .maybeSingle();
        final shop = await getUserShops();

        if (response != null) {
          setShops(shop);
          notifyListeners();
        }
        return 1;
      } catch (e) {
        await mainLocalLog(
          "❌ Failed to update location Online: $e",
        );
        return 0;
      }
    } else {
      try {
        // TempShopClass? shop = ShopFunc().getShop();
        userShop()!.updatedAt = DateTime.now();
        userShop()!.instaHandle = insta;
        userShop()!.faceBookHandle = face;
        await ShopFunc().updateShop(userShop()!);
        if (userShop() != null) {
          await UpdatedShopFunc().createUpdatedShop(
            UpdatedShop(shop: userShop()!),
          );
          // setShops(shop);
          notifyListeners();
        }
        return 1;
      } catch (e) {
        await mainLocalLog(
          "❌ Failed to update location Offline: $e",
        );
        return 0;
      }
    }
  }

  Future<Uint8List?> fetchImageBytes(
    String imageUrl,
  ) async {
    try {
      final response = await http.get(Uri.parse(imageUrl));
      if (response.statusCode == 200) {
        return response.bodyBytes;
      } else {
        await mainLocalLog(
          '⚠️ Failed to load image: ${response.statusCode}',
        );
        return null;
      }
    } catch (e) {
      await mainLocalLog(
        '❌ Error fetching image bytes: $e',
      );
      return null;
    }
  }

  Future<ui.Image> getImageInfo(
    Uint8List imageBytes,
  ) async {
    final Completer<ui.Image> completer = Completer();
    ui.decodeImageFromList(imageBytes, (ui.Image img) {
      completer.complete(img);
    });
    return completer.future;
  }

  final ImagePicker _picker = ImagePicker();
  Uint8List? selectedLogo;
  String? _selectedLogoUrl;
  XFile? rawImage;
  // String? imageName;
  int? imageWidth;
  int? imageHeight;

  void clearImage() {
    selectedLogo = null;
    _selectedLogoUrl = null;
    imageWidth = null;
    imageHeight = null;
    rawImage = null;
    logoPicked = false;
    mainLocalLog('Image Cleared');
    notifyListeners();
  }

  Future<void> _deleteOldLogoFromStorage(
    String? logoUrl,
  ) async {
    if (logoUrl == null || logoUrl.isEmpty) return;
    try {
      final uri = Uri.tryParse(logoUrl);
      if (uri == null) return;
      const marker = '/object/public/logos/';
      final idx = uri.path.indexOf(marker);
      if (idx == -1) return;
      final objectPath = uri.path.substring(
        idx + marker.length,
      );
      if (objectPath.isNotEmpty) {
        await supabase.storage.from('logos').remove([
          objectPath,
        ]);
      }
    } catch (e) {
      await mainLocalLog(
        '⚠️ Failed to delete old logo: $e',
      );
    }
  }

  bool logoPicked = false;

  void switchLogoPicked(bool value) {
    logoPicked = value;
    mainLocalLog(
      "Logo Picked Value is Now: ${logoPicked.toString()}",
    );
    notifyListeners();
  }

  Future<XFile?> pickLogoImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );

      if (image == null) {
        await mainLocalLog('No image selected.');
        return null;
      }

      final Uint8List imageBytes =
          await image.readAsBytes();

      final imageSize = await getImageInfo(imageBytes);

      imageWidth = imageSize.width;
      imageHeight = imageSize.height;
      selectedLogo = imageBytes;
      rawImage = image;
      await mainLocalLog(
        'Image selected: ${image.name} (${imageBytes.length} $imageHeight x $imageWidth bytes)',
      );
      switchLogoPicked(true);
      notifyListeners();
      return image;
    } catch (e) {
      await mainLocalLog('Error picking image: $e');
      return null;
    }
  }

  Future<Uint8List?> getLogoImage(
    BuildContext context,
  ) async {
    bool isOnline = await connectivity.isOnline();

    if (isOnline) {
      try {
        await getUserShops();
        final currentShop = userShop();
        final logoUrl = currentShop?.logoUrl;
        if (currentShop == null ||
            logoUrl == null ||
            currentShop.imageHeight == null ||
            currentShop.imageWidth == null) {
          clearImage();
          return null;
        }

        if (selectedLogo != null &&
            _selectedLogoUrl == logoUrl) {
          imageHeight = currentShop.imageHeight;
          imageWidth = currentShop.imageWidth;
          return selectedLogo;
        }

        final onlineBytes = await fetchImageBytes(logoUrl);

        if (onlineBytes != null) {
          await ShopLogosFunc().createLogo(
            TempShopLogos(
              logoPath: base64Encode(onlineBytes),
              imageName: logoUrl,
              imageHeight: currentShop.imageHeight!,
              imageWidth: currentShop.imageWidth!,
            ),
            // ignore: use_build_context_synchronously
          );
          selectedLogo = onlineBytes;
          _selectedLogoUrl = logoUrl;
          imageHeight = currentShop.imageHeight;
          imageWidth = currentShop.imageWidth;
          notifyListeners();
        } else {
          clearImage();
        }
        return onlineBytes;
      } catch (e) {
        await mainLocalLog(
          '❌❌ Get Logo Error: ${e.toString()}',
        );
        clearImage();
        return null;
      }
    } else {
      try {
        await getUserShops();
        final currentShop = userShop();
        var logo = ShopLogosFunc().getLogo(
          shopId: currentShop?.shopId,
        );
        if (logo == null || currentShop == null) {
          clearImage();
          return null;
        } else {
          var imageBytes = base64Decode(logo.logoPath);
          selectedLogo = imageBytes;
          _selectedLogoUrl = currentShop.logoUrl;
          imageHeight =
              currentShop.imageHeight ?? logo.imageHeight;
          imageWidth =
              currentShop.imageWidth ?? logo.imageWidth;
          notifyListeners();
          return imageBytes;
        }
      } catch (e) {
        await mainLocalLog(
          '❌❌ Get Logo Offline Error: ${e.toString()}',
        );
        clearImage();
        return null;
      }
    }
  }

  Future<String> uploadLogo({
    required XFile image,
    required BuildContext context,
  }) async {
    final bool isOnline = await connectivity.isOnline();
    final imageBytes = await image.readAsBytes();
    final String ext =
        image.name.split('.').last.toLowerCase();

    final String mimeType = switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'application/octet-stream',
    };

    final String filePath =
        'logos/${userShop()!.shopId!}-${DateTime.now().millisecondsSinceEpoch}.$ext';
    final previousLogoUrl = userShop()?.logoUrl;
    if (isOnline) {
      try {
        await supabase.storage
            .from('logos')
            .uploadBinary(
              filePath,
              imageBytes,
              fileOptions: FileOptions(
                contentType: mimeType,
              ),
            );

        final String publicUrl = supabase.storage
            .from('logos')
            .getPublicUrl(filePath);

        await supabase
            .from('shops')
            .update({
              'logo_url': publicUrl,
              'image_height': imageHeight,
              'image_width': imageWidth,
            })
            .eq('shop_id', userShop()!.shopId!);
        userShop()!.logoUrl = publicUrl;
        userShop()!.imageHeight = imageHeight;
        userShop()!.imageWidth = imageWidth;
        _selectedLogoUrl = publicUrl;
        notifyListeners();
        await _deleteOldLogoFromStorage(previousLogoUrl);
        await mainLocalLog(
          '✅  Online Logo uploaded and saved successfully!',
        );
        await ShopLogosFunc().createLogo(
          TempShopLogos(
            logoPath: base64Encode(imageBytes),
            imageName: filePath,
            imageHeight: imageHeight!,
            imageWidth: imageWidth!,
          ),
          // ignore: use_build_context_synchronously
        );
        return 'success';
      } catch (e) {
        await mainLocalLog('❌ Error uploading logo: $e');
        clearImage();
        return 'Error uploading logo: ${e.toString()}';
      }
    } else {
      try {
        await ShopLogosFunc().createLogo(
          TempShopLogos(
            logoPath: base64Encode(imageBytes),
            imageName: filePath,
            imageHeight: imageHeight!,
            imageWidth: imageWidth!,
          ),
          // ignore: use_build_context_synchronously
        );
        await CreatedShopLogosFunc().createCreatedShopLogo(
          TempShopLogos(
            logoPath: base64Encode(imageBytes),
            imageName: filePath,
            imageHeight: imageHeight!,
            imageWidth: imageWidth!,
          ),
          context,
        );
        // userShop()!.logoUrl = publicUrl;
        userShop()!.imageHeight = imageHeight;
        userShop()!.imageWidth = imageWidth;
        notifyListeners();
        await mainLocalLog(
          '✅  Offline Logo uploaded and saved successfully!',
        );
        return 'success';
      } catch (e) {
        await mainLocalLog(
          '❌❌ Upload Logo Offline Error: ${e.toString()}',
        );
        clearImage();
        return 'Error uploading logo: The File extension type you selected is not Support. Please Select .jpeg, .jpg, or .png images.';
      }
    }
  }

  // The shop's logo from this device's cache, without the network, so
  // documents printed before the receipt page or the template editor
  // has loaded it still carry the logo. Nothing changes when a logo is
  // already loaded or the shop has none.
  void loadCachedLogo() {
    final currentShop = userShop();
    if (currentShop == null || selectedLogo != null) return;
    final pendingUpload = CreatedShopLogosFunc().getCreatedLogo(
      shopId: currentShop.shopId,
    );
    if (currentShop.logoUrl == null && pendingUpload == null) return;
    try {
      final cached = ShopLogosFunc().getLogo(
        shopId: currentShop.shopId,
      );
      if (cached == null) return;
      selectedLogo = base64Decode(cached.logoPath);
      _selectedLogoUrl = currentShop.logoUrl;
      imageHeight = currentShop.imageHeight ?? cached.imageHeight;
      imageWidth = currentShop.imageWidth ?? cached.imageWidth;
      notifyListeners();
    } catch (e) {
      mainLocalLog('❌ Load Cached Logo Error: $e');
    }
  }

  // Picks an image and saves it straight away as the shop's logo, for
  // every document (uploadLogo: online upload, or queued offline).
  // 'cancelled' when nothing was picked; on failure the previous logo
  // stays.
  Future<String> pickAndSaveLogo(BuildContext context) async {
    final previousLogo = selectedLogo;
    final previousUrl = _selectedLogoUrl;
    final previousWidth = imageWidth;
    final previousHeight = imageHeight;
    final picked = await pickLogoImage();
    if (picked == null || !context.mounted) return 'cancelled';
    final res = await uploadLogo(image: picked, context: context);
    logoPicked = false;
    rawImage = null;
    if (res != 'success') {
      selectedLogo = previousLogo;
      _selectedLogoUrl = previousUrl;
      imageWidth = previousWidth;
      imageHeight = previousHeight;
    }
    notifyListeners();
    return res;
  }

  // Removes the shop's logo from every document: clears it here and in
  // the cache, then updates the shop online (deleting the old file) or
  // queues the shop update offline.
  Future<String> removeLogo() async {
    final shop = userShop();
    if (shop == null || shop.shopId == null) return 'No shop selected';
    final isOnline = await connectivity.isOnline();
    final previousLogoUrl = shop.logoUrl;
    shop.logoUrl = null;
    shop.imageHeight = null;
    shop.imageWidth = null;
    shop.updatedAt = DateTime.now();
    clearImage();
    await ShopLogosFunc().clearLogos();
    await CreatedShopLogosFunc().clearCreatedLogos();
    if (isOnline) {
      try {
        await supabase
            .from('shops')
            .update({
              'logo_url': null,
              'image_height': null,
              'image_width': null,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('shop_id', shop.shopId!);
        await ShopFunc().updateShop(shop);
        await _deleteOldLogoFromStorage(previousLogoUrl);
        return 'success';
      } catch (e) {
        await mainLocalLog(
          '❌ Failed to remove logo online, queued instead: $e',
        );
      }
    }
    try {
      await ShopFunc().updateShop(shop);
      await UpdatedShopFunc().createUpdatedShop(UpdatedShop(shop: shop));
      return 'success';
    } catch (e) {
      await mainLocalLog('❌ Failed to remove logo offline: $e');
      return e.toString();
    }
  }

  TempBarcodePrinterClass? printerCache;

  void setPrinterCache() {
    printerCache =
        BarcodePrinterLocalFunc()
            .getbarcodePrinterLocal()
            ?.printer;
  }

  CustomLabelPrinterSettings? customLabelPrinterSettings;

  PrinterSettings? printerSettings;

  PriceTagPrinterSettings? priceTagPrinterSettings;

  PriceAndBarcodePrinterSettings?
  priceAndBarcodePrinterSettings;

  void setPrinterSettingsCache() {
    printerSettings =
        BarcodePrinterLocalFunc()
            .getbarcodePrinterLocal()
            ?.settings ??
        PrinterSettings(
          widthMm: defaultPrinterSettings.widthMm,
          heightMm: defaultPrinterSettings.heightMm,
          startX: defaultPrinterSettings.startX,
          startY: defaultPrinterSettings.startY,
          gapMm: defaultPrinterSettings.gapMm,
          barcodeHeight:
              defaultPrinterSettings.barcodeHeight,
          barcodeScale: defaultPrinterSettings.barcodeScale,
          verticalSpacing:
              defaultPrinterSettings.verticalSpacing,
        );

    priceTagPrinterSettings =
        PriceTagPrinterFunc()
            .getPriceTagPrinterLocal()
            ?.settings ??
        defaultPriceTagPrinterSettings;

    priceAndBarcodePrinterSettings =
        PriceAndBarcodePrinterLocalFunc()
            .getpriceAndBarcodePrinterLocal()
            ?.settings ??
        defaultPriceAndBarcodePrinterSettings;
  }

  CustomLabelPrinterSettings
  defaultCustomLabelPrinterSettings =
      CustomLabelPrinterSettings(
        widthMm: 58,
        heightMm: 25,
        startX: 25,
        startY: 65,
        labelHeight: 70,
        labelScale: 3,
      );

  PrinterSettings defaultPrinterSettings = PrinterSettings(
    widthMm: 58,
    heightMm: 25,
    startX: 25,
    startY: 65,
    gapMm: 2,
    barcodeHeight: 70,
    barcodeScale: 3,
    verticalSpacing: 10,
  );

  PriceAndBarcodePrinterSettings
  defaultPriceAndBarcodePrinterSettings =
      PriceAndBarcodePrinterSettings(
        widthMm: 58,
        heightMm: 25,
        startX: 25,
        startY: 55,
        gapMm: 2,
        barcodeHeight: 70,
        barcodeScale: 3,
        verticalSpacing: 10,
      );

  PriceTagPrinterSettings defaultPriceTagPrinterSettings =
      PriceTagPrinterSettings(
        startPriceY: 90,
        labelWidth: 58,
        gapMm: 2,
        verticalSpacing: 20,
      );

  bool isDesktop() {
    if (!kIsWeb) {
      if (Platform.isLinux ||
          Platform.isMacOS ||
          Platform.isWindows) {
        return true;
      } else {
        return false;
      }
    } else {
      return false;
    }
  }

  Future<void> updateCustomLabelPrinterSettings(
    CustomLabelPrinterSettings
    customLabelPrinterSettingsNew,
  ) async {
    if (isDesktop()) {
      await CustomLabelPrinterFunc()
          .insertCustomLabelPrinter(
            CustomLabelPrinterLocal(
              printer: printerCache!,
              settings: customLabelPrinterSettingsNew,
            ),
          );

      customLabelPrinterSettings =
          customLabelPrinterSettingsNew;
      notifyListeners();
    }
  }

  Future<void> updatePrinterSettings(
    PrinterSettings newSettings,
    PriceTagPrinterSettings priceNewSettings,
    PriceAndBarcodePrinterSettings
    priceAndBarcodePrinterSettingsNew,
  ) async {
    if (isDesktop()) {
      await BarcodePrinterLocalFunc().insertbarcodePrinter(
        BarcodePrinterLocal(
          printer: printerCache!,
          settings: newSettings,
        ),
      );
      await PriceTagPrinterFunc().insertPriceTagPrinter(
        PriceTagPrinterLocal(
          printer: printerCache!,
          settings: priceNewSettings,
        ),
      );
      await PriceAndBarcodePrinterLocalFunc()
          .insertpriceBarcodeAndPrinter(
            PriceAndBarcodePrinterLocal(
              printer: printerCache!,
              settings: priceAndBarcodePrinterSettingsNew,
            ),
          );
      printerSettings = newSettings;
      priceTagPrinterSettings = priceNewSettings;
      priceAndBarcodePrinterSettings =
          priceAndBarcodePrinterSettingsNew;
      notifyListeners();
    }
  }

  List<TempBarcodePrinterClass> printers = [];

  void listPrintersSub(TempBarcodePrinterClass printer) {
    printers.add(printer);
    // notifyListeners();
  }

  void clearPrinters() {
    printers.clear();
    // notifyListeners();
  }

  Future<void> selectPrinter(
    TempBarcodePrinterClass newPrinter,
    BuildContext context,
  ) async {
    if (isDesktop()) {
      showDialog(
        context: context,
        builder: (confirmDialog) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'This printer will be automatically used to print all your subsiquent barcodes, unless if you select another.',
            title: 'Select Printer?',
            action: () {
              Navigator.of(confirmDialog).pop();
              if (BarcodePrinterLocalFunc()
                      .getbarcodePrinterLocal() ==
                  null) {
                BarcodePrinterLocalFunc()
                    .insertbarcodePrinter(
                      BarcodePrinterLocal(
                        printer: newPrinter,
                        settings: defaultPrinterSettings,
                      ),
                    );
              } else {
                BarcodePrinterLocalFunc()
                    .insertbarcodePrinter(
                      BarcodePrinterLocal(
                        printer: newPrinter,
                        settings: printerSettings!,
                      ),
                    );
              }
              printerCache = newPrinter;
              notifyListeners();
            },
          );
        },
      );
    }
  }

  ReceiptPrinterClass? getReceiptPrinter() {
    return ReceiptPrinterFunc().getReceiptPrinterClass();
  }

  void notifyReceiptPrinterChanged() {
    notifyListeners();
  }

  Future<void> selectReceiptPrinter(
    ReceiptPrinterClass newPrinter,
    bool isPaperSize,
    BuildContext context,
  ) async {
    if (isDesktop()) {
      showDialog(
        context: context,
        builder: (confirmDialog) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'This printer${isPaperSize ? " Paper Size" : ''} will be automatically used to print all your subsiquent Receipt, unless if you select another.',
            title:
                'Select Printer${isPaperSize ? " Paper Size" : ''}?',
            action: () {
              Navigator.of(confirmDialog).pop();
              if (ReceiptPrinterFunc()
                      .getReceiptPrinterClass() ==
                  null) {
                ReceiptPrinterFunc().insertPrinter(
                  newPrinter,
                );
              } else {
                ReceiptPrinterFunc().insertPrinter(
                  newPrinter,
                );
              }
              // printerCache = newPrinter;
              notifyListeners();
            },
          );
        },
      );
    }
  }

  List<PaymentMethod> getCustomPaymentMethods() {
    return List<PaymentMethod>.from(
      userShop()?.customPaymentMethods ?? [],
    );
  }

  List<String> getAllBankMethods() {
    final list = getCustomPaymentMethods();
    if (list.isEmpty) {
      return [PaymentMethods.bank];
    }
    return list.map((e) => e.displayName).toList();
  }

  Future<void> updateCustomPaymentMethods(
    List<PaymentMethod> methods,
  ) async {
    final currentShop = userShop();
    if (currentShop == null) return;
    currentShop.customPaymentMethods = methods;
    currentShop.updatedAt = DateTime.now();

    bool isOnline = await connectivity.isOnline();
    if (isOnline) {
      try {
        await supabase
            .from('shops')
            .update({
              'custom_payment_methods':
                  methods.map((e) => e.toJson()).toList(),
              'updated_at':
                  DateTime.now().toIso8601String(),
            })
            .eq('shop_id', currentShop.shopId!);
        await ShopFunc().updateShop(currentShop);
        notifyListeners();
      } catch (e) {
        await mainLocalLog(
          'Failed to update custom payment methods Online: $e',
        );
        await ShopFunc().updateShop(currentShop);
        await UpdatedShopFunc().createUpdatedShop(
          UpdatedShop(shop: currentShop),
        );
        notifyListeners();
      }
    } else {
      await ShopFunc().updateShop(currentShop);
      await UpdatedShopFunc().createUpdatedShop(
        UpdatedShop(shop: currentShop),
      );
      notifyListeners();
    }
  }

  Future<void> addCustomPaymentMethod(
    PaymentMethod method,
  ) async {
    final list = getCustomPaymentMethods();
    if (!list.any(
      (item) =>
          item.bankName.toLowerCase() ==
              method.bankName.toLowerCase() &&
          item.type == method.type &&
          (item.accountNumber ?? '') ==
              (method.accountNumber ?? ''),
    )) {
      list.add(method);
      await updateCustomPaymentMethods(list);
    }
  }

  Future<void> updateCustomPaymentMethod(
    PaymentMethod method,
  ) async {
    final list = getCustomPaymentMethods();
    final index = list.indexWhere(
      (item) => item.uuid == method.uuid,
    );
    if (index != -1) {
      list[index] = method;
      await updateCustomPaymentMethods(list);
    }
  }

  Future<void> removeCustomPaymentMethod(
    String uuid,
  ) async {
    final list = getCustomPaymentMethods();
    list.removeWhere((item) => item.uuid == uuid);
    await updateCustomPaymentMethods(list);
  }
}
