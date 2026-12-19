import 'package:flutter/material.dart';
import 'package:stockall/classes/subscription/subscription_class.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_expenses/temp_expenses_class.dart';
import 'package:stockall/classes/temp_notification/temp_notification.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/restricted_page/restricted_page.dart';
import 'package:stockall/providers/app_version_provider.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/events_log_provider.dart';
import 'package:stockall/providers/expenses_provider.dart';
import 'package:stockall/providers/invoices_provider.dart';
import 'package:stockall/providers/notifications_provider.dart';
import 'package:stockall/providers/purchase_provider.dart';
import 'package:stockall/providers/receipts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/subscription_provider.dart';
import 'package:stockall/providers/user_provider.dart';
import 'package:stockall/providers/utility_constant_provider.dart';

class RefreshFunctions {
  late final ShopProvider shopProvider;
  // late final SuggestionsProvider suggestionProvider;
  late final ReceiptsProvider receiptsProvider;
  late final InvoicesProvider invoicesProvider;
  late final NotificationProvider notificationProvider;
  late final ExpensesProvider expensesProvider;
  late final UserProvider userProvider;
  late final DataProvider dataProvider;
  late final AppVersionProvider appVersionP;
  late final UtilityConstantProvider
  utilityConstantProvider;
  late final EventsLogProvider eventLogProvider;
  late final PurchaseProvider purchaseProvider;

  // Keep a reference to context
  final BuildContext context;

  RefreshFunctions(this.context) {
    shopProvider = returnShopProvider();
    // suggestionProvider = returnSuggestionsProvider(context, listen: false);
    receiptsProvider = returnReceiptProviderSingle();
    invoicesProvider = returnInvoicesProvider();
    notificationProvider = returnNotificationProvider(
      context,
      listen: false,
    );
    expensesProvider = returnExpensesProviderSingle();
    userProvider = returnUserProviderSingle();
    appVersionP = returnAppVersionProvider(
      context,
      listen: false,
    );
    utilityConstantProvider =
        returnUtilityConstantProvider();
    dataProvider = returnData();
    eventLogProvider = returnEventsLogProvider();
    purchaseProvider = returnPurchaseProvider();
  }

  Future<bool> checkOnline() async {
    bool isOnline =
        returnConnectivityProvider().isConnected;
    return isOnline;
  }

  int isSynced() {
    return returnData().isSynced();
  }

  bool isSyncing() {
    return returnData().isSyncing;
  }

  // Future<void> loadSuggestions() async {
  //   await suggestionProvider.loadSuggestions(
  //     shopProvider. userShop()!.shopId!,
  //   );
  // }

  bool isFloatOpen = false;
  bool isUpdateLodaingWeb = false;
  bool isUpdateLodaingMobile = false;

  Future<void> getMainReceipts({
    DateTime? startDate,
    DateTime? endDate,
    bool fetchAll = false,
    bool forceRefresh = false,
  }) async {
    await mainLocalLog('Starting to get receipts');
    await receiptsProvider.loadReceipts(
      shopProvider.userShop()!.shopId!,
      startDate: startDate,
      endDate: endDate,
      fetchAll: fetchAll,
      forceRefresh: forceRefresh,
    );
  }

