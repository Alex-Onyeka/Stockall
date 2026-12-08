import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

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

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShopProvider>().userShop();
    final sessionProvider = context.watch<BusinessSessionProvider>();
    final deptProvider = context.watch<DepartmentProvider>();
    final canControl = canUserOpenCloseBusiness();

    final manageDepts = shop?.manageDepartments == true;
    final List<DepartmentClass?> scopes =
        manageDepts && deptProvider.departments.isNotEmpty
            ? deptProvider.departments.cast<DepartmentClass?>()
            : [null];

    final allSelected =
        scopes.isNotEmpty &&
        scopes.every((d) => _selectedKeys.contains(_keyFor(d)));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Open / Close Business'),
        actions: [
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
      body:
          shop == null || !shop.isBusinessSessionsEnabled
              ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'Business Open & Close is not enabled for this shop. Enable it in Settings → Business Open & Close.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
              : Column(
                children: [
                  if (canControl && scopes.length > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Row(
                        children: [
                          Checkbox(
                            value: allSelected,
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selectedKeys.addAll(
                                    scopes.map(_keyFor),
                                  );
                                } else {
                                  _selectedKeys.clear();
                                }
                              });
                            },
                          ),
                          const Text(
                            'Select All',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const Spacer(),
                          OutlinedButton(
                            onPressed:
                                _busy || _selectedKeys.isEmpty
                                    ? null
                                    : () async {
                                      setState(() => _busy = true);
                                      final targets =
                                          scopes
                                              .where(
                                                (d) => _selectedKeys.contains(
                                                  _keyFor(d),
                                                ),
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
                            child: const Text('Open Selected'),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed:
                                _busy || _selectedKeys.isEmpty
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
                            child: const Text('Close Selected'),
                          ),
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
                        final active = sessionProvider
                            .activeSessionForDepartment(dept?.uuid);
                        final lastClosed = sessionProvider
                            .lastClosedSessionForDepartment(dept?.uuid);
                        final isOpen = active != null;

                        return Card(
                          elevation: 1,
                          child: ListTile(
                            leading:
                                canControl && scopes.length > 1
                                    ? Checkbox(
                                      value: _selectedKeys.contains(key),
                                      onChanged: (v) {
                                        setState(() {
                                          if (v == true) {
                                            _selectedKeys.add(key);
                                          } else {
                                            _selectedKeys.remove(key);
                                          }
                                        });
                                      },
                                    )
                                    : Icon(
                                      isOpen
                                          ? Icons.lock_open_rounded
                                          : Icons.lock_outline_rounded,
                                      color:
                                          isOpen ? Colors.green : Colors.grey,
                                    ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        isOpen
                                            ? Colors.green.withValues(
                                              alpha: 0.14,
                                            )
                                            : Colors.red.withValues(
                                              alpha: 0.12,
                                            ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    isOpen ? 'OPEN' : 'CLOSED',
                                    style: TextStyle(
                                      fontSize: 11,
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
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                isOpen
                                    ? 'Opened ${_formatDt(active.openedAt)} by ${active.openedByName ?? 'Staff'}'
                                    : (lastClosed != null
                                        ? 'Last closed ${_formatDt(lastClosed.closedAt ?? lastClosed.openedAt)} by ${lastClosed.closedByName ?? 'Staff'}'
                                        : 'No session recorded yet'),
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            trailing:
                                !canControl
                                    ? null
                                    : ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            isOpen
                                                ? Colors.red.shade600
                                                : Colors.green.shade600,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed:
                                          _busy || shop.shopId == null
                                              ? null
                                              : () async {
                                                setState(() => _busy = true);
                                                if (isOpen) {
                                                  await sessionProvider
                                                      .closeSession(
                                                        session: active,
                                                        closeMode:
                                                            BusinessCloseRule
                                                                .manual,
                                                      );
                                                } else {
                                                  await sessionProvider
                                                      .openSession(
                                                        shopId: shop.shopId!,
                                                        departmentUuid:
                                                            dept?.uuid,
                                                        departmentName: title,
                                                        openMode:
                                                            BusinessOpenRule
                                                                .manual,
                                                      );
                                                }
                                                if (mounted) {
                                                  setState(() => _busy = false);
                                                }
                                              },
                                      child: Text(isOpen ? 'Close' : 'Open'),
                                    ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
    );
  }
}
