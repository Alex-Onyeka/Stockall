import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/online_cart/online_cart.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/report/general_report/general_report_page.dart';
import 'package:stockall/pages/sales/make_sales/page1/make_sales_page.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/report_access.dart';

class _OpenCartEntry {
  final String cartId;
  final String departmentName;
  final String staffName;
  final String cartTitle;
  final int itemCount;
  final OnlineCart? remoteCart;
  final String? localMainCartId;
  // A booking's New Order or Order Service cart: View Cart opens the
  // booking.
  final String? bookingUuid;

  const _OpenCartEntry({
    required this.cartId,
    required this.departmentName,
    required this.staffName,
    required this.cartTitle,
    required this.itemCount,
    this.remoteCart,
    this.localMainCartId,
    this.bookingUuid,
  });
}

class BusinessSessionsControlPage extends StatefulWidget {
  const BusinessSessionsControlPage({super.key});

  @override
  State<BusinessSessionsControlPage> createState() =>
      _BusinessSessionsControlPageState();
}

class _BusinessSessionsControlPageState
    extends State<BusinessSessionsControlPage> {
  final Set<String> _selectedKeys = {};
  bool _initializedSelection = false;
  bool _busy = false;

  String _keyFor(DepartmentClass? dept) => dept?.uuid ?? '__MAIN__';

  String _formatDt(DateTime dt) =>
      DateFormat('MMM d, h:mm a').format(dt.toLocal());

  Future<bool> _confirmAction({
    required ThemeProvider theme,
    required String title,
    required String message,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => ConfirmationAlert(
            theme: theme,
            title: title,
            message: message,
            action: () => Navigator.of(ctx).pop(true),
          ),
    );
    return res == true;
  }

  Future<List<_OpenCartEntry>> _findBlockingOpenCarts({
    required TempShopClass shop,
    required List<BusinessSession> targets,
  }) async {
    if (shop.allowCloseWithOpenCarts == true || shop.shopId == null) {
      return [];
    }
    final manageDepts = shop.isPerDepartmentSessions;
    // Shop-wide sessions: every department's carts are in scope.
    String scopeKey(String? deptUuid) =>
        sessionScopeKey(deptUuid, perDepartmentSessions: manageDepts);
    final targetDeptKeys =
        targets.map((s) => scopeKey(s.departmentUuid)).toSet();

    final onlineProvider = OnlineCartsProvider();
    if (onlineProvider.isFeatureEnabled) {
      await onlineProvider.fetchOnlineCarts(shop.shopId!);
    }

    final Map<String, _OpenCartEntry> byId = {};

    if (onlineProvider.isFeatureEnabled) {
      for (final oc in onlineProvider.onlineCarts) {
        final tc = oc.toTempCart();
        if (tc.getCartItems().isEmpty) continue;
        if (!targetDeptKeys.contains(scopeKey(oc.departmentUuid))) {
          continue;
        }
        byId[oc.uuid] = _OpenCartEntry(
          cartId: oc.uuid,
          departmentName: sessionScopeDisplayName(
            departmentUuid: oc.departmentUuid,
            departmentName: oc.departmentName,
            manageDepartments: manageDepts,
          ),
          staffName:
              (oc.staffName != null && oc.staffName!.trim().isNotEmpty)
                  ? oc.staffName!
                  : 'Staff',
          cartTitle:
              (oc.cartName != null && oc.cartName!.trim().isNotEmpty)
                  ? oc.cartName!
                  : (tc.selectedCustomerName?.isNotEmpty == true
                      ? tc.selectedCustomerName!
                      : 'Cart'),
          itemCount: tc.getCartItems().length,
          remoteCart: oc,
        );
      }
    }

    // This device's carts: Make Sales' and the bookings' (New Order and
    // Order Service). One without a department counts under the one its
    // checkout would use (the current department).
    final sales = returnSalesProvider();
    final currentDept = returnDepartmentProvider().currentDepartment();
    final local = localOpenCartsBlockingClose(
      targets: targets,
      mainCarts: sales.mainCartQueue,
      bookingCarts: sales.bookingMainCarts,
      perDepartmentSessions: manageDepts,
      currentDepartmentUuid: currentDept?.uuid,
      currentDepartmentName: currentDept?.name,
    );
    for (final open in local) {
      final mainCart = open.mainCart;
      final cart = open.cart;
      final cid =
          (cart.id != null && cart.id!.isNotEmpty)
              ? cart.id!
              : 'local_${mainCart.mainCartId}_${byId.length}';
      if (byId.containsKey(cid)) continue;
      final bookingUuid = open.bookingUuid;
      String title;
      if (bookingUuid != null) {
        final room =
            returnBookingRecordsProvider().bookingByUuid(bookingUuid)?.roomName;
        final kind =
            mainCart.bookingCartKind == BookingCartKind.services
                ? 'Service Order'
                : 'New Order';
        title = '${room ?? 'Booking'} · $kind';
      } else {
        title =
            (cart.cartName != null && cart.cartName!.trim().isNotEmpty)
                ? cart.cartName!
                : (cart.selectedCustomerName?.isNotEmpty == true
                    ? cart.selectedCustomerName!
                    : 'Cart');
      }
      byId[cid] = _OpenCartEntry(
        cartId: cid,
        departmentName: sessionScopeDisplayName(
          departmentUuid: open.departmentUuid,
          departmentName: open.departmentName,
          manageDepartments: manageDepts,
        ),
        staffName:
            (cart.staffName != null && cart.staffName!.trim().isNotEmpty)
                ? cart.staffName!
                : 'Staff',
        cartTitle: title,
        itemCount: cart.getCartItems().length,
        localMainCartId: bookingUuid == null ? mainCart.mainCartId : null,
        bookingUuid: bookingUuid,
      );
    }

    return byId.values.toList();
  }

  Future<void> _showOpenCartsBlockingDialog({
    required ThemeProvider theme,
    required List<_OpenCartEntry> openCarts,
  }) async {
    // Group summary counts by (department, staff)
    final Map<String, int> groupCounts = {};
    for (final c in openCarts) {
      final gk = '${c.departmentName} • ${c.staffName}';
      groupCounts[gk] = (groupCounts[gk] ?? 0) + 1;
    }

    await showDialog(
      context: context,
      builder:
          (dialogCtx) => Dialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            backgroundColor: Colors.grey.shade50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560, maxHeight: 580),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(12),
                      ),
                      border: Border(
                        bottom: BorderSide(color: Colors.grey.shade200),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.shopping_cart_checkout_rounded,
                          size: 20,
                          color: Colors.orange.shade700,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Unchecked-Out Carts (${openCarts.length})',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: theme.mobileTexts.b2.fontSize,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(dialogCtx).pop(),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Please check out or clear all open carts before closing business:',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children:
                              groupCounts.entries.map((e) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.orange.withValues(
                                        alpha: 0.3,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    '${e.key}: ${e.value} ${e.value == 1 ? 'cart' : 'carts'}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.orange.shade900,
                                    ),
                                  ),
                                );
                              }).toList(),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: openCarts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, index) {
                        final entry = openCarts[index];
                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${entry.cartTitle} (${entry.itemCount} ${entry.itemCount == 1 ? 'item' : 'items'})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: theme.mobileTexts.b3.fontSize,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${entry.departmentName} • ${entry.staffName}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: theme.mobileTexts.b4.fontSize,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () async {
                                    Navigator.of(dialogCtx).pop();
                                    if (entry.bookingUuid != null) {
                                      // Checked out or discarded from the
                                      // booking's New Order / Order Service,
                                      // on Booking Details (View Bookings).
                                      if (!authorization(
                                        authorized:
                                            Authorizations().viewBookings,
                                      )) {
                                        ScaffoldMessenger.maybeOf(
                                          context,
                                        )?.showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Opening the booking needs the View Bookings permission.',
                                            ),
                                          ),
                                        );
                                        return;
                                      }
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder:
                                              (_) => BookingDetailsPage(
                                                bookingUuid:
                                                    entry.bookingUuid!,
                                              ),
                                        ),
                                      );
                                      return;
                                    }
                                    final sales = returnSalesProvider();
                                    if (entry.remoteCart != null) {
                                      final remoteDeptUuid =
                                          entry.remoteCart!.departmentUuid;
                                      if (remoteDeptUuid != null &&
                                          remoteDeptUuid.isNotEmpty) {
                                        final deptProv =
                                            returnDepartmentProvider();
                                        final matchDept =
                                            deptProv.departments
                                                .where(
                                                  (d) =>
                                                      d.uuid == remoteDeptUuid,
                                                )
                                                .firstOrNull;
                                        if (matchDept != null) {
                                          deptProv.selectDepartment(
                                            departmentClass: matchDept,
                                          );
                                        }
                                      }
                                      await sales.openOnlineCart(
                                        entry.remoteCart!,
                                      );
                                    } else if (entry.localMainCartId != null) {
                                      await sales.jumpToCart(
                                        mainCartId: entry.localMainCartId!,
                                        cartId: entry.cartId,
                                      );
                                    }
                                    if (mounted) {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => const MakeSalesPage(),
                                        ),
                                      );
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.lightModeColor.prColor300,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      'View Cart',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: theme.mobileTexts.b4.fontSize,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  Future<void> _executeCloseTargets({
    required ThemeProvider theme,
    required TempShopClass shop,
    required BusinessSessionProvider sessionProvider,
    required List<BusinessSession> targets,
    required String confirmTitle,
    required String confirmMessage,
  }) async {
    if (targets.isEmpty) return;
    setState(() => _busy = true);
    final openCarts = await _findBlockingOpenCarts(
      shop: shop,
      targets: targets,
    );
    if (!mounted) return;
    setState(() => _busy = false);

    if (openCarts.isNotEmpty) {
      await _showOpenCartsBlockingDialog(
        theme: theme,
        openCarts: openCarts,
      );
      return;
    }

    final confirmed = await _confirmAction(
      theme: theme,
      title: confirmTitle,
      message: confirmMessage,
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    final closedList = <BusinessSession>[];
    for (final s in targets) {
      final closed = await sessionProvider.closeSession(
        session: s,
        closeMode: BusinessCloseRule.manual,
      );
      if (closed != null) closedList.add(closed);
    }
    if (!mounted) return;
    setState(() => _busy = false);

    if (closedList.isNotEmpty && canSeeReport(ReportId.general)) {
      final scopeLabel =
          closedList.length == 1
              ? sessionScopeDisplayName(
                departmentUuid: closedList.first.departmentUuid,
                departmentName: closedList.first.departmentName,
                manageDepartments: shop.manageDepartments == true,
              )
              : '${closedList.length} sessions';
      final viewReport = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => ConfirmationAlert(
              theme: theme,
              title: 'View Summary Report?',
              message:
                  '$scopeLabel ${closedList.length == 1 ? 'has' : 'have'} been closed. Would you like to view the Summary Report?',
              actionButtonText: 'View Report',
              action: () => Navigator.of(ctx).pop(true),
            ),
      );
      if (viewReport == true && mounted) {
        await showGeneralDialog(
          context: context,
          barrierDismissible: false,
          barrierColor: Colors.white,
          pageBuilder:
              (_, __, ___) => GeneralReportPage(
                closedSessions: closedList,
              ),
        );
      }
    }
  }

  Widget _buildContent(
    BuildContext context,
    ThemeProvider theme,
    bool isDesktop,
  ) {
    final shop = context.watch<ShopProvider>().userShop();
    final sessionProvider = context.watch<BusinessSessionProvider>();
    final deptProvider = context.watch<DepartmentProvider>();
    final canControl = canUserOpenCloseBusiness();

    if (shop == null || !shop.isBusinessSessionsEnabled) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Business Open & Close is not enabled for this shop. Enable it in Settings → Business Open & Close Settings.',
            textAlign: TextAlign.center,
            style: theme.mobileTexts.b3.textStyleNormal,
          ),
        ),
      );
    }

    final manageDepts = shop.isPerDepartmentSessions;
    final List<DepartmentClass?> scopes = [];
    if (manageDepts && deptProvider.departments.isNotEmpty) {
      if (canUserAccessSessionDepartment(null)) {
        scopes.add(null);
      }
      for (final d in deptProvider.departments) {
        if (canUserAccessSessionDepartment(d.uuid)) {
          scopes.add(d);
        }
      }
      if (scopes.isEmpty && canUserAccessSessionDepartment(null)) {
        scopes.add(null);
      }
    } else {
      scopes.add(null);
    }

    if (!_initializedSelection && scopes.isNotEmpty) {
      _selectedKeys.addAll(scopes.map(_keyFor));
      _initializedSelection = true;
    }

    final scopeByKey = {for (final d in scopes) _keyFor(d): d};
    final selectedScopes =
        _selectedKeys
            .where(scopeByKey.containsKey)
            .map((k) => scopeByKey[k])
            .toList();

    final openSelectedCount =
        selectedScopes
            .where(
              (d) => sessionProvider.activeSessionForDepartment(d?.uuid) != null,
            )
            .length;
    final closedSelectedCount = selectedScopes.length - openSelectedCount;
    final firstSelectedIsOpen =
        selectedScopes.isNotEmpty &&
        sessionProvider.activeSessionForDepartment(
              selectedScopes.first?.uuid,
            ) !=
            null;
    final showCloseSelected =
        openSelectedCount > closedSelectedCount ||
        (openSelectedCount == closedSelectedCount && firstSelectedIsOpen);

    final allSelected =
        scopes.isNotEmpty &&
        scopes.every((d) => _selectedKeys.contains(_keyFor(d)));

    return Column(
      children: [
        if (canControl && scopes.length > 1)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              children: [
                InkWell(
                  onTap: () {
                    setState(() {
                      if (allSelected) {
                        _selectedKeys.clear();
                      } else {
                        _selectedKeys.addAll(scopes.map(_keyFor));
                      }
                    });
                  },
                  child: Row(
                    children: [
                      Icon(
                        allSelected
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        color:
                            allSelected
                                ? theme.lightModeColor.prColor300
                                : Colors.grey.shade500,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Select All (${selectedScopes.length}/${scopes.length})',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: theme.mobileTexts.b3.fontSize,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selectedScopes.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  if (showCloseSelected)
                    MainButtonP(
                      themeProvider: theme,
                      text: 'Close Selected',
                      action:
                          _busy
                              ? null
                              : () async {
                                final activeTargets = <BusinessSession>[];
                                for (final d in selectedScopes) {
                                  final active = sessionProvider
                                      .activeSessionForDepartment(d?.uuid);
                                  if (active != null) {
                                    activeTargets.add(active);
                                  }
                                }
                                if (activeTargets.isEmpty) return;
                                await _executeCloseTargets(
                                  theme: theme,
                                  shop: shop,
                                  sessionProvider: sessionProvider,
                                  targets: activeTargets,
                                  confirmTitle: 'Close Selected',
                                  confirmMessage:
                                      'Are you sure you want to close ${activeTargets.length} open ${activeTargets.length == 1 ? 'session' : 'sessions'}?',
                                );
                              },
                    )
                  else
                    MainButtonP(
                      themeProvider: theme,
                      text: 'Open Selected',
                      action:
                          _busy || shop.shopId == null
                              ? null
                              : () async {
                                final closedTargets =
                                    selectedScopes
                                        .where(
                                          (d) =>
                                              sessionProvider
                                                  .activeSessionForDepartment(
                                                    d?.uuid,
                                                  ) ==
                                              null,
                                        )
                                        .toList();
                                if (closedTargets.isEmpty) return;
                                final confirmed = await _confirmAction(
                                  theme: theme,
                                  title: 'Open Selected',
                                  message:
                                      'Are you sure you want to open ${closedTargets.length} closed ${closedTargets.length == 1 ? 'session' : 'sessions'}?',
                                );
                                if (!confirmed || !mounted) return;
                                setState(() => _busy = true);
                                await sessionProvider.openMultipleDepartments(
                                  shopId: shop.shopId!,
                                  targets: closedTargets,
                                );
                                if (mounted) {
                                  setState(() => _busy = false);
                                }
                              },
                    ),
                ],
              ],
            ),
          ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: scopes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final dept = scopes[index];
              final key = _keyFor(dept);
              final title = sessionScopeDisplayName(
                departmentUuid: dept?.uuid,
                departmentName: dept?.name,
                manageDepartments: manageDepts,
              );
              final active =
                  sessionProvider.activeSessionForDepartment(dept?.uuid);
              final lastClosed =
                  sessionProvider.lastClosedSessionForDepartment(dept?.uuid);
              final isOpen = active != null;
              final isSelected = _selectedKeys.contains(key);

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color:
                        isSelected
                            ? theme.lightModeColor.prColor300
                            : Colors.grey.shade300,
                    width: isSelected ? 1.5 : 1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color.fromARGB(10, 0, 0, 0),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    if (canControl && scopes.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedKeys.remove(key);
                              } else {
                                _selectedKeys.add(key);
                              }
                            });
                          },
                          child: Icon(
                            isSelected
                                ? Icons.check_box_rounded
                                : Icons.check_box_outline_blank_rounded,
                            color:
                                isSelected
                                    ? theme.lightModeColor.prColor300
                                    : Colors.grey.shade500,
                            size: 22,
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: theme.mobileTexts.b2.fontSize,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      isOpen
                                          ? Colors.green.withValues(alpha: 0.12)
                                          : Colors.red.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  isOpen ? 'OPEN' : 'CLOSED',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        isOpen
                                            ? Colors.green.shade800
                                            : Colors.red.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            isOpen
                                ? 'Opened ${_formatDt(active.openedAt)} • ${active.openedByName ?? 'Staff'}'
                                : (lastClosed != null
                                    ? 'Last closed ${_formatDt(lastClosed.closedAt ?? lastClosed.openedAt)} • ${lastClosed.closedByName ?? 'Staff'}'
                                    : 'No session recorded yet'),
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (canControl) ...[
                      const SizedBox(width: 10),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          mouseCursor: SystemMouseCursors.click,
                          onTap:
                              _busy || shop.shopId == null
                                  ? null
                                  : () async {
                                    if (isOpen) {
                                      await _executeCloseTargets(
                                        theme: theme,
                                        shop: shop,
                                        sessionProvider: sessionProvider,
                                        targets: [active],
                                        confirmTitle: 'Close Business',
                                        confirmMessage:
                                            'Are you sure you want to close $title?',
                                      );
                                    } else {
                                      final confirmed = await _confirmAction(
                                        theme: theme,
                                        title: 'Open Business',
                                        message:
                                            'Are you sure you want to open $title?',
                                      );
                                      if (!confirmed || !mounted) return;
                                      setState(() => _busy = true);
                                      await sessionProvider.openSession(
                                        shopId: shop.shopId!,
                                        departmentUuid: dept?.uuid,
                                        departmentName: title,
                                        openMode: BusinessOpenRule.manual,
                                      );
                                      if (mounted) {
                                        setState(() => _busy = false);
                                      }
                                    }
                                  },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isOpen
                                      ? Colors.red.shade600
                                      : theme.lightModeColor.prColor300,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isOpen ? 'Close' : 'Open',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: theme.mobileTexts.b4.fontSize,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shop = context.watch<ShopProvider>().userShop();
    final sessionProvider = context.watch<BusinessSessionProvider>();
    final isDesktop = screenWidth(context) >= mobileScreen;

    if (isDesktop) {
      return DesktopCenterContainer(
        mainWidget: Column(
          children: [
            const SizedBox(height: 10),
            Row(
              children: [
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () => Navigator.of(context).pop(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 15,
                      ),
                      child: const Icon(
                        color: Colors.grey,
                        size: 20,
                        Icons.arrow_back_ios_new_rounded,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        'Open / Close Business',
                        style: TextStyle(
                          color: theme.lightModeColor.shadesColorBlack,
                          fontSize: theme.mobileTexts.h4.fontSize,
                          fontWeight: theme.mobileTexts.h3.fontWeightBold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Start or end sales sessions for your shop or departments.',
                        style: theme.mobileTexts.b3.textStyleNormal,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed:
                      shop?.shopId == null
                          ? null
                          : () => sessionProvider.loadSessions(
                            shop!.shopId!,
                            forceRefresh: true,
                          ),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            Expanded(child: _buildContent(context, theme, true)),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Open / Close Business',
        backAction: () => Navigator.of(context).pop(),
        widget: IconButton(
          tooltip: 'Refresh',
          onPressed:
              shop?.shopId == null
                  ? null
                  : () => sessionProvider.loadSessions(
                    shop!.shopId!,
                    forceRefresh: true,
                  ),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ),
      body: SafeArea(child: _buildContent(context, theme, false)),
    );
  }
}
