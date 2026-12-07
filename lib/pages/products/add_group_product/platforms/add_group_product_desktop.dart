import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// Desktop frame of the Add Group Product page. The fields are
// in [form] (GroupProductForm), shared with the mobile frame.
class AddGroupProductDesktop extends StatelessWidget {
  final ThemeProvider theme;
  final bool isEdit;
  final Widget form;
  final Function() onSave;
  final bool isLoading;
  final bool showSuccess;

  const AddGroupProductDesktop({
    super.key,
    required this.theme,
    required this.isEdit,
    required this.form,
    required this.onSave,
    required this.isLoading,
    required this.showSuccess,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          DesktopCenterContainer(
            width: 650,
            mainWidget: Scaffold(
              appBar: AppBar(
                scrolledUnderElevation: 0,
                centerTitle: true,
                title: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.h4.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                      isEdit ? 'Edit Group' : 'New Group',
                    ),
                    SizedBox(height: 5),
                    Text(
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b2.fontSize,
                      ),
                      isEdit
                          ? 'Edit group details'
                          : 'Sell several items as one.',
                    ),
                  ],
                ),
              ),
              body: Column(
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10.0,
                      ),
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.only(
                            top: 10.0,
                          ),
                          child: form,
                        ),
                      ),
                    ),
                  ),
                  Container(
                    color: Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        bottom: 30.0,
                        top: 20,
                        left: 30,
                        right: 30,
                      ),
                      child: MainButtonP(
                        themeProvider: theme,
                        action: onSave,
                        text:
                            isEdit
                                ? 'Update Group'
                                : 'Create Group',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Visibility(
            visible: isLoading,
            child: returnCompProvider(
              context,
              listen: false,
            ).showLoader(
              message:
                  isEdit
                      ? 'Updating Group'
                      : 'Creating Group',
            ),
          ),
          Visibility(
            visible: showSuccess,
            child: returnCompProvider(
              context,
              listen: false,
            ).showSuccess(
              isEdit
                  ? 'Group Updated Successfully'
                  : 'Group Created Successfully',
            ),
          ),
        ],
      ),
    );
  }
}
