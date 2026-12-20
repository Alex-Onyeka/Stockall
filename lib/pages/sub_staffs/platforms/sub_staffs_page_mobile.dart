import 'package:flutter/material.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_form_dialog.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_list_tile_widget.dart';

class SubStaffsPageMobile extends StatefulWidget {
  const SubStaffsPageMobile({super.key});

  @override
  State<SubStaffsPageMobile> createState() =>
      _SubStaffsPageMobileState();
}

class _SubStaffsPageMobileState
    extends State<SubStaffsPageMobile> {
  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Scaffold(
      appBar: appBar(
        context: context,
        title: 'Sub Staffs',
        backAction: () {
          Navigator.of(context).pop();
        },
        widget: Padding(
          padding: const EdgeInsets.only(right: 10.0),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              onTap: () {
                showSubStaffFormDialog(context: context);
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
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 15.0,
          ),
          child: Column(
            children: [
              SizedBox(height: 20),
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
                        color:
                            theme
                                .lightModeColor
                                .secColor200,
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
              SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