  Future<void> refreshReceipts(
    context, {
    DateTime? startDate,
    DateTime? endDate,
    bool fetchAll = false,
    bool forceRefresh = true,
  }) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    await appVersionP.getAppVersion(context);
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await getMainReceipts(
                startDate: startDate,
                endDate: endDate,
                fetchAll: fetchAll,
                forceRefresh: forceRefresh,
              );
            },
          );
        },
      );
    } else {
      await getMainReceipts(
        startDate: startDate,
        endDate: endDate,
        fetchAll: fetchAll,
        forceRefresh: forceRefresh,
      );
    }
  }
  //
  //
  //
  //
  //

  Future<void> getInvoices({
    DateTime? startDate,
    DateTime? endDate,
    bool fetchAll = false,
    bool forceRefresh = false,
  }) async {
    await mainLocalLog('Starting to get invoices');
    await invoicesProvider.loadInvoices(
      shopProvider.userShop()!.shopId!,
      startDate: startDate,
      endDate: endDate,
      fetchAll: fetchAll,
      forceRefresh: forceRefresh,
    );
  }

  Future<void> refreshInvoices(
    context, {
    DateTime? startDate,
    DateTime? endDate,
    bool fetchAll = false,
    bool forceRefresh = true,
  }) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (confirmContext) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(confirmContext).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await getInvoices(
                startDate: startDate,
                endDate: endDate,
                fetchAll: fetchAll,
                forceRefresh: forceRefresh,
              );
            },
          );
        },
      );
    } else {
      await getInvoices(
        startDate: startDate,
        endDate: endDate,
        fetchAll: fetchAll,
        forceRefresh: forceRefresh,
      );
    }
  }
  //
  //
  //
  //
  //

  Future<List<TempShopClass>> getUserShop({
    bool forceRefresh = false,
  }) async {
    return await shopProvider.getUserShops(
      forceRefresh: forceRefresh,
    );
  }

  Future<void> refreshUserShop(context) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await getUserShop(forceRefresh: true);
            },
          );
        },
      );
    } else {
      await getUserShop(forceRefresh: true);
    }
  }
  //
  //
  //

  //
  //
  //
  //

  Future<List<TempProductClass>> getProducts() async {
    var tempP = await dataProvider.getProducts(
      shopProvider.userShop()!.shopId!,
    );
    return tempP;
  }

  Future<void> refreshProducts(context) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await getProducts();
            },
          );
        },
      );
    } else {
      await getProducts();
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

  Future<List<TempNotification>>
  fetchNotifications() async {
    var tempGet = await notificationProvider
        .fetchRecentNotifications(
          shopProvider.userShop()!.shopId!,
        );

    return tempGet;
  }

  Future<void> refreshNotifications(context) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await fetchNotifications();
            },
          );
        },
      );
    } else {
      await fetchNotifications();
    }
  }

  //
  //
  //
  //
  //

  // late Future<List<TempProductSaleRecord>>
  // getProdutRecordsFuture;

  //
  //
  //
  //
  //

  // Future<List<TempProductSaleRecord>>
  // getProductSalesRecord() async {
  //   var tempRecords = await receiptsProvider
  //       .loadProductSalesRecord(
  //         shopProvider.userShop()!.shopId!,
  //       );

  //   return tempRecords
  //       .where(
  //         (beans) =>
  //             beans.shopId ==
  //             shopProvider.userShop()!.shopId!,
  //       )
  //       .toList();
  // }

  Future<void> refreshProductSalesRecord(context) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              // await getProductSalesRecord();
            },
          );
        },
      );
    } else {
      // await getProductSalesRecord();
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

  Future<List<TempExpensesClass>> getExpenses({
    DateTime? startDate,
    DateTime? endDate,
    bool fetchAll = false,
    bool forceRefresh = false,
  }) async {
    var tempExp = await expensesProvider.getExpenses(
      shopProvider.userShop()!.shopId ?? 0,
      startDate: startDate,
      endDate: endDate,
      fetchAll: fetchAll,
      forceRefresh: forceRefresh,
    );

    return tempExp;
  }

  Future<void> getEventLogs() async {
    await eventLogProvider.getEventLogs();
  }

  Future<void> getErrorLogs() async {
    await returnErrorLogProvider().getErrorLogs();
  }

  Future<void> refreshExpenses(
    context, {
    DateTime? startDate,
    DateTime? endDate,
    bool fetchAll = false,
    bool forceRefresh = true,
  }) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await getExpenses(
                startDate: startDate,
                endDate: endDate,
                fetchAll: fetchAll,
                forceRefresh: forceRefresh,
              );
            },
          );
        },
      );
    } else {
      await getExpenses(
        startDate: startDate,
        endDate: endDate,
        fetchAll: fetchAll,
        forceRefresh: forceRefresh,
      );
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

  Future<List<TempUserClass>> getEmployees() async {
    await shopProvider.getUserShops();
    var users = await userProvider.fetchUsersByShop();
    return users;
  }

  Future<void> refreshEmployees(context) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await getEmployees();
            },
          );
        },
      );
    } else {
      await getEmployees();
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

  Future<List<TempCustomersClass>> getCustomers({
    bool forceRefresh = false,
  }) async {
    var customers = await returnCustomers(
      context,
      listen: false,
    ).fetchCustomers(
      returnShopProvider().userShop()!.shopId!,
      forceRefresh: forceRefresh,
    );

    return customers;
  }

  Future<void> refreshCustomers(
    context, {
    bool forceRefresh = true,
  }) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await getCustomers(
                forceRefresh: forceRefresh,
              );
            },
          );
        },
      );
    } else {
      await getCustomers(forceRefresh: forceRefresh);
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

  Future<SubscriptionClass?> loadSubscription() async {
    if (!context.mounted) {
      return SubscriptionProvider().subscription;
    }
    return await returnSubcsription(
      context,
      listen: false,
    ).getSubscription(context);
  }

  //
  //
  //

  Future<void> refreshSubscription(context) async {
    var safeContext = context;
    bool isOnline = await checkOnline();
    if (isOnline && isSynced() == 0) {
      showDialog(
        context: context,
        builder: (context) {
          return ConfirmationAlert(
            theme: returnTheme(context, listen: false),
            message:
                'You have unsynced Records, are you sure you want to proceed?',
            title: 'Unsynced Records Detected',
            action: () async {
              Navigator.of(context).pop();
              await returnData().syncData(
                context: safeContext,
              );
              await loadSubscription();
            },
          );
        },
      );
    } else {
      await loadSubscription();
    }
  }

  //
  //
  //

  Future<void> _fetchDashboardOnline(
    BuildContext safeContext,
  ) async {
    if (safeContext.mounted) {
      await returnUserProviderSingle().fetchCurrentUser(
        safeContext,
        forceRefresh: true,
      );
    }
    await utilityConstantProvider.getUtilityConstants();
    await returnPermissionProvider().getPermissions(
      forceRefresh: true,
    );
    final activeShopId = shopProvider.userShop()?.shopId;
    if (activeShopId != null) {
      await returnBusinessSessionProviderSingle().loadSessions(
        activeShopId,
        forceRefresh: true,
      );
    }

    var subs = await loadSubscription();
    await mainLocalLog(
      "Subscription Plan RefreshDashboard: ${subs?.plan}",
    );
    if (safeContext.mounted) {
      dataProvider.setAllowedRange(plan: subs?.plan);
    }

    if (shopProvider.userShop()?.manageDepartments ==
        true) {
      await returnDepartmentProvider().getDepartments();
    }
    if (shopProvider.isHotelOn()) {
      await getHotelData();
    }
    await getServicesData();
    await getProducts();
    await getStorageProducts();
    await getMainReceipts(forceRefresh: true);
    await getInvoices(forceRefresh: true, fetchAll: true);
    await getDrafts();
    await getExpenses(forceRefresh: true);
    await getDocumentTemplates();
    await fetchNotifications();
  }

  Future<void> getStorageProducts() async {
    final activeShopId = shopProvider.userShop()?.shopId;
    if (activeShopId == null ||
        shopProvider.userShop()?.manageInventoryStorage != true) {
      return;
    }
    await returnStorageProductProvider().getStorageProducts(
      activeShopId,
    );
  }

  Future<void> getDrafts() async {
    final shopId = shopProvider.userShop()?.shopId;
    if (shopId == null) return;
    await returnDraftsProvider().loadDrafts(shopId);
  }

  Future<void> getDocumentTemplates() async {
    final shopId = shopProvider.userShop()?.shopId;
    if (shopId == null) return;
    // Documents print the logo from memory; load it from the cache.
    shopProvider.loadCachedLogo();
    await returnDocumentTemplateProvider().getTemplates(shopId);
  }

  // Rooms and active bookings (Manage Hotel on).
  // Categories and room attendants are loaded on their respective pages.
  Future<void> getHotelData() async {
    await returnRoomsProvider().getRooms();
    await returnBookingRecordsProvider().getActiveBookings();
  }

  // Services catalogue (Manage Services on and on the plan): local first,
  // then the queued changes are replayed and the list fetched when online.
  Future<void> getServicesData() async {
    final shopId = shopProvider.userShop()?.shopId;
    if (shopId == null || !shopProvider.isServicesOn()) return;
    await returnServicesProvider().fetchServices(shopId: shopId);
    await returnServiceRecordsProvider().fetchServiceRecords(
      shopIdOverride: shopId,
    );
    await returnServiceCategoriesProvider().fetchCategories(
      shopIdOverride: shopId,
    );
  }

  Future<void> _safeStep(
    String name,
    Future<void> Function() step,
  ) async {
    try {
      await step();
    } catch (e, s) {
      await mainLocalLog(
        '⚠️ $name failed during dashboard refresh: $e',
        error: e,
        stackTrace: s,
      );
    }
  }

  Future<void> _fetchDashboardStartup(
    BuildContext safeContext,
  ) async {
    final isOnline = returnConnectivityProvider().isConnected;
    if (!isOnline) {
      await _safeStep(
        'loadDashboardDataOffline',
        loadDashboardDataOffline,
      );
    }
    if (returnShopProvider().userShops.isEmpty) {
      await _safeStep('getUserShop', getUserShop);
    }
    SubscriptionClass? subs = SubscriptionProvider().subscription;
    if (subs == null) {
      await _safeStep('loadSubscription', () async {
        subs = await loadSubscription();
      });
    }
    await mainLocalLog(
      "Subscription Plan RefreshDashboard: ${subs?.plan}",
    );
    dataProvider.setAllowedRange(plan: subs?.plan);
    if (utilityConstantProvider.utilityConstants == null) {
      await _safeStep(
        'getUtilityConstants',
        () => utilityConstantProvider.getUtilityConstants(),
      );
    }
    if (returnPermissionProvider().permissionsCache.isEmpty) {
      await _safeStep(
        'getPermissions',
        () => returnPermissionProvider().getPermissions(),
      );
    }
    if (shopProvider.userShop()?.manageDepartments ==
        true) {
      await _safeStep(
        'getDepartments',
        () => returnDepartmentProvider().getDepartments(),
      );
      final deptP = returnDepartmentProvider();
      if (deptP.currentDepartment() == null &&
          !authorization(
            authorized: Authorizations().viewAllDepartments,
          ) &&
          !deptP.isWorkingOutsideDepartment() &&
          deptP.departments.isNotEmpty) {
        deptP.selectDepartment(
          departmentClass: deptP.departments.first,
        );
      }
    }
    if (shopProvider.isHotelOn()) {
      await _safeStep('getHotelData', getHotelData);
    }
    await _safeStep('getServicesData', getServicesData);
    await _safeStep('getProducts', () => getProducts());
    await _safeStep('getStorageProducts', getStorageProducts);
    await _safeStep(
      'getMainReceipts',
      () => getMainReceipts(),
    );
    await _safeStep(
      'getInvoices',
      () => getInvoices(fetchAll: true),
    );
    await _safeStep('getDrafts', () => getDrafts());
    await _safeStep('getExpenses', () => getExpenses());
    await _safeStep(
      'getDocumentTemplates',
      getDocumentTemplates,
    );
    if (safeContext.mounted &&
        returnUserProviderSingle().currentUserMain == null) {
      await _safeStep(
        'fetchCurrentUser',
        () => returnUserProviderSingle().fetchCurrentUser(
          safeContext,
        ),
      );
    }
    await _safeStep(
      'fetchNotifications',
      fetchNotifications,
    );
  }

  static bool _isRefreshingDashboard = false;

  Future<void> refreshDashboard(
    BuildContext context, {
    bool isManualRefresh = false,
  }) async {
    if (!isSyncing() && !_isRefreshingDashboard) {
      var safeContext = context;
      if (!safeContext.mounted) return;
      _isRefreshingDashboard = true;
      var navPro = returnNavProvider(
        safeContext,
        listen: false,
      );

      dataProvider.toggleRefreshing(true);

      try {
        List<TempShopClass> shop =
            (!isManualRefresh && shopProvider.userShops.isNotEmpty)
                ? shopProvider.userShops
                : await getUserShop(
                  forceRefresh: isManualRefresh,
                );
        if (shop.isEmpty) {
          if (safeContext.mounted) {
            navPro.nullShop(
              logoutAction: () {
                navPro.navPush(safeContext);
              },
            );
          }
        } else {
          bool isOnline =
              returnConnectivityProvider().isConnected;
          if (isSynced() == 0 &&
              context.mounted &&
              isOnline) {
            final proceed = await showDialog<bool>(
              context: context,
              builder: (confirmDialog) {
                return ConfirmationAlert(
                  theme: returnTheme(
                    context,
                    listen: false,
                  ),
                  message:
                      'You have unsynced Records, are you sure you want to proceed?',
                  title: 'Unsynced Records Detected',
                  action: () {
                    Navigator.of(confirmDialog).pop(true);
                  },
                );
              },
            );
            if (proceed == true) {
              if (safeContext.mounted) {
                await returnData().syncData(
                  context: safeContext,
                );
              }
              if (isManualRefresh) {
                await _fetchDashboardOnline(
                  safeContext,
                );
              } else {
                await _fetchDashboardStartup(
                  safeContext,
                );
              }
            }
          } else {
            if (isManualRefresh) {
              await _fetchDashboardOnline(safeContext);
            } else {
              await _fetchDashboardStartup(safeContext);
            }
          }
        }
      } catch (e, s) {
        await mainLocalLog(
          '❌ refreshDashboard error: $e',
          error: e,
          stackTrace: s,
        );
      } finally {
        _isRefreshingDashboard = false;
        dataProvider.toggleRefreshing(false);
      }
    }
  }

  static bool _isRefreshingWaitressCart = false;

  /// Essential startup / manual refresh for Waitress landing on MakeSalesPage:
  /// fetches shop, user, permissions, subscription, sessions, departments,
  /// hotel rooms/active bookings (if enabled), products, drafts, templates,
  /// and online carts—skipping heavy report-only queries (expenses/invoices).
  Future<void> refreshWaitressCartStartup(
    BuildContext context, {
    bool isManualRefresh = false,
  }) async {
    if (isSyncing() || _isRefreshingWaitressCart) return;
    final safeContext = context;
    if (!safeContext.mounted) return;
    _isRefreshingWaitressCart = true;
    dataProvider.toggleRefreshing(true);

    try {
      final shopList =
          (!isManualRefresh && shopProvider.userShops.isNotEmpty)
              ? shopProvider.userShops
              : await getUserShop(forceRefresh: isManualRefresh);
      if (shopList.isEmpty) return;

      final isOnline = returnConnectivityProvider().isConnected;
      if (isManualRefresh && isSynced() == 0 && safeContext.mounted && isOnline) {
        final proceed = await showDialog<bool>(
          context: safeContext,
          builder: (confirmDialog) {
            return ConfirmationAlert(
              theme: returnTheme(safeContext, listen: false),
              message:
                  'You have unsynced Records, are you sure you want to proceed?',
              title: 'Unsynced Records Detected',
              action: () {
                Navigator.of(confirmDialog).pop(true);
              },
            );
          },
        );
        if (proceed != true) return;
        if (safeContext.mounted) {
          await returnData().syncData(context: safeContext);
        }
      }

      if (!isOnline && !isManualRefresh) {
        await _safeStep('loadDashboardDataOffline', loadDashboardDataOffline);
      }

      if (safeContext.mounted) {
        await _safeStep(
          'fetchCurrentUser',
          () => returnUserProviderSingle().fetchCurrentUser(
            safeContext,
            forceRefresh: isManualRefresh,
          ),
        );
      }
      await _safeStep(
        'getUtilityConstants',
        () => utilityConstantProvider.getUtilityConstants(),
      );
      await _safeStep(
        'getPermissions',
        () => returnPermissionProvider().getPermissions(
          forceRefresh: isManualRefresh,
        ),
      );

      final activeShopId = shopProvider.userShop()?.shopId;
      if (activeShopId != null) {
        await _safeStep(
          'loadSessions',
          () => returnBusinessSessionProviderSingle().loadSessions(
            activeShopId,
            forceRefresh: isManualRefresh,
          ),
        );
      }

      if (safeContext.mounted) {
        await _safeStep(
          'getAppVersion',
          () => appVersionP.getAppVersion(safeContext),
        );
      }

      SubscriptionClass? subs = SubscriptionProvider().subscription;
      if (isManualRefresh ||
          subs == null ||
          subs.userId != shopProvider.userShop()?.userId) {
        await _safeStep('loadSubscription', () async {
          subs = await loadSubscription();
        });
      }
      if (subs != null &&
          subs!.plan != 0 &&
          subs!.nextPayment != null &&
          (DateTime.now().isAfter(subs!.nextPayment!) ||
              DateTime.now().isAtSameMomentAs(subs!.nextPayment!))) {
        if (safeContext.mounted) {
          Navigator.pushAndRemoveUntil(
            safeContext,
            MaterialPageRoute(builder: (_) => RestrictedPage()),
            (route) => false,
          );
        }
        return;
      }
      if (safeContext.mounted) {
        dataProvider.setAllowedRange(plan: subs?.plan);
      }

      if (shopProvider.userShop()?.manageDepartments == true) {
        await _safeStep(
          'getDepartments',
          () => returnDepartmentProvider().getDepartments(),
        );
        final deptP = returnDepartmentProvider();
        if (deptP.currentDepartment() == null &&
            !authorization(
              authorized: Authorizations().viewAllDepartments,
            ) &&
            !deptP.isWorkingOutsideDepartment() &&
            deptP.departments.isNotEmpty) {
          deptP.selectDepartment(
            departmentClass: deptP.departments.first,
          );
        }
      }
      if (shopProvider.isServicesOn()) {
        await _safeStep('getServicesData', getServicesData);
      }
      if (shopProvider.isHotelOn()) {
        await _safeStep('getHotelData', getHotelData);
      }
      await _safeStep('getProducts', () => getProducts());
      await _safeStep(
        'getMainReceipts',
        () => getMainReceipts(forceRefresh: isManualRefresh),
      );
      if (activeShopId != null) {
        await _safeStep(
          'getCategories',
          () => returnCategoriesProvider().getCategories(activeShopId),
        );
      }
      await _safeStep('getCustomers', () => getCustomers());
      if (shopProvider.userShop()?.bulkSale == true) {
        await _safeStep(
          'getSubStaffs',
          () => returnSubStaffProvider().getSubStaffs(),
        );
      }
      await _safeStep('getDrafts', () => getDrafts());
      await _safeStep('getDocumentTemplates', getDocumentTemplates);
      if (activeShopId != null &&
          safeContext.mounted &&
          returnOnlineCartsProvider(
            safeContext,
            listen: false,
          ).isFeatureEnabled) {
        await _safeStep(
          'fetchOnlineCarts',
          () => returnOnlineCartsProvider(
            safeContext,
            listen: false,
          ).fetchOnlineCarts(activeShopId),
        );
      }
    } catch (e, s) {
      await mainLocalLog(
        '❌ refreshWaitressCartStartup error: $e',
        error: e,
        stackTrace: s,
      );
    } finally {
      _isRefreshingWaitressCart = false;
      dataProvider.toggleRefreshing(false);
    }
  }

  //
  //
  //

  Future<void> refreshAll(BuildContext context) async {
    if (!isSyncing()) {
      var safeContext = context;
      var navPro = returnNavProvider(
        context,
        listen: false,
      );

      dataProvider.toggleRefreshing(true);

      List<TempShopClass> shop = await getUserShop(
        forceRefresh: true,
      );
      if (shop.isEmpty) {
        navPro.nullShop(
          logoutAction: () {
            navPro.navPush(context);
          },
        );
      } else {
        bool isOnline =
            returnConnectivityProvider().isConnected;
        if (isSynced() == 0 &&
            context.mounted &&
            isOnline) {
          showDialog(
            context: context,
            builder: (confirmDialog) {
              return ConfirmationAlert(
                theme: returnTheme(context, listen: false),
                message:
                    'You have unsynced Records, are you sure you want to proceed?',
                title: 'Unsynced Records Detected',
                action: () async {
                  Navigator.of(confirmDialog).pop();
                  if (safeContext.mounted) {
                    await returnData().syncData(
                      context: safeContext,
                    );
                  }
                  if (safeContext.mounted) {
                    await returnUserProviderSingle()
                        .fetchCurrentUser(safeContext);
                  }
                  await utilityConstantProvider
                      .getUtilityConstants();

                  var subs = await loadSubscription();
                  await mainLocalLog(
                    "Subscription Plan RefreshAll: ${subs?.plan}",
                  );
                  if (safeContext.mounted) {
                    dataProvider.setAllowedRange(
                      plan: subs?.plan,
                    );
                  }
                  await mainLocalLog(
                    "Allowed Items RefreshAll: ${dataProvider.allowedRangeItems}",
                  );

                  await returnDepartmentProvider()
                      .getDepartments();
                  await getServicesData();
                  await getProducts();
                  await getStorageProducts();
                  if (safeContext.mounted) {
                    await getMainReceipts();
                  }
                  await getInvoices();
                  if (shopProvider.userShop()?.bulkSale ==
                      true) {
                    await returnSubStaffProvider()
                        .getSubStaffs();
                  }
                  await getEventLogs();
                  await getErrorLogs();
                  await getExpenses();
                  await getDocumentTemplates();
                  await getEmployees();
                  await fetchNotifications();
                  await getCustomers();
                  await purchaseProvider.loadPurchases(
                    shopId(),
                  );
                  await returnMaterialsProvider()
                      .getMaterials();
                  await returnProductionItemsProvider()
                      .getProductionItems();
                  await returnProductionRecordsProvider()
                      .getProductionRecords(shopId());
                  await returnOrdersProvider().loadOrders(
                    shopId(),
                  );
                  await returnDraftsProvider().loadDrafts(
                    shopId(),
                  );
                },
              );
            },
          );
        } else {
          await getUserShop();
          await utilityConstantProvider
              .getUtilityConstants();
          var subs = await loadSubscription();
          await mainLocalLog(
            "Subscription Plan RefreshAll: ${subs?.plan}",
          );
          if (safeContext.mounted) {
            dataProvider.setAllowedRange(plan: subs?.plan);
          }
          await mainLocalLog(
            "Allowed Items RefreshAll: ${dataProvider.allowedRangeItems}",
          );
          await returnDepartmentProvider().getDepartments();
          await getServicesData();
          await getProducts();
          await getStorageProducts();
          if (safeContext.mounted) {
            await getMainReceipts();
          }
          await getInvoices();
          if (shopProvider.userShop()?.bulkSale == true) {
            await returnSubStaffProvider().getSubStaffs();
          }
          await getEventLogs();
          await getErrorLogs();
          await getExpenses();
          await getDocumentTemplates();
          await getEmployees();
          if (safeContext.mounted) {
            await returnUserProvider(
              safeContext,
              listen: false,
            ).fetchCurrentUser(safeContext);
          }
          await fetchNotifications();
          await getCustomers();
          await returnDepartmentProvider().getDepartments();
          await purchaseProvider.loadPurchases(shopId());
          await returnProductionItemsProvider()
              .getProductionItems();
          await returnMaterialsProvider().getMaterials();
          await returnProductionRecordsProvider()
              .getProductionRecords(shopId());
          await returnOrdersProvider().loadOrders(shopId());
          await returnDraftsProvider().loadDrafts(shopId());
        }
      }

      dataProvider.toggleRefreshing(false);
    }
  }
}

