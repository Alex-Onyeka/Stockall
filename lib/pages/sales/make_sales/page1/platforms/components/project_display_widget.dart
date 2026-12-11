import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stockall/components/online_carts/online_carts_dialog.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/dashboard/components/total_sales_banner.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/online_carts_provider.dart';

class ProjectDisplayWidget extends StatelessWidget {
  final bool showProjectButton;
  const ProjectDisplayWidget({
    super.key,
    this.showProjectButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final showOnline =
        context
            .watch<OnlineCartsProvider>()
            .isFeatureEnabled;
    if (!showOnline) {
      return const SizedBox.shrink();
    }
    final bool isMobile =
        screenWidth(context) < mobileScreen;

    return Padding(
      padding: EdgeInsets.only(bottom: isMobile ? 6 : 10),
      child: const Align(
        alignment: Alignment.centerRight,
        child: OnlineCartsIndicatorButton(),
      ),
    );
  }
}

/// Compact row showing Business Open/Closed status and Department Switcher
/// for Waiter / Waitress on the Total Sales Page.
class WaitressStatusAndDeptRow extends StatelessWidget {
  final bool centered;
  final bool compact;
  const WaitressStatusAndDeptRow({
    super.key,
    this.centered = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final sessionProv =
        context.watch<BusinessSessionProvider>();
    final shop =
        returnShopProvider(context: context).userShop();
    final bool manageDepartments =
        shop?.manageDepartments == true;
    final assignedDepts =
        returnUserProvider(
          context,
        ).currentUserMain?.departmentUuids;
    final bool canSwitchDept =
        manageDepartments &&
        (assignedDepts == null ||
            assignedDepts.isEmpty ||
            assignedDepts.length > 1);
    final currentDept =
        returnDepartmentProvider(
          context: context,
        ).currentDepartment();
    final String? deptUuid =
        shop?.isPerDepartmentSessions == true
            ? currentDept?.uuid
            : null;
    final bool showSessionStatus =
        sessionProv.isFeatureEnabled;
    final bool isBusinessOpen =
        showSessionStatus &&
        sessionProv.activeSessionForDepartment(deptUuid) !=
            null;

    if (!showSessionStatus && !canSwitchDept) {
      return const SizedBox.shrink();
    }

    final bool isMobile =
        screenWidth(context) < mobileScreen;

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 0 : 10),
      child: Align(
        alignment:
            centered
                ? Alignment.center
                : Alignment.centerRight,
        child: Wrap(
          alignment:
              centered
                  ? WrapAlignment.center
                  : WrapAlignment.end,
          runAlignment:
              centered
                  ? WrapAlignment.center
                  : WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            if (showSessionStatus)
              Container(
                padding: EdgeInsets.symmetric(
                  vertical: isMobile ? 4 : 5,
                  horizontal: isMobile ? 8 : 10,
                ),
                decoration: BoxDecoration(
                  color:
                      isBusinessOpen
                          ? Colors.green.withValues(
                            alpha: 0.12,
                          )
                          : Colors.red.withValues(
                            alpha: 0.10,
                          ),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color:
                        isBusinessOpen
                            ? Colors.green.withValues(
                              alpha: 0.4,
                            )
                            : Colors.red.withValues(
                              alpha: 0.35,
                            ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Icon(
                      isBusinessOpen
                          ? Icons.lock_open_rounded
                          : Icons.lock_outline_rounded,
                      size: 14,
                      color:
                          isBusinessOpen
                              ? Colors.green.shade700
                              : Colors.red.shade700,
                    ),
                    Text(
                      isBusinessOpen ? 'Open' : 'Closed',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        fontWeight: FontWeight.bold,
                        color:
                            isBusinessOpen
                                ? Colors.green.shade700
                                : Colors.red.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            if (canSwitchDept)
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  borderRadius: BorderRadius.circular(5),
                  onTap:
                      () => setDepartment(context: context),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      vertical: isMobile ? 4 : 5,
                      horizontal: isMobile ? 8 : 10,
                    ),
                    decoration: BoxDecoration(
                      color: theme.lightModeColor.prColor300
                          .withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(
                        5,
                      ),
                      border: Border.all(
                        color: theme
                            .lightModeColor
                            .prColor300
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        Icon(
                          Icons.apartment_rounded,
                          size: 14,
                          color:
                              theme
                                  .lightModeColor
                                  .prColor300,
                        ),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth:
                                compact
                                    ? 100
                                    : (isMobile
                                        ? 120
                                        : 160),
                          ),
                          child: Text(
                            currentDept != null
                                ? cutLongText(
                                  currentDept.name,
                                  18,
                                )
                                : 'All Departments',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                              color:
                                  theme
                                      .lightModeColor
                                      .prColor300,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 15,
                          color:
                              theme
                                  .lightModeColor
                                  .prColor300,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
