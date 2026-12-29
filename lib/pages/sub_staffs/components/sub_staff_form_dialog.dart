import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/phone_number_text_field.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

Future<void> showSubStaffDepartmentBottomSheet({
  required BuildContext context,
  required List<String> selectedDepartmentUuids,
  required void Function(List<DepartmentClass> departments) onChanged,
}) async {
  final theme = returnTheme(context, listen: false);
  if (returnDepartmentProvider().departments.isEmpty) {
    await returnDepartmentProvider().getDepartments();
  }
  if (!context.mounted) return;

  final Set<String> currentUuids = selectedDepartmentUuids.toSet();

  void emitSelection(List<DepartmentClass> allDepts) {
    final selected =
        allDepts
            .where((d) => currentUuids.contains(d.uuid))
            .toList();
    onChanged(selected);
  }

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(20),
      ),
    ),
    backgroundColor: Colors.white,
    builder: (BuildContext sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          final shopDepts =
              returnDepartmentProvider(context: context).departments;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.7,
            maxChildSize: 0.9,
            minChildSize: 0.35,
            builder: (context, scrollController) {
              return Container(
                padding: const EdgeInsets.fromLTRB(30, 15, 30, 35),
                child: Material(
                  color: Colors.white,
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          height: 4,
                          width: 80,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            color: Colors.grey.shade400,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Add to Department(s)',
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b1.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Select one or more Departments',
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            mouseCursor: SystemMouseCursors.click,
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                            },
                            icon: Icon(
                              currentUuids.isNotEmpty
                                  ? Icons.check
                                  : Icons.clear_rounded,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.grey.shade300,
                            ),
                          ),
                          child:
                              shopDepts.isEmpty
                                  ? Material(
                                    color: Colors.white,
                                    child: EmptyWidgetDisplayOnly(
                                      title: 'No Departments',
                                      subText:
                                          'You currently do not have any departments available.',
                                      theme: theme,
                                      height: 30,
                                      icon: Icons.store_mall_directory_outlined,
                                      altAction: () async {
                                        await returnDepartmentProvider()
                                            .getDepartments();
                                        if (context.mounted) {
                                          setSheetState(() {});
                                        }
                                      },
                                      altActionText: 'Refresh',
                                    ),
                                  )
                                  : ListView.builder(
                                    controller: scrollController,
                                    itemCount: shopDepts.length,
                                    itemBuilder: (context, index) {
                                      final dept = shopDepts[index];
                                      final deptUuid = dept.uuid;
                                      final isSelected =
                                          currentUuids.contains(deptUuid);

                                      void toggleDept() {
                                        setSheetState(() {
                                          if (isSelected) {
                                            currentUuids.remove(deptUuid);
                                          } else {
                                            currentUuids.add(deptUuid);
                                          }
                                          emitSelection(shopDepts);
                                        });
                                      }

                                      return Container(
                                        decoration: BoxDecoration(
                                          border:
                                              index == 0
                                                  ? null
                                                  : Border(
                                                    top: BorderSide(
                                                      color:
                                                          Colors.grey.shade300,
                                                    ),
                                                  ),
                                        ),
                                        child: Material(
                                          color: Colors.white,
                                          child: ListTile(
                                            title: Text(
                                              dept.name,
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b2
                                                        .fontSize,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            onTap: toggleDept,
                                            trailing: Checkbox(
                                              shape: const CircleBorder(
                                                side: BorderSide(),
                                              ),
                                              side: BorderSide(
                                                color: Colors.grey.shade400,
                                                width: 1.2,
                                              ),
                                              activeColor:
                                                  theme
                                                      .lightModeColor
                                                      .prColor250,
                                              value: isSelected,
                                              onChanged: (_) => toggleDept(),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                        ),
                      ),
                      const SizedBox(height: 15),
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          mouseCursor: SystemMouseCursors.click,
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                          },
                          borderRadius: BorderRadius.circular(5),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 10,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(5),
                              color: theme.lightModeColor.prColor300,
                            ),
                            child: Center(
                              child: Text(
                                'Done',
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      );
    },
  );
}

Future<void> showSubStaffFormDialog({
  required BuildContext context,
  TempSubStaff? existingStaff,
}) async {
  final theme = returnTheme(context, listen: false);
  final isEdit = existingStaff != null;
  final nameController = TextEditingController(
    text: existingStaff?.staffName ?? '',
  );
  final phoneController = TextEditingController(
    text: existingStaff?.phone ?? '',
  );
  final emailController = TextEditingController(
    text: existingStaff?.email ?? '',
  );

  final currentDept = returnDepartmentProvider().currentDepartment();
  List<String> selectedDepartmentUuids =
      isEdit
          ? List<String>.from(existingStaff.effectiveDepartmentUuids)
          : (currentDept != null ? [currentDept.uuid] : <String>[]);

  List<String> resolveSelectedDepartmentNames() {
    if (selectedDepartmentUuids.isEmpty) return [];
    final allDepts = returnDepartmentProvider().departments;
    final matched =
        allDepts
            .where((d) => selectedDepartmentUuids.contains(d.uuid))
            .map((d) => d.name)
            .toList();
    if (matched.isNotEmpty) return matched;
    if (isEdit &&
        existingStaff.departmentName != null &&
        existingStaff.departmentName!.trim().isNotEmpty) {
      return [existingStaff.departmentName!];
    }
    if (!isEdit && currentDept != null) {
      return [currentDept.name];
    }
    return [];
  }

  List<String> selectedDepartmentNames = resolveSelectedDepartmentNames();
  bool turnOnSales = existingStaff?.isSalesEnabled ?? true;
  bool turnOnStorage = existingStaff?.isStorageEnabled ?? false;
  bool turnOnRoomAttendant = existingStaff?.isRoomAttendantEnabled ?? false;
  bool turnOnServiceAttendant =
      existingStaff?.isServiceAttendantEnabled ?? false;
  bool isLoading = false;

  final manageDepts =
      returnShopProvider().userShop()?.manageDepartments == true;
  final isHotelOn = returnShopProvider().isHotelOn();
  final isServicesOn = returnShopProvider().isServicesOn();

  await showDialog(
    context: context,
    builder: (confirmDialog) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          final deptDisplayText =
              selectedDepartmentNames.isNotEmpty
                  ? selectedDepartmentNames.join(', ')
                  : 'Add to Department(s)';
          return DialogTemplate(
            theme: theme,
            message: 'Enter Sub Staff Details',
            title: isEdit ? 'Edit Sub Staff' : 'Create Sub Staff',
            action: () async {
              if (isLoading) return;
              if (nameController.text.trim().isEmpty) {
                showDialog(
                  context: context,
                  builder: (context) {
                    return InfoAlert(
                      theme: theme,
                      message:
                          'Staff Name Cannot be empty. Please enter staff name and try again.',
                      title: 'Staff Name Empty',
                    );
                  },
                );
                return;
              }
              showDialog(
                context: context,
                builder: (mainDialog) {
                  return ConfirmationAlert(
                    theme: theme,
                    message: 'Are you sure you want to proceed?',
                    title: 'Proceed with action?',
                    action: () async {
                      Navigator.of(mainDialog).pop();
                      setDialogState(() {
                        isLoading = true;
                      });
                      final subStaff = TempSubStaff(
                        uuid: existingStaff?.uuid,
                        phone: phoneController.text.trim(),
                        createdAt: existingStaff?.createdAt ?? DateTime.now(),
                        shopId: existingStaff?.shopId ?? shopId(),
                        staffName: nameController.text.trim(),
                        departmentName:
                            selectedDepartmentNames.isNotEmpty
                                ? selectedDepartmentNames.join(', ')
                                : null,
                        departmentUuid:
                            selectedDepartmentUuids.isNotEmpty
                                ? selectedDepartmentUuids.first
                                : null,
                        departmentUuids: List<String>.from(
                          selectedDepartmentUuids,
                        ),
                        turnOnSales: turnOnSales,
                        turnOnStorage: turnOnStorage,
                        turnOnRoomAttendant: turnOnRoomAttendant,
                        turnOnServiceAttendant: turnOnServiceAttendant,
                        email:
                            emailController.text.trim().isEmpty
                                ? null
                                : emailController.text.trim(),
                      );

                      final res =
                          isEdit
                              ? await returnSubStaffProvider().updateSubStaff(
                                subStaff,
                              )
                              : await returnSubStaffProvider().createSubStaff(
                                subStaff,
                              );

                      if (res == 0) {
                        setDialogState(() {
                          isLoading = false;
                        });
                        if (context.mounted) {
                          showDialog(
                            context: context,
                            builder: (context) {
                              return InfoAlert(
                                theme: theme,
                                message:
                                    'An Error Occoured. Please and try again.',
                                title: 'Failed',
                              );
                            },
                          );
                        }
                      } else {
                        if (confirmDialog.mounted) {
                          Navigator.of(confirmDialog).pop();
                        }
                      }
                    },
                  );
                },
              );
            },
            widget: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10.0,
                        vertical: 8.0,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          GeneralTextField(
                            title: 'Staff Name *',
                            hint: 'Enter Name',
                            controller: nameController,
                            lines: 1,
                            theme: theme,
                          ),
                          PhoneNumberTextField(
                            controller: phoneController,
                            theme: theme,
                            title: 'Phone Number (Optional)',
                            hint: 'Enter Phone',
                          ),
                          GeneralTextField(
                            title: 'Email (Optional)',
                            hint: 'Enter Email',
                            controller: emailController,
                            lines: 1,
                            theme: theme,
                          ),
                          if (manageDepts)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 5,
                              children: [
                                Text(
                                  'Department(s)',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b3.fontSize,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                InkWell(
                                  mouseCursor: SystemMouseCursors.click,
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () {
                                    showSubStaffDepartmentBottomSheet(
                                      context: context,
                                      selectedDepartmentUuids:
                                          selectedDepartmentUuids,
                                      onChanged: (depts) {
                                        setDialogState(() {
                                          selectedDepartmentUuids =
                                              depts
                                                  .map((d) => d.uuid)
                                                  .whereType<String>()
                                                  .toList();
                                          selectedDepartmentNames =
                                              depts
                                                  .map((d) => d.name)
                                                  .toList();
                                        });
                                      },
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: Colors.grey.shade300,
                                      ),
                                      color: Colors.grey.shade50,
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Row(
                                            spacing: 8,
                                            children: [
                                              Icon(
                                                Icons.business_outlined,
                                                size: 16,
                                                color:
                                                    selectedDepartmentNames
                                                            .isNotEmpty
                                                        ? theme
                                                            .lightModeColor
                                                            .prColor300
                                                        : Colors.grey.shade600,
                                              ),
                                              Expanded(
                                                child: Text(
                                                  deptDisplayText,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme
                                                            .mobileTexts
                                                            .b3
                                                            .fontSize,
                                                    fontWeight:
                                                        selectedDepartmentNames
                                                                .isNotEmpty
                                                            ? FontWeight.w600
                                                            : FontWeight.normal,
                                                    color:
                                                        selectedDepartmentNames
                                                                .isNotEmpty
                                                            ? Colors.black87
                                                            : Colors
                                                                .grey
                                                                .shade600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          size: 20,
                                          color: Colors.grey.shade600,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          _SubStaffToggleRow(
                            theme: theme,
                            label: 'Turn On Sales?',
                            value: turnOnSales,
                            onToggle: () {
                              setDialogState(() {
                                turnOnSales = !turnOnSales;
                              });
                            },
                          ),
                          _SubStaffToggleRow(
                            theme: theme,
                            label: 'Turn on Storage?',
                            value: turnOnStorage,
                            onToggle: () {
                              setDialogState(() {
                                turnOnStorage = !turnOnStorage;
                              });
                            },
                          ),
                          if (isHotelOn)
                            _SubStaffToggleRow(
                              theme: theme,
                              label: 'Turn on Room Attendant?',
                              value: turnOnRoomAttendant,
                              onToggle: () {
                                setDialogState(() {
                                  turnOnRoomAttendant = !turnOnRoomAttendant;
                                });
                              },
                            ),
                          if (isServicesOn)
                            _SubStaffToggleRow(
                              theme: theme,
                              label: 'Turn on Service Attendant?',
                              value: turnOnServiceAttendant,
                              onToggle: () {
                                setDialogState(() {
                                  turnOnServiceAttendant =
                                      !turnOnServiceAttendant;
                                });
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (isLoading)
                    Positioned.fill(
                      child: Container(
                        color: const Color.fromARGB(120, 255, 255, 255),
                        child: const Center(
                          child: CircularProgressIndicator(),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  nameController.dispose();
  phoneController.dispose();
  emailController.dispose();
}

class _SubStaffToggleRow extends StatelessWidget {
  final ThemeProvider theme;
  final String label;
  final bool value;
  final VoidCallback onToggle;

  const _SubStaffToggleRow({
    required this.theme,
    required this.label,
    required this.value,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.grey.shade200),
        color: Colors.grey.shade50,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.w600,
            ),
          ),
          MyToggleButton(
            theme: theme,
            boolValue: value,
            toggle: onToggle,
          ),
        ],
      ),
    );
  }
}
