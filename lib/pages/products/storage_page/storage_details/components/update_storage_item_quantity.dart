import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_item_history/item_history.dart';
import 'package:stockall/classes/temp_item_history/item_history_event_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_storage_item_history/storage_item_history.dart';
import 'package:stockall/classes/temp_storage_item_history/storage_item_history_event_class.dart';
import 'package:stockall/classes/temp_storage_product/storage_transfer.dart';
import 'package:stockall/classes/temp_storage_product/temp_storage_products.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/product_details/platforms/components/item_comment_widget.dart';
import 'package:stockall/pages/products/product_details/platforms/components/unit_selection_widget.dart';
import 'package:stockall/providers/theme_provider.dart';

void updateStorageItemQuantity({
  required TempStorageProducts storageProduct,
  required BuildContext context,
  required ThemeProvider theme,
  Function()? action,
}) {
  showDialog(
    context: context,
    builder: (firstContext) {
      return StatefulBuilder(
        builder:
            (context, setState) => DialogTemplate(
              theme: theme,
              message: 'Enter Details',
              title:
                  'Update ${storageProduct.getProductUnit().name} Quantity',
              topRightWidget:
                  returnStorageProductProvider(
                        context: context,
                      ).isLoading
                      ? SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color:
                              theme
                                  .lightModeColor
                                  .secColor200,
                        ),
                      )
                      : null,
              action: () {},
              showBottomActionButtons: false,
              widget: StorageQuantityUpdateWidget(
                storageProduct: storageProduct,
              ),
            ),
      );
    },
  ).then((_) {
    // returnStorageProductProvider().toggleGroupUnit(
    //   value: false,
    // );
  });
}

class StorageQuantityUpdateWidget extends StatefulWidget {
  final TempStorageProducts storageProduct;
  const StorageQuantityUpdateWidget({
    super.key,
    required this.storageProduct,
  });

  @override
  State<StorageQuantityUpdateWidget> createState() =>
      _StorageQuantityUpdateWidgetState();
}

