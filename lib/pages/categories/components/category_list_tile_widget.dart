import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_categories/category_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/total_products/total_products_page.dart';

class CategoryListTileWidget extends StatefulWidget {
  final String categoryUuid;
  const CategoryListTileWidget({
    super.key,
    required this.categoryUuid,
  });

  @override
  State<CategoryListTileWidget> createState() =>
      _CategoryListTileWidgetState();
}

class _CategoryListTileWidgetState
    extends State<CategoryListTileWidget> {
  bool isLoading = false;
  bool isDeleteLoading = false;
  TextEditingController nameController =
      TextEditingController();

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    CategoryClass category =
        returnCategoriesProvider(context: context)
                .categories()
                .where(
                  (cat) => cat.uuid == widget.categoryUuid,
                )
                .isNotEmpty
            ? returnCategoriesProvider(context: context)
                .categories()
                .where(
                  (cat) => cat.uuid == widget.categoryUuid,
                )
                .first
            : CategoryClass(
              name: 'Category Name',
              shopId: shopId(),
              uuid: 'uuid',
              departmentId:
                  returnDepartmentProvider()
                      .currentDepartment()
                      ?.uuid,
              departmentName:
                  returnDepartmentProvider()
                      .currentDepartment()
                      ?.name,
            );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5.0),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: Colors.white,
          ),
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) {
                    return TotalProductsPage(
                      categoryUuid: widget.categoryUuid,
                      theme: theme,
                    );
                  },
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 5,
              ),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  // color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: const Color.fromARGB(
                        10,
                        0,
                        0,
                        0,
                      ),
                      blurRadius: 10,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Ink(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        8,
                      ),
                      color: Colors.white,
                    ),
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
                                  Icons.category_outlined,
                                ),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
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
                                              FontWeight
                                                  .bold,
                                        ),
                                        category.name,
                                      ),
                                      if (returnShopProvider()
                                              .userShop()
                                              ?.manageDepartments ==
                                          true)
                                        Text(
                                          (category.departmentId !=
                                                      null &&
                                                  category
                                                      .departmentId!
                                                      .trim()
                                                      .isNotEmpty)
                                              ? (category
                                                      .departmentName ??
                                                  'Department')
                                              : 'General (All Departments)',
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b4
                                                    .fontSize,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade600,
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
                                      child: CircularProgressIndicator(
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
                                            context:
                                                context,
                                            builder: (
                                              mainDialog,
                                            ) {
                                              return ConfirmationAlert(
                                                theme:
                                                    theme,
                                                message:
                                                    'You are about to delete this Category, Are you sure you want to proceed?',
                                                title:
                                                    'Delete Category',
                                                action: () async {
                                                  Navigator.of(
                                                    mainDialog,
                                                  ).pop();
                                                  setState(() {
                                                    isDeleteLoading =
                                                        true;
                                                  });
                                                  var res = await returnCategoriesProvider().deleteCategory(
                                                    category:
                                                        category,
                                                  );

                                                  if (res ==
                                                      0) {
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
                                    ItemsAuthAction().applyVariationsAction(
                                      context: context,
                                      action: () {
                                        nameController
                                                .text =
                                            category.name;
                                        String?
                                        selectedDepartmentId =
                                            (category.departmentId !=
                                                        null &&
                                                    category
                                                        .departmentId!
                                                        .trim()
                                                        .isNotEmpty)
                                                ? category
                                                    .departmentId
                                                : null;
                                        String?
                                        selectedDepartmentName =
                                            selectedDepartmentId !=
                                                    null
                                                ? category
                                                    .departmentName
                                                : null;
                                        final manageDepartments =
                                            returnShopProvider()
                                                .userShop()
                                                ?.manageDepartments ==
                                            true;
                                        final departments =
                                            returnDepartmentProvider()
                                                .departments;
                                        showDialog(
                                          context: context,
                                          builder: (
                                            confirmDialog,
                                          ) {
                                            return StatefulBuilder(
                                              builder: (
                                                context,
                                                setState,
                                              ) {
                                                String
                                                selectedDeptLabel() {
                                                  if (selectedDepartmentId ==
                                                          null ||
                                                      selectedDepartmentId!
                                                          .trim()
                                                          .isEmpty) {
                                                    return 'No Department (General)';
                                                  }
                                                  for (final d
                                                      in departments) {
                                                    if (d.uuid ==
                                                        selectedDepartmentId) {
                                                      return d.name;
                                                    }
                                                  }
                                                  return selectedDepartmentName ??
                                                      'No Department (General)';
                                                }

                                                return DialogTemplate(
                                                  theme:
                                                      theme,
                                                  message:
                                                      'Enter Category Details',
                                                  title:
                                                      'Edit Category',
                                                  action: () async {
                                                    if (!isLoading) {
                                                      if (nameController
                                                          .text
                                                          .isEmpty) {
                                                        showDialog(
                                                          context:
                                                              context,
                                                          builder: (
                                                            context,
                                                          ) {
                                                            return InfoAlert(
                                                              theme:
                                                                  theme,
                                                              message:
                                                                  'Category Name Cannot be empty. Please enter Category name and try again.',
                                                              title:
                                                                  'Category Name Empty',
                                                            );
                                                          },
                                                        );
                                                      } else {
                                                        showDialog(
                                                          context:
                                                              context,
                                                          builder: (
                                                            mainDialog,
                                                          ) {
                                                            return ConfirmationAlert(
                                                              theme:
                                                                  theme,
                                                              message:
                                                                  'Are you sure you want to proceed?',
                                                              title:
                                                                  'Proceed with action?',
                                                              action: () async {
                                                                Navigator.of(
                                                                  mainDialog,
                                                                ).pop();
                                                                setState(
                                                                  () {
                                                                    isLoading =
                                                                        true;
                                                                  },
                                                                );
                                                                var categoryUpdate = CategoryClass(
                                                                  createdAt:
                                                                      category.createdAt ??
                                                                      DateTime.now(),
                                                                  shopId:
                                                                      category.shopId,
                                                                  name:
                                                                      nameController.text.trim(),
                                                                  uuid:
                                                                      category.uuid,
                                                                  updatedAt:
                                                                      DateTime.now(),
                                                                  departmentId:
                                                                      selectedDepartmentId,
                                                                  departmentName:
                                                                      selectedDepartmentName,
                                                                );
                                                                var res = await returnCategoriesProvider().updateCategory(
                                                                  categoryUpdate,
                                                                );

                                                                if (res ==
                                                                    0) {
                                                                  setState(
                                                                    () {
                                                                      isLoading =
                                                                          false;
                                                                    },
                                                                  );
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
                                                                  if (confirmDialog
                                                                      .mounted) {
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
                                                    alignment:
                                                        AlignmentGeometry.xy(
                                                          0,
                                                          0,
                                                        ),
                                                    children: [
                                                      ConstrainedBox(
                                                        constraints: BoxConstraints(
                                                          maxWidth:
                                                              500,
                                                        ),
                                                        child: Stack(
                                                          alignment: AlignmentGeometry.xy(
                                                            0,
                                                            0,
                                                          ),
                                                          children: [
                                                            Container(
                                                              color: const Color.fromARGB(
                                                                47,
                                                                255,
                                                                255,
                                                                255,
                                                              ),
                                                              width:
                                                                  500,
                                                              child: Padding(
                                                                padding: const EdgeInsets.symmetric(
                                                                  horizontal:
                                                                      30.0,
                                                                  vertical:
                                                                      16.0,
                                                                ),
                                                                child: Column(
                                                                  mainAxisAlignment:
                                                                      MainAxisAlignment.center,
                                                                  mainAxisSize:
                                                                      MainAxisSize.min,
                                                                  crossAxisAlignment:
                                                                      CrossAxisAlignment.start,
                                                                  spacing:
                                                                      14,
                                                                  children: [
                                                                    GeneralTextField(
                                                                      title:
                                                                          'Category Name *',
                                                                      hint:
                                                                          'Enter Name',
                                                                      controller:
                                                                          nameController,
                                                                      lines:
                                                                          1,
                                                                      theme:
                                                                          theme,
                                                                    ),
                                                                    if (manageDepartments)
                                                                      Column(
                                                                        crossAxisAlignment:
                                                                            CrossAxisAlignment.start,
                                                                        spacing:
                                                                            5,
                                                                        children: [
                                                                          Text(
                                                                            'Department:',
                                                                            style: TextStyle(
                                                                              fontSize:
                                                                                  theme.mobileTexts.b4.fontSize,
                                                                              fontWeight:
                                                                                  FontWeight.bold,
                                                                            ),
                                                                          ),
                                                                          ConstrainedBox(
                                                                            constraints: const BoxConstraints(
                                                                              maxWidth:
                                                                                  600,
                                                                            ),
                                                                            child: PopupMenuButton(
                                                                              color:
                                                                                  Colors.white,
                                                                              itemBuilder: (
                                                                                menuContext,
                                                                              ) {
                                                                                final isGeneral =
                                                                                    selectedDepartmentId ==
                                                                                        null ||
                                                                                    selectedDepartmentId!
                                                                                        .trim()
                                                                                        .isEmpty;
                                                                                return [
                                                                                  PopupMenuItem(
                                                                                    onTap: () {
                                                                                      setState(
                                                                                        () {
                                                                                          selectedDepartmentId =
                                                                                              null;
                                                                                          selectedDepartmentName =
                                                                                              null;
                                                                                        },
                                                                                      );
                                                                                    },
                                                                                    child: Padding(
                                                                                      padding: const EdgeInsets.symmetric(
                                                                                        horizontal:
                                                                                            10.0,
                                                                                      ),
                                                                                      child: Row(
                                                                                        mainAxisAlignment:
                                                                                            MainAxisAlignment.spaceBetween,
                                                                                        children: [
                                                                                          Expanded(
                                                                                            child: Text(
                                                                                              'No Department (General)',
                                                                                              style: TextStyle(
                                                                                                fontSize:
                                                                                                    theme.mobileTexts.b3.fontSize,
                                                                                                fontWeight:
                                                                                                    isGeneral ? FontWeight.bold : null,
                                                                                              ),
                                                                                            ),
                                                                                          ),
                                                                                          Visibility(
                                                                                            visible:
                                                                                                isGeneral,
                                                                                            child: Icon(
                                                                                              size:
                                                                                                  17,
                                                                                              color:
                                                                                                  Colors.grey.shade700,
                                                                                              Icons.check,
                                                                                            ),
                                                                                          ),
                                                                                        ],
                                                                                      ),
                                                                                    ),
                                                                                  ),
                                                                                  ...departments.map(
                                                                                    (
                                                                                      dept,
                                                                                    ) {
                                                                                      final isSelected =
                                                                                          selectedDepartmentId ==
                                                                                          dept.uuid;
                                                                                      return PopupMenuItem(
                                                                                        onTap: () {
                                                                                          setState(
                                                                                            () {
                                                                                              selectedDepartmentId =
                                                                                                  dept.uuid;
                                                                                              selectedDepartmentName =
                                                                                                  dept.name;
                                                                                            },
                                                                                          );
                                                                                        },
                                                                                        child: Padding(
                                                                                          padding: const EdgeInsets.symmetric(
                                                                                            horizontal:
                                                                                                10.0,
                                                                                          ),
                                                                                          child: Row(
                                                                                            mainAxisAlignment:
                                                                                                MainAxisAlignment.spaceBetween,
                                                                                            children: [
                                                                                              Expanded(
                                                                                                child: Text(
                                                                                                  dept.name,
                                                                                                  style: TextStyle(
                                                                                                    fontSize:
                                                                                                        theme.mobileTexts.b3.fontSize,
                                                                                                    fontWeight:
                                                                                                        isSelected ? FontWeight.bold : null,
                                                                                                  ),
                                                                                                ),
                                                                                              ),
                                                                                              Visibility(
                                                                                                visible:
                                                                                                    isSelected,
                                                                                                child: Icon(
                                                                                                  size:
                                                                                                      17,
                                                                                                  color:
                                                                                                      Colors.grey.shade700,
                                                                                                  Icons.check,
                                                                                                ),
                                                                                              ),
                                                                                            ],
                                                                                          ),
                                                                                        ),
                                                                                      );
                                                                                    },
                                                                                  ),
                                                                                ];
                                                                              },
                                                                              child: Container(
                                                                                padding: const EdgeInsets.fromLTRB(
                                                                                  10,
                                                                                  8,
                                                                                  8,
                                                                                  8,
                                                                                ),
                                                                                decoration: BoxDecoration(
                                                                                  border: Border.all(
                                                                                    color:
                                                                                        Colors.grey.shade200,
                                                                                  ),
                                                                                  borderRadius: BorderRadius.circular(
                                                                                    3,
                                                                                  ),
                                                                                ),
                                                                                child: Row(
                                                                                  mainAxisAlignment:
                                                                                      MainAxisAlignment.spaceBetween,
                                                                                  children: [
                                                                                    Expanded(
                                                                                      child: Text(
                                                                                        selectedDeptLabel(),
                                                                                        overflow:
                                                                                            TextOverflow.ellipsis,
                                                                                        style: TextStyle(
                                                                                          fontSize:
                                                                                              theme.mobileTexts.b3.fontSize,
                                                                                          fontWeight:
                                                                                              FontWeight.bold,
                                                                                        ),
                                                                                      ),
                                                                                    ),
                                                                                    const Icon(
                                                                                      Icons.keyboard_arrow_down,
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
                                                              ),
                                                            ),
                                                            Visibility(
                                                              visible:
                                                                  isLoading,
                                                              child: Positioned.fill(
                                                                child: Container(
                                                                  decoration: const BoxDecoration(
                                                                    color: Color.fromARGB(
                                                                      61,
                                                                      255,
                                                                      255,
                                                                      255,
                                                                    ),
                                                                  ),
                                                                  child: const Center(
                                                                    child:
                                                                        CircularProgressIndicator(),
                                                                  ),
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
                                            isLoading =
                                                false;
                                          });
                                          nameController
                                              .clear();
                                        });
                                      },
                                    );
                                  },
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.all(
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
          ),
        ),
      ),
    );
  }
}
