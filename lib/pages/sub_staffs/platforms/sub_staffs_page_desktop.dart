import 'package:flutter/material.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_form_dialog.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_list_tile_widget.dart';

class SubStaffsPageDesktop extends StatefulWidget {
  const SubStaffsPageDesktop({super.key});

  @override
  State<SubStaffsPageDesktop> createState() =>
      _SubStaffsPageDesktopState();
}

class _SubStaffsPageDesktopState
    extends State<SubStaffsPageDesktop> {
  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return DesktopCenterContainer(
      mainWidget: Column(
        mainAxisSize: MainAxisSize.max,
        children: [
          SizedBox(height: 5),
          Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    Navigator.of(context).pop();
                  },
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      vertical: 6,
                      horizontal: 20,
                    ),
                    child: Icon(
                      color: Colors.grey,
                      size: 20,
                      Icons.arrow_back_ios_new_rounded,
                    ),
                  ),
                ),
              ),
              Opacity(
                opacity: 0,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () {
                      returnSubStaffProvider()
                          .getSubStaffs();
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 15,
                      ),
                      child: Row(
                        spacing: 5,
                        children: [
                          Icon(
                            color: Colors.grey,
                            size: 18,
                            Icons.refresh,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                spacing: 8,
                children: [
                  Text(
                    style: TextStyle(
                      color:
                          theme
                              .lightModeColor
                              .shadesColorBlack,
                      fontSize:
                          theme.mobileTexts.h3.fontSize,
                      fontWeight:
                          theme
                              .mobileTexts
                              .h3
                              .fontWeightBold,
                    ),
                    'Sub Staffs',
                  ),
                  Text(
                    style:
                        theme
                            .mobileTexts
                            .b1
                            .textStyleNormal,
                    "Manage Your Sub Staffs",
                  ),
                ],
              ),
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      onTap: () {
                        returnSubStaffProvider()
                            .getSubStaffs();
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 15,
                        ),
                        child: Row(
                          spacing: 5,
                          children: [
                            Icon(
                              color: Colors.grey,
                              size: 18,
                              Icons.refresh,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      onTap: () {
                        showSubStaffFormDialog(
                          context: context,
                        );
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 15,
                        ),
                        child: Row(
                          spacing: 5,
                          children: [
                            Text(
                              style:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .textStyleBold,
                              "Add",
                            ),
                            Icon(
                              color: Colors.grey,
                              size: 20,
                              Icons.add,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 30),
          Expanded(
            child: Builder(
              builder: (context) {
                if (returnSubStaffProvider(
                  context: context,
                ).subStaffs().isEmpty) {
                  return Material(
                    color: Colors.transparent,
                    child: EmptyWidgetDisplayOnly(
                      title: 'No Staffs Added',
                      subText:
                          'You have not added any Sub Staff.',
                      theme: theme,
                      height: 25,
                      altAction: () {
                        returnSubStaffProvider()
                            .getSubStaffs();
                      },
                      altActionText: 'Refresh',
                      altIcon: Icons.refresh,
                      icon: Icons.clear,
                    ),
                  );
                } else {
                  return RefreshIndicator(
                    onRefresh: () {
                      return returnSubStaffProvider()
                          .getSubStaffs();
                    },
                    backgroundColor: Colors.white,
                    color: theme.lightModeColor.secColor200,
                    displacement: 10,
                    strokeWidth: 2,
                    child: ListView(
                      // shrinkWrap: true,
                      children:
                          returnSubStaffProvider(
                                context: context,
                              )
                              .subStaffs()
                              .map(
                                (staff) =>
                                    SubStaffListTileWidget(
                                      staff: staff,
                                    ),
                              )
                              .toList(),
                    ),
                  );
                }
              },
            ),
          ),
          SizedBox(height: 10),
        ],
      ),
    );
  }
}
