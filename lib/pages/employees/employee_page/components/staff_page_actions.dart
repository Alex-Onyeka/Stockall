// The staff page's Edit and Delete flows, moved out of
// employee_page_desktop.dart / employee_page_mobile.dart unchanged.
// The few differences between the two copies stay behind isDesktop.

import 'package:flutter/material.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/components/text_fields/pin_code.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/employees/add_employee_page/add_employee_page.dart';
import 'package:stockall/pages/employees/customize_role/customize_role_page.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';

/// The Select Action dialog: Customize Access, Manage Staff
/// Departments and Select New Role. [onReturn] runs after Select New
/// Role's page closes, so the page can read the staff again.
void showStaffEditDialog({
  required BuildContext context,
  required ThemeProvider theme,
  required TempUserClass employee,
  required bool isDesktop,
  required VoidCallback onReturn,
}) {
  showDialog(
    context: context,
    builder: (editDialoge) {
      return DialogTemplate(
        theme: theme,
        message: 'Select the action you want to perform.',
        title: 'Select Action',
        action: () {},
        showBottomActionButtons: false,
        topRightWidget: IconButton(
          mouseCursor: SystemMouseCursors.click,
          onPressed: () {
            Navigator.of(editDialoge).pop();
          },
          icon: Icon(Icons.clear),
        ),
        widget: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            SizedBox(height: 10),
            Visibility(
              visible: employee.userId != currentUser().userId,
              child: MainButtonP(
                themeProvider: theme,
                action: () {
                  Navigator.of(editDialoge).pop();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) {
                        return CustomizeRolePage(user: employee);
                      },
                    ),
                  );
                },
                text: 'Customize Access',
              ),
            ),
            Visibility(
              visible:
                  returnShopProvider().userShop()?.manageDepartments ==
                      true &&
                  employee.userId != currentUser().userId,
              child: MainButtonTransparent(
                themeProvider: theme,
                constraints: BoxConstraints(),
                text: 'Manage Staff Departments',
                action: () {
                  _manageDepartments(
                    context: context,
                    theme: theme,
                    employee: employee,
                    isDesktop: isDesktop,
                  );
                },
              ),
            ),
            Visibility(
              visible: employee.userId != currentUser().userId,
              child: MainButtonTransparent(
                themeProvider: theme,
                constraints: BoxConstraints(),
                text: 'Select New Role',
                action: () {
                  Navigator.of(editDialoge).pop();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) {
                        return AddEmployeePage(employee: employee);
                      },
                    ),
                  ).then((_) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      onReturn();
                    });
                  });
                },
              ),
            ),
            Visibility(
              visible:
                  employee.userId != currentUser().userId &&
                  employee.userId != null &&
                  employee.role != 'Owner',
              child: MainButtonTransparent(
                themeProvider: theme,
                constraints: BoxConstraints(),
                text: 'Rename Role',
                action: () {
                  Navigator.of(editDialoge).pop();
                  _renameStaffRole(
                    context: context,
                    theme: theme,
                    employee: employee,
                    onReturn: onReturn,
                  );
                },
              ),
            ),
            Visibility(
              visible:
                  employee.userId != currentUser().userId &&
                  employee.userId != null,
              child: MainButtonTransparent(
                themeProvider: theme,
                constraints: BoxConstraints(),
                text: 'Reset Staff PIN',
                action: () {
                  Navigator.of(editDialoge).pop();
                  _resetStaffPin(
                    context: context,
                    theme: theme,
                    employee: employee,
                    onReturn: onReturn,
                  );
                },
              ),
            ),
            Visibility(
              visible:
                  employee.userId != currentUser().userId &&
                  employee.userId != null,
              child: MainButtonTransparent(
                themeProvider: theme,
                constraints: BoxConstraints(),
                text:
                    employee.isActive
                        ? 'Suspend Staff'
                        : 'Reactivate Staff',
                action: () {
                  Navigator.of(editDialoge).pop();
                  _toggleStaffActive(
                    context: context,
                    theme: theme,
                    employee: employee,
                    onReturn: onReturn,
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  );
}

void _manageDepartments({
  required BuildContext context,
  required ThemeProvider theme,
  required TempUserClass employee,
  required bool isDesktop,
}) {
  List<String> list = [];
  list.addAll(employee.departmentUuids ?? []);
  showDialog(
    context: context,
    builder: (firstContext) {
      return StatefulBuilder(
        builder: (secondContext, setState) {
          return DialogTemplate(
            theme: theme,
            message: 'Select Department for this Staff',
            title:
                isDesktop ? 'Select Department(s)' : 'Select Department',
            topRightWidget:
                returnDepartmentsDashboardProvider().isLoading
                    ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: theme.lightModeColor.secColor200,
                        strokeWidth: 2.5,
                      ),
                    )
                    : null,
            action: () {
              if (!returnDepartmentsDashboardProvider().isLoading) {
                showDialog(
                  context: secondContext,
                  builder: (confirmContext) {
                    return ConfirmationAlert(
                      theme: theme,
                      message:
                          'You are about to update this users Department(s). Are you sure you want to proceed?',
                      title: 'Update Departments',
                      action: () async {
                        Navigator.of(confirmContext).pop();
                        returnDepartmentsDashboardProvider()
                            .toggleIsLoading(true);
                        if (secondContext.mounted) {
                          setState(() {});
                        }
                        final res = await returnUserProviderSingle()
                            .updateStaffDepartments(
                              user: employee,
                              newDepartments: list,
                            );
                        returnDepartmentsDashboardProvider()
                            .toggleIsLoading(false);
                        if (res == 1) {
                          if (secondContext.mounted) {
                            Navigator.of(secondContext).pop();
                          }
                          if (firstContext.mounted) {
                            Navigator.of(firstContext).pop();
                          }
                        } else {
                          if (secondContext.mounted) {
                            setState(() {});
                          }
                        }
                      },
                    );
                  },
                );
              }
            },
            widget: SizedBox(
              height: screenHeight(context) - (isDesktop ? 300 : 370),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20.0,
                    vertical: 15,
                  ),
                  child: Column(
                    spacing: 5,
                    children:
                        returnDepartmentProvider().departments
                            .map(
                              (dept) => Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  mouseCursor: SystemMouseCursors.click,
                                  onTap: () {
                                    setState(() {
                                      if (list.contains(dept.uuid)) {
                                        list.remove(dept.uuid);
                                      } else {
                                        list.add(dept.uuid);
                                      }
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9.0,
                                      horizontal: 12,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          style: TextStyle(
                                            fontSize:
                                                theme.mobileTexts.b3.fontSize,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          dept.name,
                                        ),
                                        Container(
                                          padding: EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.grey,
                                            ),
                                          ),
                                          child: Container(
                                            padding: EdgeInsets.all(5),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color:
                                                  list.contains(dept.uuid)
                                                      ? theme
                                                          .lightModeColor
                                                          .prColor250
                                                      : Colors.transparent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  ).then((_) {
    returnDepartmentsDashboardProvider().toggleIsLoading(false);
  });
}

/// Removes the staff from the shop: online only, after a
/// confirmation. [onState] drives the page's loading and success
/// overlays; the page closes 2 seconds after success.
Future<void> deleteStaffAction({
  required BuildContext context,
  required ThemeProvider theme,
  required String employeeId,
  required void Function({required bool loading, required bool success})
  onState,
}) async {
  var isOnline = returnConnectivityProvider().isConnected;
  if (!isOnline) {
    showDialog(
      // ignore: use_build_context_synchronously
      context: context,
      builder: (context) {
        return InfoAlert(
          theme: returnTheme(context, listen: false),
          message:
              'Internet connection is not detected, therefore, You cannot delete a Staff.',
          title: 'No Internet Connection',
        );
      },
    );
    return;
  }
  final safeContext = context;
  final shopProvider = returnShopProvider();
  showDialog(
    context: safeContext,
    builder: (confirmDialg) {
      return ConfirmationAlert(
        theme: theme,
        message:
            'You are about to delete your staff, are you sure you want to proceed?',
        title: 'Are you sure?',
        action: () async {
          if (confirmDialg.mounted) {
            Navigator.of(confirmDialg).pop();
          }
          onState(loading: true, success: false);

          final shopId = shopProvider.userShop()?.shopId;
          final isPinStaff = returnUserProviderSingle().usersMain.any(
            (u) => u.userId == employeeId && u.isStaffAccount,
          );
          bool removed = false;
          if (isPinStaff && shopId != null) {
            final res = await returnUserProviderSingle().deleteStaffAccount(
              shopId: shopId,
              targetUserId: employeeId,
            );
            removed = res.ok;
          } else {
            removed = await shopProvider.removeEmployeeFromShop(
              context: safeContext,
              employeeIdToRemove: employeeId,
            );
          }
          if (!removed) {
            onState(loading: false, success: false);
            if (safeContext.mounted) {
              showDialog(
                context: safeContext,
                builder: (_) => InfoAlert(
                  theme: theme,
                  title: 'Delete Failed',
                  message:
                      'Could not remove this staff. Please check your internet connection and try again.',
                ),
              );
            }
            return;
          }
          onState(loading: false, success: true);

          await Future.delayed(Duration(seconds: 2));

          if (safeContext.mounted) {
            Navigator.of(safeContext).pop();
          }
        },
      );
    },
  );
}

void _resetStaffPin({
  required BuildContext context,
  required ThemeProvider theme,
  required TempUserClass employee,
  required VoidCallback onReturn,
}) {
  final pinController = TextEditingController();
  bool isSaving = false;
  showDialog(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          return DialogTemplate(
            theme: theme,
            title: 'Reset Staff PIN',
            message: 'Enter a new 4-digit PIN for ${employee.name}.',
            action: () {},
            showBottomActionButtons: false,
            topRightWidget: IconButton(
              onPressed: isSaving ? null : () => Navigator.of(dialogCtx).pop(),
              icon: const Icon(Icons.clear),
            ),
            widget: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                PinCodeWidget(
                  controller: pinController,
                  hideText: false,
                  length: 4,
                  focus: true,
                ),
                const SizedBox(height: 15),
                MainButtonP(
                  themeProvider: theme,
                  text: isSaving ? 'Saving...' : 'Update PIN',
                  action: isSaving
                      ? () {}
                      : () async {
                          final newPin = pinController.text.trim();
                          if (!RegExp(r'^\d{4}$').hasMatch(newPin)) {
                            showDialog(
                              context: context,
                              builder: (_) => InfoAlert(
                                theme: theme,
                                title: 'Invalid PIN',
                                message: 'PIN must be exactly 4 digits.',
                              ),
                            );
                            return;
                          }
                          setDialogState(() => isSaving = true);
                          final shopId = returnShopProvider().userShop()?.shopId;
                          final ok = await returnUserProviderSingle()
                              .updatePinInSupabase(
                                userId: employee.userId!,
                                newPin: newPin,
                                shopId: shopId,
                              );
                          if (!dialogCtx.mounted) return;
                          Navigator.of(dialogCtx).pop();
                          if (context.mounted) {
                            showDialog(
                              context: context,
                              builder: (_) => InfoAlert(
                                theme: theme,
                                title: ok ? 'PIN Updated' : 'Update Failed',
                                message: ok
                                    ? 'New PIN ($newPin) saved for ${employee.name}.'
                                    : 'Could not update PIN. Please check your internet connection.',
                              ),
                            );
                          }
                          if (ok) onReturn();
                        },
                ),
              ],
            ),
          );
        },
      );
    },
  ).then((_) => pinController.dispose());
}

void _toggleStaffActive({
  required BuildContext context,
  required ThemeProvider theme,
  required TempUserClass employee,
  required VoidCallback onReturn,
}) {
  final shopId = returnShopProvider().userShop()?.shopId;
  if (shopId == null || employee.userId == null) return;
  final nextActive = !employee.isActive;
  showDialog(
    context: context,
    builder: (confirmCtx) {
      return ConfirmationAlert(
        theme: theme,
        title: nextActive ? 'Reactivate Staff?' : 'Suspend Staff?',
        message: nextActive
            ? 'Allow ${employee.name} to log in again?'
            : 'Suspend ${employee.name}? They will no longer be able to log in until reactivated.',
        action: () async {
          Navigator.of(confirmCtx).pop();
          final res = await returnUserProviderSingle().setStaffActive(
            shopId: shopId,
            targetUserId: employee.userId!,
            isActive: nextActive,
          );
          if (!context.mounted) return;
          showDialog(
            context: context,
            builder: (_) => InfoAlert(
              theme: theme,
              title: res.ok ? 'Success' : 'Failed',
              message: res.message,
            ),
          );
          if (res.ok) onReturn();
        },
      );
    },
  );
}

void _renameStaffRole({
  required BuildContext context,
  required ThemeProvider theme,
  required TempUserClass employee,
  required VoidCallback onReturn,
}) {
  final roleController = TextEditingController(text: employee.role);
  bool isSaving = false;
  showDialog(
    context: context,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          return DialogTemplate(
            theme: theme,
            title: 'Rename Role',
            message:
                'Enter a new role name for ${employee.name} (e.g. Housekeeper, Security, Waiter).',
            action: () {},
            showBottomActionButtons: false,
            topRightWidget: IconButton(
              onPressed: isSaving ? null : () => Navigator.of(dialogCtx).pop(),
              icon: const Icon(Icons.clear),
            ),
            widget: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                GeneralTextfieldOnly(
                  hint: 'Role Name',
                  controller: roleController,
                  lines: 1,
                  theme: theme,
                ),
                const SizedBox(height: 15),
                MainButtonP(
                  themeProvider: theme,
                  text: isSaving ? 'Saving...' : 'Save Role Name',
                  action:
                      isSaving
                          ? () {}
                          : () async {
                            final newRole = roleController.text.trim();
                            if (newRole.isEmpty) {
                              showDialog(
                                context: context,
                                builder:
                                    (_) => InfoAlert(
                                      theme: theme,
                                      title: 'Role Name Required',
                                      message: 'Please enter a role name.',
                                    ),
                              );
                              return;
                            }
                            if (newRole.toLowerCase() == 'owner') {
                              showDialog(
                                context: context,
                                builder:
                                    (_) => InfoAlert(
                                      theme: theme,
                                      title: 'Invalid Role Name',
                                      message:
                                          'You cannot rename a staff role to Owner.',
                                    ),
                              );
                              return;
                            }
                            setDialogState(() => isSaving = true);
                            final err = await returnUserProvider(
                              context,
                              listen: false,
                            ).updateEmployeeRole(
                              userId: employee.userId!,
                              newRole: newRole,
                              authUserId: AuthService().currentUser ?? '',
                            );
                            if (!dialogCtx.mounted) return;
                            Navigator.of(dialogCtx).pop();
                            if (context.mounted) {
                              showDialog(
                                context: context,
                                builder:
                                    (_) => InfoAlert(
                                      theme: theme,
                                      title:
                                          err == null
                                              ? 'Role Renamed'
                                              : 'Update Failed',
                                      message:
                                          err == null
                                              ? '${employee.name}\'s role has been updated to $newRole.'
                                              : 'Could not rename role. Please check your internet connection and try again.',
                                    ),
                              );
                            }
                            if (err == null) onReturn();
                          },
                ),
              ],
            ),
          );
        },
      );
    },
  ).then((_) => roleController.dispose());
}