Future<void> loadAllDataOffline({
  required BuildContext context,
}) async {
  returnUserProviderSingle().fetchCurrentUserOffline();
  await returnUtilityConstantProvider()
      .getUtilityConstantsOffline();
  var subss =
      await SubscriptionProvider().getSubscriptionOffline();
  returnData().setAllowedRange(plan: subss?.plan);
  await returnDepartmentProvider().getDepartmentsOffline();
  await returnReceiptProviderSingle().loadReceiptsOffline(
    shopId(),
  );
  if (returnShopProvider().userShop()?.bulkSale == true) {
    await returnSubStaffProvider().getSubStaffsOffline();
  }
  await returnEventsLogProvider().getEventLogsOffline();
  await returnErrorLogProvider().getErrorLogsOffline();
  await returnExpensesProviderSingle().getExpensesOffline(
    shopId(),
  );
  await returnUserProviderSingle()
      .fetchUsersByShopOffline();

  await NotificationProvider()
      .fetchRecentNotificationsOffline();

  await returnCustomersSingle().fetchCustomersOffline();

  await returnPurchaseProvider().loadPurchasesOffline();

  await returnMaterialsProvider().getMaterialsOffline(
    shopId(),
  );
  await returnProductionItemsProvider()
      .getProductionItemsOffline(shopId());
  await returnProductionRecordsProvider()
      .getProductionRecordsOffline();
  await returnOrdersProvider().loadOrdersOffline(shopId());
  await returnDraftsProvider().loadDraftsOffline(shopId());
  if (returnShopProvider().userShop()?.manageInventoryStorage ==
      true) {
    await returnStorageProductProvider()
        .getStorageProductsOffline(shopId());
  }
  await loadHotelDataOffline();
  await loadServicesOffline();
}

