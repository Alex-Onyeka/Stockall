import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/online_cart/online_cart.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

Future<void> showOnlineCartsDialog(BuildContext context) async {
  await showDialog(
    context: context,
    builder: (_) => const OnlineCartsDialog(),
  );
}

class OnlineCartsIndicatorButton extends StatelessWidget {
  final bool compact;
  const OnlineCartsIndicatorButton({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final onlineProvider = context.watch<OnlineCartsProvider>();
    if (!onlineProvider.isFeatureEnabled) return const SizedBox.shrink();
    final isConnected = context.watch<ConnectivityProvider>().isConnected;
    final theme = returnTheme(context);
    final iconColor = isConnected ? Colors.green.shade600 : Colors.grey.shade600;
    final bgColor =
        isConnected
            ? Colors.green.withValues(alpha: 0.12)
            : Colors.grey.withValues(alpha: 0.12);

    return Tooltip(
      message: isConnected ? 'Online Carts (Connected)' : 'Online Carts (Offline)',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(3),
          onTap: () => showOnlineCartsDialog(context),
          child: Container(
            padding: EdgeInsets.symmetric(
              vertical: 5,
              horizontal: compact ? 6 : 8,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              color: bgColor,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_sync_outlined,
                  size: 16,
                  color: iconColor,
                ),
                if (!compact) ...[
                  const SizedBox(width: 4),
                  Text(
                    'Online',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.w600,
                      color: iconColor,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class OnlineCartsDialog extends StatefulWidget {
  const OnlineCartsDialog({super.key});

  @override
  State<OnlineCartsDialog> createState() => _OnlineCartsDialogState();
}

class _OnlineCartsDialogState extends State<OnlineCartsDialog> {
  String? _selectedDeptUuid; // null = All, '__NONE__' = No Department
  String? _selectedStaffId; // null = All

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sid = returnShopProvider().userShop()?.shopId;
      if (sid != null) {
        returnOnlineCartsProviderSingle().fetchOnlineCarts(sid);
      }
    });
  }

  Widget _popupSelector({
    required ThemeProvider theme,
    required String label,
    required List<({String? value, String title})> options,
    required String? currentValue,
    required ValueChanged<String?> onSelected,
  }) {
    final activeTitle =
        options
            .where((o) => o.value == currentValue)
            .map((o) => o.title)
            .firstOrNull ??
        options.first.title;

    return PopupMenuButton<String?>(
      color: Colors.white,
      itemBuilder:
          (_) =>
              options.map((opt) {
                final isSelected = opt.value == currentValue;
                return PopupMenuItem<String?>(
                  onTap: () => onSelected(opt.value),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            opt.title,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              fontWeight: isSelected ? FontWeight.bold : null,
                            ),
                          ),
                        ),
                        Visibility(
                          visible: isSelected,
                          child: Icon(
                            Icons.check,
                            size: 17,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                '$label: $activeTitle',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Icon(Icons.keyboard_arrow_down, size: 18),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shop = context.watch<ShopProvider>().userShop();
    final onlineProvider = context.watch<OnlineCartsProvider>();
    final deptProvider = context.watch<DepartmentProvider>();
    final canViewAll = authorization(
      authorized: Authorizations().viewAllOnlineCarts,
    );
    final manageDepts = shop?.manageDepartments == true;
    final myUserId = currentUser().userId;
    final canViewAllDepts = deptProvider.canUserViewAllDepartments();
    final allowedDeptUuids =
        deptProvider.departments
            .map((d) => d.uuid)
            .whereType<String>()
            .toSet();

    final baseCarts =
        canViewAll
            ? onlineProvider.onlineCarts.where((c) {
              if (!manageDepts || canViewAllDepts) return true;
              if (c.staffId == myUserId) return true;
              return c.departmentUuid != null &&
                  allowedDeptUuids.contains(c.departmentUuid);
            }).toList()
            : onlineProvider.onlineCarts
                .where((c) => c.staffId == myUserId)
                .toList();

    // Build distinct staff options from available carts
    final staffMap = <String, String>{};
    for (final c in baseCarts) {
      if (c.staffId != null && c.staffId!.isNotEmpty) {
        staffMap[c.staffId!] =
            (c.staffName != null && c.staffName!.trim().isNotEmpty)
                ? c.staffName!
                : 'Staff';
      }
    }

    final filtered =
        baseCarts.where((c) {
          if (canViewAll && manageDepts && _selectedDeptUuid != null) {
            if (_selectedDeptUuid == '__NONE__') {
              if (c.departmentUuid != null && c.departmentUuid!.isNotEmpty) {
                return false;
              }
            } else if (c.departmentUuid != _selectedDeptUuid) {
              return false;
            }
          }
          if (canViewAll &&
              _selectedStaffId != null &&
              c.staffId != _selectedStaffId) {
            return false;
          }
          return true;
        }).toList();

    final deptOptions = <({String? value, String title})>[
      (value: null, title: 'All'),
      (value: '__NONE__', title: 'No Department'),
      ...deptProvider.departments.map((d) => (value: d.uuid, title: d.name)),
    ];

    final staffOptions = <({String? value, String title})>[
      (value: null, title: 'All Staff'),
      ...staffMap.entries.map((e) => (value: e.key, title: e.value)),
    ];

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      backgroundColor: Colors.grey.shade50,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 620),
        child: Column(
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
                    Icons.cloud_sync_outlined,
                    size: 20,
                    color: theme.lightModeColor.prColor300,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Online Carts (${filtered.length})',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: theme.mobileTexts.b2.fontSize,
                      ),
                    ),
                  ),
                  if (onlineProvider.isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else
                    IconButton(
                      tooltip: 'Refresh Online Carts',
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed:
                          shop?.shopId == null
                              ? null
                              : () => onlineProvider.fetchOnlineCarts(
                                shop!.shopId!,
                              ),
                    ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (canViewAll && (manageDepts || staffOptions.length > 1))
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                child: Row(
                  children: [
                    if (manageDepts)
                      Expanded(
                        child: _popupSelector(
                          theme: theme,
                          label: 'Dept',
                          options: deptOptions,
                          currentValue: _selectedDeptUuid,
                          onSelected:
                              (v) => setState(() => _selectedDeptUuid = v),
                        ),
                      ),
                    if (manageDepts && staffOptions.length > 1)
                      const SizedBox(width: 10),
                    if (staffOptions.length > 1)
                      Expanded(
                        child: _popupSelector(
                          theme: theme,
                          label: 'Staff',
                          options: staffOptions,
                          currentValue:
                              staffMap.containsKey(_selectedStaffId)
                                  ? _selectedStaffId
                                  : null,
                          onSelected:
                              (v) => setState(() => _selectedStaffId = v),
                        ),
                      ),
                  ],
                ),
              ),
            Expanded(
              child:
                  filtered.isEmpty
                      ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            onlineProvider.isLoading
                                ? 'Fetching online carts...'
                                : 'No active online carts found.',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                      )
                      : ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final cart = filtered[index];
                          return _OnlineCartTile(
                            cart: cart,
                            theme: theme,
                            showDept: manageDepts,
                            onTap: () async {
                              await returnSalesProvider().openOnlineCart(cart);
                              if (context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                          );
                        },
                      ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnlineCartTile extends StatelessWidget {
  final OnlineCart cart;
  final ThemeProvider theme;
  final bool showDept;
  final VoidCallback onTap;

  const _OnlineCartTile({
    required this.cart,
    required this.theme,
    required this.showDept,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tempCart = cart.toTempCart();
    final itemCount = tempCart.getCartItems().length;
    final total = tempCart.getCartItems().fold<double>(
      0.0,
      (sum, item) => sum + item.revenue(),
    );
    final updatedStr = DateFormat('MMM d, h:mm a').format(cart.updatedAt);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            cart.cartName?.isNotEmpty == true
                                ? cart.cartName!
                                : (tempCart.selectedCustomerName?.isNotEmpty ==
                                        true
                                    ? tempCart.selectedCustomerName!
                                    : 'Cart'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: theme.mobileTexts.b3.fontSize,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.lightModeColor.prColor300.withValues(
                              alpha: 0.1,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: theme.lightModeColor.prColor300,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        'By ${cart.staffName?.isNotEmpty == true ? cart.staffName : 'Staff'}',
                        if (showDept)
                          cart.departmentName?.isNotEmpty == true
                              ? cart.departmentName!
                              : 'No Department',
                        updatedStr,
                      ].join(' • '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (cart.editedBy.isNotEmpty ||
                        (cart.lastEditedByName?.isNotEmpty == true)) ...[
                      const SizedBox(height: 4),
                      Builder(
                        builder: (_) {
                          final names = <String>[];
                          for (final entry in cart.editedBy) {
                            final n = (entry['staff_name'] as String?)?.trim();
                            if (n != null && n.isNotEmpty && !names.contains(n)) {
                              names.add(n);
                            }
                          }
                          if (names.isEmpty &&
                              cart.lastEditedByName?.isNotEmpty == true) {
                            names.add(cart.lastEditedByName!.trim());
                          }
                          final editedTime =
                              cart.lastEditedAt != null
                                  ? ' (${DateFormat('MMM d, h:mm a').format(cart.lastEditedAt!)})'
                                  : '';
                          return Row(
                            children: [
                              Icon(
                                Icons.edit_note_rounded,
                                size: 14,
                                color: Colors.orange.shade700,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Edited by ${names.join(', ')}$editedTime',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.orange.shade800,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoneyBig(amount: total, context: context),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: theme.mobileTexts.b3.fontSize,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Open',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.w600,
                      color: theme.lightModeColor.prColor300,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
