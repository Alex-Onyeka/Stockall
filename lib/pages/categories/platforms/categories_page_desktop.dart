import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_categories/category_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/categories/components/category_list_tile_widget.dart';

class CategoriesPageDesktop extends StatefulWidget {
  const CategoriesPageDesktop({super.key});

  @override
  State<CategoriesPageDesktop> createState() =>
      _CategoriesPageDesktopState();
}

class _CategoriesPageDesktopState
    extends State<CategoriesPageDesktop> {
  bool _isRefreshing = false;

  Future<void> _refreshCategories({
    bool forceRefresh = true,
  }) async {
    if (_isRefreshing) return;
    if (mounted) {
      setState(() => _isRefreshing = true);
    }
    try {
      await returnCategoriesProvider().getCategories(
        shopId(),
        forceRefresh: forceRefresh,
      );
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshCategories(forceRefresh: true);
    });
  }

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
                      returnCategoriesProvider()
                          .getCategories(shopId());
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
              Expanded(
                child: Column(
                  spacing: 8,
                  children: [
                    Text(
                      style: TextStyle(
                        color:
                            theme
                                .lightModeColor
                                .shadesColorBlack,
                        fontSize:
                            theme.mobileTexts.h4.fontSize,
                        fontWeight:
                            theme
                                .mobileTexts
                                .h4
                                .fontWeightBold,
                      ),
                      'Categories',
                    ),
                    Text(
                      style:
                          theme
                              .mobileTexts
                              .b3
                              .textStyleNormal,
                      "Manage Your Items Categories",
                    ),
                  ],
                ),
              ),
              Row(
                children: [
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      onTap: () {
                        _refreshCategories(
                          forceRefresh: true,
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
                            _isRefreshing
                                ? SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color:
                                            theme
                                                .lightModeColor
                                                .secColor200,
                                      ),
                                )
                                : Icon(
                                  color: Colors.grey,
                                  size: 18,
                                  Icons.refresh,
                                ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  CreateCategoryWidget(),
                ],
              ),
            ],
          ),
          SizedBox(height: 30),
          Expanded(
            child: Builder(
              builder: (context) {
                returnDepartmentProvider(context: context);
                final categories =
                    returnCategoriesProvider(
                      context: context,
                    ).categories();
                if (_isRefreshing && categories.isEmpty) {
                  return Center(
                    child: CircularProgressIndicator(
                      color:
                          theme.lightModeColor.secColor200,
                    ),
                  );
                }
                if (categories.isEmpty) {
                  return Material(
                    color: Colors.transparent,
                    child: EmptyWidgetDisplayOnly(
                      title: 'No Categories Added',
                      subText:
                          'You have not added any Category.',
                      theme: theme,
                      height: 25,
                      altAction: () {
                        _refreshCategories(
                          forceRefresh: true,
                        );
                      },
                      altActionText: 'Refresh',
                      altIcon: Icons.refresh,
                      icon: Icons.clear,
                    ),
                  );
                } else {
                  return RefreshIndicator(
                    onRefresh: () {
                      return _refreshCategories(
                        forceRefresh: true,
                      );
                    },
                    backgroundColor: Colors.white,
                    color: theme.lightModeColor.secColor200,
                    displacement: 10,
                    strokeWidth: 2,
                    child: ListView(
                      // shrinkWrap: true,
                      children:
                          categories
                              .map(
                                (category) =>
                                    CategoryListTileWidget(
                                      categoryUuid:
                                          category.uuid,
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

class CreateCategoryWidget extends StatefulWidget {
  const CreateCategoryWidget({super.key});

  @override
  State<CreateCategoryWidget> createState() =>
      _CreateCategoryWidgetState();
}

class _CreateCategoryWidgetState
    extends State<CreateCategoryWidget> {
  bool isLoading = false;
  final nameController = TextEditingController();
  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () {
          ItemsAuthAction().applyVariationsAction(
            context: context,
            action: () {
              showDialog(
                context: context,
                builder: (confirmDialog) {
                  return StatefulBuilder(
                    builder: (context, setState) {
                      return DialogTemplate(
                        theme: theme,
                        message: 'Enter Category Name',
                        title: 'Create Category',
                        action: () async {
                          if (!isLoading) {
                            if (nameController
                                .text
                                .isEmpty) {
                              showDialog(
                                context: context,
                                builder: (context) {
                                  return InfoAlert(
                                    theme: theme,
                                    message:
                                        'Category Name Cannot be empty. Please enter Category name and try again.',
                                    title:
                                        'Category Name Empty',
                                  );
                                },
                              );
                            } else {
                              showDialog(
                                context: context,
                                builder: (mainDialog) {
                                  return ConfirmationAlert(
                                    theme: theme,
                                    message:
                                        'Are you sure you want to proceed?',
                                    title:
                                        'Proceed with action?',
                                    action: () async {
                                      Navigator.of(
                                        mainDialog,
                                      ).pop();
                                      setState(() {
                                        isLoading = true;
                                      });
                                      var res = await returnCategoriesProvider().addCategory(
                                        category: CategoryClass(
                                          name:
                                              nameController
                                                  .text
                                                  .trim(),
                                          shopId: shopId(),
                                          uuid: uuidGen(),
                                          createdAt:
                                              DateTime.now(),
                                          updatedAt:
                                              DateTime.now(),
                                          departmentId:
                                              returnDepartmentProvider()
                                                  .currentDepartment()
                                                  ?.uuid,
                                          departmentName:
                                              returnDepartmentProvider()
                                                  .currentDepartment()
                                                  ?.name,
                                        ),
                                      );

                                      if (res == 0) {
                                        setState(() {
                                          isLoading = false;
                                        });
                                        showDialog(
                                          // ignore: use_build_context_synchronously
                                          context: context,
                                          builder: (
                                            context,
                                          ) {
                                            return InfoAlert(
                                              theme: theme,
                                              message:
                                                  'An Error Occoured. Please and try again.',
                                              title:
                                                  'Failed',
                                            );
                                          },
                                        );
                                      } else {
                                        isLoading = false;
                                        nameController.clear();
                                        if (confirmDialog.mounted) {
                                          Navigator.of(
                                            confirmDialog,
                                          ).pop();
                                        }
                                      }
                                    },
                                  );
                                },
                              );
                            }
                          }
                        },
                        widget: Stack(
                          alignment: AlignmentGeometry.xy(
                            0,
                            0,
                          ),
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: 500,
                              ),
                              child: Stack(
                                alignment:
                                    AlignmentGeometry.xy(
                                      0,
                                      0,
                                    ),
                                children: [
                                  Container(
                                    color:
                                        const Color.fromARGB(
                                          47,
                                          255,
                                          255,
                                          255,
                                        ),
                                    height: 120,
                                    width: 500,
                                    child: Center(
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.symmetric(
                                              horizontal:
                                                  30.0,
                                            ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment
                                                  .center,
                                          mainAxisSize:
                                              MainAxisSize
                                                  .min,
                                          spacing: 10,
                                          children: [
                                            GeneralTextField(
                                              title:
                                                  'Category Name *',
                                              hint:
                                                  'Enter Name',
                                              controller:
                                                  nameController,
                                              lines: 1,
                                              theme: theme,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Visibility(
                                    visible: isLoading,
                                    child: Container(
                                      height: 120,
                                      width: 300,
                                      decoration: BoxDecoration(
                                        color:
                                            const Color.fromARGB(
                                              61,
                                              255,
                                              255,
                                              255,
                                            ),
                                      ),
                                      child: Center(
                                        child:
                                            CircularProgressIndicator(),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ).then((_) {
                setState(() {
                  isLoading = false;
                });
                nameController.clear();
              });
            },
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
                style: theme.mobileTexts.b3.textStyleBold,
                "Add",
              ),
              Icon(color: Colors.grey, size: 20, Icons.add),
            ],
          ),
        ),
      ),
    );
  }
}
