import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/storage_page/storage_item_history_page/item_history_page.dart';
import 'package:stockall/pages/sales/total_sales/total_sales_page.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_form_dialog.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/components/sub_staff_details_section_widget.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/components/sub_staff_hotel_sections.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/components/sub_staff_sales_section.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/components/sub_staff_storage_history_section.dart';

class SubStaffDetailsPageMobile extends StatefulWidget {
  final TempSubStaff subStaff;
  const SubStaffDetailsPageMobile({
    super.key,
    required this.subStaff,
  });

  @override
  State<SubStaffDetailsPageMobile> createState() =>
      _SubStaffDetailsPageMobileState();
}

class _SubStaffDetailsPageMobileState
    extends State<SubStaffDetailsPageMobile> {
  bool isDeleting = false;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final subStaff = widget.subStaff;

    return SafeArea(
      child: Scaffold(
        backgroundColor: const Color.fromARGB(255, 253, 254, 255),
        body: Column(
          spacing: 10,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 15,
              ),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.grey.shade200),
                ),
                color: Colors.white,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    spacing: 6,
                    children: [
                      Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          mouseCursor: SystemMouseCursors.click,
                          onTap: () {
                            Navigator.pop(context);
                          },
                          borderRadius: BorderRadius.circular(30),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.grey.shade200,
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              size: 16,
                              color: Colors.grey.shade700,
                              Icons.arrow_back_ios_new_outlined,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                        ),
                        'Sub Staff Details',
                      ),
                    ],
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.only(right: 15.0),
                    child: PopupMenuButton(
                      offset: const Offset(-20, 30),
                      color: Colors.white,
                      itemBuilder: (context) {
                        return [
                          if (subStaff.isStorageEnabled &&
                              subStaff.uuid != null)
                            PopupMenuItem(
                              height: 45,
                              onTap: () {
                                if (!isDeleting) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) {
                                        return StorageItemHistoryPage(
                                          fromItemDetails: false,
                                          subStaffUuid: subStaff.uuid,
                                        );
                                      },
                                    ),
                                  );
                                }
                              },
                              child: Text(
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                                'Storage Histories',
                              ),
                            ),
                          if (subStaff.isSalesEnabled && subStaff.uuid != null)
                            PopupMenuItem(
                              height: 45,
                              onTap: () {
                                if (!isDeleting) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) {
                                        return TotalSalesPage(
                                          subStaffId: subStaff.uuid,
                                        );
                                      },
                                    ),
                                  );
                                }
                              },
                              child: Text(
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                                'Sales',
                              ),
                            ),
                          if (authorization(
                            authorized: Authorizations().manageSubStaff,
                          ))
                            PopupMenuItem(
                              height: 45,
                              onTap: () {
                                if (!isDeleting) {
                                  showSubStaffFormDialog(
                                    context: context,
                                    existingStaff: subStaff,
                                  );
                                }
                              },
                              child: Text(
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                                'Edit Sub Staff',
                              ),
                            ),
                          PopupMenuItem(
                            enabled: authorization(
                              authorized: Authorizations().manageSubStaff,
                            ),
                            height: 45,
                            onTap: () {
                              if (!isDeleting) {
                                showDialog(
                                  context: context,
                                  builder: (confirmDialog) {
                                    return ConfirmationAlert(
                                      theme: theme,
                                      message:
                                          'You are about to delete this Sub Staff, are you sure you want to proceed?',
                                      title: 'Delete Sub Staff?',
                                      action: () async {
                                        final navigator =
                                            Navigator.of(context);
                                        Navigator.of(confirmDialog).pop();
                                        setState(() {
                                          isDeleting = true;
                                        });
                                        await returnSubStaffProvider()
                                            .deleteSubStaff(subStaff);
                                        if (navigator.mounted) {
                                          navigator.pop();
                                        }
                                        if (mounted) {
                                          setState(() {
                                            isDeleting = false;
                                          });
                                        }
                                      },
                                    );
                                  },
                                );
                              }
                            },
                            child: Text(
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                                color: Colors.red,
                              ),
                              'Delete Sub Staff',
                            ),
                          ),
                        ];
                      },
                      child: const Icon(Icons.more_vert_rounded),
                    ),
                  ),
                ],
              ),
            ),
            Builder(
              builder: (context) {
                if (isDeleting) {
                  return Expanded(
                    child: Center(
                      child: returnCompProvider(
                        context,
                      ).showLoader(message: 'Deleting Sub Staff'),
                    ),
                  );
                }
                return Expanded(
                  child: ListView(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15.0,
                        ),
                        child: Column(
                          spacing: 5,
                          children: [
                            SubStaffDetailsSectionWidget(
                              subStaff: subStaff,
                            ),
                            if (subStaff.isStorageEnabled &&
                                subStaff.uuid != null)
                              SubStaffStorageHistorySection(
                                subStaffUuid: subStaff.uuid!,
                              ),
                            if (subStaff.isSalesEnabled &&
                                subStaff.uuid != null)
                              SubStaffSalesSection(
                                subStaffUuid: subStaff.uuid!,
                              ),
                            if (subStaff.isRoomAttendantEnabled &&
                                subStaff.uuid != null)
                              SubStaffHotelSections(
                                subStaff: subStaff,
                              ),
                            const SizedBox(height: 30),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}
