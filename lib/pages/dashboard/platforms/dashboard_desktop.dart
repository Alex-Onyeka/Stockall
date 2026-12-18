import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
// import 'package:path/path.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_notification/temp_notification.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/desktop_page_container.dart';
import 'package:stockall/components/major/rejected_receipts_banner.dart';
import 'package:stockall/components/major/drawer_widget/my_drawer_widget.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/major/right_side_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/helpers/clean_up_url/clean_up_url.dart';
import 'package:stockall/local_database/new_feature_pop_up_func/new_feature_pop_up_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/customers/customers_list/customer_list.dart';
import 'package:stockall/pages/dashboard/components/button_tab.dart';
import 'package:stockall/pages/dashboard/components/contact_us_float_widget.dart';
import 'package:stockall/pages/dashboard/components/expiry_sub_popup_desktop.dart';
import 'package:stockall/pages/dashboard/components/hotel_dashboard_tabs.dart';
import 'package:stockall/pages/dashboard/components/main_info_tab.dart';
import 'package:stockall/pages/dashboard/components/store_keeper_department_switch_widget.dart';
import 'package:stockall/pages/dashboard/components/top_nav_bar.dart';
import 'package:stockall/pages/dashboard/components/dashboard_business_session_card.dart';
import 'package:stockall/pages/dashboard/components/total_sales_banner.dart';
import 'package:stockall/pages/employees/employee_list/employee_list_page.dart';
import 'package:stockall/pages/expenses/expenses_page.dart';
import 'package:stockall/pages/invoices/invoice_list/invoice_list_page.dart';
import 'package:stockall/pages/notifications/notifications_page.dart';
import 'package:stockall/pages/production/production_page.dart';
import 'package:stockall/pages/products/storage_page/storage_page.dart';
import 'package:stockall/pages/report/report_page.dart';
import 'package:stockall/pages/sales/make_sales/page1/make_sales_page.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:stockall/services/report_access.dart';

class DashboardDesktop extends StatefulWidget {
  // final int? shopId;
  const DashboardDesktop({super.key});

  @override
  State<DashboardDesktop> createState() =>
      _DashboardDesktopState();
}

