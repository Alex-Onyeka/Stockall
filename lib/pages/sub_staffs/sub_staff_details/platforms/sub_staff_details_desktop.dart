import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/products/storage_page/storage_item_history_page/item_history_page.dart';
import 'package:stockall/pages/sales/total_sales/total_sales_page.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/components/sub_staff_details_section_widget.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/components/sub_staff_hotel_sections.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/components/sub_staff_sales_section.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/components/sub_staff_storage_history_section.dart';

class SubStaffDetailsPageDesktop extends StatefulWidget {
  final TempSubStaff subStaff;
  const SubStaffDetailsPageDesktop({
    super.key,
    required this.subStaff,
  });

  @override
  State<SubStaffDetailsPageDesktop> createState() =>
      _SubStaffDetailsPageDesktopState();
}

class _SubStaffDetailsPageDesktopState
    extends State<SubStaffDetailsPageDesktop> {
  bool isDeleting = false;

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final subStaff = widget.subStaff;

    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 30,
              vertical: 20,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
              color: Colors.white,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 10,
              children: [
                Row(
                  spacing: 10,
                  children: [
                    InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      onTap: () {
                        Navigator.pop(context);
                      },
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.grey.shade200,
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          size: 18,
                          color: Colors.grey.shade700,
                          Icons.arrow_back_ios_new_outlined,
                        ),
                      ),
                    ),
                    Text(
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                      'Sub Staff Details',
                    ),
                  ],
                ),
                Row(
                  spacing: 5,
                  children: [
                    if (subStaff.isStorageEnabled && subStaff.uuid != null)
                      ActionButtonSmall(
                        isLoading: isDeleting,
                        action: () {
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
                        text: 'Storage Histories',
                        textColor: Colors.grey.shade500,
                        icon: Icon(
                          size: 14,
                          color: Colors.grey.shade500,
                          Icons.arrow_forward_ios_rounded,
                        ),
                      ),
                    if (subStaff.isSalesEnabled && subStaff.uuid != null)
                      ActionButtonSmall(
                        isLoading: isDeleting,
                        action: () {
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
                        text: 'Sales',
                        textColor: Colors.grey.shade500,
                        icon: Icon(
                          size: 14,
                          color: Colors.grey.shade500,
                          Icons.arrow_forward_ios_rounded,
                        ),
                      ),
                    Visibility(
                      visible: authorization(
                        authorized: Authorizations().manageSubStaff,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(right: 20.0),
                        child: ActionButtonSmall(
                          isLoading: isDeleting,
                          action: () {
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
                                      final navigator = Navigator.of(context);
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
                          text: 'Delete',
                          textColor: Colors.red.shade300,
                          icon: Icon(
                            size: 16,
                            color: Colors.red.shade300,
                            Icons.delete,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (isDeleting) {
                  return Center(
                    child: returnCompProvider(
                      context,
                    ).showLoader(message: 'Deleting Sub Staff'),
                  );
                }
                return Padding(
                  padding: const EdgeInsets.fromLTRB(50, 0, 50, 30),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10.0,
                          ),
                          child: SubStaffDetailsSectionWidget(
                            subStaff: subStaff,
                          ),
                        ),
                        if (subStaff.isStorageEnabled && subStaff.uuid != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10.0,
                            ),
                            child: SubStaffStorageHistorySection(
                              subStaffUuid: subStaff.uuid!,
                            ),
                          ),
                        if (subStaff.isSalesEnabled && subStaff.uuid != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10.0,
                            ),
                            child: SubStaffSalesSection(
                              subStaffUuid: subStaff.uuid!,
                            ),
                          ),
                        if (subStaff.isRoomAttendantEnabled &&
                            subStaff.uuid != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10.0,
                            ),
                            child: SubStaffHotelSections(
                              subStaff: subStaff,
                            ),
                          ),
                        const SizedBox(height: 30),
                      ],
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