Future<void> loadHotelDataOffline() async {
  await returnRoomsProvider().getRoomsOffline();
  await returnBookingRecordsProvider().getBookingsOffline();
  await returnRoomServiceRecordsProvider().getRecordsOffline();
}

Future<void> loadServicesOffline() async {
  if (!returnShopProvider().isServicesOn()) return;
  await returnServicesProvider().loadServicesOffline(shopId());
  await returnServiceRecordsProvider().loadOffline();
  await returnServiceCategoriesProvider().getCategoriesOffline();
}

Future<void> loadDashboardDataOffline() async {
  returnUserProviderSingle().fetchCurrentUserOffline();
  await returnUtilityConstantProvider()
      .getUtilityConstantsOffline();
  var subss =
      await SubscriptionProvider().getSubscriptionOffline();
  returnData().setAllowedRange(plan: subss?.plan);
  await returnDepartmentProvider().getDepartmentsOffline();
  await returnReceiptProviderSingle().loadReceiptsOffline(
    shopId(),
  );
  await returnExpensesProviderSingle().getExpensesOffline(
    shopId(),
  );
  await NotificationProvider()
      .fetchRecentNotificationsOffline();
  await returnInvoicesProvider().loadInvoicesOffline(
    shopId(),
  );
  await returnData().getProductsOffline(shopId());
  if (returnShopProvider().userShop()?.manageInventoryStorage ==
      true) {
    await returnStorageProductProvider()
        .getStorageProductsOffline(shopId());
  }
  await loadHotelDataOffline();
  await loadServicesOffline();
}