class _DashboardDesktopState
    extends State<DashboardDesktop> {
  bool isUpdateLodaingWeb = false;
  bool isUpdateLodaingMobile = false;

  bool isLoading = false;
  void clearDate() {
    returnReportProvider(
      context,
      listen: false,
    ).clearDate(context);
  }

  late Future<List<TempNotification>> notificationsFuture;

  Future<List<TempNotification>>
  fetchNotifications() async {
    var tempGet = await returnNotificationProvider(
      context,
      listen: false,
    ).fetchRecentNotifications(
      returnShopProvider().userShop()?.shopId ?? 1,
    );

    return tempGet;
  }

  TextEditingController emailController =
      TextEditingController();
  TextEditingController passwordController =
      TextEditingController();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      NewFeaturePopUpFunc().checkIfIsNew(context: context);
      returnAppVersionProvider(
        context,
        listen: false,
      ).onDashboardOpened(context);
      if (!returnReceiptProvider(
        context,
        listen: false,
      ).isLoaded) {
        returnData().toggleRefreshing(true);
        try {
          await RefreshFunctions(context).refreshDashboard(context);
        } finally {
          if (mounted) {
            returnReceiptProvider(
              context,
              listen: false,
            ).load(true);
          }
          returnData().toggleRefreshing(false);
        }
        await mainLocalLog('Data Loaded');
      }
    });

    // loadSuggestions();
  }

  final GlobalKey<ScaffoldState> _scaffoldKey =
      GlobalKey<ScaffoldState>();

  //
  //
  //

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    var productsLocal = returnData().productList();
    // All Items counts products and, with Services on, services too
    // (both follow the selected department).
    final servicesCount =
        returnShopProvider().isServicesOn()
            ? returnServicesProvider(
              context: context,
            ).servicesInCurrentDepartment.length
            : 0;
    if (returnShopProvider().userShop() == null) {
      return Scaffold(
        body: returnCompProvider(
          context,
          listen: false,
        ).showLoader(message: 'Loading User Data'),
      );
    } else {
      // if (returnReceiptProvider(context).isLoaded) {
      //   return returnCompProvider(
      //     context,
      //     listen: false,
      //   ).showLoader(message: 'Loading Shop Data');
      // } else {
      return Scaffold(
        key: _scaffoldKey,
        drawer: MyDrawerWidgetDesktopMain(
          action: () {
            var safeContext = context;
            showDialog(
              context: context,
              builder: (context) {
                return ConfirmationAlert(
                  theme: theme,
                  message: 'You are about to Logout',
                  title: 'Are you Sure?',
                  action: () async {
                    Navigator.of(context).pop();
                    setState(() {
                      isLoading = true;
                    });
                    if (safeContext.mounted) {
                      var res = await AuthService().signOut(
                        context: safeContext,
                        allowLogout: false,
                      );
                      if (res == 0 && safeContext.mounted) {
                        setState(() {
                          isLoading = false;
                        });
                      }
                    }
                  },
                );
              },
            );
          },
          theme: theme,
          notifications:
              returnNotificationProvider(
                    context,
                  ).notifications().isEmpty
                  ? []
                  : returnNotificationProvider(
                    context,
                  ).notifications(),
          globalKey: _scaffoldKey,
        ),
        body: Stack(
          children: [
            Row(
              spacing: 15,
              children: [
                MyDrawerWidget(
                  globalKey: _scaffoldKey,
                  action: () {
                    var safeContext = context;
                    showDialog(
                      context: context,
                      builder: (context) {
                        return ConfirmationAlert(
                          theme: theme,
                          message:
                              'You are about to Logout',
                          title: 'Are you Sure?',
                          action: () async {
                            Navigator.of(context).pop();
                            setState(() {
                              isLoading = true;
                            });
                            if (safeContext.mounted) {
                              var res = await AuthService()
                                  .signOut(
                                    context: safeContext,
                                    allowLogout: false,
                                  );
                              if (res == 0 &&
                                  safeContext.mounted) {
                                setState(() {
                                  isLoading = false;
                                });
                              }
                            }
                          },
                        );
                      },
                    );
                  },
                  theme: theme,
                  notifications:
                      returnNotificationProvider(
                            context,
                          ).notifications().isEmpty
                          ? []
                          : returnNotificationProvider(
                            context,
                          ).notifications(),
                ),
                Expanded(
                  child: DesktopPageContainer(
                    widget: Stack(
                      children: [
                        Scaffold(
                          body: Stack(
                            children: [
                              Column(
                                children: [
                                  TopNavBar(
                                    refreshAction: () async {
                                      await RefreshFunctions(
                                        context,
                                      ).refreshDashboard(
                                        context,
                                        isManualRefresh: true,
                                      );
                                      // setState(() {});
                                    },
                                    action: () {
                                      final nav = returnNavProvider(
                                        context,
                                        listen: false,
                                      );
                                      nav.navigate(13);
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (
                                            context,
                                          ) {
                                            return NotificationsPage();
                                          },
                                        ),
                                      ).then((_) {
                                        if (mounted) {
                                          nav.navigate(0);
                                        }
                                      });
                                    },
                                    openSideBar: () {},
                                    theme: theme,
                                  ),
                                  const RejectedReceiptsBanner(),
                                  Expanded(
                                    child: RefreshIndicator(
                                      onRefresh: () async {
                                        return await RefreshFunctions(
                                          context,
                                        ).refreshDashboard(
                                          context,
                                          isManualRefresh: true,
                                        );
                                      },
                                      backgroundColor:
                                          Colors.white,
                                      color:
                                          theme
                                              .lightModeColor
                                              .prColor300,
                                      displacement: 10,
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.symmetric(
                                              horizontal:
                                                  15.0,
                                            ),
                                        child: ListView(
                                          children: [
                                            SizedBox(
                                              height: 10,
                                            ),
                                            const DashboardBusinessSessionCard(),
                                            Visibility(
                                              visible:
                                                  authorization(
                                                    authorized:
                                                        Authorizations()
                                                            .viewSales,
                                                  ) ||
                                                  authorization(
                                                    authorized:
                                                        Authorizations()
                                                            .makeSale,
                                                  ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: DashboardTotalSalesBanner(
                                                      // expenses:
                                                      //     expensesLocal,
                                                      userValue: returnReceiptProvider(
                                                        context,
                                                      ).getTotalRevenueForSelectedDayAll(
                                                        staffId:
                                                            userGeneral(
                                                              context,
                                                            ).userId,
                                                      ),
                                                      theme:
                                                          theme,
                                                      value:
                                                          returnReceiptProvider(
                                                            context,
                                                          ).getTotalRevenueForSelectedDay(),
                                                    ),
                                                  ),
                                                  Visibility(
                                                    visible: authorization(
                                                      authorized:
                                                          Authorizations().makeSale,
                                                    ),
                                                    child: Padding(
                                                      padding: const EdgeInsets.only(
                                                        left:
                                                            15.0,
                                                      ),
                                                      child: Material(
                                                        child: Ink(
                                                          decoration: BoxDecoration(
                                                            boxShadow: [
                                                              BoxShadow(
                                                                color: const Color.fromARGB(
                                                                  24,
                                                                  0,
                                                                  0,
                                                                  0,
                                                                ),
                                                                blurRadius:
                                                                    10,
                                                              ),
                                                            ],
                                                            color:
                                                                theme.lightModeColor.prColor300,
                                                            borderRadius: BorderRadius.circular(
                                                              10,
                                                            ),
                                                          ),
                                                          child: InkWell(
                                                            borderRadius: BorderRadius.circular(
                                                              10,
                                                            ),
                                                            mouseCursor:
                                                                SystemMouseCursors.click,
                                                            onTap: () {
                                                              Navigator.push(
                                                                context,
                                                                MaterialPageRoute(
                                                                  builder: (
                                                                    context,
                                                                  ) {
                                                                    return MakeSalesPage();
                                                                  },
                                                                ),
                                                              );
                                                            },
                                                            child: Container(
                                                              padding: EdgeInsets.symmetric(
                                                                horizontal:
                                                                    30,
                                                                vertical:
                                                                    returnShopProvider().userShop()?.manageDepartments ==
                                                                            true
                                                                        ? 49
                                                                        : 41,
                                                              ),
                                                              child: Column(
                                                                spacing:
                                                                    5,
                                                                mainAxisAlignment:
                                                                    MainAxisAlignment.center,
                                                                children: [
                                                                  SvgPicture.asset(
                                                                    plusIconSvg,
                                                                    color:
                                                                        theme.lightModeColor.secColor200,
                                                                    height:
                                                                        20,
                                                                  ),
                                                                  Text(
                                                                    style: TextStyle(
                                                                      color:
                                                                          Colors.white,
                                                                      fontWeight:
                                                                          FontWeight.bold,
                                                                      fontSize:
                                                                          theme.mobileTexts.b3.fontSize,
                                                                    ),
                                                                    'Make Sale',
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            SizedBox(
                                              height: 20,
                                            ),
                                            StoreKeeperDepartmentSwitchWidget(),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .center,
                                              children: [
                                                if (returnShopProvider(
                                                      context: context,
                                                    ).isHotelOn()) ...[
                                                  if (authorization(
                                                        authorized:
                                                            Authorizations()
                                                                .viewRooms,
                                                      ) ||
                                                      authorization(
                                                        authorized:
                                                            Authorizations()
                                                                .viewAllRooms,
                                                      )) ...[
                                                    Expanded(
                                                      child: RoomsInfoTab(
                                                        theme: theme,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                  ],
                                                  if (authorization(
                                                        authorized:
                                                            Authorizations()
                                                                .viewBookings,
                                                      ) ||
                                                      authorization(
                                                        authorized:
                                                            Authorizations()
                                                                .viewAllBookings,
                                                      )) ...[
                                                    Expanded(
                                                      child: RoomBookingsInfoTab(
                                                        theme: theme,
                                                      ),
                                                    ),
                                                    const SizedBox(width: 10),
                                                  ],
                                                ],
                                                Expanded(
                                                  child: Row(
                                                    children: [
                                                      Expanded(
                                                        child: MainInfoTab(
                                                          theme:
                                                              theme,
                                                          icon:
                                                              productIconSvg,
                                                          number:
                                                              '${productsLocal.length + servicesCount}',
                                                          title:
                                                              'All Items',
                                                          action: () {
                                                            returnNavProvider(
                                                              context,
                                                              listen:
                                                                  false,
                                                            ).navigate(
                                                              1,
                                                            );
                                                          },
                                                        ),
                                                      ),
                                                      SizedBox(
                                                        width:
                                                            10,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Visibility(
                                                  visible:
                                                      returnShopProvider(
                                                            context: context,
                                                          ).userShop()?.manageInventoryStorage ==
                                                          true &&
                                                      authorization(
                                                        authorized:
                                                            Authorizations()
                                                                .viewStorageItems,
                                                      ) &&
                                                      !(authorization(
                                                            authorized:
                                                                Authorizations()
                                                                    .viewSales,
                                                          ) ||
                                                          authorization(
                                                            authorized:
                                                                Authorizations()
                                                                    .makeSale,
                                                          )),
                                                  child: Expanded(
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: MainInfoTab(
                                                            theme:
                                                                theme,
                                                            iconColor:
                                                                theme.lightModeColor.tertColor200,
                                                            icon:
                                                                productIconSvg,
                                                            number:
                                                                '${returnStorageProductProvider(context: context).storageProductListMain.length}',
                                                            title:
                                                                'Storage Items',
                                                            action: () {
                                                              ItemsAuthAction()
                                                                  .manageInventoryStorageAction(
                                                                    context:
                                                                        context,
                                                                    action: () {
                                                                      Navigator.push(
                                                                        context,
                                                                        MaterialPageRoute(
                                                                          builder: (
                                                                            context,
                                                                          ) {
                                                                            return StoragePage();
                                                                          },
                                                                        ),
                                                                      );
                                                                    },
                                                                  );
                                                            },
                                                          ),
                                                        ),
                                                        SizedBox(
                                                          width:
                                                              10,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Visibility(
                                                  visible:
                                                      authorization(
                                                        authorized:
                                                            Authorizations()
                                                                .viewSales,
                                                      ) ||
                                                      authorization(
                                                        authorized:
                                                            Authorizations()
                                                                .makeSale,
                                                      ),
                                                  child: Expanded(
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: MainInfoTab(
                                                            theme:
                                                                theme,
                                                            icon:
                                                                salesIconSvg,
                                                            number:
                                                                '${returnReceiptProvider(context).returnOwnReceiptsByDayOrWeek().where(countsAsSale).length}',
                                                            title:
                                                                'Sales',
                                                            action: () {
                                                              returnNavProvider(
                                                                context,
                                                                listen:
                                                                    false,
                                                              ).navigate(
                                                                2,
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                        SizedBox(
                                                          width:
                                                              10,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Visibility(
                                                  visible:
                                                      authorization(
                                                        authorized:
                                                            Authorizations()
                                                                .viewReports,
                                                      ) &&
                                                      canSeeAnyReport(
                                                        context,
                                                      ) &&
                                                      !(authorization(
                                                            authorized:
                                                                Authorizations()
                                                                    .viewSales,
                                                          ) ||
                                                          authorization(
                                                            authorized:
                                                                Authorizations()
                                                                    .makeSale,
                                                          )),
                                                  child: Expanded(
                                                    child: Row(
                                                      children: [
                                                        ButtonTab(
                                                          theme:
                                                              theme,
                                                          icon:
                                                              reportIconSvg,
                                                          title:
                                                              'Report',
                                                          action: () {
                                                            returnNavProvider(
                                                              context,
                                                              listen:
                                                                  false,
                                                            ).navigate(
                                                              8,
                                                            );
                                                            Navigator.push(
                                                              context,
                                                              MaterialPageRoute(
                                                                builder: (
                                                                  context,
                                                                ) {
                                                                  return ReportPage();
                                                                },
                                                              ),
                                                            ).then(
                                                              (
                                                                context,
                                                              ) {
                                                                setState(
                                                                  () {
                                                                    clearDate();
                                                                  },
                                                                );
                                                              },
                                                            );
                                                          },
                                                        ),
                                                        // SizedBox(
                                                        //   width:
                                                        //       10,
                                                        // ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Visibility(
                                                  visible:
                                                      screenWidth(
                                                            context,
                                                          ) >
                                                          tabletScreen &&
                                                      (authorization(
                                                            authorized:
                                                                Authorizations()
                                                                    .viewExpenses,
                                                          ) ||
                                                          authorization(
                                                            authorized:
                                                                Authorizations()
                                                                    .addExpense,
                                                          )) &&
                                                      !returnShopProvider(
                                                        context: context,
                                                      ).isHotelOn(),
                                                  child: Expanded(
                                                    child: Row(
                                                      children: [
                                                        Expanded(
                                                          child: MainInfoTab(
                                                            theme:
                                                                theme,
                                                            icon:
                                                                expensesIconSvg,
                                                            number:
                                                                '${returnExpensesProvider(context).returnExpensesByDayOrWeek(context).length}',
                                                            title:
                                                                'Expenses',
                                                            action: () {
                                                              returnNavProvider(
                                                                context,
                                                                listen:
                                                                    false,
                                                              ).navigate(
                                                                4,
                                                              );
                                                              Navigator.push(
                                                                context,
                                                                MaterialPageRoute(
                                                                  builder: (
                                                                    context,
                                                                  ) {
                                                                    return ExpensesPage(
                                                                      isMain:
                                                                          true,
                                                                    );
                                                                  },
                                                                ),
                                                              ).then(
                                                                (
                                                                  context,
                                                                ) {
                                                                  setState(
                                                                    () {
                                                                      clearDate();
                                                                    },
                                                                  );
                                                                },
                                                              );
                                                            },
                                                          ),
                                                        ),
                                                        SizedBox(
                                                          width:
                                                              10,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                                Visibility(
                                                  visible:
                                                      (authorization(
                                                            authorized:
                                                                Authorizations()
                                                                    .viewInvoices,
                                                          ) ||
                                                          authorization(
                                                            authorized:
                                                                Authorizations()
                                                                    .updateInvoice,
                                                          )) &&
                                                      !returnShopProvider(
                                                        context: context,
                                                      ).isHotelOn(),
                                                  child: Expanded(
                                                    child: SubWrapper(
                                                      isVisible:
                                                          !SalesAuthAction().invoiceManagementAction(
                                                            context:
                                                                context,
                                                          ),
                                                      mainWidget: MainInfoTab(
                                                        theme:
                                                            theme,
                                                        icon:
                                                            custBookIconSvg,
                                                        number:
                                                            '${returnInvoicesProvider(context: context).returnUnpaidInvoices().length}',
                                                        title:
                                                            'Invoices',
                                                        action: () {
                                                          SalesAuthAction().invoiceManagementAction(
                                                            context:
                                                                context,
                                                            action: () {
                                                              returnNavProvider(
                                                                context,
                                                                listen:
                                                                    false,
                                                              ).navigate(
                                                                5,
                                                              );
                                                              Navigator.push(
                                                                context,
                                                                MaterialPageRoute(
                                                                  builder: (
                                                                    context,
                                                                  ) {
                                                                    return InvoiceListPage();
                                                                  },
                                                                ),
                                                              );
                                                            },
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            SizedBox(
                                              height: 20,
                                            ),
                                            Visibility(
                                              visible:
                                                  authorization(
                                                    authorized:
                                                        Authorizations()
                                                            .viewSales,
                                                  ) ||
                                                  authorization(
                                                    authorized:
                                                        Authorizations()
                                                            .makeSale,
                                                  ),
                                              child: Column(
                                                children: [
                                                  Row(
                                                    children: [
                                                      Text(
                                                        style: TextStyle(
                                                          fontSize:
                                                              theme.mobileTexts.b1.fontSize,
                                                          fontWeight:
                                                              theme.mobileTexts.b1.fontWeightBold,
                                                        ),
                                                        'Quick Actions',
                                                      ),
                                                    ],
                                                  ),
                                                  SizedBox(
                                                    height:
                                                        15,
                                                  ),

                                                  SizedBox(
                                                    width:
                                                        double.infinity,
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment.center,
                                                      spacing:
                                                          10,
                                                      children: [
                                                        Row(
                                                          spacing:
                                                              10,
                                                          children: [
                                                            Builder(
                                                              builder: (
                                                                context,
                                                              ) {
                                                                if (authorization(
                                                                      authorized:
                                                                          Authorizations().viewProductions,
                                                                    ) &&
                                                                    returnShopProvider().userShop()?.manageProductions ==
                                                                        true) {
                                                                  return ButtonTab(
                                                                    theme:
                                                                        theme,
                                                                    iconWidget: Icon(
                                                                      color:
                                                                          theme.lightModeColor.secColor200,
                                                                      size:
                                                                          21,
                                                                      Icons.view_in_ar_rounded,
                                                                    ),
                                                                    title:
                                                                        'Production',
                                                                    action: () {
                                                                      Navigator.push(
                                                                        context,
                                                                        MaterialPageRoute(
                                                                          builder: (
                                                                            context,
                                                                          ) {
                                                                            return ProductionPage();
                                                                          },
                                                                        ),
                                                                      );
                                                                    },
                                                                  );
                                                                } else {
                                                                  return ButtonTab(
                                                                    theme:
                                                                        theme,
                                                                    icon:
                                                                        productIconSvg,
                                                                    title:
                                                                        'Items',
                                                                    action: () {
                                                                      returnNavProvider(
                                                                        context,
                                                                        listen:
                                                                            false,
                                                                      ).navigate(
                                                                        1,
                                                                      );
                                                                    },
                                                                  );
                                                                }
                                                              },
                                                            ),
                                                            ButtonTab(
                                                              theme:
                                                                  theme,
                                                              iconWidget: Icon(
                                                                size:
                                                                    23,
                                                                color:
                                                                    theme.lightModeColor.prColor250,
                                                                Icons.people_alt_outlined,
                                                              ),
                                                              title:
                                                                  'Customers',
                                                              action: () {
                                                                Navigator.push(
                                                                  context,
                                                                  MaterialPageRoute(
                                                                    builder: (
                                                                      context,
                                                                    ) {
                                                                      return CustomerList();
                                                                    },
                                                                  ),
                                                                );
                                                              },
                                                            ),
                                                            if (canSeeAnyReport(
                                                              context,
                                                            ))
                                                            ButtonTab(
                                                              theme:
                                                                  theme,
                                                              icon:
                                                                  reportIconSvg,
                                                              title:
                                                                  'Report',
                                                              action: () {
                                                                returnNavProvider(
                                                                  context,
                                                                  listen:
                                                                      false,
                                                                ).navigate(
                                                                  6,
                                                                );
                                                                Navigator.push(
                                                                  context,
                                                                  MaterialPageRoute(
                                                                    builder: (
                                                                      context,
                                                                    ) {
                                                                      return ReportPage();
                                                                    },
                                                                  ),
                                                                ).then(
                                                                  (
                                                                    context,
                                                                  ) {
                                                                    setState(
                                                                      () {
                                                                        clearDate();
                                                                      },
                                                                    );
                                                                  },
                                                                );
                                                              },
                                                            ),
                                                          ],
                                                        ),
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment.start,
                                                          children: [
                                                            Visibility(
                                                              visible: true,
                                                              child: ButtonTab(
                                                                theme:
                                                                    theme,
                                                                icon:
                                                                    employeesIconSvg,
                                                                iconColor:
                                                                    theme.lightModeColor.prColor250,
                                                                title:
                                                                    'Staffs',
                                                                action: () {
                                                                  returnNavProvider(
                                                                    context,
                                                                    listen:
                                                                        false,
                                                                  ).navigate(
                                                                    7,
                                                                  );
                                                                  Navigator.push(
                                                                    context,
                                                                    MaterialPageRoute(
                                                                      builder: (
                                                                        context,
                                                                      ) {
                                                                        return EmployeeListPage(
                                                                          empId:
                                                                              userGeneral(
                                                                                context,
                                                                              ).userId!,
                                                                        );
                                                                      },
                                                                    ),
                                                                  );
                                                                },
                                                              ),
                                                            ),
                                                            Visibility(
                                                              visible: true,
                                                              child: SizedBox(
                                                                width:
                                                                    10,
                                                              ),
                                                            ),

                                                            ButtonTab(
                                                              theme:
                                                                  theme,
                                                              icon:
                                                                  custBookIconSvg,
                                                              title:
                                                                  'Invoices',
                                                              action: () {
                                                                SalesAuthAction().invoiceManagementAction(
                                                                  context:
                                                                      context,
                                                                  action: () {
                                                                    returnNavProvider(
                                                                      context,
                                                                      listen:
                                                                          false,
                                                                    ).navigate(
                                                                      5,
                                                                    );
                                                                    Navigator.push(
                                                                      context,
                                                                      MaterialPageRoute(
                                                                        builder: (
                                                                          context,
                                                                        ) {
                                                                          return InvoiceListPage();
                                                                        },
                                                                      ),
                                                                    );
                                                                  },
                                                                );
                                                              },
                                                            ),
                                                            SizedBox(
                                                              width:
                                                                  10,
                                                            ),
                                                            ButtonTab(
                                                              theme:
                                                                  theme,
                                                              icon:
                                                                  expensesIconSvg,
                                                              title:
                                                                  'Expenses',
                                                              action: () async {
                                                                returnNavProvider(
                                                                  context,
                                                                  listen:
                                                                      false,
                                                                ).navigate(
                                                                  4,
                                                                );
                                                                Navigator.push(
                                                                  context,
                                                                  MaterialPageRoute(
                                                                    builder: (
                                                                      context,
                                                                    ) {
                                                                      return ExpensesPage(
                                                                        isMain:
                                                                            true,
                                                                      );
                                                                    },
                                                                  ),
                                                                ).then(
                                                                  (
                                                                    context,
                                                                  ) {
                                                                    setState(
                                                                      () {
                                                                        clearDate();
                                                                      },
                                                                    );
                                                                  },
                                                                );
                                                              },
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            SizedBox(
                                              height: 30,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              ContactUsFloatWidget(
                                theme: theme,
                              ),
                              Visibility(
                                visible:
                                    returnAppVersionProvider(
                                      context,
                                    ).shouldShowUpdatePopup(
                                      context,
                                    ),
                                child: Align(
                                  alignment: Alignment(
                                    0,
                                    -0.8,
                                  ),
                                  child: Material(
                                    elevation: 2,
                                    color:
                                        Colors.transparent,
                                    child: Container(
                                      width: 450,
                                      padding:
                                          EdgeInsets.fromLTRB(
                                            15,
                                            15,
                                            15,
                                            30,
                                          ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        boxShadow: [
                                          BoxShadow(
                                            color:
                                                const Color.fromARGB(
                                                  84,
                                                  0,
                                                  0,
                                                  0,
                                                ),
                                            blurRadius: 20,
                                            spreadRadius:
                                                10,
                                          ),
                                        ],
                                        borderRadius:
                                            BorderRadius.circular(
                                              5,
                                            ),
                                      ),
                                      child: Column(
                                        mainAxisSize:
                                            MainAxisSize
                                                .min,
                                        children: [
                                          Row(
                                            spacing: 10,
                                            mainAxisSize:
                                                MainAxisSize
                                                    .max,
                                            mainAxisAlignment:
                                                MainAxisAlignment
                                                    .spaceBetween,
                                            children: [
                                              Opacity(
                                                opacity: 0,
                                                child: IconButton(
                                                  mouseCursor:
                                                      SystemMouseCursors
                                                          .click,
                                                  onPressed:
                                                      () {},
                                                  icon: Icon(
                                                    Icons
                                                        .clear,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                style: TextStyle(
                                                  fontWeight:
                                                      FontWeight
                                                          .bold,
                                                ),
                                                'NEW UPDATE AVAILABLE',
                                              ),
                                              IconButton(
                                                mouseCursor:
                                                    SystemMouseCursors
                                                        .click,
                                                onPressed: () {
                                                  returnAppVersionProvider(
                                                    context,
                                                    listen:
                                                        false,
                                                  ).dismissUpdatePopup(
                                                    context,
                                                  );
                                                },
                                                icon: Icon(
                                                  Icons
                                                      .clear,
                                                ),
                                              ),
                                            ],
                                          ),
                                          Text(
                                            textAlign:
                                                TextAlign
                                                    .center,
                                            style: TextStyle(
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b2
                                                      .fontSize,
                                            ),
                                            'New Update is Available. Please Click the button below to download the updated version.',
                                          ),
                                          Visibility(
                                            visible: kIsWeb,
                                            child: Column(
                                              children: [
                                                SizedBox(
                                                  height:
                                                      10,
                                                ),
                                                Text(
                                                  textAlign:
                                                      TextAlign
                                                          .center,
                                                  style: TextStyle(
                                                    color:
                                                        theme.lightModeColor.secColor100,
                                                    fontSize:
                                                        theme.mobileTexts.b3.fontSize,
                                                  ),
                                                  'Note: If you decide to update web, You might need to refresh more than twice before the update can relfect',
                                                ),
                                              ],
                                            ),
                                          ),
                                          SizedBox(
                                            height: 15,
                                          ),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment
                                                    .center,
                                            children: [
                                              Visibility(
                                                visible:
                                                    kIsWeb &&
                                                    Theme.of(
                                                          context,
                                                        ).platform ==
                                                        TargetPlatform.iOS,
                                                child: Expanded(
                                                  child: Material(
                                                    color:
                                                        Colors.transparent,
                                                    child: Ink(
                                                      decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(
                                                          5,
                                                        ),
                                                        color:
                                                            theme.lightModeColor.prColor300,
                                                      ),
                                                      child: InkWell(
                                                        mouseCursor:
                                                            SystemMouseCursors.click,

                                                        onTap: () async {
                                                          setState(
                                                            () {
                                                              isUpdateLodaingWeb =
                                                                  true;
                                                            },
                                                          );
                                                          performRestart();
                                                        },
                                                        child: Container(
                                                          padding: EdgeInsets.symmetric(
                                                            vertical:
                                                                10,
                                                            horizontal:
                                                                15,
                                                          ),
                                                          child: Center(
                                                            child: Padding(
                                                              padding: const EdgeInsets.only(
                                                                bottom:
                                                                    3.0,
                                                              ),
                                                              child:
                                                                  isUpdateLodaingWeb
                                                                      ? CircularProgressIndicator(
                                                                        color:
                                                                            Colors.white,
                                                                      )
                                                                      : Text(
                                                                        style: TextStyle(
                                                                          color:
                                                                              Colors.white,
                                                                          fontSize:
                                                                              theme.mobileTexts.b3.fontSize,
                                                                          fontWeight:
                                                                              FontWeight.bold,
                                                                        ),
                                                                        'Install Update',
                                                                      ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Visibility(
                                                visible:
                                                    !kIsWeb ||
                                                    (kIsWeb &&
                                                        Theme.of(context).platform !=
                                                            TargetPlatform.iOS),
                                                child: Expanded(
                                                  child: Material(
                                                    color:
                                                        Colors.transparent,
                                                    child: Ink(
                                                      decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(
                                                          5,
                                                        ),
                                                        color:
                                                            theme.lightModeColor.prColor300,
                                                      ),
                                                      child: InkWell(
                                                        mouseCursor:
                                                            SystemMouseCursors.click,
                                                        onTap: () async {
                                                          setState(
                                                            () {
                                                              isUpdateLodaingMobile =
                                                                  true;
                                                            },
                                                          );
                                                          downloadApkFromApp(
                                                            context:
                                                                context,
                                                          );
                                                          setState(
                                                            () {
                                                              isUpdateLodaingMobile =
                                                                  false;
                                                            },
                                                          );
                                                        },
                                                        child: Container(
                                                          padding: EdgeInsets.symmetric(
                                                            vertical:
                                                                10,
                                                            horizontal:
                                                                15,
                                                          ),
                                                          child: Center(
                                                            child: Padding(
                                                              padding: const EdgeInsets.only(
                                                                bottom:
                                                                    3.0,
                                                              ),
                                                              child:
                                                                  isUpdateLodaingMobile
                                                                      ? CircularProgressIndicator(
                                                                        color:
                                                                            Colors.white,
                                                                      )
                                                                      : Text(
                                                                        style: TextStyle(
                                                                          color:
                                                                              Colors.white,
                                                                          fontSize:
                                                                              theme.mobileTexts.b3.fontSize,
                                                                          fontWeight:
                                                                              FontWeight.bold,
                                                                        ),
                                                                        !kIsWeb
                                                                            ? 'Install Update'
                                                                            : kIsWeb &&
                                                                                Theme.of(
                                                                                      context,
                                                                                    ).platform !=
                                                                                    TargetPlatform.iOS
                                                                            ? 'Download ${screenWidth(context) > tabletScreenSmall ? 'Desktop' : ''} App'
                                                                            : '',
                                                                      ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Visibility(
                                                visible:
                                                    (kIsWeb &&
                                                        Theme.of(context).platform !=
                                                            TargetPlatform.iOS),
                                                child:
                                                    SizedBox(
                                                      width:
                                                          10,
                                                    ),
                                              ),
                                              Visibility(
                                                visible:
                                                    kIsWeb &&
                                                    Theme.of(
                                                          context,
                                                        ).platform !=
                                                        TargetPlatform.iOS,
                                                child: Expanded(
                                                  child: Material(
                                                    color:
                                                        Colors.transparent,
                                                    child: Ink(
                                                      decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(
                                                          5,
                                                        ),
                                                        color:
                                                            theme.lightModeColor.prColor300,
                                                      ),
                                                      child: InkWell(
                                                        mouseCursor:
                                                            SystemMouseCursors.click,
                                                        onTap: () async {
                                                          setState(
                                                            () {
                                                              isUpdateLodaingWeb =
                                                                  true;
                                                            },
                                                          );
                                                          performRestart();
                                                        },
                                                        child: Container(
                                                          padding: EdgeInsets.symmetric(
                                                            vertical:
                                                                10,
                                                            horizontal:
                                                                15,
                                                          ),
                                                          child: Center(
                                                            child: Padding(
                                                              padding: const EdgeInsets.only(
                                                                bottom:
                                                                    3.0,
                                                              ),
                                                              child:
                                                                  isUpdateLodaingWeb
                                                                      ? CircularProgressIndicator(
                                                                        color:
                                                                            Colors.white,
                                                                      )
                                                                      : Text(
                                                                        style: TextStyle(
                                                                          color:
                                                                              Colors.white,
                                                                          fontSize:
                                                                              theme.mobileTexts.b3.fontSize,
                                                                          fontWeight:
                                                                              FontWeight.bold,
                                                                        ),
                                                                        'Install Update',
                                                                      ),
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              // DesktopFocusBarcodeWidget(
                              //   theme: theme,
                              // ),
                              ExpirySubPopUpDesktop(),
                              Visibility(
                                visible:
                                    context
                                        .watch<
                                          AuthService
                                        >()
                                        .isLoading,
                                child: returnCompProvider(
                                  context,
                                ).showSuccess('Loading'),
                              ),
                              Visibility(
                                visible:
                                    context
                                        .watch<
                                          AuthService
                                        >()
                                        .isLoading,
                                child: returnCompProvider(
                                  context,
                                ).showLoader(
                                  message: 'Loading',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                RightSideBar(theme: theme),
              ],
            ),
            Visibility(
              visible: isLoading,
              child: returnCompProvider(
                context,
              ).showLoader(message: 'Logging Out'),
            ),
          ],
        ),
      );
    }
    // }
  }
}
