import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_form_dialog.dart';
import 'package:stockall/pages/sub_staffs/sub_staff_details/sub_staff_details_page.dart';

class SubStaffListTileWidget extends StatefulWidget {
  final TempSubStaff staff;
  const SubStaffListTileWidget({
    super.key,
    required this.staff,
  });

  @override
  State<SubStaffListTileWidget> createState() =>
      _SubStaffListTileWidgetState();
}

class _SubStaffListTileWidgetState
    extends State<SubStaffListTileWidget> {
  bool isDeleteLoading = false;

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: const Color.fromARGB(10, 0, 0, 0),
              blurRadius: 10,
              spreadRadius: 5,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
            ),
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                if (widget.staff.uuid == null) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) {
                      return SubStaffDetailsPage(
                        uuid: widget.staff.uuid!,
                      );
                    },
                  ),
                );
              },
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 10,
                ),

                child: Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        spacing: 10,
                        children: [
                          Icon(
                            size: 18,
                            color:
                                theme
                                    .lightModeColor
                                    .secColor200,
                            Icons.person,
                          ),
                          Flexible(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              spacing: 2,
                              children: [
                                Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                  widget.staff.staffName ??
                                      'Staff Name',
                                ),
                                Visibility(
                                  visible:
                                      widget.staff.phone !=
                                          null &&
                                      widget
                                          .staff
                                          .phone!
                                          .isNotEmpty,
                                  child: Text(
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b4
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.normal,
                                      color: Colors.grey,
                                    ),
                                    widget.staff.phone ??
                                        'Staff Phone',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      spacing: 2,
                      children: [
                        Builder(
                          builder: (context) {
                            if (isDeleteLoading) {
                              return SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color:
                                          theme
                                              .lightModeColor
                                              .secColor200,
                                    ),
                              );
                            } else {
                              return Material(
                                type:
                                    MaterialType
                                        .transparency,
                                child: InkWell(
                                  mouseCursor:
                                      SystemMouseCursors
                                          .click,
                                  borderRadius:
                                      BorderRadius.circular(
                                        10,
                                      ),
                                  onTap: () {
                                    showDialog(
                                      context: context,
                                      builder: (
                                        mainDialog,
                                      ) {
                                        return ConfirmationAlert(
                                          theme: theme,
                                          message:
                                              'You are about to delete this Sub Staff, Are you sure you want to proceed?',
                                          title:
                                              'Delete Staff',
                                          action: () async {
                                            Navigator.of(
                                              mainDialog,
                                            ).pop();
                                            setState(() {
                                              isDeleteLoading =
                                                  true;
                                            });
                                            var res = await returnSubStaffProvider()
                                                .deleteSubStaff(
                                                  widget
                                                      .staff,
                                                );

                                            if (res == 0) {
                                              setState(() {
                                                isDeleteLoading =
                                                    false;
                                              });
                                              showDialog(
                                                // ignore: use_build_context_synchronously
                                                context:
                                                    context,
                                                builder: (
                                                  context,
                                                ) {
                                                  return InfoAlert(
                                                    theme:
                                                        theme,
                                                    message:
                                                        'An Error Occoured. Please and try again.',
                                                    title:
                                                        'Failed',
                                                  );
                                                },
                                              );
                                            } else {
                                              setState(() {
                                                isDeleteLoading =
                                                    false;
                                              });
                                            }
                                          },
                                        );
                                      },
                                    );
                                  },
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.all(
                                          12.0,
                                        ),
                                    child: Icon(
                                      size: 20,
                                      color:
                                          Colors
                                              .red
                                              .shade400,
                                      Icons
                                          .delete_outline_rounded,
                                    ),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                        Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            mouseCursor:
                                SystemMouseCursors.click,
                            borderRadius:
                                BorderRadius.circular(10),
                            onTap: () {
                              showSubStaffFormDialog(
                                context: context,
                                existingStaff: widget.staff,
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(
                                12.0,
                              ),
                              child: Icon(
                                size: 18,
                                color: Colors.grey,
                                Icons.edit,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
