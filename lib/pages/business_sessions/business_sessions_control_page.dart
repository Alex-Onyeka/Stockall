import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

class BusinessSessionsControlPage extends StatefulWidget {
  const BusinessSessionsControlPage({super.key});

  @override
  State<BusinessSessionsControlPage> createState() =>
      _BusinessSessionsControlPageState();
}

class _BusinessSessionsControlPageState
    extends State<BusinessSessionsControlPage> {
  final Set<String> _selectedKeys = {};
  bool _busy = false;

  String _keyFor(DepartmentClass? dept) => dept?.uuid ?? '__MAIN__';

  String _formatDt(DateTime dt) =>
      DateFormat('MMM d, h:mm a').format(dt.toLocal());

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

    final manageDepts = shop.manageDepartments == true;
    final List<DepartmentClass?> scopes =
        manageDepts && deptProvider.departments.isNotEmpty
            ? deptProvider.departments.cast<DepartmentClass?>()
            : [null];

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
                        'Select All (${_selectedKeys.length}/${scopes.length})',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: theme.mobileTexts.b3.fontSize,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_selectedKeys.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: LayoutBuilder(
                          builder: (ctx, c) {
                            return MainButtonTransparent(
                              themeProvider: theme,
                              constraints: c,
                              text: 'Open Selected',
                              action:
                                  _busy
                                      ? null
                                      : () async {
                                        setState(() => _busy = true);
                                        final targets =
                                            scopes
                                                .where(
                                                  (d) => _selectedKeys
                                                      .contains(_keyFor(d)),
                                                )
                                                .toList();
                                        await sessionProvider
                                            .openMultipleDepartments(
                                              shopId: shop.shopId!,
                                              targets: targets,
                                            );
                                        if (mounted) {
                                          setState(() => _busy = false);
                                        }
                                      },
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MainButtonP(
                          themeProvider: theme,
                          text: 'Close Selected',
                          action:
                              _busy
                                  ? null
                                  : () async {
                                    setState(() => _busy = true);
                                    final activeTargets = <BusinessSession>[];
                                    for (final d in scopes) {
                                      if (_selectedKeys.contains(_keyFor(d))) {
                                        final active = sessionProvider
                                            .activeSessionForDepartment(
                                              d?.uuid,
                                            );
                                        if (active != null) {
                                          activeTargets.add(active);
                                        }
                                      }
                                    }
                                    await sessionProvider
                                        .closeMultipleDepartments(
                                          targets: activeTargets,
                                        );
                                    if (mounted) {
                                      setState(() => _busy = false);
                                    }
                                  },
                        ),
                      ),
                    ],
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
              final title = dept?.name ?? 'Main Shop';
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
                                    setState(() => _busy = true);
                                    if (isOpen) {
                                      await sessionProvider.closeSession(
                                        session: active,
                                        closeMode: BusinessCloseRule.manual,
                                      );
                                    } else {
                                      await sessionProvider.openSession(
                                        shopId: shop.shopId!,
                                        departmentUuid: dept?.uuid,
                                        departmentName: title,
                                        openMode: BusinessOpenRule.manual,
                                      );
                                    }
                                    if (mounted) {
                                      setState(() => _busy = false);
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
