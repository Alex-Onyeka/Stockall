import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_form_dialog.dart';
import 'package:stockall/providers/theme_provider.dart';

class SubStaffDetailsSectionWidget extends StatelessWidget {
  final TempSubStaff subStaff;
  const SubStaffDetailsSectionWidget({
    super.key,
    required this.subStaff,
  });

  String _resolveDepartmentDisplay(
    BuildContext context,
    TempSubStaff subStaff,
  ) {
    final uuids = subStaff.effectiveDepartmentUuids;
    if (uuids.isNotEmpty) {
      final allDepts =
          returnDepartmentProvider(context: context).departments;
      final matchedNames =
          allDepts
              .where((d) => uuids.contains(d.uuid))
              .map((d) => d.name)
              .toList();
      if (matchedNames.isNotEmpty) {
        return matchedNames.join(', ');
      }
    }
    if (subStaff.departmentName != null &&
        subStaff.departmentName!.trim().isNotEmpty) {
      return subStaff.departmentName!;
    }
    return 'Not Set';
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final showDept =
        returnShopProvider(context: context).userShop()?.manageDepartments ==
        true;
    final showHotel = returnShopProvider(context: context).isHotelOn();

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(
        vertical: 25,
        horizontal: 15,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(
            color: Color.fromARGB(26, 0, 0, 0),
            blurRadius: 10,
          ),
        ],
        color: Colors.white,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                spacing: 5,
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey.shade100,
                    ),
                    child: const Icon(
                      size: 16,
                      Icons.people_outline_sharp,
                    ),
                  ),
                  Text(
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                    'Sub Staff Details'.toUpperCase(),
                  ),
                ],
              ),
              Visibility(
                visible: authorization(
                  authorized: Authorizations().manageSubStaff,
                ),
                child: ActionButtonSmall(
                  isLoading: false,
                  action: () {
                    showSubStaffFormDialog(
                      context: context,
                      existingStaff: subStaff,
                    );
                  },
                  text: 'Edit',
                  textColor: Colors.grey.shade500,
                  icon: Icon(
                    size: 16,
                    color: Colors.grey.shade500,
                    Icons.edit,
                  ),
                ),
              ),
            ],
          ),
          Divider(color: Colors.grey.shade300, height: 25),
          Column(
            spacing: 15,
            children: [
              Row(
                spacing: 5,
                children: [
                  Expanded(
                    flex: 3,
                    child: _SubStaffDetailsColumnItem(
                      theme: theme,
                      title: 'Name',
                      text:
                          (subStaff.staffName != null &&
                                  subStaff.staffName!.trim().isNotEmpty)
                              ? subStaff.staffName!
                              : 'Not Set',
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: _SubStaffDetailsColumnItem(
                      theme: theme,
                      title: 'Created',
                      text: formatDateTime(subStaff.createdAt),
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 5,
                children: [
                  Expanded(
                    flex: 3,
                    child: _SubStaffDetailsColumnItem(
                      theme: theme,
                      title: 'Phone',
                      text:
                          (subStaff.phone != null &&
                                  subStaff.phone!.trim().isNotEmpty)
                              ? subStaff.phone!
                              : 'Not Set',
                    ),
                  ),
                  if (showDept)
                    Expanded(
                      flex: 2,
                      child: _SubStaffDetailsColumnItem(
                        theme: theme,
                        title: 'Department(s)',
                        text: _resolveDepartmentDisplay(
                          context,
                          subStaff,
                        ),
                      ),
                    ),
                ],
              ),
              Row(
                spacing: 5,
                children: [
                  Expanded(
                    flex: 3,
                    child: _SubStaffDetailsColumnItem(
                      theme: theme,
                      title: 'Sales',
                      text:
                          subStaff.isSalesEnabled
                              ? 'Enabled'
                              : 'Disabled',
                      valueColor:
                          subStaff.isSalesEnabled
                              ? Colors.green.shade700
                              : Colors.grey.shade600,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: _SubStaffDetailsColumnItem(
                      theme: theme,
                      title: 'Storage',
                      text:
                          subStaff.isStorageEnabled
                              ? 'Enabled'
                              : 'Disabled',
                      valueColor:
                          subStaff.isStorageEnabled
                              ? Colors.green.shade700
                              : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
              if (showHotel ||
                  returnShopProvider().isServicesOn() ||
                  (subStaff.email != null &&
                      subStaff.email!.trim().isNotEmpty))
                Row(
                  spacing: 5,
                  children: [
                    if (showHotel)
                      Expanded(
                        flex: 3,
                        child: _SubStaffDetailsColumnItem(
                          theme: theme,
                          title: 'Room Attendant',
                          text:
                              subStaff.isRoomAttendantEnabled
                                  ? 'Enabled'
                                  : 'Disabled',
                          valueColor:
                              subStaff.isRoomAttendantEnabled
                                  ? Colors.green.shade700
                                  : Colors.grey.shade600,
                        ),
                      ),
                    if (returnShopProvider().isServicesOn())
                      Expanded(
                        flex: 3,
                        child: _SubStaffDetailsColumnItem(
                          theme: theme,
                          title: 'Service Attendant',
                          text:
                              subStaff.isServiceAttendantEnabled
                                  ? 'Enabled'
                                  : 'Disabled',
                          valueColor:
                              subStaff.isServiceAttendantEnabled
                                  ? Colors.green.shade700
                                  : Colors.grey.shade600,
                        ),
                      ),
                    if (subStaff.email != null &&
                        subStaff.email!.trim().isNotEmpty)
                      Expanded(
                        flex: showHotel ? 2 : 3,
                        child: _SubStaffDetailsColumnItem(
                          theme: theme,
                          title: 'Email',
                          text: subStaff.email!.trim(),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SubStaffDetailsColumnItem extends StatelessWidget {
  final ThemeProvider theme;
  final String title;
  final String text;
  final Color? valueColor;

  const _SubStaffDetailsColumnItem({
    required this.theme,
    required this.title,
    required this.text,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 5,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            color: theme.lightModeColor.secColor200,
          ),
          '$title:'.toUpperCase(),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.bold,
                  color: valueColor,
                ),
                text,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
