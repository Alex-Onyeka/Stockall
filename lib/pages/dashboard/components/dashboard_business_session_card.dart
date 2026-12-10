import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/business_sessions/business_sessions_control_page.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

class DashboardBusinessSessionCard extends StatelessWidget {
  const DashboardBusinessSessionCard({super.key});

  String _formatDt(DateTime dt) =>
      DateFormat('MMM d, h:mm a').format(dt.toLocal());

  @override
  Widget build(BuildContext context) {
    final shop = context.watch<ShopProvider>().userShop();
    if (shop == null || !shop.isBusinessSessionsEnabled) {
      return const SizedBox.shrink();
    }

    final theme = returnTheme(context);
    final sessionProvider =
        context.watch<BusinessSessionProvider>();
    final deptProvider =
        context.watch<DepartmentProvider>();
    final manageDepts = shop.manageDepartments == true;
    final currentDept =
        manageDepts
            ? deptProvider.currentDepartment()
            : null;
    final canControl = canUserOpenCloseBusiness();

    // If departments are enabled and user is viewing "All Departments"
    // (currentDept == null && canUserViewAllDepartments), summarize across scopes.
    final isAllDeptView =
        manageDepts &&
        currentDept == null &&
        deptProvider.canUserViewAllDepartments() &&
        deptProvider.departments.isNotEmpty;

    late final bool isOpen;
    late final String titleText;
    late final String primaryLine;

    if (isAllDeptView) {
      final scopeUuids = <String?>[
        null,
        ...deptProvider.departments.map((d) => d.uuid),
      ];
      final openCount =
          scopeUuids
              .where(
                (id) =>
                    sessionProvider
                        .activeSessionForDepartment(id) !=
                    null,
              )
              .length;
      isOpen = openCount > 0;
      titleText =
          'Status ($openCount/${scopeUuids.length} Open)';

      final openSessions =
          sessionProvider.openSessions
              .where(
                (s) => canUserAccessSessionDepartment(
                  s.departmentUuid,
                ),
              )
              .toList()
            ..sort(
              (a, b) => b.openedAt.compareTo(a.openedAt),
            );
      if (openSessions.isNotEmpty) {
        final latest = openSessions.first;
        final scopeLabel = sessionScopeDisplayName(
          departmentUuid: latest.departmentUuid,
          departmentName: latest.departmentName,
          manageDepartments: manageDepts,
        );
        primaryLine =
            'Latest opened: $scopeLabel (${_formatDt(latest.openedAt)}) • ${latest.openedByName ?? 'Staff'}';
      } else {
        final closedSessions =
            sessionProvider.sessions
                .where(
                  (s) =>
                      s.isClosed &&
                      canUserAccessSessionDepartment(
                        s.departmentUuid,
                      ),
                )
                .toList()
              ..sort(
                (a, b) => (b.closedAt ?? b.openedAt)
                    .compareTo(a.closedAt ?? a.openedAt),
              );
        if (closedSessions.isNotEmpty) {
          final latest = closedSessions.first;
          primaryLine =
              'Last opened ${_formatDt(latest.openedAt)} • Closed ${_formatDt(latest.closedAt ?? latest.openedAt)}';
        } else {
          primaryLine = 'No session recorded yet';
        }
      }
    } else {
      final scopeUuid = currentDept?.uuid;
      final scopeName = sessionScopeDisplayName(
        departmentUuid: scopeUuid,
        departmentName: currentDept?.name,
        manageDepartments: manageDepts,
      );
      final active = sessionProvider
          .activeSessionForDepartment(scopeUuid);
      final lastClosed = sessionProvider
          .lastClosedSessionForDepartment(scopeUuid);
      isOpen = active != null;
      titleText = scopeName;

      if (active != null) {
        primaryLine =
            'Opened ${_formatDt(active.openedAt)} • ${active.openedByName ?? 'Staff'}';
      } else if (lastClosed != null) {
        primaryLine =
            'Last opened ${_formatDt(lastClosed.openedAt)} • Closed ${_formatDt(lastClosed.closedAt ?? lastClosed.openedAt)}';
      } else {
        primaryLine = 'No session recorded yet';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              isOpen
                  ? Colors.green.withValues(alpha: 0.35)
                  : Colors.red.withValues(alpha: 0.30),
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
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color:
                  isOpen
                      ? Colors.green.withValues(alpha: 0.12)
                      : Colors.red.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(
              isOpen
                  ? Icons.lock_open_rounded
                  : Icons.lock_clock_rounded,
              size: 16,
              color:
                  isOpen
                      ? Colors.green.shade700
                      : Colors.red.shade600,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        titleText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isOpen
                                ? Colors.green.withValues(
                                  alpha: 0.12,
                                )
                                : Colors.red.withValues(
                                  alpha: 0.10,
                                ),
                        borderRadius: BorderRadius.circular(
                          12,
                        ),
                      ),
                      child: Text(
                        isOpen ? 'OPEN' : 'CLOSED',
                        style: TextStyle(
                          fontSize: 9.5,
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
                const SizedBox(height: 1),
                Text(
                  primaryLine,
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
          if (canControl) ...[
            const SizedBox(width: 8),
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                mouseCursor: SystemMouseCursors.click,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder:
                          (_) =>
                              const BusinessSessionsControlPage(),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.lightModeColor.prColor300,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Open / Close',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
