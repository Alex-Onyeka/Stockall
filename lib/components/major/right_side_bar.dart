import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:stockall/classes/temp_notification/temp_notification.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/pages/dashboard/components/contact_us_float_widget.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/calculator_page/calculator_page.dart';
import 'package:stockall/pages/employees/employee_page/employee_page.dart';
import 'package:stockall/pages/expenses/single_expense/expense_details.dart';
import 'package:stockall/pages/notifications/notifications_page.dart';
import 'package:stockall/pages/products/product_details/product_details_page.dart';
import 'package:stockall/pages/profile/profile_page.dart';
import 'package:stockall/pages/report/sales_report_/sales_report/sales_report_page.dart';
import 'package:stockall/pages/rooms/rooms_page.dart';
import 'package:stockall/pages/sales/make_sales/page1/make_sales_page.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/project_display_widget.dart';
import 'package:stockall/pages/sales/search_receipt/search_receipt_page.dart';
import 'package:stockall/pages/services/sold_services/receipts_services_switch.dart';
import 'package:stockall/pages/services/sold_services/search_sold_services_page.dart';
import 'package:stockall/pages/settings/components/manage_access_pin.dart';
import 'package:stockall/pages/settings/settings_page.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:stockall/services/report_access.dart';

class RightSideBar extends StatelessWidget {
  const RightSideBar({
    super.key,
    required this.theme,
    this.isMobileDrawer = false,
    this.isCalculatorPage = false,
    // required this.receiptsLocal,
  });

  final ThemeProvider theme;
  final bool isMobileDrawer;
  final bool isCalculatorPage;
  // final List<TempMainReceipt> receiptsLocal;

  bool _isWide(BuildContext context) =>
      isMobileDrawer ||
      screenWidth(context) > tabletScreenSmall;

  void _pushWaitressPage(
    BuildContext context,
    Widget page,
  ) {
    if (isMobileDrawer) {
      Navigator.of(context).pop();
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    );
  }

  void _continueSales(BuildContext context) {
    if (isWaitressRole()) {
      final nav = Navigator.of(context);
      nav.popUntil((route) => route.isFirst);
      nav.push(
        MaterialPageRoute(
          builder: (_) => const MakeSalesPage(),
        ),
      );
      return;
    }
    if (isMobileDrawer) {
      Navigator.of(context).pop();
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      returnNavProvider(context, listen: false).navigate(0);
    }
  }

