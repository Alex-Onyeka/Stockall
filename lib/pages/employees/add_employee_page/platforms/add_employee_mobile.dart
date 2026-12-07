import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_permission/temp_permission_class.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/employee_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/employees/add_employee_page/components/create_staff_form_section.dart';
import 'package:stockall/pages/employees/add_employee_page/platforms/add_employee_desktop.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:uuid/uuid.dart';

class AddEmployeeMobile extends StatefulWidget {
  final TextEditingController idC;
  final TextEditingController nameC;
  final TextEditingController usernameC;
  final TextEditingController pinC;
  final TextEditingController phoneC;
  final bool createWithPin;
  final ValueChanged<bool> onModeChanged;
  final TempUserClass? employee;

  const AddEmployeeMobile({
    super.key,
    required this.idC,
    required this.nameC,
    required this.usernameC,
    required this.pinC,
    required this.phoneC,
    required this.createWithPin,
    required this.onModeChanged,
    this.employee,
  });

  @override
  State<AddEmployeeMobile> createState() =>
      _AddEmployeeMobileState();
}

class _AddEmployeeMobileState
    extends State<AddEmployeeMobile> {
  bool isLoading = false;
  bool showSuccess = false;

  //
  //
  //
  int? currentSelected;

  late Future<List<TempUserClass>> usersFuture;
  Future<List<TempUserClass>> getUsers() {
    var tempUsers =
        returnUserProvider(
          context,
          listen: false,
        ).fetchUsersByShop();
    return tempUsers;
  }

  List<PermissionModel> _availableRoles() {
    final perms = returnPermissionProvider().permissions();
    if (returnShopProvider().shopOwnerUser?.role == 'Owner') {
      return perms.where((emp) => emp.role != 'Owner').toList();
    }
    return perms;
  }

  @override
  void initState() {
    super.initState();
    usersFuture = getUsers();
    if (widget.employee != null) {
      final beans = _availableRoles();
      final idx = beans.indexWhere(
        (emp) => emp.role == widget.employee!.role,
      );
      if (idx != -1) {
        currentSelected = idx;
      }
    }
  }

  //
  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Stack(
      children: [
        Scaffold(
          backgroundColor: Colors.grey.shade100,
          appBar: AppBar(
            scrolledUnderElevation: 0,
            toolbarHeight: 60,
            centerTitle: true,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  style: TextStyle(
                    fontSize: theme.mobileTexts.h4.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  widget.employee != null
                      ? 'Edit Employee'
                      : 'Add New Employee',
                ),
              ],
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        // SizedBox(height: 20),
                        Padding(
                          padding:
                              const EdgeInsets.symmetric(
                                horizontal: 10.0,
                              ),
                          child: Column(
                            children: [
                              Column(
                                children: [
                                  Padding(
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 20.0,
                                        ),
                                    child: Column(
                                      children: [
                                        // SizedBox(
                                        //   height: 20,
                                        // ),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment
                                                  .center,
                                          children: [
                                            Text(
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .h4
                                                        .fontSize,
                                                fontWeight:
                                                    FontWeight
                                                        .bold,
                                              ),
                                              widget
                                                      .employee
                                                      ?.name ??
                                                  '',
                                            ),
                                            SizedBox(
                                              height: 5,
                                            ),
                                          ],
                                        ),
                                        Visibility(
                                          visible:
                                              widget
                                                  .employee ==
                                              null,
                                          child: CreateStaffFormSection(
                                            theme: theme,
                                            createWithPin: widget.createWithPin,
                                            onModeChanged: widget.onModeChanged,
                                            idC: widget.idC,
                                            nameC: widget.nameC,
                                            usernameC: widget.usernameC,
                                            pinC: widget.pinC,
                                            phoneC: widget.phoneC,
                                          ),
                                        ),
                                        SizedBox(
                                          height: 25,
                                        ),
                                        Visibility(
                                          visible: authorization(
                                            authorized:
                                                Authorizations()
                                                    .addEmployee,
                                          ),
                                          child: Row(
                                            spacing: 5,
                                            children: [
                                              Icon(
                                                size: 20,
                                                color:
                                                    theme
                                                        .lightModeColor
                                                        .secColor100,
                                                Icons
                                                    .warning_rounded,
                                              ),
                                              Flexible(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment
                                                          .start,
                                                  children: [
                                                    Text(
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme.mobileTexts.b2.fontSize,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                      'Select Staff Role.',
                                                    ),
                                                    Text(
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme.mobileTexts.b4.fontSize,
                                                        fontWeight:
                                                            FontWeight.normal,
                                                      ),
                                                      'Note, Staff Role Determines their Authorization level.',
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(height: 5),
                                  Visibility(
                                    visible: authorization(
                                      authorized:
                                          Authorizations()
                                              .addEmployee,
                                    ),

                                    child: Padding(
                                      padding:
                                          const EdgeInsets.symmetric(
                                            horizontal:
                                                10.0,
                                          ),
                                      child: ListView.builder(
                                        shrinkWrap: true,
                                        physics:
                                            NeverScrollableScrollPhysics(),
                                        itemCount:
                                            returnShopProvider(
                                                      context:
                                                          context,
                                                    ).shopOwnerUser!.role ==
                                                    'Owner'
                                                ? returnPermissionProvider()
                                                    .permissions()
                                                    .where((
                                                      emp,
                                                    ) {
                                                      return emp.role !=
                                                          'Owner';
                                                    })
                                                    .toList()
                                                    .length
                                                : returnPermissionProvider()
                                                    .permissions()
                                                    .length,
                                        itemBuilder: (
                                          context,
                                          index,
                                        ) {
                                          PermissionModel
                                          employee =
                                              returnShopProvider(
                                                        context:
                                                            context,
                                                      ).shopOwnerUser!.role ==
                                                      'Owner'
                                                  ? returnPermissionProvider()
                                                      .permissions()
                                                      .where(
                                                        (
                                                          emp,
                                                        ) =>
                                                            emp.role !=
                                                            'Owner',
                                                      )
                                                      .toList()[index]
                                                  : returnPermissionProvider()
                                                      .permissions()[index];
                                          return EmployeeListTile(
                                            currentSelected:
                                                currentSelected ??
                                                5,
                                            index: index,
                                            action: () async {
                                              setState(() {
                                                currentSelected =
                                                    index;
                                              });
                                              await mainLocalLog(
                                                index
                                                    .toString(),
                                              );
                                              await mainLocalLog(
                                                employee
                                                    .role,
                                              );
                                            },
                                            authorizations:
                                                employee
                                                    .access,
                                            position:
                                                employee
                                                    .role,
                                            theme: theme,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 20),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  color: Colors.white,
                  padding: EdgeInsets.only(top: 20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 30.0,
                    ),
                    child: FutureBuilder(
                      future: usersFuture,
                      builder: (context, snapshot) {
                        return MainButtonP(
                          themeProvider: theme,
                          action: () {
                            if (widget.employee == null) {
                              if (widget.createWithPin) {
                                final roles = _availableRoles();
                                final selectedRole =
                                    currentSelected != null &&
                                            currentSelected! < roles.length
                                        ? roles[currentSelected!]
                                        : null;
                                submitCreateStaffWithPin(
                                  context: context,
                                  theme: theme,
                                  nameC: widget.nameC,
                                  usernameC: widget.usernameC,
                                  pinC: widget.pinC,
                                  phoneC: widget.phoneC,
                                  selectedRole: selectedRole,
                                  onState: ({
                                    required bool loading,
                                    required bool success,
                                  }) {
                                    if (!mounted) return;
                                    setState(() {
                                      isLoading = loading;
                                      showSuccess = success;
                                    });
                                  },
                                  onSuccessDone: () {
                                    if (context.mounted) {
                                      Navigator.of(context).pop();
                                    }
                                  },
                                );
                                return;
                              }
                              if (widget.idC.text.isEmpty) {
                                showDialog(
                                  context: context,
                                  builder: (context) {
                                    return InfoAlert(
                                      theme: theme,
                                      message:
                                          'Staff Id field cannot be empty.',
                                      title: 'Empty Field',
                                    );
                                  },
                                );
                              } else if (currentSelected ==
                                  null) {
                                showDialog(
                                  context: context,
                                  builder: (context) {
                                    return InfoAlert(
                                      theme: theme,
                                      message:
                                          'Staff Role cannot be empty.',
                                      title: 'Empty Field',
                                    );
                                  },
                                );
                              } else {
                                var userProvider =
                                    returnUserProvider(
                                      context,
                                      listen: false,
                                    );
                                // var safeContext = context;
                                var shopProvider =
                                    returnShopProvider();
                                showDialog(
                                  context: context,
                                  builder: (dialogContext) {
                                    return ConfirmationAlert(
                                      theme: theme,
                                      message:
                                          'You are about to add a new Staff, are you sure you want to proceed?',
                                      title:
                                          'Are you Sure?',
                                      action: () async {
                                        var isOnline =
                                            returnConnectivityProvider()
                                                .isConnected;
                                        if (!isOnline) {
                                          showDialog(
                                            // ignore: use_build_context_synchronously
                                            context:
                                                context,
                                            builder: (
                                              context,
                                            ) {
                                              return InfoAlert(
                                                theme: returnTheme(
                                                  context,
                                                  listen:
                                                      false,
                                                ),
                                                message:
                                                    'Internet connection is not detected, therefore, You cannot add a Staff.',
                                                title:
                                                    'No Internet Connection',
                                                action: () {
                                                  Navigator.of(
                                                    context,
                                                  ).pop();
                                                },
                                              );
                                            },
                                          );
                                          return;
                                        }
                                        setState(() {
                                          isLoading = true;
                                        });

                                        try {
                                          // Validate UUID
                                          final uuid =
                                              Uuid.parse(
                                                widget
                                                    .idC
                                                    .text
                                                    .trim(),
                                              );
                                          if (uuid
                                              .toString()
                                              .isEmpty) {
                                            throw Exception();
                                          }
                                        } catch (_) {
                                          setState(
                                            () =>
                                                isLoading =
                                                    false,
                                          );
                                          showDialog(
                                            context:
                                                context,
                                            builder:
                                                (
                                                  _,
                                                ) => InfoAlert(
                                                  theme:
                                                      theme,
                                                  message:
                                                      'Staff Id is invalid.',
                                                  title:
                                                      'Invalid Staff Id.',
                                                  action: () {
                                                    Navigator.of(
                                                      context,
                                                    ).pop();
                                                  },
                                                ),
                                          );
                                          return;
                                        }

                                        final roles = _availableRoles();
                                        if (currentSelected == null ||
                                            currentSelected! < 0 ||
                                            currentSelected! >= roles.length) {
                                          setState(
                                            () => isLoading = false,
                                          );
                                          showDialog(
                                            context: context,
                                            builder: (_) => InfoAlert(
                                              theme: theme,
                                              title: 'Role Required',
                                              message:
                                                  'Please select a role for this staff.',
                                            ),
                                          );
                                          return;
                                        }

                                        if ((shopProvider
                                                    .userShop()
                                                    ?.employees ??
                                                [])
                                            .contains(
                                              widget
                                                  .idC
                                                  .text
                                                  .trim(),
                                            )) {
                                          setState(
                                            () =>
                                                isLoading =
                                                    false,
                                          );
                                          showDialog(
                                            // ignore: use_build_context_synchronously
                                            context:
                                                context,
                                            builder: (
                                              context,
                                            ) {
                                              return InfoAlert(
                                                theme: returnTheme(
                                                  context,
                                                  listen:
                                                      false,
                                                ),
                                                message:
                                                    'This staff already Exists in your Store, You cannot Add this Staff Twice.',
                                                title:
                                                    'Staff Already Exists',
                                                action: () {
                                                  Navigator.of(
                                                    context,
                                                  ).pop();
                                                },
                                              );
                                            },
                                          );
                                          return;
                                        }

                                        EmployeesAuthAction().numberOfEmployeesAction(
                                          context: context,
                                          action: () async {
                                            final selectedRole =
                                                roles[currentSelected!].role;
                                            final res = await userProvider.updateEmployeeRole(
                                              userId:
                                                  widget
                                                      .idC
                                                      .text
                                                      .trim(),
                                              newRole: selectedRole,
                                              authUserId:
                                                  AuthService()
                                                          .currentUser ??
                                                      '',
                                            );

                                            if (res != null) {
                                              if (mounted) {
                                                setState(
                                                  () => isLoading = false,
                                                );
                                              }
                                              if (context.mounted) {
                                                showDialog(
                                                  context: context,
                                                  builder: (_) => InfoAlert(
                                                    theme: theme,
                                                    message:
                                                        res == '121'
                                                            ? 'Staff Id is invalid.'
                                                            : res == '131'
                                                                ? 'User is not found in the database.'
                                                                : 'Failed to update staff role. Please try again.',
                                                    title:
                                                        res == '121'
                                                            ? 'Invalid Staff Id.'
                                                            : res == '131'
                                                                ? 'User not Found.'
                                                                : 'Error',
                                                  ),
                                                );
                                              }
                                              return;
                                            }

                                            final added = await shopProvider
                                                .addEmployeeToShop(
                                                  role: selectedRole,
                                                  newEmployeeId:
                                                      widget.idC.text.trim(),
                                                  // ignore: use_build_context_synchronously
                                                  context: context,
                                                );
                                            if (!added) {
                                              if (mounted) {
                                                setState(
                                                  () => isLoading = false,
                                                );
                                              }
                                              if (context.mounted) {
                                                showDialog(
                                                  context: context,
                                                  builder: (_) => InfoAlert(
                                                    theme: theme,
                                                    title: 'Failed',
                                                    message:
                                                        'Could not add staff to the store. Please try again.',
                                                  ),
                                                );
                                              }
                                              return;
                                            }

                                            if (mounted) {
                                              setState(() {
                                                isLoading =
                                                    false;
                                                showSuccess =
                                                    true;
                                              });
                                            }

                                            if (context.mounted) {
                                              Navigator.of(
                                                context,
                                              ).pop(); // close confirmation dialog immediately

                                              showDialog(
                                                context:
                                                    context,
                                                builder:
                                                    (
                                                      _,
                                                    ) => InfoAlert(
                                                      theme:
                                                          theme,
                                                      message:
                                                          'Staff added successfully.',
                                                      title:
                                                          'Success',
                                                      action: () {
                                                        Navigator.of(
                                                          context,
                                                        ).pop();
                                                      },
                                                    ),
                                              );
                                            }
                                          },
                                        );
                                      },
                                    );
                                  },
                                );
                              }
                            } else {
                              final safeContext = context;
                              showDialog(
                                context: safeContext,
                                builder: (context) {
                                  return ConfirmationAlert(
                                    theme: theme,
                                    message:
                                        'You are about to update details, do you want to proceed?',
                                    title: 'Procced?',
                                    action: () async {
                                      var isOnline =
                                          returnConnectivityProvider()
                                              .isConnected;
                                      if (!isOnline) {
                                        showDialog(
                                          // ignore: use_build_context_synchronously
                                          context: context,
                                          builder: (
                                            context,
                                          ) {
                                            return InfoAlert(
                                              theme:
                                                  returnTheme(
                                                    context,
                                                    listen:
                                                        false,
                                                  ),
                                              message:
                                                  'Internet connection is not detected, therefore, You cannot update a Staff.',
                                              title:
                                                  'No Internet Connection',
                                              action: () {
                                                Navigator.of(
                                                  context,
                                                ).pop();
                                              },
                                            );
                                          },
                                        );
                                        return;
                                      }
                                      final roles = _availableRoles();
                                      if (currentSelected == null ||
                                          currentSelected! < 0 ||
                                          currentSelected! >= roles.length) {
                                        showDialog(
                                          context: context,
                                          builder: (_) => InfoAlert(
                                            theme: theme,
                                            title: 'Role Required',
                                            message:
                                                'Please select a role for this staff.',
                                          ),
                                        );
                                        return;
                                      }
                                      if (safeContext
                                          .mounted) {
                                        Navigator.of(
                                          safeContext,
                                        ).pop();
                                      }
                                      setState(() {
                                        isLoading = true;
                                      });
                                      final roleErr = await returnUserProvider(
                                        context,
                                        listen: false,
                                      ).updateEmployeeRole(
                                        newRole: roles[currentSelected!].role,
                                        userId:
                                            widget.employee !=
                                                    null
                                                ? widget
                                                    .employee!
                                                    .userId!
                                                : '',
                                        authUserId:
                                            AuthService()
                                                    .currentUser ??
                                                '',
                                      );
                                      if (!mounted) return;
                                      if (roleErr != null) {
                                        setState(() {
                                          isLoading = false;
                                        });
                                        if (safeContext.mounted) {
                                          showDialog(
                                            context: safeContext,
                                            builder: (_) => InfoAlert(
                                              theme: theme,
                                              title: 'Update Failed',
                                              message:
                                                  'Failed to update staff role. Please try again.',
                                            ),
                                          );
                                        }
                                        return;
                                      }
                                      // await returnUserProvider(
                                      //   context,
                                      //   listen: false,
                                      // ).fetchUsers();

                                      setState(() {
                                        isLoading = false;
                                        showSuccess = true;
                                      });

                                      await Future.delayed(
                                        Duration(
                                          seconds: 2,
                                        ),
                                      );

                                      if (safeContext
                                          .mounted) {
                                        Navigator.of(
                                          safeContext,
                                        ).pop();
                                      }
                                    },
                                  );
                                },
                              );
                            }
                          },
                          text:
                              widget.employee != null
                                  ? 'Update Details'
                                  : 'Add Employee',
                        );
                      },
                    ),
                  ),
                ),
                SizedBox(height: 20),
              ],
            ),
          ),
        ),
        Visibility(
          visible: isLoading,
          child: returnCompProvider(
            context,
            listen: false,
          ).showLoader(message: 'Loading'),
        ),
        Visibility(
          visible: showSuccess,
          child: returnCompProvider(
            context,
            listen: false,
          ).showSuccess(
            widget.employee != null
                ? 'Updated Successfully'
                : 'Staff Added Successfully',
          ),
        ),
      ],
    );
  }
}