class _StorageQuantityUpdateWidgetState
    extends State<StorageQuantityUpdateWidget> {
  final quantityController = TextEditingController();
  final commentController = TextEditingController();
  int currentIndex = 0;
  String? productUuid;
  String? staffUuid;
  bool isSubStaffSelected = false;
  String? departmentUuid;
  String? unitUuid;

  String? _selectedStaffName() {
    if (staffUuid == null) return null;
    if (isSubStaffSelected) {
      final sub =
          returnSubStaffProvider().subStaffsMain
              .where((s) => s.uuid == staffUuid)
              .firstOrNull;
      return sub?.staffName;
    }
    final user =
        returnUserProviderSingle().usersMain
            .where((u) => u.userId == staffUuid)
            .firstOrNull;
    return user?.name;
  }

  List<String> _selectedStaffDepartmentUuids() {
    if (staffUuid == null) return const [];
    if (isSubStaffSelected) {
      final sub =
          returnSubStaffProvider().subStaffsMain
              .where((s) => s.uuid == staffUuid)
              .firstOrNull;
      if (sub == null) return const [];
      return sub.effectiveDepartmentUuids
          .where((u) => u.trim().isNotEmpty)
          .toSet()
          .toList();
    }
    final user =
        returnUserProviderSingle().usersMain
            .where((u) => u.userId == staffUuid)
            .firstOrNull;
    if (user == null) return const [];
    return (user.departmentUuids ?? const [])
        .where((u) => u.trim().isNotEmpty)
        .toSet()
        .toList();
  }

  // Entered quantity in getActualQuantity units (area for 2D).
  double storageActualFromEntered(double quantity) {
    return widget.storageProduct.actualFromUnit(
      widget.storageProduct.getProductUnit(
        unitUuid: unitUuid,
      ),
      quantity,
    );
  }

  double salesActualFromEntered(
    TempProductClass product,
    double quantity,
  ) {
    return product
        .getProductUnit(unitUuid: unitUuid)
        .getQuantityEquivMultiplied(
          index: 1,
          product: product,
          newQuantity: quantity,
        );
  }

  @override
  void initState() {
    super.initState();
    departmentUuid =
        returnDepartmentProvider()
            .currentDepartment()
            ?.uuid;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (returnUserProviderSingle().usersMain.isEmpty) {
        await returnUserProviderSingle().fetchUsersByShop();
        if (mounted) setState(() {});
      }
      if (returnSubStaffProvider().subStaffsMain.isEmpty) {
        await returnSubStaffProvider().getSubStaffs();
        if (mounted) setState(() {});
      }
      if (returnShopProvider()
                  .userShop()
                  ?.manageDepartments ==
              true &&
          returnDepartmentProvider().departments.isEmpty) {
        await returnDepartmentProvider().getDepartments();
        if (mounted) setState(() {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    TempProductClass? product() {
      if (currentIndex == 0 && productUuid != null) {
        return returnData().productListMain
            .where((pro) => pro.uuid == productUuid)
            .firstOrNull;
      } else {
        return null;
      }
    }

    TempStorageProducts? storageP() {
      if (currentIndex == 0 && productUuid != null) {
        return null;
      } else {
        return widget.storageProduct;
      }
    }

    final currentStockDisplay = formatLargeNumberDouble(
      widget.storageProduct
          .getProductUnit()
          .getQuantityEquivDivided(
            index: 4,
            newQuantity:
                widget.storageProduct.getActualQuantity() ??
                0,
          ),
    );
    final primaryUnitLabel =
        widget.storageProduct.getProductUnit().name;
    final manageDepts =
        returnShopProvider()
            .userShop()
            ?.manageDepartments ==
        true;
    final selectedDept =
        departmentUuid == null
            ? null
            : returnDepartmentProvider().departments
                .where((d) => d.uuid == departmentUuid)
                .firstOrNull;

    return SingleChildScrollView(
      child: Column(
        spacing: 8,
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Compact current stock summary banner
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color: theme.lightModeColor.prColor300
                  .withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: theme.lightModeColor.prColor300
                    .withValues(alpha: 0.18),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.inventory_2_outlined,
                  size: 14,
                  color: theme.lightModeColor.prColor300,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.storageProduct.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.grey.shade900,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Colors.grey.shade300,
                    ),
                  ),
                  child: Text(
                    'In Stock: $currentStockDisplay $primaryUnitLabel',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color:
                          theme.lightModeColor.prColor300,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Segmented mode selector
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.grey.shade200,
              ),
            ),
            child: Row(
              spacing: 4,
              children: [
                ToggleButton(
                  theme: theme,
                  currentIndex: currentIndex,
                  myIndex: 0,
                  title: 'Stock-In',
                  icon: Icons.south_west_rounded,
                  action: () {
                    setState(() {
                      currentIndex = 0;
                      productUuid = null;
                      staffUuid = null;
                      isSubStaffSelected = false;
                      unitUuid = null;
                    });
                  },
                ),
                ToggleButton(
                  theme: theme,
                  currentIndex: currentIndex,
                  myIndex: 1,
                  title: 'Stock-Out',
                  icon: Icons.north_east_rounded,
                  action: () {
                    setState(() {
                      currentIndex = 1;
                      productUuid = null;
                      staffUuid = null;
                      isSubStaffSelected = false;
                      unitUuid = null;
                      quantityController.text = '0';
                    });
                  },
                ),
                ToggleButton(
                  theme: theme,
                  currentIndex: currentIndex,
                  myIndex: 2,
                  title: 'Set Stock',
                  icon: Icons.tune_rounded,
                  action: () {
                    setState(() {
                      currentIndex = 2;
                      productUuid = null;
                      staffUuid = null;
                      isSubStaffSelected = false;
                      unitUuid = null;
                    });
                  },
                ),
              ],
            ),
          ),
          UnitSelectionWidget(
            material: null,
            productionItem: null,
            product: product(),
            storageProduct: storageP(),
            setUnitUuid: (uuid) {
              setState(() {
                unitUuid = uuid;
              });
            },
            theme: theme,
            unitUuid: unitUuid,
          ),

          EditCartTextField(
            title: 'Quantity',
            hint:
                'Enter ${(product() != null ? product()!.getProductUnit(unitUuid: unitUuid) : widget.storageProduct.getProductUnit(unitUuid: unitUuid)).name} Quantity',
            controller: quantityController,
            theme: theme,
            showTitle: false,
            onChanged: (value) {
              final entered =
                  double.tryParse(
                    quantityController.text.replaceAll(
                      ',',
                      '',
                    ),
                  ) ??
                  0;
              if (currentIndex == 0 &&
                  productUuid != null) {
                var tempProducts = returnData()
                    .productListMain
                    .where(
                      (pro) => pro.uuid == productUuid,
                    );
                if (tempProducts.isNotEmpty) {
                  var pro = tempProducts.first;
                  if (salesActualFromEntered(pro, entered) >
                      (pro.getActualQuantity() ?? 0)) {
                    quantityController.text = '0';
                  }
                }
              } else if (currentIndex == 1) {
                if (storageActualFromEntered(entered) >
                    (widget.storageProduct
                            .getActualQuantity() ??
                        0)) {
                  quantityController.text = '0';
                }
              }
            },
          ),
          Visibility(
            visible: currentIndex != 2,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Colors.grey.shade200,
                ),
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  Text(
                    'Assignment & Routing (Optional)',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      SelectProductButton(
                        icon:
                            returnData().productListMain
                                    .where(
                                      (product) =>
                                          product.uuid ==
                                          productUuid,
                                    )
                                    .isNotEmpty
                                ? Icons.clear
                                : Icons.add,
                        isBold:
                            returnData().productListMain
                                .where(
                                  (product) =>
                                      product.uuid ==
                                      productUuid,
                                )
                                .isNotEmpty,
                        theme: theme,
                        title:
                            returnData().productListMain
                                    .where(
                                      (product) =>
                                          product.uuid ==
                                          productUuid,
                                    )
                                    .isNotEmpty
                                ? cutLongText(
                                  returnData()
                                      .productListMain
                                      .where(
                                        (product) =>
                                            product.uuid ==
                                            productUuid,
                                      )
                                      .first
                                      .name,
                                  10,
                                )
                                : 'Product',
                        action: () {
                          returnData().productListMain
                                  .where(
                                    (product) =>
                                        product.uuid ==
                                        productUuid,
                                  )
                                  .isNotEmpty
                              ? setState(() {
                                productUuid = null;
                              })
                              : showDialog(
                                context: context,
                                builder: (productContext) {
                                  return DialogTemplate(
                                    theme: theme,
                                    message:
                                        'Choose from the List of Products below',
                                    title:
                                        'Select Products',
                                    action: () {},
                                    showBottomActionButtons:
                                        false,
                                    widget: SizedBox(
                                      height:
                                          screenHeight(
                                            context,
                                          ) -
                                          250,
                                      child: Builder(
                                        builder: (context) {
                                          if (returnData()
                                              .productListMain
                                              .where(
                                                (pro) =>
                                                    pro.storageUuid ==
                                                    widget
                                                        .storageProduct
                                                        .uuid,
                                              )
                                              .isEmpty) {
                                            return EmptyWidgetDisplayOnly(
                                              title:
                                                  'No Items',
                                              subText:
                                                  'You have not created any Items',
                                              theme: theme,
                                              height: 30,
                                              icon:
                                                  Icons
                                                      .clear,
                                            );
                                          } else {
                                            return Column(
                                              spacing: 5,
                                              children:
                                                  returnData()
                                                      .productListMain
                                                      .where(
                                                        (
                                                          pro,
                                                        ) =>
                                                            pro.storageUuid ==
                                                            widget.storageProduct.uuid,
                                                      )
                                                      .map(
                                                        (
                                                          product,
                                                        ) => InkWell(
                                                          mouseCursor:
                                                              SystemMouseCursors.click,
                                                          onTap: () {
                                                            if (!storageCanManage(
                                                              widget.storageProduct,
                                                              product,
                                                            )) {
                                                              showDimensionMismatchAlert(
                                                                context:
                                                                    productContext,
                                                                theme:
                                                                    theme,
                                                              );
                                                              return;
                                                            }
                                                            setState(
                                                              () {
                                                                if (productUuid ==
                                                                    product.uuid) {
                                                                  productUuid =
                                                                      null;
                                                                } else {
                                                                  productUuid =
                                                                      product.uuid;
                                                                }
                                                              },
                                                            );
                                                            Navigator.of(
                                                              productContext,
                                                            ).pop();
                                                          },
                                                          child: Padding(
                                                            padding: EdgeInsetsGeometry.symmetric(
                                                              vertical:
                                                                  15,
                                                              horizontal:
                                                                  10,
                                                            ),
                                                            child: Row(
                                                              mainAxisAlignment:
                                                                  MainAxisAlignment.spaceBetween,
                                                              spacing:
                                                                  5,
                                                              children: [
                                                                Expanded(
                                                                  child: Row(
                                                                    spacing:
                                                                        5,
                                                                    children: [
                                                                      Icon(
                                                                        size:
                                                                            14,
                                                                        color:
                                                                            theme.lightModeColor.prColor300,
                                                                        Icons.width_normal_rounded,
                                                                      ),
                                                                      Expanded(
                                                                        child: Text(
                                                                          style: TextStyle(
                                                                            fontSize:
                                                                                theme.mobileTexts.b3.fontSize,
                                                                            fontWeight:
                                                                                FontWeight.bold,
                                                                          ),
                                                                          product.name,
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                                DimensionMismatchLabel(
                                                                  storageProduct:
                                                                      widget.storageProduct,
                                                                  product:
                                                                      product,
                                                                  theme:
                                                                      theme,
                                                                ),
                                                                Visibility(
                                                                  visible:
                                                                      product.departmentName !=
                                                                      null,
                                                                  child: Padding(
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal:
                                                                          5.0,
                                                                    ),
                                                                    child: Text(
                                                                      style: TextStyle(
                                                                        fontSize:
                                                                            theme.mobileTexts.b4.fontSize,
                                                                        fontWeight:
                                                                            FontWeight.normal,
                                                                        color:
                                                                            product.departmentName !=
                                                                                    null
                                                                                ? theme.lightModeColor.secColor200
                                                                                : Colors.grey,
                                                                      ),
                                                                      cutLongText(
                                                                        product.departmentName ??
                                                                            'Not Set',
                                                                        20,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                                Icon(
                                                                  size:
                                                                      16,
                                                                  color:
                                                                      Colors.grey,
                                                                  productUuid ==
                                                                          product.uuid
                                                                      ? Icons.check
                                                                      : Icons.add,
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      )
                                                      .toList(),
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  );
                                },
                              ).then((_) {
                                if (currentIndex == 0 &&
                                    productUuid != null) {
                                  var tempProducts =
                                      returnData()
                                          .productListMain
                                          .where(
                                            (pro) =>
                                                pro.uuid ==
                                                productUuid,
                                          );
                                  if (tempProducts
                                      .isNotEmpty) {
                                    var pro =
                                        tempProducts.first;
                                    if (!returnStorageProductProvider()
                                        .isGroupUnit) {
                                      if ((pro.getActualQuantity() ??
                                              0) <
                                          (double.tryParse(
                                                (quantityController
                                                    .text
                                                    .replaceAll(
                                                      ',',
                                                      '',
                                                    )),
                                              ) ??
                                              0)) {
                                        setState(() {
                                          quantityController
                                              .text = '';
                                        });
                                      }
                                    } else {
                                      if ((pro
                                                  .getActualQuantity() ??
                                              0) <
                                          (((double.tryParse(
                                                    (quantityController
                                                        .text
                                                        .replaceAll(
                                                          ',',
                                                          '',
                                                        )),
                                                  )) ??
                                                  0) *
                                              (widget
                                                      .storageProduct
                                                      .qttyPerGroup ??
                                                  0))) {
                                        setState(() {
                                          quantityController
                                              .text = '';
                                        });
                                      }
                                    }
                                  }
                                }
                              });
                        },
                      ),
                      SelectProductButton(
                        icon:
                            _selectedStaffName() != null
                                ? Icons.clear
                                : Icons.add,
                        isBold:
                            _selectedStaffName() != null,
                        theme: theme,
                        title:
                            _selectedStaffName() != null
                                ? cutLongText(
                                  _selectedStaffName()!,
                                  10,
                                )
                                : 'Staff',
                        action: () {
                          _selectedStaffName() != null
                              ? setState(() {
                                staffUuid = null;
                                isSubStaffSelected = false;
                              })
                              : showDialog(
                                context: context,
                                builder: (userContext) {
                                  int staffTabIndex =
                                      isSubStaffSelected
                                          ? 1
                                          : 0;
                                  return StatefulBuilder(
                                    builder: (
                                      dialogContext,
                                      setDialogState,
                                    ) {
                                      final realStaffs =
                                          returnUserProviderSingle()
                                              .usersMain;
                                      final subStaffs =
                                          returnSubStaffProvider(
                                            context:
                                                dialogContext,
                                          ).storageSubStaffs();
                                      return DialogTemplate(
                                        theme: theme,
                                        message:
                                            'Choose from the List of Staffs below',
                                        title:
                                            'Select Staff',
                                        action: () {},
                                        showBottomActionButtons:
                                            false,
                                        widget: ConstrainedBox(
                                          constraints:
                                              BoxConstraints(
                                                maxWidth:
                                                    600,
                                                maxHeight:
                                                    screenHeight(
                                                      context,
                                                    ) -
                                                    250,
                                              ),
                                          child: Column(
                                            spacing: 10,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.all(
                                                      3,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color:
                                                      Colors
                                                          .grey
                                                          .shade100,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        8,
                                                      ),
                                                  border: Border.all(
                                                    color:
                                                        Colors.grey.shade200,
                                                  ),
                                                ),
                                                child: Row(
                                                  spacing:
                                                      4,
                                                  children: [
                                                    ToggleButton(
                                                      theme:
                                                          theme,
                                                      currentIndex:
                                                          staffTabIndex,
                                                      myIndex:
                                                          0,
                                                      title:
                                                          'Real Staffs',
                                                      icon:
                                                          Icons.verified_user_outlined,
                                                      action: () {
                                                        returnUserProviderSingle().fetchUsersByShop();
                                                        setDialogState(() {
                                                          staffTabIndex =
                                                              0;
                                                        });
                                                      },
                                                    ),
                                                    ToggleButton(
                                                      theme:
                                                          theme,
                                                      currentIndex:
                                                          staffTabIndex,
                                                      myIndex:
                                                          1,
                                                      title:
                                                          'Sub Staffs',
                                                      icon:
                                                          Icons.people_outline_rounded,
                                                      action: () {
                                                        returnSubStaffProvider().getSubStaffs();
                                                        setDialogState(() {
                                                          staffTabIndex =
                                                              1;
                                                        });
                                                      },
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Expanded(
                                                child: Builder(
                                                  builder: (
                                                    context,
                                                  ) {
                                                    if (staffTabIndex ==
                                                        0) {
                                                      if (realStaffs
                                                          .isEmpty) {
                                                        return EmptyWidgetDisplayOnly(
                                                          title:
                                                              'No Real Staffs',
                                                          subText:
                                                              'You have not created any Staffs',
                                                          theme:
                                                              theme,
                                                          height:
                                                              30,
                                                          icon:
                                                              Icons.clear,
                                                        );
                                                      }
                                                      return RefreshIndicator(
                                                        onRefresh: () {
                                                          return returnUserProviderSingle().fetchUsersByShop();
                                                        },
                                                        child: SingleChildScrollView(
                                                          child: Column(
                                                            children:
                                                                realStaffs
                                                                    .map(
                                                                      (
                                                                        user,
                                                                      ) => InkWell(
                                                                        mouseCursor:
                                                                            SystemMouseCursors.click,
                                                                        onTap: () {
                                                                          setState(
                                                                            () {
                                                                              if (!isSubStaffSelected &&
                                                                                  staffUuid ==
                                                                                      user.userId) {
                                                                                staffUuid =
                                                                                    null;
                                                                              } else {
                                                                                staffUuid =
                                                                                    user.userId;
                                                                                isSubStaffSelected =
                                                                                    false;
                                                                              }
                                                                            },
                                                                          );
                                                                          Navigator.of(
                                                                            userContext,
                                                                          ).pop();
                                                                        },
                                                                        child: Padding(
                                                                          padding: const EdgeInsets.symmetric(
                                                                            vertical:
                                                                                10,
                                                                            horizontal:
                                                                                10,
                                                                          ),
                                                                          child: Row(
                                                                            mainAxisAlignment:
                                                                                MainAxisAlignment.spaceBetween,
                                                                            spacing:
                                                                                5,
                                                                            children: [
                                                                              Expanded(
                                                                                child: Row(
                                                                                  spacing:
                                                                                      10,
                                                                                  children: [
                                                                                    Icon(
                                                                                      size:
                                                                                          14,
                                                                                      color:
                                                                                          theme.lightModeColor.prColor300,
                                                                                      Icons.person_outline_rounded,
                                                                                    ),
                                                                                    Expanded(
                                                                                      child: Text(
                                                                                        style: TextStyle(
                                                                                          fontSize:
                                                                                              theme.mobileTexts.b4.fontSize,
                                                                                          fontWeight:
                                                                                              FontWeight.bold,
                                                                                        ),
                                                                                        user.name,
                                                                                      ),
                                                                                    ),
                                                                                  ],
                                                                                ),
                                                                              ),
                                                                              Icon(
                                                                                size:
                                                                                    16,
                                                                                color:
                                                                                    Colors.grey,
                                                                                !isSubStaffSelected &&
                                                                                        staffUuid ==
                                                                                            user.userId
                                                                                    ? Icons.check
                                                                                    : Icons.add,
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    )
                                                                    .toList(),
                                                          ),
                                                        ),
                                                      );
                                                    } else {
                                                      if (subStaffs
                                                          .isEmpty) {
                                                        return EmptyWidgetDisplayOnly(
                                                          title:
                                                              'No Sub Staffs',
                                                          subText:
                                                              'No Sub Staffs have Storage turned on.',
                                                          theme:
                                                              theme,
                                                          height:
                                                              30,
                                                          icon:
                                                              Icons.clear,
                                                        );
                                                      }
                                                      return RefreshIndicator(
                                                        onRefresh: () {
                                                          return returnSubStaffProvider().getSubStaffs();
                                                        },
                                                        child: SingleChildScrollView(
                                                          child: Column(
                                                            children:
                                                                subStaffs
                                                                    .map(
                                                                      (
                                                                        subStaff,
                                                                      ) => InkWell(
                                                                        mouseCursor:
                                                                            SystemMouseCursors.click,
                                                                        onTap: () {
                                                                          setState(
                                                                            () {
                                                                              if (isSubStaffSelected &&
                                                                                  staffUuid ==
                                                                                      subStaff.uuid) {
                                                                                staffUuid =
                                                                                    null;
                                                                                isSubStaffSelected =
                                                                                    false;
                                                                              } else {
                                                                                staffUuid =
                                                                                    subStaff.uuid;
                                                                                isSubStaffSelected =
                                                                                    true;
                                                                              }
                                                                            },
                                                                          );
                                                                          Navigator.of(
                                                                            userContext,
                                                                          ).pop();
                                                                        },
                                                                        child: Padding(
                                                                          padding: const EdgeInsets.symmetric(
                                                                            vertical:
                                                                                10,
                                                                            horizontal:
                                                                                10,
                                                                          ),
                                                                          child: Row(
                                                                            mainAxisAlignment:
                                                                                MainAxisAlignment.spaceBetween,
                                                                            spacing:
                                                                                5,
                                                                            children: [
                                                                              Expanded(
                                                                                child: Row(
                                                                                  spacing:
                                                                                      10,
                                                                                  children: [
                                                                                    Icon(
                                                                                      size:
                                                                                          14,
                                                                                      color:
                                                                                          theme.lightModeColor.secColor200,
                                                                                      Icons.person,
                                                                                    ),
                                                                                    Expanded(
                                                                                      child: Text(
                                                                                        style: TextStyle(
                                                                                          fontSize:
                                                                                              theme.mobileTexts.b4.fontSize,
                                                                                          fontWeight:
                                                                                              FontWeight.bold,
                                                                                        ),
                                                                                        subStaff.staffName ??
                                                                                            'Sub Staff',
                                                                                      ),
                                                                                    ),
                                                                                  ],
                                                                                ),
                                                                              ),
                                                                              Icon(
                                                                                size:
                                                                                    16,
                                                                                color:
                                                                                    Colors.grey,
                                                                                isSubStaffSelected &&
                                                                                        staffUuid ==
                                                                                            subStaff.uuid
                                                                                    ? Icons.check
                                                                                    : Icons.add,
                                                                              ),
                                                                            ],
                                                                          ),
                                                                        ),
                                                                      ),
                                                                    )
                                                                    .toList(),
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  },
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
                      ),
                      if (manageDepts)
                        SelectProductButton(
                          icon:
                              selectedDept != null
                                  ? Icons.clear
                                  : Icons.business_outlined,
                          isBold: selectedDept != null,
                          theme: theme,
                          title:
                              selectedDept?.name ??
                              'Select Department',
                          action: () {
                            if (selectedDept != null) {
                              setState(() {
                                departmentUuid = null;
                              });
                              return;
                            }
                            showDialog(
                              context: context,
                              builder: (deptCtx) {
                                final depts =
                                    returnDepartmentProvider()
                                        .departments;
                                return DialogTemplate(
                                  showBottomActionButtons:
                                      false,
                                  theme: theme,
                                  message:
                                      'Select the department for this stock movement.',
                                  title:
                                      'Select Department',
                                  action: () {},
                                  widget:
                                      depts.isEmpty
                                          ? Padding(
                                            padding:
                                                const EdgeInsets.symmetric(
                                                  vertical:
                                                      16,
                                                ),
                                            child: Text(
                                              'No departments available.',
                                              style: TextStyle(
                                                fontSize:
                                                    12,
                                                color:
                                                    Colors
                                                        .grey
                                                        .shade600,
                                              ),
                                            ),
                                          )
                                          : Column(
                                            mainAxisSize:
                                                MainAxisSize
                                                    .min,
                                            children:
                                                depts
                                                    .map(
                                                      (
                                                        dept,
                                                      ) => InkWell(
                                                        mouseCursor:
                                                            SystemMouseCursors.click,
                                                        borderRadius: BorderRadius.circular(
                                                          6,
                                                        ),
                                                        onTap: () {
                                                          setState(
                                                            () {
                                                              departmentUuid =
                                                                  dept.uuid;
                                                            },
                                                          );
                                                          Navigator.of(
                                                            deptCtx,
                                                          ).pop();
                                                        },
                                                        child: Container(
                                                          padding: const EdgeInsets.symmetric(
                                                            horizontal:
                                                                10,
                                                            vertical:
                                                                10,
                                                          ),
                                                          decoration: BoxDecoration(
                                                            border: Border(
                                                              bottom: BorderSide(
                                                                color:
                                                                    Colors.grey.shade200,
                                                              ),
                                                            ),
                                                          ),
                                                          child: Row(
                                                            mainAxisAlignment:
                                                                MainAxisAlignment.spaceBetween,
                                                            children: [
                                                              Expanded(
                                                                child: Text(
                                                                  dept.name,
                                                                  style: const TextStyle(
                                                                    fontSize:
                                                                        12,
                                                                    fontWeight:
                                                                        FontWeight.w600,
                                                                  ),
                                                                ),
                                                              ),
                                                              Icon(
                                                                departmentUuid ==
                                                                        dept.uuid
                                                                    ? Icons.check
                                                                    : Icons.add,
                                                                size:
                                                                    16,
                                                                color:
                                                                    departmentUuid ==
                                                                            dept.uuid
                                                                        ? theme.lightModeColor.prColor300
                                                                        : Colors.grey,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    )
                                                    .toList(),
                                          ),
                                );
                              },
                            );
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          ItemCommentWidget(
            commentController: commentController,
          ),
          SizedBox(height: 10),
          Row(
            spacing: 15,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: Ink(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: Colors.grey.shade200,
                  ),
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () {
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),

                      child: Center(
                        child: Text(
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                          'Cancel',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Ink(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color:
                        theme.lightModeColor.errorColor200,
                  ),
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () {
                      if (quantityController
                          .text
                          .isNotEmpty) {
                        if (currentIndex != 2 &&
                            manageDepts &&
                            departmentUuid == null &&
                            _selectedStaffDepartmentUuids()
                                    .length >=
                                2) {
                          showDialog(
                            context: context,
                            builder: (errorContext) {
                              return InfoAlert(
                                theme: theme,
                                message:
                                    'The selected staff belongs to multiple departments. Please select a department for this transaction and try again.',
                                title:
                                    'Department Required',
                              );
                            },
                          );
                          return;
                        }
                        showDialog(
                          context: context,
                          builder: (actionContext) {
                            return ConfirmationAlert(
                              theme: theme,
                              message:
                                  'You are about to ${quantityController.text.isEmpty || quantityController.text == '0' ? 'Clear' : 'Update'} the quantity of This item in Storage. Are you sure you want to proceed?',
                              title:
                                  '${quantityController.text.isEmpty || quantityController.text == '0' ? 'Clear' : 'Update'} Stock',
                              action: () async {
                                TempStorageProducts
                                newProduct =
                                    widget.storageProduct
                                        .copyWith();

                                Navigator.of(
                                  actionContext,
                                ).pop();

                                double enteredQuantity =
                                    (double.tryParse(
                                          quantityController
                                              .text
                                              .replaceAll(
                                                ',',
                                                '',
                                              ),
                                        ) ??
                                        0);

                                var prs = returnData()
                                    .productListMain
                                    .where((pr) {
                                      return pr.storageUuid ==
                                              widget
                                                  .storageProduct
                                                  .uuid &&
                                          pr.uuid ==
                                              productUuid;
                                    });
                                final originalProduct =
                                    prs.isNotEmpty
                                        ? prs.first
                                        : null;

                                // Amount in getActualQuantity units
                                // (area for 2D items): in the sales
                                // item's unit for Stock-In from an
                                // item, otherwise in a storage unit.
                                final actualAmount =
                                    currentIndex == 0 &&
                                            originalProduct !=
                                                null
                                        ? salesActualFromEntered(
                                          originalProduct,
                                          enteredQuantity,
                                        )
                                        : storageActualFromEntered(
                                          enteredQuantity,
                                        );

                                final StorageTransferResult
                                transfer;
                                try {
                                  transfer = computeStorageTransfer(
                                    mode:
                                        currentIndex == 0
                                            ? StorageTransferMode
                                                .stockIn
                                            : currentIndex ==
                                                1
                                            ? StorageTransferMode
                                                .stockOut
                                            : StorageTransferMode
                                                .update,
                                    storage:
                                        widget
                                            .storageProduct,
                                    sales:
                                        currentIndex == 2
                                            ? null
                                            : originalProduct,
                                    actualAmount:
                                        actualAmount,
                                  );
                                } on StorageTypeMismatch {
                                  showDimensionMismatchAlert(
                                    context: context,
                                    theme: theme,
                                  );
                                  return;
                                }

                                returnStorageProductProvider()
                                    .toggleIsLoading(true);

                                // Stored quantities are sheet counts
                                // for 2D items.
                                newProduct.quantity =
                                    transfer
                                        .storageQuantity;
                                final double qttyChange =
                                    transfer.storageChange;

                                // Old/new values in getActualQuantity
                                // units, for the history texts.
                                final storageOldQty =
                                    widget.storageProduct
                                        .getActualQuantity() ??
                                    0;
                                final double
                                storageNewQuantity =
                                    newProduct
                                        .getActualQuantity() ??
                                    0;

                                final salesOldQuantity =
                                    originalProduct
                                        ?.getActualQuantity() ??
                                    0;

                                final newPr =
                                    originalProduct
                                        ?.copyWith();
                                if (transfer
                                        .salesQuantity !=
                                    null) {
                                  newPr?.quantity =
                                      transfer
                                          .salesQuantity;
                                }
                                final salesNewQuantity =
                                    newPr
                                        ?.getActualQuantity() ??
                                    0;

                                if ((currentIndex != 2) &&
                                    newPr != null) {
                                  ItemHistory
                                  itemHistory = ItemHistory(
                                    event:
                                        (currentIndex == 1)
                                            ? ItemHistoryEventClass
                                                .transferedIn
                                            : ItemHistoryEventClass
                                                .transferedOut,
                                    isManaged:
                                        newPr.isManaged,
                                    source:
                                        (currentIndex == 1)
                                            ? ItemHistoryEventClass
                                                .storageSource
                                            : ItemHistoryEventClass
                                                .productSource,
                                    destination:
                                        (currentIndex == 1)
                                            ? ItemHistoryEventClass
                                                .productDestination
                                            : ItemHistoryEventClass
                                                .storageDestination,
                                    shopId: shopId(),
                                    isIncreased:
                                        salesNewQuantity >
                                        salesOldQuantity,
                                    oldValue: formatLargeNumberDouble(
                                      newPr
                                          .getProductUnit()
                                          .getQuantityEquivDivided(
                                            index: 1,
                                            newQuantity:
                                                salesOldQuantity,
                                          ),
                                    ),
                                    desc:
                                        'Item ${(salesNewQuantity > salesOldQuantity) ? "Received From" : 'Returned To'} Storage',
                                    title:
                                        'Item ${(salesNewQuantity > salesOldQuantity) ? "Received From" : 'Returned To'} Storage.',
                                    quantityChange: newPr
                                        .getProductUnit(
                                          unitUuid:
                                              product() !=
                                                      null
                                                  ? unitUuid
                                                  : null,
                                        )
                                        .getQuantityEquivDivided(
                                          index: 1,
                                          newQuantity:
                                              salesNewQuantity -
                                              salesOldQuantity,
                                        ),
                                    newValue: formatLargeNumberDouble(
                                      newPr
                                          .getProductUnit()
                                          .getQuantityEquivDivided(
                                            index: 1,
                                            newQuantity:
                                                salesNewQuantity,
                                          ),
                                    ),
                                    primaryUnit:
                                        newPr
                                            .getProductUnit()
                                            .name,
                                    unit: formatHistoryUnit(
                                      selectedUnit:
                                          product() == null
                                              ? newPr
                                                  .getProductUnit()
                                                  .name
                                              : newPr
                                                  .getProductUnit(
                                                    unitUuid:
                                                        unitUuid,
                                                  )
                                                  .name,
                                      primaryUnit:
                                          newPr
                                              .getProductUnit()
                                              .name,
                                      primaryQuantity:
                                          (newPr.getProductUnit().getQuantityEquivDivided(
                                                    index:
                                                        1,
                                                    newQuantity:
                                                        salesNewQuantity,
                                                  ) -
                                                  newPr.getProductUnit().getQuantityEquivDivided(
                                                    index:
                                                        1,
                                                    newQuantity:
                                                        salesOldQuantity,
                                                  ))
                                              .abs(),
                                    ),
                                  );
                                  await returnData().updateProduct(
                                    itemHistory:
                                        itemHistory,
                                    includeQuantity: false,
                                    isIncrement:
                                        salesNewQuantity >
                                        salesOldQuantity,
                                    isQuantityUpdate: true,
                                    // Stored units (sheets for 2D).
                                    quantityChange:
                                        transfer
                                            .salesChange ??
                                        0,
                                    product: newPr,
                                  );
                                }
                                final staffDeptUuids =
                                    _selectedStaffDepartmentUuids();
                                final autoStaffDeptUuid =
                                    currentIndex != 2 &&
                                            staffDeptUuids
                                                    .length ==
                                                1
                                        ? staffDeptUuids
                                            .first
                                        : null;
                                final targetDeptUuid =
                                    departmentUuid ??
                                    autoStaffDeptUuid ??
                                    newPr?.departmentUuid;
                                var depts =
                                    returnDepartmentProvider()
                                        .departments
                                        .where(
                                          (dept) =>
                                              dept.uuid ==
                                              targetDeptUuid,
                                        );

                                DepartmentClass?
                                department =
                                    depts.isNotEmpty
                                        ? depts.first
                                        : null;
                                TempUserClass? user;
                                TempSubStaff?
                                selectedSubStaff;
                                if (isSubStaffSelected) {
                                  final subTemp =
                                      returnSubStaffProvider()
                                          .subStaffsMain
                                          .where(
                                            (s) =>
                                                s.uuid ==
                                                staffUuid,
                                          );
                                  selectedSubStaff =
                                      subTemp.isNotEmpty
                                          ? subTemp.first
                                          : null;
                                } else {
                                  final usersTemp =
                                      returnUserProviderSingle()
                                          .usersMain
                                          .where(
                                            (user) =>
                                                user.userId ==
                                                staffUuid,
                                          );
                                  user =
                                      usersTemp.isNotEmpty
                                          ? usersTemp.first
                                          : null;
                                }
                                final resolvedSalesStaffUuid =
                                    isSubStaffSelected
                                        ? selectedSubStaff
                                            ?.uuid
                                        : user?.userId;
                                final resolvedSalesStaffName =
                                    isSubStaffSelected
                                        ? selectedSubStaff
                                            ?.staffName
                                        : user?.name;
                                String desc() {
                                  if (commentController
                                      .text
                                      .isNotEmpty) {
                                    return commentController
                                        .text
                                        .trim();
                                  } else {
                                    if (currentIndex == 0) {
                                      if (productUuid ==
                                          null) {
                                        return 'Stock In';
                                      } else {
                                        return 'Item Returned';
                                      }
                                    } else if (currentIndex ==
                                        1) {
                                      return 'Stock Out';
                                    } else {
                                      return 'Stock Updated';
                                    }
                                  }
                                }

                                String title() {
                                  if (currentIndex == 0 &&
                                      productUuid != null) {
                                    return 'Return Item';
                                  } else if (currentIndex ==
                                          0 &&
                                      productUuid == null) {
                                    return 'Stock In';
                                  } else if (currentIndex ==
                                      1) {
                                    return 'Stock Out';
                                  } else {
                                    return 'Stock Updated';
                                  }
                                }

                                String event() {
                                  if (currentIndex == 0 &&
                                      productUuid != null) {
                                    return StorageItemHistoryEventClass
                                        .returnEvent;
                                  } else if (currentIndex ==
                                          0 &&
                                      productUuid == null) {
                                    return StorageItemHistoryEventClass
                                        .stockIn;
                                  } else if (currentIndex ==
                                      1) {
                                    return StorageItemHistoryEventClass
                                        .stockOut;
                                  } else {
                                    return storageNewQuantity >
                                            storageOldQty
                                        ? StorageItemHistoryEventClass
                                            .quantityUpdatedIncrease
                                        : StorageItemHistoryEventClass
                                            .quantityUpdatedDecrease;
                                  }
                                }

                                String source() {
                                  if (currentIndex == 0 &&
                                      productUuid != null) {
                                    return StorageItemHistoryEventClass
                                        .productSource;
                                  } else if (currentIndex ==
                                          0 &&
                                      productUuid == null) {
                                    return StorageItemHistoryEventClass
                                        .manualSource;
                                  } else if (currentIndex ==
                                      1) {
                                    return StorageItemHistoryEventClass
                                        .storageSource;
                                  } else {
                                    return StorageItemHistoryEventClass
                                        .storageSource;
                                  }
                                }

                                String destination() {
                                  if (currentIndex == 0 &&
                                      productUuid != null) {
                                    return StorageItemHistoryEventClass
                                        .storageDestination;
                                  } else if (currentIndex ==
                                          0 &&
                                      productUuid == null) {
                                    return StorageItemHistoryEventClass
                                        .storageDestination;
                                  } else if (currentIndex ==
                                      1) {
                                    if (productUuid !=
                                        null) {
                                      return StorageItemHistoryEventClass
                                          .productDestination;
                                    } else if (department !=
                                        null) {
                                      return StorageItemHistoryEventClass
                                          .departmentDestination;
                                    } else {
                                      return StorageItemHistoryEventClass
                                          .manualDestination;
                                    }
                                  } else {
                                    return StorageItemHistoryEventClass
                                        .adjustmentDestination;
                                  }
                                }

                                var storageItemHistory = StorageItemHistory(
                                  event: event(),
                                  source: source(),
                                  destination:
                                      destination(),
                                  shopId: shopId(),
                                  title: title(),
                                  createdAt: DateTime.now(),
                                  salesDepartmentName:
                                      department?.name,
                                  salesDepartmentUuid:
                                      department?.uuid,
                                  storageItemName:
                                      widget
                                          .storageProduct
                                          .name,
                                  storageItemUuid:
                                      widget
                                          .storageProduct
                                          .uuid,
                                  storageStaffId:
                                      currentUser().userId,
                                  storageStaffName:
                                      currentUser().name,
                                  salesStaffUuid:
                                      resolvedSalesStaffUuid,
                                  salesStaffName:
                                      resolvedSalesStaffName,
                                  storageItemOldValue:
                                      formatLargeNumberDouble(
                                        widget
                                            .storageProduct
                                            .getProductUnit()
                                            .getQuantityEquivDivided(
                                              index: 4,
                                              newQuantity:
                                                  storageOldQty,
                                            ),
                                      ),
                                  storageItemNewValue:
                                      formatLargeNumberDouble(
                                        widget
                                            .storageProduct
                                            .getProductUnit()
                                            .getQuantityEquivDivided(
                                              index: 4,
                                              newQuantity:
                                                  storageNewQuantity,
                                            ),
                                      ),
                                  uuid: uuidGen(),
                                  salesItemOldValue:
                                      productUuid == null ||
                                              newPr == null
                                          ? null
                                          : formatLargeNumberDouble(
                                            newPr
                                                .getProductUnit()
                                                .getQuantityEquivDivided(
                                                  index: 1,
                                                  newQuantity:
                                                      salesOldQuantity,
                                                ),
                                          ),
                                  salesItemNewValue:
                                      productUuid == null ||
                                              newPr == null
                                          ? null
                                          : formatLargeNumberDouble(
                                            newPr
                                                .getProductUnit()
                                                .getQuantityEquivDivided(
                                                  index: 1,
                                                  newQuantity:
                                                      salesNewQuantity,
                                                ),
                                          ),
                                  salesItemUuid:
                                      productUuid,
                                  salesItemName:
                                      newPr?.name,
                                  quantityChange: widget
                                      .storageProduct
                                      .getProductUnit(
                                        unitUuid:
                                            product() ==
                                                    null
                                                ? unitUuid
                                                : null,
                                      )
                                      .getQuantityEquivDivided(
                                        index: 4,
                                        newQuantity:
                                            (storageNewQuantity -
                                                storageOldQty),
                                      ),
                                  isIncreased:
                                      storageNewQuantity >
                                      storageOldQty,
                                  desc: desc(),
                                  salesPrimaryUnit:
                                      newPr
                                          ?.getProductUnit()
                                          .name,
                                  salesUnit:
                                      product() == null
                                          ? newPr
                                              ?.getProductUnit()
                                              .name
                                          : newPr
                                              ?.getProductUnit(
                                                unitUuid:
                                                    unitUuid,
                                              )
                                              .name,
                                  storagePrimaryUnit:
                                      widget.storageProduct
                                          .getProductUnit()
                                          .name,
                                  storageUnit: formatHistoryUnit(
                                    selectedUnit:
                                        product() == null
                                            ? widget
                                                .storageProduct
                                                .getProductUnit(
                                                  unitUuid:
                                                      unitUuid,
                                                )
                                                .name
                                            : widget
                                                .storageProduct
                                                .getProductUnit()
                                                .name,
                                    primaryUnit:
                                        widget
                                            .storageProduct
                                            .getProductUnit()
                                            .name,
                                    primaryQuantity:
                                        (storageNewQuantity -
                                                storageOldQty)
                                            .abs(),
                                  ),
                                );

                                var res = await returnStorageProductProvider()
                                    .updateProduct(
                                      product: newProduct,
                                      isQuantityUpdate:
                                          true,
                                      quantityChange:
                                          qttyChange,
                                      isIncrement:
                                          storageOldQty <
                                          storageNewQuantity,
                                      storageItemHistory:
                                          storageItemHistory,
                                    );

                                returnStorageProductProvider()
                                    .toggleIsLoading(false);
                                if (res == 0) {
                                  showDialog(
                                    // ignore: use_build_context_synchronously
                                    context: context,
                                    builder: (
                                      errorContext,
                                    ) {
                                      return InfoAlert(
                                        theme: theme,
                                        message:
                                            'An Error occoured while updating Your Stock. Please Try Again.',
                                        title:
                                            'An Error Occoured.',
                                      );
                                    },
                                  );
                                } else {
                                  Navigator.of(
                                    context,
                                  ).pop();
                                }
                              },
                            );
                          },
                        );
                      }
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),

                      child: Center(
                        child: Text(
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          'Proceed',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SelectProductButton extends StatelessWidget {
  const SelectProductButton({
    super.key,
    required this.theme,
    required this.title,
    this.action,
    required this.isBold,
    required this.icon,
  });

  final ThemeProvider theme;
  final String title;
  final Function()? action;
  final bool isBold;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(7),
        onTap: action,
        child: Container(
          padding: const EdgeInsets.symmetric(
            vertical: 5,
            horizontal: 8,
          ),
          decoration: BoxDecoration(
            color:
                isBold
                    ? theme.lightModeColor.prColor300
                        .withValues(alpha: 0.08)
                    : Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color:
                  isBold
                      ? theme.lightModeColor.prColor300
                          .withValues(alpha: 0.45)
                      : Colors.grey.shade300,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Icon(
                icon,
                size: 12.5,
                color:
                    isBold
                        ? theme.lightModeColor.prColor300
                        : Colors.grey.shade600,
              ),
              Text(
                title,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight:
                      isBold
                          ? FontWeight.w700
                          : FontWeight.w500,
                  color:
                      isBold
                          ? theme.lightModeColor.prColor300
                          : Colors.grey.shade800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ToggleButton extends StatelessWidget {
  const ToggleButton({
    super.key,
    required this.theme,
    required this.myIndex,
    required this.currentIndex,
    required this.title,
    this.icon,
    this.action,
  });

  final ThemeProvider theme;
  final int currentIndex;
  final int myIndex;
  final String title;
  final IconData? icon;
  final Function()? action;

  @override
  Widget build(BuildContext context) {
    final isSelected = currentIndex == myIndex;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(6),
          onTap: action,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 6,
            ),
            decoration: BoxDecoration(
              color:
                  isSelected
                      ? Colors.white
                      : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
              boxShadow:
                  isSelected
                      ? [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: 0.06,
                          ),
                          blurRadius: 4,
                          offset: const Offset(0, 1),
                        ),
                      ]
                      : null,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 3,
              children: [
                if (icon != null)
                  Icon(
                    icon,
                    size: 12,
                    color:
                        isSelected
                            ? theme
                                .lightModeColor
                                .prColor300
                            : Colors.grey.shade600,
                  ),
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight:
                          isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                      color:
                          isSelected
                              ? theme
                                  .lightModeColor
                                  .prColor300
                              : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ManageProductsStorage extends StatefulWidget {
  final String productUuid;
  final ThemeProvider theme;
  const ManageProductsStorage({
    super.key,
    required this.productUuid,
    required this.theme,
  });

  @override
  State<ManageProductsStorage> createState() =>
      _ManageProductsStorageState();
}

class _ManageProductsStorageState
    extends State<ManageProductsStorage> {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: 5,
      children: [
        InkWell(
          mouseCursor: SystemMouseCursors.click,
          onTap: () {
            List<String> list = [];
            List<String> tempList = [];
            setState(() {
              list.addAll(
                returnData().productListMain
                    .where(
                      (pr) =>
                          pr.storageUuid ==
                          widget.productUuid,
                    )
                    .map((pro) => pro.uuid!),
              );
            });
            showDialog(
              context: context,
              builder: (firstContext) {
                return StatefulBuilder(
                  builder: (secondContext, setState) {
                    return DialogTemplate(
                      theme: widget.theme,
                      message:
                          'Select Products that you want to be managed under this Storage',
                      title: 'Select Product(s)',
                      topRightWidget:
                          returnStorageProductProvider()
                                  .isLoading
                              ? SizedBox(
                                height: 20,
                                width: 20,
                                child:
                                    CircularProgressIndicator(
                                      color:
                                          widget
                                              .theme
                                              .lightModeColor
                                              .secColor200,
                                      strokeWidth: 1.5,
                                    ),
                              )
                              : null,
                      action: () {
                        if (!returnStorageProductProvider()
                            .isLoading) {
                          showDialog(
                            context: context,
                            builder: (confirmContext) {
                              return ConfirmationAlert(
                                theme: widget.theme,
                                message:
                                    'You are about to Add/Remove This products To/From this Storage. Are you sure you want to proceed?',
                                title: 'Update Storage',
                                action: () async {
                                  Navigator.of(
                                    confirmContext,
                                  ).pop();
                                  returnStorageProductProvider()
                                      .toggleIsLoading(
                                        true,
                                      );
                                  setState(() {});
                                  try {
                                    for (var pr in returnData()
                                        .productListMain
                                        .where(
                                          (pro) =>
                                              list.contains(
                                                pro.uuid,
                                              ) &&
                                              pro.storageUuid !=
                                                  widget
                                                      .productUuid,
                                        )) {
                                      var newPr =
                                          pr.copyWith();
                                      newPr.storageUuid =
                                          widget
                                              .productUuid;
                                      await returnData()
                                          .updateProduct(
                                            itemHistory:
                                                null,
                                            includeQuantity:
                                                false,
                                            isIncrement:
                                                null,
                                            isQuantityUpdate:
                                                false,
                                            quantityChange:
                                                null,
                                            product: newPr,
                                          );
                                    }

                                    for (var pr in returnData()
                                        .productListMain
                                        .where(
                                          (pro) =>
                                              tempList
                                                  .contains(
                                                    pro.uuid,
                                                  ) &&
                                              pro.storageUuid ==
                                                  widget
                                                      .productUuid,
                                        )) {
                                      var newPr =
                                          pr.copyWith();
                                      newPr.storageUuid =
                                          null;

                                      await returnData()
                                          .updateProduct(
                                            itemHistory:
                                                null,
                                            includeQuantity:
                                                false,
                                            isIncrement:
                                                null,
                                            isQuantityUpdate:
                                                false,
                                            quantityChange:
                                                null,
                                            product: newPr,
                                          );
                                    }
                                  } finally {
                                    returnStorageProductProvider()
                                        .toggleIsLoading(
                                          false,
                                        );
                                  }

                                  if (firstContext
                                      .mounted) {
                                    Navigator.of(
                                      firstContext,
                                    ).pop();
                                  }
                                },
                              );
                            },
                          );
                        }
                      },
                      widget: SizedBox(
                        height: screenHeight(context) - 300,
                        child: SingleChildScrollView(
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 20.0,
                                  vertical: 15,
                                ),
                            child: Column(
                              spacing: 5,
                              children:
                                  manageableProductsFor(
                                        widget.productUuid,
                                      )
                                      .map(
                                        (dept) => Material(
                                          color:
                                              Colors
                                                  .transparent,
                                          child: Ink(
                                            decoration:
                                                BoxDecoration(
                                                  color:
                                                      Colors
                                                          .grey
                                                          .shade100,
                                                ),
                                            child: InkWell(
                                              mouseCursor:
                                                  SystemMouseCursors
                                                      .click,
                                              onTap: () {
                                                setState(() {
                                                  if (list.contains(
                                                    dept.uuid,
                                                  )) {
                                                    list.remove(
                                                      dept.uuid,
                                                    );
                                                    tempList.add(
                                                      dept.uuid!,
                                                    );
                                                  } else {
                                                    list.add(
                                                      dept.uuid!,
                                                    );
                                                    tempList.remove(
                                                      dept.uuid,
                                                    );
                                                  }
                                                });
                                              },
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  vertical:
                                                      10.0,
                                                  horizontal:
                                                      12,
                                                ),
                                                child: Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment
                                                          .spaceBetween,
                                                  children: [
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment.start,
                                                        children: [
                                                          Text(
                                                            style: TextStyle(
                                                              fontSize:
                                                                  widget.theme.mobileTexts.b3.fontSize,
                                                              fontWeight:
                                                                  FontWeight.bold,
                                                            ),
                                                            dept.name,
                                                          ),
                                                          Padding(
                                                            padding: const EdgeInsets.only(
                                                              top:
                                                                  2.0,
                                                            ),
                                                            child: Row(
                                                              spacing:
                                                                  2,
                                                              children: [
                                                                Text(
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        widget.theme.mobileTexts.b5.fontSize,
                                                                    fontWeight:
                                                                        FontWeight.bold,
                                                                    color:
                                                                        Colors.grey.shade500,
                                                                  ),
                                                                  'Dept:',
                                                                ),
                                                                Text(
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        widget.theme.mobileTexts.b5.fontSize,
                                                                    fontWeight:
                                                                        FontWeight.bold,
                                                                    color:
                                                                        dept.departmentName !=
                                                                                null
                                                                            ? widget.theme.lightModeColor.secColor200
                                                                            : Colors.grey,
                                                                  ),
                                                                  dept.departmentName ??
                                                                      'Not Set',
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                          DimensionMismatchLabel(
                                                            storageProduct: storageItemByUuid(
                                                              widget.productUuid,
                                                            ),
                                                            product:
                                                                dept,
                                                            theme:
                                                                widget.theme,
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    Container(
                                                      padding:
                                                          EdgeInsets.all(
                                                            2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        shape:
                                                            BoxShape.circle,
                                                        border: Border.all(
                                                          color:
                                                              Colors.grey,
                                                        ),
                                                      ),
                                                      child: Container(
                                                        padding: EdgeInsets.all(
                                                          5,
                                                        ),
                                                        decoration: BoxDecoration(
                                                          shape:
                                                              BoxShape.circle,
                                                          color:
                                                              list.contains(
                                                                    dept.uuid,
                                                                  )
                                                                  ? widget.theme.lightModeColor.prColor250
                                                                  : Colors.transparent,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ).then((_) {
              returnStorageProductProvider()
                  .toggleIsLoading(false);
            });
          },
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              spacing: 5,
              children: [
                Icon(
                  size: 16,
                  color: Colors.grey,
                  Icons.add,
                ),
                Text(
                  style: TextStyle(
                    fontSize:
                        widget
                            .theme
                            .mobileTexts
                            .b4
                            .fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                  'Manage Products',
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

//
//
// 1D / 2D: a storage item only manages sales items of its own
// dimension type, and transfers between different types are
// blocked (see storage_transfer.dart).

TempStorageProducts? storageItemByUuid(String? uuid) {
  return returnStorageProductProvider()
      .storageProductListMain
      .where((item) => item.uuid == uuid)
      .firstOrNull;
}

List<TempProductClass> manageableProductsFor(
  String storageUuid,
) {
  final storage = storageItemByUuid(storageUuid);
  if (storage == null) {
    return returnData().productListMain
        .where((item) => item.storageUuid == storageUuid)
        .toList();
  }
  return manageableProducts(
    storage: storage,
    products: returnData().productListMain,
  );
}

void showDimensionMismatchAlert({
  required BuildContext context,
  required ThemeProvider theme,
}) {
  showDialog(
    context: context,
    builder: (alertContext) {
      return InfoAlert(
        theme: theme,
        message:
            'This item and the storage item have different dimension types (1D / 2D). Transfers between them are not allowed. Remove the item from this storage in Manage Products, or change the storage item\'s type in Edit.',
        title: 'Dimension Type Does Not Match',
      );
    },
  );
}

class DimensionMismatchLabel extends StatelessWidget {
  final TempStorageProducts? storageProduct;
  final TempProductClass product;
  final ThemeProvider theme;
  const DimensionMismatchLabel({
    super.key,
    required this.storageProduct,
    required this.product,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    if (storageProduct == null ||
        storageCanManage(storageProduct!, product)) {
      return SizedBox.shrink();
    }
    return Text(
      style: TextStyle(
        fontSize: theme.mobileTexts.b5.fontSize,
        fontWeight: FontWeight.bold,
        color: Colors.red.shade400,
      ),
      product.quantityType == 2
          ? '2D item: dimension type doesn\'t match'
          : '1D item: dimension type doesn\'t match',
    );
  }
}
