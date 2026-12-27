import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/buttons/floating_action_butto.dart';
import 'package:stockall/components/list_tiles/main_receipt_tile.dart';
import 'package:stockall/components/major/desktop_page_container.dart';
import 'package:stockall/components/major/drawer_widget/my_drawer_widget.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/major/right_side_bar.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/product_filter_button.dart';
import 'package:stockall/pages/sales/make_sales/page1/make_sales_page.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/sales/search_receipt/search_receipt_page.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:stockall/pages/services/sold_services/receipts_services_switch.dart';
import 'package:stockall/pages/services/sold_services/search_sold_services_page.dart';
import 'package:stockall/pages/services/sold_services/sold_services_view.dart';

class TotalSalesDesktop extends StatefulWidget {
  final String? id;
  final String? customerUuid;
  final String? subStaffId;
  // final bool? isInvoice;
  final bool? turnOff;
  final bool isMainTab;
  const TotalSalesDesktop({
    super.key,
    this.id,
    this.customerUuid,
    // this.isInvoice,
    this.turnOff,
    this.subStaffId,
    this.isMainTab = false,
  });

  @override
  State<TotalSalesDesktop> createState() =>
      _TotalSalesDesktopState();
}

class _TotalSalesDesktopState
    extends State<TotalSalesDesktop> {
  Future<void> getMainReceipts() async {
    if (isWaitressRole()) {
      await RefreshFunctions(
        context,
      ).refreshWaitressCartStartup(
        context,
        isManualRefresh: true,
      );
    } else {
      await RefreshFunctions(
        context,
      ).refreshReceipts(context);
    }
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      clearDate();
      if (!isWaitressRole()) {
        returnNavProvider(
          context,
          listen: false,
        ).navigate(2);
      } else if (!returnReceiptProvider(
        context,
        listen: false,
      ).isLoaded) {
        returnAppVersionProvider(
          context,
          listen: false,
        ).onDashboardOpened(context);
        await RefreshFunctions(
          context,
        ).refreshWaitressCartStartup(context);
        if (mounted) {
          returnReceiptProvider(
            context,
            listen: false,
          ).load(true);
        }
      }
    });
  }

  bool isLoading = false;

  void clearDate() {
    returnReceiptProvider(
      context,
      listen: false,
    ).clearDate();
  }

  final GlobalKey<ScaffoldState> _scaffoldKey =
      GlobalKey<ScaffoldState>();

  void _confirmLogout(dynamic theme) {
    var safeContext = context;
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          message: 'You are about to Logout',
          title: 'Are you Sure?',
          action: () async {
            Navigator.of(dialogContext).pop();
            if (!mounted) return;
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
  }

  // The Receipts/Services switch is on the Sales page itself, not
  // on one staff member's, sub-staff's or customer's sales.
  bool get servicesSwitchAllowed =>
      widget.id == null &&
      widget.subStaffId == null &&
      widget.customerUuid == null;

  bool get showsServices =>
      servicesSwitchAllowed &&
      ReceiptsServicesSwitch.showsServicesNow();

  // The switch sits in the app bar in place of the title, as the
  // Items page's Products/Services switch does.
  bool get servicesSwitchShown =>
      servicesSwitchAllowed &&
      returnShopProvider().isServicesOn();

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Scaffold(
      key: _scaffoldKey,
      drawer:
          widget.isMainTab && !isWaitressRole()
              ? MyDrawerWidgetDesktopMain(
                action: () => _confirmLogout(theme),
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
              )
              : null,
      body: Stack(
        children: [
          Row(
            spacing: 15,
            children: [
              if (widget.isMainTab && !isWaitressRole())
                MyDrawerWidget(
                  globalKey: _scaffoldKey,
                  action: () => _confirmLogout(theme),
                  theme: theme,
                  notifications:
                      returnNotificationProvider(
                            context,
                          ).notifications().isEmpty
                          ? []
                          : returnNotificationProvider(
                            context,
                          ).notifications(),
                )
              else if (isWaitressRole())
                const SizedBox(width: 5)
              else
                Container(
                  width:
                      screenWidth(context) <
                              tabletScreenSmall
                          ? 50
                          : (screenWidth(context) >
                                  tabletScreenSmall &&
                              screenWidth(context) <
                                  tabletScreen + 100)
                          ? 100
                          : 230,
                ),
              Expanded(
                child: DesktopPageContainer(
                  widget: Scaffold(
                    appBar: appBar(
                      turnOff:
                          isWaitressRole()
                              ? !Navigator.of(
                                context,
                              ).canPop()
                              : widget.turnOff,
                      backAction:
                          isWaitressRole() &&
                                  Navigator.of(
                                    context,
                                  ).canPop()
                              ? () =>
                                  Navigator.of(
                                    context,
                                  ).pop()
                              : null,
                      context: context,
                      title: 'All Sales',
                      titleWidget:
                          servicesSwitchShown
                              ? ReceiptsServicesSwitch(
                                theme: theme,
                                onChanged:
                                    (_) => setState(() {}),
                              )
                              : null,
                      widget: Row(
                        spacing: 15,
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment:
                            MainAxisAlignment.end,
                        children: [
                          if (!isWaitressRole())
                            Material(
                              color: Colors.transparent,
                              child: InkWell(
                                mouseCursor:
                                    SystemMouseCursors
                                        .click,
                                borderRadius:
                                    BorderRadius.circular(
                                      5,
                                    ),
                                onTap: () {
                                  if (showsServices) {
                                    showSearchSoldServicesPage(
                                      context,
                                    );
                                  } else {
                                    showSearchReceiptPage(
                                      context,
                                    );
                                  }
                                },
                                child: Padding(
                                  padding:
                                      EdgeInsetsGeometry.all(
                                        6.5,
                                      ),
                                  child: Row(
                                    mainAxisSize:
                                        MainAxisSize.min,
                                    children: [
                                      Row(
                                        mainAxisSize:
                                            MainAxisSize
                                                .min,
                                        children: [
                                          Text(
                                            style: TextStyle(
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b3
                                                      .fontSize,
                                              fontWeight:
                                                  FontWeight
                                                      .bold,
                                              color:
                                                  Colors
                                                      .grey
                                                      .shade700,
                                            ),
                                            'Search',
                                          ),
                                          SizedBox(
                                            width: 3,
                                          ),
                                        ],
                                      ),
                                      Icon(
                                        size: 20,
                                        Icons
                                            .manage_search_rounded,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          Visibility(
                            visible:
                                screenWidth(context) >
                                mobileScreen,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                mouseCursor:
                                    SystemMouseCursors
                                        .click,
                                borderRadius:
                                    BorderRadius.circular(
                                      10,
                                    ),
                                onTap: () async {
                                  getMainReceipts();
                                },
                                child: Padding(
                                  padding:
                                      const EdgeInsets.all(
                                        10,
                                      ),
                                  child: Row(
                                    spacing: 5,
                                    children: [
                                      Icon(
                                        size: 18,
                                        Icons
                                            .refresh_rounded,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    floatingActionButton: Visibility(
                      visible: authorization(
                        authorized:
                            Authorizations().makeSale,
                      ),
                      child: FloatingActionButtonMain(
                        action: () {
                          if (isWaitressRole()) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder:
                                    (_) =>
                                        const MakeSalesPage(),
                              ),
                            ).then((_) {
                              if (mounted) setState(() {});
                            });
                            return;
                          }
                          SalesAuthAction()
                              .invoiceManagementAction(
                                context: context,
                                action: () {
                                  returnNavProvider(
                                    context,
                                    listen: false,
                                  ).navigate(2);
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) {
                                        return MakeSalesPage(
                                          cartItemTypeIndex:
                                              1,
                                        );
                                      },
                                    ),
                                  ).then((_) {
                                    setState(() {
                                      // getProductList(context);
                                    });
                                  });
                                },
                              );
                        },
                        color:
                            theme
                                .lightModeColor
                                .secColor100,
                        text:
                            isWaitressRole()
                                ? 'Continue Sales'
                                : 'Create Sale',
                        theme: theme,
                      ),
                    ),
                    body: Builder(
                      builder: (context) {
                        return Padding(
                          padding:
                              const EdgeInsets.symmetric(
                                horizontal: 20.0,
                              ),
                          child: Column(
                            children: [
                              Material(
                                color: Colors.white,
                                child: Column(
                                  children: [
                                    Row(
                                      spacing: 10,
                                      children: [
                                        ValueSummaryTabSmall(
                                          color:
                                              Colors.amber,
                                          isMoney: true,
                                          title:
                                              'Total Revenue',
                                          value: returnReceiptProvider(
                                            context,
                                            listen: false,
                                          ).getTotalRevenueForSelectedDayAll(
                                            customerId:
                                                widget
                                                    .customerUuid,
                                            staffId:
                                                widget.id,
                                            subStaffId:
                                                widget
                                                    .subStaffId,
                                          ),
                                        ),
                                        ValueSummaryTabSmall(
                                          value:
                                              widget.id !=
                                                      null
                                                  ? returnReceiptProvider(
                                                        context,
                                                      )
                                                      .returnOwnReceiptsByDayOrWeek()
                                                      .where(
                                                        (
                                                          receipt,
                                                        ) =>
                                                            receipt.staffId ==
                                                            widget.id,
                                                      )
                                                      .where(
                                                        countsAsSale,
                                                      )
                                                      .length
                                                      .toDouble()
                                                  : widget.subStaffId !=
                                                      null
                                                  ? returnReceiptProvider(
                                                        context,
                                                      )
                                                      .returnOwnReceiptsByDayOrWeek()
                                                      .where(
                                                        (
                                                          receipt,
                                                        ) =>
                                                            receipt.subStaffUuid ==
                                                            widget.subStaffId,
                                                      )
                                                      .where(
                                                        countsAsSale,
                                                      )
                                                      .length
                                                      .toDouble()
                                                  : widget.customerUuid !=
                                                      null
                                                  ? returnReceiptProvider(
                                                        context,
                                                      )
                                                      .returnOwnReceiptsByDayOrWeek(ignoreDepartment: returnShopProvider().userShop()?.customersByDepartment != true)
                                                      .where(
                                                        (
                                                          receipt,
                                                        ) =>
                                                            receipt.customerUuid ==
                                                            widget.customerUuid,
                                                      )
                                                      .where(
                                                        countsAsSale,
                                                      )
                                                      .length
                                                      .toDouble()
                                                  : returnReceiptProvider(
                                                        context,
                                                      )
                                                      .returnOwnReceiptsByDayOrWeek()
                                                      .where(
                                                        countsAsSale,
                                                      )
                                                      .length
                                                      .toDouble(),
                                          title:
                                              'Sales Number',
                                          color:
                                              Colors.green,
                                          isMoney: false,
                                        ),
                                      ],
                                    ),
                                    // SizedBox(height: 20),
                                    Padding(
                                      padding:
                                          const EdgeInsets.symmetric(
                                            vertical: 10.0,
                                          ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment
                                                .spaceBetween,
                                        children: [
                                          Visibility(
                                            visible: authorization(
                                              authorized:
                                                  Authorizations()
                                                      .viewDate,
                                            ),
                                            child: Text(
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b3
                                                        .fontSize,
                                                fontWeight:
                                                    FontWeight
                                                        .bold,
                                              ),
                                              returnReceiptProvider(
                                                            context,
                                                          ).dateSet !=
                                                          null ||
                                                      returnReceiptProvider(
                                                            context,
                                                          ).rangeStartDate !=
                                                          null
                                                  ? 'All Sales'
                                                  : 'For Today',
                                            ),
                                          ),
                                          SizedBox(
                                            width: 10,
                                          ),
                                          Flexible(
                                            child: SingleChildScrollView(
                                              scrollDirection:
                                                  Axis.horizontal,
                                              child: Builder(
                                                builder: (
                                                  context,
                                                ) {
                                                  final customMethods =
                                                      returnShopProvider()
                                                          .userShop()
                                                          ?.customPaymentMethods;
                                                  final selected =
                                                      returnReceiptProvider(
                                                        context,
                                                      ).paymentMethod;
                                                  return Row(
                                                    spacing:
                                                        6,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    children: [
                                                      ProductsFilterButton(
                                                        action: () {
                                                          returnReceiptProviderSingle().selectPaymentMethod(
                                                            0,
                                                          );
                                                        },
                                                        currentSelected:
                                                            selected,
                                                        number:
                                                            0,
                                                        title:
                                                            'All',
                                                        theme:
                                                            theme,
                                                      ),
                                                      ProductsFilterButton(
                                                        action: () {
                                                          returnReceiptProviderSingle().selectPaymentMethod(
                                                            1,
                                                          );
                                                        },
                                                        currentSelected:
                                                            selected,
                                                        number:
                                                            1,
                                                        title:
                                                            'Cash',
                                                        theme:
                                                            theme,
                                                      ),
                                                      if (customMethods ==
                                                              null ||
                                                          customMethods.isEmpty)
                                                        ProductsFilterButton(
                                                          action: () {
                                                            returnReceiptProviderSingle().selectPaymentMethod(
                                                              2,
                                                            );
                                                          },
                                                          currentSelected:
                                                              selected,
                                                          number:
                                                              2,
                                                          title:
                                                              'Bank',
                                                          theme:
                                                              theme,
                                                        )
                                                      else
                                                        for (
                                                          var i = 0;
                                                          i <
                                                              customMethods.length;
                                                          i++
                                                        )
                                                          ProductsFilterButton(
                                                            action: () {
                                                              returnReceiptProviderSingle().selectPaymentMethod(
                                                                5 +
                                                                    i,
                                                                customMethodName:
                                                                    customMethods[i].displayName,
                                                              );
                                                            },
                                                            currentSelected:
                                                                selected,
                                                            number:
                                                                5 +
                                                                i,
                                                            title:
                                                                customMethods[i].displayName,
                                                            theme:
                                                                theme,
                                                          ),
                                                      ProductsFilterButton(
                                                        currentSelected:
                                                            selected,
                                                        action: () {
                                                          returnReceiptProviderSingle().selectPaymentMethod(
                                                            3,
                                                          );
                                                        },
                                                        number:
                                                            3,
                                                        title:
                                                            'Split',
                                                        theme:
                                                            theme,
                                                      ),
                                                      ProductsFilterButton(
                                                        currentSelected:
                                                            selected,
                                                        action: () {
                                                          returnReceiptProviderSingle().selectPaymentMethod(
                                                            4,
                                                          );
                                                        },
                                                        number:
                                                            4,
                                                        title:
                                                            'Account',
                                                        theme:
                                                            theme,
                                                      ),
                                                    ],
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 10,
                                          ),
                                          Visibility(
                                            visible: authorization(
                                              authorized:
                                                  Authorizations()
                                                      .viewDate,
                                            ),
                                            child: Material(
                                              color:
                                                  Colors
                                                      .transparent,
                                              child: InkWell(
                                                mouseCursor:
                                                    SystemMouseCursors
                                                        .click,
                                                onTap: () {
                                                  if (returnReceiptProvider(
                                                            context,
                                                            listen:
                                                                false,
                                                          ).dateSet !=
                                                          null ||
                                                      returnReceiptProvider(
                                                            context,
                                                            listen:
                                                                false,
                                                          ).rangeStartDate !=
                                                          null) {
                                                    returnReceiptProvider(
                                                      context,
                                                      listen:
                                                          false,
                                                    ).clearDate();
                                                  } else {
                                                    mainDatePicker(
                                                      context:
                                                          context,
                                                      theme:
                                                          theme,
                                                      singleDate: (
                                                        date,
                                                      ) {
                                                        returnReceiptProvider(
                                                          context,
                                                          listen:
                                                              false,
                                                        ).setDate(
                                                          date!,
                                                        );
                                                      },
                                                      rangeDate: (
                                                        firstDate,
                                                        lastDate,
                                                      ) {
                                                        returnReceiptProvider(
                                                          context,
                                                          listen:
                                                              false,
                                                        ).setRange(
                                                          firstDate!,
                                                          lastDate ??
                                                              DateTime.now(),
                                                        );
                                                      },
                                                    );
                                                  }
                                                },
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal:
                                                        8,
                                                    vertical:
                                                        4.0,
                                                  ),
                                                  child: Row(
                                                    spacing:
                                                        3,
                                                    children: [
                                                      if (screenWidth(
                                                            context,
                                                          ) >
                                                          tabletScreenSmall) ...[
                                                        Text(
                                                          style: TextStyle(
                                                            fontSize:
                                                                theme.mobileTexts.b3.fontSize,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            color:
                                                                Colors.grey.shade700,
                                                          ),
                                                          returnReceiptProvider(
                                                                        context,
                                                                      ).dateSet !=
                                                                      null ||
                                                                  returnReceiptProvider(
                                                                        context,
                                                                      ).rangeStartDate !=
                                                                      null
                                                              ? 'Clear'
                                                              : 'Set Date',
                                                        ),
                                                      ],
                                                      DatePickerActionIcon(
                                                        isLoading:
                                                            returnReceiptProvider(
                                                              context,
                                                            ).isLoading,
                                                        hasDate:
                                                            returnReceiptProvider(
                                                                  context,
                                                                ).dateSet !=
                                                                null ||
                                                            returnReceiptProvider(
                                                                  context,
                                                                ).rangeStartDate !=
                                                                null,
                                                        size:
                                                            20,
                                                        color:
                                                            theme.lightModeColor.secColor100,
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child:
                                    showsServices
                                        ? SoldServicesView(
                                          theme: theme,
                                          isDesktop: true,
                                        )
                                        : Builder(
                                          builder: (
                                            context,
                                          ) {
                                            if (widget.id !=
                                                    null
                                                ? returnReceiptProvider(
                                                      context,
                                                    )
                                                    .returnOwnReceiptsByDayOrWeek()
                                                    .toList()
                                                    .where(
                                                      (
                                                        rec,
                                                      ) =>
                                                          rec.staffId ==
                                                          widget.id,
                                                    )
                                                    .toList()
                                                    .isEmpty
                                                : widget.subStaffId !=
                                                    null
                                                ? returnReceiptProvider(
                                                      context,
                                                    )
                                                    .returnOwnReceiptsByDayOrWeek()
                                                    .toList()
                                                    .where(
                                                      (
                                                        rec,
                                                      ) =>
                                                          rec.subStaffUuid ==
                                                          widget.subStaffId,
                                                    )
                                                    .toList()
                                                    .isEmpty
                                                : widget.customerUuid !=
                                                    null
                                                ? returnReceiptProvider(
                                                      context,
                                                    )
                                                    .returnOwnReceiptsByDayOrWeek(ignoreDepartment: returnShopProvider().userShop()?.customersByDepartment != true)
                                                    .where(
                                                      (
                                                        rec,
                                                      ) =>
                                                          rec.customerUuid ==
                                                          widget.customerUuid,
                                                    )
                                                    .toList()
                                                    .isEmpty
                                                : returnReceiptProvider(
                                                      context,
                                                    )
                                                    .returnOwnReceiptsByDayOrWeek()
                                                    .toList()
                                                    .isEmpty) {
                                              return EmptyWidgetDisplayOnly(
                                                title:
                                                    'Empty List',
                                                subText:
                                                    'You don\'t have any Sales under this category',
                                                icon:
                                                    Icons
                                                        .clear,
                                                theme:
                                                    theme,
                                                height: 35,
                                                altAction: () {
                                                  getMainReceipts();
                                                },
                                                altActionText:
                                                    'Refresh List',
                                              );
                                            } else {
                                              return RefreshIndicator(
                                                onRefresh:
                                                    getMainReceipts,
                                                backgroundColor:
                                                    Colors
                                                        .white,
                                                color:
                                                    theme
                                                        .lightModeColor
                                                        .prColor300,
                                                displacement:
                                                    10,
                                                child: ListView.builder(
                                                  itemCount:
                                                      widget.id !=
                                                              null
                                                          ? returnReceiptProvider(
                                                                context,
                                                              )
                                                              .returnOwnReceiptsByDayOrWeek()
                                                              .where(
                                                                (
                                                                  rec,
                                                                ) =>
                                                                    rec.staffId ==
                                                                    widget.id,
                                                              )
                                                              .toList()
                                                              .length
                                                          : widget.subStaffId !=
                                                              null
                                                          ? returnReceiptProvider(
                                                                context,
                                                              )
                                                              .returnOwnReceiptsByDayOrWeek()
                                                              .where(
                                                                (
                                                                  rec,
                                                                ) =>
                                                                    rec.subStaffUuid ==
                                                                    widget.subStaffId,
                                                              )
                                                              .toList()
                                                              .length
                                                          : widget.customerUuid !=
                                                              null
                                                          ? returnReceiptProvider(
                                                                context,
                                                              )
                                                              .returnOwnReceiptsByDayOrWeek(ignoreDepartment: returnShopProvider().userShop()?.customersByDepartment != true)
                                                              .where(
                                                                (
                                                                  rec,
                                                                ) =>
                                                                    rec.customerUuid ==
                                                                    widget.customerUuid,
                                                              )
                                                              .toList()
                                                              .length
                                                          : returnReceiptProvider(
                                                            context,
                                                          ).returnOwnReceiptsByDayOrWeek().toList().length,
                                                  itemBuilder: (
                                                    context,
                                                    index,
                                                  ) {
                                                    var receipt =
                                                        widget.id !=
                                                                null
                                                            ? returnReceiptProvider(
                                                                  context,
                                                                )
                                                                .returnOwnReceiptsByDayOrWeek()
                                                                .where(
                                                                  (
                                                                    rec,
                                                                  ) =>
                                                                      rec.staffId ==
                                                                      widget.id,
                                                                )
                                                                .toList()[index]
                                                            : widget.subStaffId !=
                                                                null
                                                            ? returnReceiptProvider(
                                                                  context,
                                                                )
                                                                .returnOwnReceiptsByDayOrWeek()
                                                                .where(
                                                                  (
                                                                    rec,
                                                                  ) =>
                                                                      rec.subStaffUuid ==
                                                                      widget.subStaffId,
                                                                )
                                                                .toList()[index]
                                                            : widget.customerUuid !=
                                                                null
                                                            ? returnReceiptProvider(
                                                                  context,
                                                                )
                                                                .returnOwnReceiptsByDayOrWeek(ignoreDepartment: returnShopProvider().userShop()?.customersByDepartment != true)
                                                                .where(
                                                                  (
                                                                    rec,
                                                                  ) =>
                                                                      rec.customerUuid ==
                                                                      widget.customerUuid,
                                                                )
                                                                .toList()[index]
                                                            : returnReceiptProvider(
                                                              context,
                                                            ).returnOwnReceiptsByDayOrWeek().toList()[index];
                                                    return MainReceiptTile(
                                                      action: () {
                                                        Navigator.push(
                                                          context,
                                                          MaterialPageRoute(
                                                            builder: (
                                                              context,
                                                            ) {
                                                              return ReceiptPage(
                                                                response: CheckoutResponse(
                                                                  receipt:
                                                                      receipt,
                                                                ),
                                                                isMain:
                                                                    false,
                                                              );
                                                            },
                                                          ),
                                                        ).then((
                                                          _,
                                                        ) {
                                                          // mainReceiptFuture =
                                                          //     getMainReceipts();
                                                        });
                                                      },
                                                      key: ValueKey(
                                                        receipt.uuid,
                                                      ),
                                                      mainReceipt:
                                                          receipt,
                                                    );
                                                  },
                                                ),
                                              );
                                            }
                                          },
                                        ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              if (widget.isMainTab)
                RightSideBar(theme: theme)
              else
                Container(
                  width:
                      screenWidth(context) <
                              tabletScreenSmall
                          ? 50
                          : (screenWidth(context) >
                                  tabletScreenSmall &&
                              screenWidth(context) <
                                  tabletScreen + 100)
                          ? 100
                          : 230,
                ),
            ],
          ),
          Visibility(
            visible: isLoading,
            child: returnCompProvider(
              context,
            ).showLoader(message: 'Logging Out...'),
          ),
        ],
      ),
    );
  }
}

class ValueSummaryTabSmall extends StatelessWidget {
  final double value;
  final String title;
  final Color color;
  final bool isMoney;

  const ValueSummaryTabSmall({
    super.key,
    required this.value,
    required this.title,
    required this.color,
    required this.isMoney,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.grey.shade300),
          color: Colors.grey.shade200,
        ),
        child: Row(
          spacing: 10,
          children: [
            Container(
              height: 10,
              width: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
              ),
            ),
            Column(
              spacing: 0,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                  title,
                ),
                Row(
                  children: [
                    Visibility(
                      visible: false,
                      child: Text(
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                        "N",
                      ),
                    ),
                    SizedBox(width: 2),
                    Text(
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: Colors.grey.shade700,
                      ),
                      isMoney
                          ? formatMoneyMid(
                            amount: value,
                            context: context,
                          )
                          : formatLargeNumberDoubleWidgetDecimal(
                            value,
                          ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
