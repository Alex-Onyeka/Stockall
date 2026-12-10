import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stockall/components/online_carts/online_carts_dialog.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/refresh_functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/dashboard/components/total_sales_banner.dart';
import 'package:stockall/providers/business_session_provider.dart';
import 'package:stockall/providers/data_provider.dart';
import 'package:stockall/providers/online_carts_provider.dart';

class ProjectDisplayWidget extends StatelessWidget {
  final bool showProjectButton;
  const ProjectDisplayWidget({
    super.key,
    this.showProjectButton = true,
  });

  Future<void> _handleRefresh(BuildContext context) async {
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
      ).refreshDashboard(context, isManualRefresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    final showOnline =
        context
            .watch<OnlineCartsProvider>()
            .isFeatureEnabled;
    final sessionProv =
        context.watch<BusinessSessionProvider>();
    final isRefreshing =
        context.watch<DataProvider>().isRefreshing;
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
        manageDepartments ? currentDept?.uuid : null;
    final bool showSessionStatus =
        sessionProv.isFeatureEnabled;
    final bool isBusinessOpen =
        showSessionStatus &&
        sessionProv.activeSessionForDepartment(deptUuid) !=
            null;
    final bool isMobile =
        screenWidth(context) < mobileScreen;

    return Padding(
      padding: EdgeInsets.only(bottom: isMobile ? 6 : 10),
      child: Align(
        alignment:
            screenWidth(context) > tabletScreenSmall
                ? Alignment.centerRight
                : Alignment.center,
        child: Wrap(
          alignment: WrapAlignment.end,
          runAlignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            if (isWaitressRole()) ...[
              if (showSessionStatus)
                Container(
                  padding: EdgeInsets.symmetric(
                    vertical: isMobile ? 3.5 : 4,
                    horizontal: isMobile ? 7 : 8,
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
                        size: 13,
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
              Material(
                type: MaterialType.transparency,
                child: Tooltip(
                  message: 'Refresh Records',
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(5),
                    onTap:
                        isRefreshing
                            ? null
                            : () => _handleRefresh(context),
                    child: Container(
                      padding: EdgeInsets.all(
                        isMobile ? 4 : 4.5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(
                          5,
                        ),
                        border: Border.all(
                          color: Colors.grey.shade300,
                        ),
                      ),
                      child:
                          isRefreshing
                              ? SizedBox(
                                width: 14,
                                height: 14,
                                child:
                                    CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color:
                                          theme
                                              .lightModeColor
                                              .prColor300,
                                    ),
                              )
                              : Icon(
                                Icons.refresh_rounded,
                                size: 14,
                                color:
                                    theme
                                        .lightModeColor
                                        .prColor300,
                              ),
                    ),
                  ),
                ),
              ),
              if (canSwitchDept)
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(5),
                    onTap:
                        () =>
                            setDepartment(context: context),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        vertical: isMobile ? 3.5 : 4,
                        horizontal: isMobile ? 7 : 8,
                      ),
                      decoration: BoxDecoration(
                        color: theme
                            .lightModeColor
                            .prColor300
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
                            size: 13,
                            color:
                                theme
                                    .lightModeColor
                                    .prColor300,
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: isMobile ? 95 : 115,
                            ),
                            child: Text(
                              currentDept != null
                                  ? cutLongText(
                                    currentDept.name,
                                    14,
                                  )
                                  : 'No Dept',
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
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
                            Icons
                                .keyboard_arrow_down_rounded,
                            size: 14,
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
            if (showOnline &&
                screenWidth(context) > tabletScreen)
              const OnlineCartsIndicatorButton(),
          ],
        ),
      ),
    );
  }
}