  void _confirmLogout(BuildContext context) {
    final safeContext = context;
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Are you Sure?',
          message: 'You are about to Logout',
          action: () async {
            Navigator.of(dialogContext).pop();
            if (!safeContext.mounted) return;
            await AuthService().signOut(
              context: safeContext,
              allowLogout: false,
            );
          },
        );
      },
    );
  }

  void _switchWaitressTab(BuildContext context, int pageIndex) {
    final nav = returnNavProvider(context, listen: false);
    if (isMobileDrawer) {
      Navigator.of(context).pop();
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
    nav.navigate(pageIndex);
  }

  Widget _buildWaitressMenuTile({
    required BuildContext context,
    required String title,
    required IconData icon,
    required VoidCallback onTap,
    bool selected = false,
  }) {
    final isWide = _isWide(context);
    final activeColor = theme.lightModeColor.prColor200;
    return Material(
      color:
          selected
              ? activeColor.withValues(alpha: 0.1)
              : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: 10,
            horizontal: isWide ? 8 : 4,
          ),
          child:
              isWide
                  ? Row(
                    spacing: 10,
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color:
                            selected
                                ? activeColor
                                : Colors.grey.shade700,
                      ),
                      Expanded(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight:
                                selected
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                            color:
                                selected
                                    ? activeColor
                                    : Colors.grey.shade800,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 12,
                        color:
                            selected
                                ? activeColor
                                : Colors.grey.shade500,
                      ),
                    ],
                  )
                  : Tooltip(
                    message: title,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3,
                      children: [
                        Icon(
                          icon,
                          size: 18,
                          color:
                              selected
                                  ? activeColor
                                  : Colors.grey.shade700,
                        ),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight:
                                selected
                                    ? FontWeight.bold
                                    : FontWeight.w600,
                            color:
                                selected
                                    ? activeColor
                                    : Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
        ),
      ),
    );
  }

  Widget _buildWaitressProfile(
    BuildContext context,
    bool isWide,
  ) {
    final user = userGeneral(context);
    void openProfile() {
      if (isMobileDrawer) {
        Navigator.of(context).pop();
      }
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProfilePage()),
      );
    }

    final roleBadge = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 5,
        vertical: 1.5,
      ),
      decoration: BoxDecoration(
        color: const Color.fromARGB(32, 255, 193, 7),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: theme.lightModeColor.secColor200,
        ),
      ),
      child: Text(
        user.role,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: theme.mobileTexts.b4.fontSize,
        ),
      ),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(10),
        onTap: openProfile,
        child: Padding(
          padding: EdgeInsets.symmetric(
            vertical: 20,
            horizontal: isWide ? 5 : 5,
          ),
          child:
              isWide
                  ? Row(
                    spacing: 10,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          profileIconImage,
                          height: 44,
                          width: 44,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          spacing: 2,
                          children: [
                            Text(
                              user.name,
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b3
                                        .fontSize,
                              ),
                            ),
                            Text(
                              user.displayContactOrUsername,
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                              style: TextStyle(
                                color:
                                    theme
                                        .lightModeColor
                                        .secColor200,
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                              ),
                            ),
                            roleBadge,
                          ],
                        ),
                      ),
                    ],
                  )
                  : Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 3,
                    children: [
                      ClipOval(
                        child: Image.asset(
                          profileIconImage,
                          height: 36,
                          width: 36,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                        ),
                      ),
                    ],
                  ),
        ),
      ),
    );
  }

  Widget _buildWaitressMenuList(BuildContext context) {
    final currentPage = returnNavProvider(context).currentPage;
    final bool isItemsSelected = currentPage == 1;
    final bool isSalesSelected = !isItemsSelected;
    return Expanded(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _buildWaitressMenuTile(
            context: context,
            title: 'Sales',
            icon: Icons.point_of_sale_rounded,
            selected: isSalesSelected,
            onTap: () => _switchWaitressTab(context, 0),
          ),
          _buildWaitressMenuTile(
            context: context,
            title: 'Items',
            icon: Icons.inventory_2_outlined,
            selected: isItemsSelected,
            onTap: () => _switchWaitressTab(context, 1),
          ),
          _buildWaitressMenuTile(
            context: context,
            title: 'Search Record',
            icon: Icons.manage_search_rounded,
            onTap: () {
              if (isMobileDrawer) {
                Navigator.of(context).pop();
              }
              if (ReceiptsServicesSwitch.showsServicesNow()) {
                showSearchSoldServicesPage(context);
              } else {
                showSearchReceiptPage(context);
              }
            },
          ),
          _buildWaitressMenuTile(
            context: context,
            title: 'View Records',
            icon: Icons.badge_outlined,
            onTap:
                () => _pushWaitressPage(
                  context,
                  EmployeePage(
                    employeeId: currentUser().userId ?? '',
                  ),
                ),
          ),
          if (canSeeReport(ReportId.sales))
            _buildWaitressMenuTile(
              context: context,
              title: 'Sales Report',
              icon: Icons.bar_chart_rounded,
              onTap:
                  () => _pushWaitressPage(
                    context,
                    const SalesReportPage(),
                  ),
            ),
          if (returnShopProvider(context: context).isHotelOn() &&
              (authorization(
                    authorized: Authorizations().viewRooms,
                  ) ||
                  authorization(
                    authorized: Authorizations().viewAllRooms,
                  )))
            _buildWaitressMenuTile(
              context: context,
              title: 'Rooms',
              icon: Icons.hotel_rounded,
              onTap:
                  () => _pushWaitressPage(
                    context,
                    const RoomsPage(),
                  ),
            ),
          if (returnShopProvider(context: context).isHotelOn() &&
              (authorization(
                    authorized: Authorizations().viewBookings,
                  ) ||
                  authorization(
                    authorized: Authorizations().viewAllBookings,
                  )))
            _buildWaitressMenuTile(
              context: context,
              title: 'Room Bookings',
              icon: Icons.event_note_rounded,
              onTap:
                  () => _pushWaitressPage(
                    context,
                    const BookingsPage(),
                  ),
            ),
          if (!isCalculatorPage)
            _buildWaitressMenuTile(
              context: context,
              title: 'Open Calculator',
              icon: Icons.calculate_outlined,
              onTap:
                  () => _pushWaitressPage(
                    context,
                    const CalculatorPage(),
                  ),
            ),
          if (authorization(
            authorized: Authorizations().contactStockall,
          ))
            _buildWaitressMenuTile(
              context: context,
              title: 'Contact Support',
              icon: Icons.manage_accounts_outlined,
              onTap: () {
                if (isMobileDrawer) {
                  Navigator.of(context).pop();
                }
                contactUsAction(context: context);
              },
            ),
          _buildWaitressMenuTile(
            context: context,
            title:
                authorization(
                      authorized:
                          Authorizations().generateAccessPin,
                    )
                    ? 'Manage Access Pin'
                    : 'View Access Pin',
            icon: Icons.key,
            onTap: () {
              if (isMobileDrawer) {
                Navigator.of(context).pop();
              }
              manageAccessPinAction(context: context);
            },
          ),
          _buildWaitressMenuTile(
            context: context,
            title: 'General Settings',
            icon: Icons.settings_outlined,
            onTap:
                () => _pushWaitressPage(
                  context,
                  const SettingsPage(),
                ),
          ),
          if (kIsWeb &&
              (Theme.of(context).platform ==
                      TargetPlatform.android ||
                  screenWidth(context) > tabletScreenSmall))
            _buildWaitressMenuTile(
              context: context,
              title:
                  screenWidth(context) > tabletScreenSmall
                      ? 'Download Desktop App'
                      : 'Download Mobile App',
              icon: Icons.download_outlined,
              onTap: () {
                if (isMobileDrawer) {
                  Navigator.of(context).pop();
                }
                showDialog(
                  context: context,
                  builder: (dialogCtx) {
                    return ConfirmationAlert(
                      theme: theme,
                      message:
                          'You are about to download and install our official Native application, for better experience.',
                      title:
                          screenWidth(context) >
                                  tabletScreenSmall
                              ? 'Proceed to Download Desktop App'
                              : 'Proceed to Download Mobile App',
                      action: () async {
                        Navigator.of(dialogCtx).pop();
                        await downloadApkFromApp(
                          context: context,
                        );
                      },
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isWaitress = isWaitressRole();
    final bool isWide = _isWide(context);
    return Material(
      child: Container(
        width: isWide ? 230 : 90,
        padding: EdgeInsets.symmetric(
          vertical: 20,
          horizontal: 10,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            bottomLeft: Radius.circular(10),
            topLeft: Radius.circular(10),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color.fromARGB(39, 4, 1, 41),
              blurRadius: 10,
            ),
          ],
        ),
        child: Column(
          children: [
            isWaitress
                ? _buildWaitressProfile(context, isWide)
                : Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      if (isMobileDrawer) {
                        Navigator.of(context).pop();
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) {
                            return ProfilePage();
                          },
                        ),
                      );
                    },
                    child: SizedBox(
                      child: Column(
                        children: [
                          SizedBox(
                            height:
                                isMobileDrawer ? 20 : 60,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                            ),
                            clipBehavior: Clip.hardEdge,
                            child: Image.asset(
                              profileIconImage,
                              height: isWide ? 70 : 50,
                            ),
                          ),
                          SizedBox(height: 10),
                          Text(
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize:
                                  isWide
                                      ? theme
                                          .mobileTexts
                                          .b2
                                          .fontSize
                                      : theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                            ),
                            userGeneral(context).name,
                          ),
                          Visibility(
                            visible: isWide,
                            child: Text(
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight:
                                    FontWeight.normal,
                                color:
                                    theme
                                        .lightModeColor
                                        .secColor200,
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b3
                                        .fontSize,
                              ),
                              userGeneral(
                                context,
                              ).displayContactOrUsername,
                            ),
                          ),
                          SizedBox(height: 5),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color.fromARGB(
                                32,
                                255,
                                193,
                                7,
                              ),
                              borderRadius:
                                  BorderRadius.circular(5),
                              border: Border.all(
                                color:
                                    theme
                                        .lightModeColor
                                        .secColor200,
                              ),
                            ),
                            child: Text(
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                // color:
                                //     theme
                                //         .lightModeColor
                                //         .secColor200,
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                              ),
                              userGeneral(context).role,
                            ),
                          ),
                          Visibility(
                            visible: !isWide,
                            child: SizedBox(height: 30),
                          ),
                          Visibility(
                            visible: isWide,
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(
                                0,
                                5,
                                20,
                                20,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.end,
                                children: [
                                  Icon(
                                    size: 15,
                                    color: Colors.grey,
                                    Icons
                                        .arrow_forward_ios_rounded,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            if (isWaitress) ...[
              const SizedBox(height: 8),
              isWide
                  ? const WaitressStatusAndDeptRow(
                    centered: true,
                    compact: true,
                  )
                  : const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: WaitressStatusAndDeptRow(
                      centered: true,
                      compact: true,
                    ),
                  ),
            ],
            Divider(
              color: Colors.grey.shade300,
              height: isWaitress ? 16 : 50,
            ),
            if (isWaitress)
              _buildWaitressMenuList(context)
            else
              Visibility(
                visible: authorization(
                  authorized:
                      Authorizations().notificationsPage,
                ),
                child: Expanded(
                  child: SizedBox(
                    child: Column(
                      spacing: 10,
                      children: [
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            mouseCursor:
                                SystemMouseCursors.click,
                            onTap: () {
                              final nav = returnNavProvider(
                                context,
                                listen: false,
                              );
                              final prevIndex =
                                  nav.currentPage;
                              nav.navigate(13);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) {
                                    return NotificationsPage();
                                  },
                                ),
                              ).then((_) {
                                if (context.mounted &&
                                    (prevIndex == 0 ||
                                        prevIndex == 1 ||
                                        prevIndex == 2 ||
                                        prevIndex == 11)) {
                                  nav.navigate(prevIndex);
                                }
                              });
                            },
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(
                                    0,
                                    10,
                                    0,
                                    10,
                                  ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment
                                        .spaceBetween,
                                children: [
                                  Text(
                                    style: TextStyle(
                                      fontSize:
                                          screenWidth(
                                                    context,
                                                  ) >
                                                  tabletScreenSmall
                                              ? theme
                                                  .mobileTexts
                                                  .b2
                                                  .fontSize
                                              : theme
                                                  .mobileTexts
                                                  .b4
                                                  .fontSize,
                                      fontWeight:
                                          FontWeight.bold,
                                    ),
                                    screenWidth(context) <
                                            tabletScreenSmall
                                        ? 'Notif'
                                        : 'Notifications',
                                  ),
                                  Icon(
                                    size:
                                        screenWidth(
                                                  context,
                                                ) <=
                                                tabletScreenSmall
                                            ? 13
                                            : 15,
                                    color: Colors.grey,
                                    Icons
                                        .arrow_forward_ios_rounded,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // SizedBox(height: 10),
                        Visibility(
                          visible:
                              screenWidth(context) >
                              tabletScreenSmall,
                          child: Builder(
                            builder: (context) {
                              if (returnNotificationProvider(
                                    context,
                                  )
                                  .notifications()
                                  .where(
                                    (notif) =>
                                        !notif.isViewed,
                                  )
                                  .isEmpty) {
                                return Expanded(
                                  child: Material(
                                    color:
                                        Colors.transparent,
                                    child: Center(
                                      child: Column(
                                        spacing: 10,
                                        mainAxisAlignment:
                                            MainAxisAlignment
                                                .center,
                                        children: [
                                          Icon(
                                            size: 20,
                                            color:
                                                Colors.grey,
                                            Icons
                                                .notifications_active_outlined,
                                          ),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment
                                                    .center,
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b3.fontSize,
                                                  ),
                                                  'No New Notifications',
                                                ),
                                              ),
                                            ],
                                          ),
                                          SizedBox(
                                            height: 20,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              } else {
                                return Expanded(
                                  child: ListView.builder(
                                    itemCount:
                                        returnNotificationProvider(
                                              context,
                                            )
                                            .notifications()
                                            .where(
                                              (notif) =>
                                                  !notif
                                                      .isViewed,
                                            )
                                            .length,
                                    itemBuilder: (
                                      context,
                                      index,
                                    ) {
                                      var notif =
                                          returnNotificationProvider(
                                                context,
                                              )
                                              .notifications()
                                              .where(
                                                (notif) =>
                                                    !notif
                                                        .isViewed,
                                              )
                                              .toList();
                                      notif.sort(
                                        (a, b) => b.date
                                            .compareTo(
                                              a.date,
                                            ),
                                      );
                                      TempNotification?
                                      notification =
                                          notif[index];
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(
                                              bottom: 2,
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
                                              if (context
                                                      .mounted &&
                                                  notification
                                                          .productUuid !=
                                                      null) {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (
                                                      context,
                                                    ) {
                                                      return ProductDetailsPage(
                                                        notifId:
                                                            notification.uuid,
                                                        productUuid:
                                                            notification.productUuid!,
                                                      );
                                                    },
                                                  ),
                                                ).then((_) {
                                                  returnNotificationProvider(
                                                    context,
                                                    listen:
                                                        false,
                                                  ).refreshState();
                                                });
                                              } else if (context
                                                      .mounted &&
                                                  notification
                                                          .expensesUuid !=
                                                      null) {
                                                Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (
                                                      context,
                                                    ) {
                                                      return ExpenseDetails(
                                                        notifId:
                                                            notification.uuid,
                                                        expenseUuid:
                                                            notification.expensesUuid ??
                                                            '0',
                                                      );
                                                    },
                                                  ),
                                                ).then((_) {
                                                  returnNotificationProvider(
                                                    context,
                                                    listen:
                                                        false,
                                                  ).refreshState();
                                                });
                                              } else if (notification
                                                          .expensesUuid ==
                                                      null &&
                                                  notification
                                                          .productUuid ==
                                                      null) {
                                                if (!notification
                                                    .isViewed) {
                                                  showDialog(
                                                    context:
                                                        context,
                                                    builder: (
                                                      confirmDialog,
                                                    ) {
                                                      return ConfirmationAlert(
                                                        theme:
                                                            theme,
                                                        message:
                                                            'Are you sure you want to mark this notification as read?',
                                                        title:
                                                            'Mark As Read?',
                                                        action: () async {
                                                          Navigator.of(
                                                            confirmDialog,
                                                          ).pop();
                                                          await returnNotificationProvider(
                                                            context,
                                                            listen:
                                                                false,
                                                          ).updateNotification(
                                                            notification.uuid!,
                                                          );
                                                        },
                                                      );
                                                    },
                                                  );
                                                }
                                              }
                                            },
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal:
                                                        5,
                                                    vertical:
                                                        11,
                                                  ),
                                              child: Row(
                                                spacing: 10,
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Expanded(
                                                    flex: 7,
                                                    child: Row(
                                                      spacing:
                                                          10,
                                                      children: [
                                                        SvgPicture.asset(
                                                          notifIconSvg,
                                                          color:
                                                              Colors.grey,
                                                          height:
                                                              13,
                                                        ),
                                                        Expanded(
                                                          child: Text(
                                                            style: TextStyle(
                                                              fontSize:
                                                                  theme.mobileTexts.b4.fontSize,
                                                              fontWeight:
                                                                  FontWeight.bold,
                                                            ),
                                                            cutLongText(
                                                              notification.title,
                                                              30,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Icon(
                                                    size:
                                                        15,
                                                    color:
                                                        Colors.grey,
                                                    Icons
                                                        .arrow_forward_ios_rounded,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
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
                  ),
                ),
              ),
            if (isWaitress) ...[
              const SizedBox(height: 8),
              if (isWide) ...[
                if (authorization(
                  authorized: Authorizations().makeSale,
                )) ...[
                  MainButtonP(
                    themeProvider: theme,
                    action: () => _continueSales(context),
                    text: 'Continue Sales',
                  ),
                  const SizedBox(height: 8),
                ],
                MainButtonTransparent(
                  themeProvider: theme,
                  constraints: const BoxConstraints(),
                  text: 'Logout',
                  action: () => _confirmLogout(context),
                ),
              ] else ...[
                if (authorization(
                  authorized: Authorizations().makeSale,
                )) ...[
                  InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => _continueSales(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 4,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 3,
                        children: [
                          SvgPicture.asset(
                            height: 40,
                            makeSalesIconSvg,
                          ),
                          Text(
                            'Continue Sales',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: const Color.fromARGB(
                                255,
                                4,
                                49,
                                199,
                              ),
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _confirmLogout(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 4,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 2,
                      children: [
                        Icon(
                          Icons.logout_rounded,
                          size: 18,
                          color: Colors.red.shade700,
                        ),
                        Text(
                          'Logout',
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ] else ...[
              Visibility(
                visible:
                    screenWidth(context) >
                        tabletScreenSmall &&
                    authorization(
                      authorized: Authorizations().makeSale,
                    ),
                child: MainButtonP(
                  themeProvider: theme,
                  action: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) {
                          return MakeSalesPage();
                        },
                      ),
                    ).then((_) {
                      // returnData().startBarcodeTimer();
                    });
                  },
                  text: 'Make New Sale',
                ),
              ),
              Visibility(
                visible:
                    screenWidth(context) <=
                        tabletScreenSmall &&
                    authorization(
                      authorized: Authorizations().makeSale,
                    ),
                child: Material(
                  color: Colors.transparent,
                  child: Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        10,
                      ),
                    ),
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(
                        10,
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) {
                              return MakeSalesPage();
                            },
                          ),
                        ).then((_) {
                          // returnData().startBarcodeTimer();
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 10.0,
                          horizontal: 5,
                        ),
                        child: Column(
                          spacing: 4,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SvgPicture.asset(
                              height: 50,
                              makeSalesIconSvg,
                            ),
                            Text(
                              style: TextStyle(
                                color: const Color.fromARGB(
                                  255,
                                  4,
                                  49,
                                  199,
                                ),
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                              'Make Sale',
                            ),
                            SizedBox(height: 5),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
