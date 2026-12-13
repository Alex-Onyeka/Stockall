import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';
import 'package:stockall/classes/temp_purchase/purchase_list_item/purchase_list_item.dart';
import 'package:stockall/classes/temp_storage_product/temp_storage_products.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/small_button_main.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/product_details/platforms/components/unit_selection_widget.dart';
import 'package:stockall/pages/suppliers/supplier_list/supplier_list.dart';

void selectProductPurchase({
  required Function() closeAction,
  required TextEditingController priceController,
  required TextEditingController quantityController,
  required BuildContext context,
  required PurchaseListItem purchaseItem,
  required bool isEdit,
}) {
  final theme = returnTheme(context, listen: false);
  final prColor = theme.lightModeColor.prColor300;
  bool setCustomPrice = false;

  final TempProductClass? product =
      purchaseItem.itemUuid != null
          ? returnData(context: context, listen: false)
              .productListMain
              .where((p) => p.uuid == purchaseItem.itemUuid)
              .firstOrNull
          : null;
  final TempStorageProducts? storageProduct =
      purchaseItem.storageItemUuid != null
          ? returnStorageProductProvider(
                context: context,
                listen: false,
              ).storageProductListMain
              .where(
                (s) => s.uuid == purchaseItem.storageItemUuid,
              )
              .firstOrNull
          : null;
  final bool isStorage = purchaseItem.storageItemUuid != null;
  final bool is2D =
      (product?.quantityType == 2) ||
      (storageProduct?.quantityType == 2);
  final bool itemHasDimensions =
      (product?.hasDimensions ?? false) ||
      (storageProduct?.hasDimensions ?? false);
  final double? originalWidth =
      product?.widthDimension ?? storageProduct?.widthDimension;
  final double? originalHeight =
      product?.heightDimension ??
      storageProduct?.heightDimension;
  final String? dimensionUnit =
      product?.dimensionUnit ?? storageProduct?.dimensionUnit;

  final trackingNumberController = TextEditingController(
    text: purchaseItem.trackingNumber ?? '',
  );
  String? selectedSupplierId = purchaseItem.supplierId;
  String? selectedSupplierName = purchaseItem.supplierName;
  if (selectedSupplierName == null &&
      selectedSupplierId != null) {
    selectedSupplierName =
        returnSuppliersProvider(
              context: context,
              listen: false,
            ).suppliers
            .where((s) => s.uuid == selectedSupplierId)
            .firstOrNull
            ?.name;
  }
  final widthController = TextEditingController();
  final heightController = TextEditingController();
  if (purchaseItem.widthDimension != null) {
    widthController.text = formatDimension(
      purchaseItem.widthDimension!,
    ).replaceAll(',', '');
  } else if (itemHasDimensions && originalWidth != null) {
    widthController.text = formatDimension(
      originalWidth,
    ).replaceAll(',', '');
  }
  if (purchaseItem.heightDimension != null) {
    heightController.text = formatDimension(
      purchaseItem.heightDimension!,
    ).replaceAll(',', '');
  } else if (itemHasDimensions && originalHeight != null) {
    heightController.text = formatDimension(
      originalHeight,
    ).replaceAll(',', '');
  }

  String? unitUuid;

  void selectUnit(String unit) {
    unitUuid = unit;
  }

  List<ProductUnitsClass> tempUnitList = [];
  String unitName = 'Unit(s)';
  String productUuid = '';
  tempUnitList = purchaseItem.getUnitListFinal();
  final initialSelectedUnit = purchaseItem.getSelectedUnit(
    unitUuidNew: unitUuid,
  );
  unitName = initialSelectedUnit.name;
  unitUuid = initialSelectedUnit.uuid;
  productUuid =
      purchaseItem.itemUuid ??
      purchaseItem.storageItemUuid ??
      '';
  List<ProductUnitsClass> getUnitListFinal() {
    return tempUnitList
        .map((item) => item.copyWith())
        .toList();
  }

  ProductUnitsClass getPrimaryUnit() {
    var items = tempUnitList.where(
      (item) => item.uuid == unitUuid,
    );
    if (items.isEmpty) {
      var items = tempUnitList.where((item) => item.isPrimary);
      if (items.isNotEmpty) {
        return items.first;
      } else {
        return ProductUnitsClass(
          uuid: '${productUuid}_primary_unit',
          staffUuid: currentUser().userId,
          createdAt: DateTime.now(),
          staffName: currentUser().name,
          conversion: 1,
          name: unitName == 'Others' ? 'Unit(s)' : unitName,
          isPrimary: true,
          productUuid: productUuid,
        );
      }
    } else {
      return items.first;
    }
  }

  bool isAreaUnit() => is2D && getPrimaryUnit().isAreaUnit;

  if (purchaseItem.customPrice != null) {
    priceController.text = '${purchaseItem.customPrice ?? ''}';
    setCustomPrice = true;
  }
  quantityController.text =
      !isEdit
          ? (purchaseItem.quantity).toStringAsFixed(0)
          : (purchaseItem.quantity).toString();

  double amount() {
    if (setCustomPrice) {
      return (double.tryParse(
            priceController.text.replaceAll(',', ''),
          ) ??
          0);
    } else {
      final double qty =
          double.tryParse(
            quantityController.text.replaceAll(',', ''),
          ) ??
          0;
      final double? w = double.tryParse(
        widthController.text.replaceAll(',', '').trim(),
      );
      final double? h = double.tryParse(
        heightController.text.replaceAll(',', '').trim(),
      );
      final isDimensionalSheet = is2D && !isAreaUnit();
      return (purchaseItem.originalPrice ?? 0) *
          getPrimaryUnit().getQuantityEquivMultiplied(
            index: 1,
            product: product,
            newQuantity: qty,
            customWidth:
                isDimensionalSheet
                    ? (w ??
                        (itemHasDimensions
                            ? originalWidth
                            : null))
                    : null,
            customHeight:
                isDimensionalSheet
                    ? (h ??
                        (itemHasDimensions
                            ? originalHeight
                            : null))
                    : null,
          );
    }
  }

  showDialog(
    context: context,
    builder: (dialogContext) {
      return GestureDetector(
        onTap:
            () =>
                FocusManager.instance.primaryFocus?.unfocus(),
        child: StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 20,
              ),
              titlePadding: const EdgeInsets.fromLTRB(
                16,
                14,
                16,
                0,
              ),
              contentPadding: const EdgeInsets.fromLTRB(
                16,
                10,
                16,
                16,
              ),
              backgroundColor: Colors.white,
              title: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color:
                              isStorage
                                  ? Colors.amber.shade50
                                  : prColor.withValues(
                                    alpha: 0.1,
                                  ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          isStorage
                              ? Icons.warehouse_outlined
                              : Icons.inventory_2_outlined,
                          size: 16,
                          color:
                              isStorage
                                  ? Colors.amber.shade800
                                  : prColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEdit
                                  ? 'Edit Purchase Item'
                                  : 'Item Purchase Details',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                            ),
                            Text(
                              purchaseItem.itemName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        mouseCursor: SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(16),
                        onTap:
                            () =>
                                Navigator.of(
                                  dialogContext,
                                ).pop(),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Divider(
                    height: 1,
                    color: Colors.grey.shade200,
                  ),
                ],
              ),
              content: SizedBox(
                width: 420,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      EditCartTextField(
                        title: 'Item Quantity',
                        hint: 'Enter quantity',
                        controller: quantityController,
                        theme: theme,
                        onChanged: (value) {
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: 6),
                      UnitSelectionWidget(
                        unitList: tempUnitList,
                        product: null,
                        storageProduct: null,
                        productionItem: null,
                        material: null,
                        theme: theme,
                        unitUuid: getPrimaryUnit().uuid,
                        setUnitUuid: (d) {
                          setState(() {
                            selectUnit(d ?? '');
                          });
                        },
                      ),
                      if (is2D && !isAreaUnit())
                        Padding(
                          padding: const EdgeInsets.only(
                            top: 10.0,
                          ),
                          child: Row(
                            spacing: 10,
                            children: [
                              Expanded(
                                child: EditCartTextField(
                                  onChanged: (value) {
                                    setState(() {});
                                  },
                                  title:
                                      '${dimensionUnit ?? getPrimaryUnit().name} Width',
                                  hint:
                                      originalWidth != null
                                          ? 'Max ${formatDimension(originalWidth)}${dimensionUnit != null ? ' $dimensionUnit' : ''}'
                                          : 'Enter Width',
                                  controller: widthController,
                                  theme: theme,
                                ),
                              ),
                              Expanded(
                                child: EditCartTextField(
                                  onChanged: (value) {
                                    setState(() {});
                                  },
                                  title:
                                      '${dimensionUnit ?? getPrimaryUnit().name} Height',
                                  hint:
                                      originalHeight != null
                                          ? 'Max ${formatDimension(originalHeight)}${dimensionUnit != null ? ' $dimensionUnit' : ''}'
                                          : 'Enter Height',
                                  controller: heightController,
                                  theme: theme,
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 12),
                      if (setCustomPrice) ...[
                        MoneyTextfield(
                          title: 'Custom Price',
                          hint: 'Enter Price',
                          controller: priceController,
                          theme: theme,
                          onChanged: (value) {
                            setState(() {});
                          },
                        ),
                        const SizedBox(height: 8),
                      ],
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Material(
                          color:
                              setCustomPrice
                                  ? Colors.red.shade50
                                  : prColor.withValues(
                                    alpha: 0.08,
                                  ),
                          borderRadius: BorderRadius.circular(7),
                          child: InkWell(
                            mouseCursor:
                                SystemMouseCursors.click,
                            borderRadius: BorderRadius.circular(
                              7,
                            ),
                            onTap: () {
                              setState(() {
                                setCustomPrice = !setCustomPrice;
                              });
                              priceController.clear();
                            },
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 5,
                                children: [
                                  Icon(
                                    setCustomPrice
                                        ? Icons.close_rounded
                                        : Icons
                                            .mode_edit_outlined,
                                    size: 13,
                                    color:
                                        setCustomPrice
                                            ? Colors.red.shade600
                                            : prColor,
                                  ),
                                  Text(
                                    setCustomPrice
                                        ? 'Cancel Custom Price'
                                        : 'Set Custom Price',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight:
                                          FontWeight.w700,
                                      color:
                                          setCustomPrice
                                              ? Colors
                                                  .red
                                                  .shade700
                                              : prColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAFAFB),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: Colors.grey.shade200,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              'OPTIONAL DETAILS',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 36,
                              child: TextField(
                                controller:
                                    trackingNumberController,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Colors.black87,
                                ),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: Colors.white,
                                  hintText:
                                      'Tracking Number (Optional)',
                                  hintStyle: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.grey.shade500,
                                  ),
                                  prefixIcon: Icon(
                                    Icons.tag_rounded,
                                    size: 14,
                                    color: Colors.grey.shade500,
                                  ),
                                  prefixIconConstraints:
                                      const BoxConstraints(
                                        minWidth: 32,
                                        minHeight: 32,
                                      ),
                                  contentPadding:
                                      const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 6,
                                      ),
                                  enabledBorder:
                                      OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(
                                              7,
                                            ),
                                        borderSide: BorderSide(
                                          color:
                                              Colors
                                                  .grey
                                                  .shade300,
                                        ),
                                      ),
                                  focusedBorder:
                                      OutlineInputBorder(
                                        borderRadius:
                                            BorderRadius.circular(
                                              7,
                                            ),
                                        borderSide: BorderSide(
                                          color: prColor,
                                          width: 1.2,
                                        ),
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              mouseCursor:
                                  SystemMouseCursors.click,
                              borderRadius:
                                  BorderRadius.circular(7),
                              onTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) {
                                      return SupplierList(
                                        isPurchase: true,
                                        onSelectSupplier: (
                                          supplier,
                                        ) {
                                          setState(() {
                                            selectedSupplierId =
                                                supplier.uuid;
                                            selectedSupplierName =
                                                supplier.name;
                                          });
                                        },
                                      );
                                    },
                                  ),
                                );
                              },
                              child: Container(
                                height: 36,
                                padding: const EdgeInsets.only(
                                  left: 9,
                                  right: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius:
                                      BorderRadius.circular(7),
                                  border: Border.all(
                                    color:
                                        selectedSupplierName !=
                                                null
                                            ? prColor.withValues(
                                              alpha: 0.45,
                                            )
                                            : Colors
                                                .grey
                                                .shade300,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons
                                          .local_shipping_outlined,
                                      size: 14,
                                      color:
                                          selectedSupplierName !=
                                                  null
                                              ? prColor
                                              : Colors
                                                  .grey
                                                  .shade500,
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        selectedSupplierName ??
                                            'Select Item Supplier (Optional)',
                                        overflow:
                                            TextOverflow
                                                .ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight:
                                              selectedSupplierName !=
                                                      null
                                                  ? FontWeight
                                                      .w700
                                                  : FontWeight
                                                      .normal,
                                          color:
                                              selectedSupplierName !=
                                                      null
                                                  ? Colors
                                                      .black87
                                                  : Colors
                                                      .grey
                                                      .shade600,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      mouseCursor:
                                          SystemMouseCursors
                                              .click,
                                      borderRadius:
                                          BorderRadius.circular(
                                            14,
                                          ),
                                      onTap: () {
                                        if (selectedSupplierId !=
                                            null) {
                                          setState(() {
                                            selectedSupplierId =
                                                null;
                                            selectedSupplierName =
                                                null;
                                          });
                                        } else {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (
                                                context,
                                              ) {
                                                return SupplierList(
                                                  isPurchase:
                                                      true,
                                                  onSelectSupplier: (
                                                    supplier,
                                                  ) {
                                                    setState(() {
                                                      selectedSupplierId =
                                                          supplier
                                                              .uuid;
                                                      selectedSupplierName =
                                                          supplier
                                                              .name;
                                                    });
                                                  },
                                                );
                                              },
                                            ),
                                          );
                                        }
                                      },
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.all(
                                              5,
                                            ),
                                        child: Icon(
                                          selectedSupplierId ==
                                                  null
                                              ? Icons
                                                  .chevron_right_rounded
                                              : Icons
                                                  .close_rounded,
                                          size: 16,
                                          color:
                                              Colors
                                                  .grey
                                                  .shade600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          color: prColor.withValues(alpha: 0.07),
                          border: Border.all(
                            color: prColor.withValues(
                              alpha: 0.2,
                            ),
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Item Total',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            Text(
                              formatMoneyMid(
                                amount: amount(),
                                context: context,
                              ),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: prColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(
                                color: Colors.grey.shade300,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(dialogContext).pop();
                            },
                            child: Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                          SmallButtonMain(
                            theme: theme,
                            action: () {
                              if (quantityController
                                  .text
                                  .isNotEmpty) {
                                if (!setCustomPrice ||
                                    (setCustomPrice &&
                                        priceController
                                            .text
                                            .isNotEmpty)) {
                                  if (is2D && !isAreaUnit()) {
                                    final w = double.tryParse(
                                      widthController.text
                                          .replaceAll(',', '')
                                          .trim(),
                                    );
                                    final h = double.tryParse(
                                      heightController.text
                                          .replaceAll(',', '')
                                          .trim(),
                                    );
                                    if (w == null ||
                                        h == null ||
                                        w <= 0 ||
                                        h <= 0 ||
                                        (originalWidth != null &&
                                            w > originalWidth) ||
                                        (originalHeight !=
                                                null &&
                                            h >
                                                originalHeight)) {
                                      showDialog(
                                        context: context,
                                        builder:
                                            (
                                              context,
                                            ) => InfoAlert(
                                              theme: theme,
                                              message:
                                                  itemHasDimensions
                                                      ? 'Enter positive dimensions no larger than the original slab / sheet.'
                                                      : 'Enter positive Width and Height for this item.',
                                              title:
                                                  'Invalid Dimensions',
                                            ),
                                      );
                                      return;
                                    }
                                  }

                                  final double? customW =
                                      is2D && !isAreaUnit()
                                          ? (double.tryParse(
                                                widthController
                                                    .text
                                                    .replaceAll(
                                                      ',',
                                                      '',
                                                    )
                                                    .trim(),
                                              ) ??
                                              (itemHasDimensions
                                                  ? originalWidth
                                                  : null))
                                          : null;
                                  final double? customH =
                                      is2D && !isAreaUnit()
                                          ? (double.tryParse(
                                                heightController
                                                    .text
                                                    .replaceAll(
                                                      ',',
                                                      '',
                                                    )
                                                    .trim(),
                                              ) ??
                                              (itemHasDimensions
                                                  ? originalHeight
                                                  : null))
                                          : null;

                                  final updatedItem =
                                      PurchaseListItem(
                                        unitUuid: unitUuid,
                                        unitsList:
                                            getUnitListFinal(),
                                        unit:
                                            getPrimaryUnit()
                                                .name,
                                        qttyPerGroup:
                                            purchaseItem
                                                .qttyPerGroup,
                                        storageItemUuid:
                                            purchaseItem
                                                .storageItemUuid,
                                        originalPrice:
                                            purchaseItem
                                                .originalPrice,
                                        itemName:
                                            purchaseItem
                                                .itemName,
                                        customPrice:
                                            double.tryParse(
                                              priceController
                                                  .text
                                                  .replaceAll(
                                                    ',',
                                                    '',
                                                  ),
                                            ),
                                        itemUuid:
                                            purchaseItem
                                                .itemUuid,
                                        totalPrice: amount(),
                                        quantity:
                                            (double.tryParse(
                                                  quantityController
                                                      .text
                                                      .replaceAll(
                                                        ',',
                                                        '',
                                                      ),
                                                ) ??
                                                0),
                                        isGroup:
                                            getPrimaryUnit()
                                                .conversion !=
                                            1,
                                        widthDimension: customW,
                                        heightDimension: customH,
                                        trackingNumber:
                                            trackingNumberController
                                                    .text
                                                    .trim()
                                                    .isEmpty
                                                ? null
                                                : trackingNumberController
                                                    .text
                                                    .trim(),
                                        supplierId:
                                            selectedSupplierId,
                                        supplierName:
                                            selectedSupplierName,
                                      );

                                  if (isEdit) {
                                    returnPurchaseActionProvider()
                                        .updateItem(
                                          item: updatedItem,
                                        );
                                  } else {
                                    returnPurchaseActionProvider()
                                        .addItemToList(
                                          item: updatedItem,
                                        );
                                    Navigator.of(context).pop();
                                  }
                                  Navigator.of(context).pop();
                                }
                              }
                            },
                            buttonText:
                                isEdit
                                    ? 'Update Item'
                                    : 'Add Item',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    },
  ).then((value) {
    quantityController.clear();
    priceController.clear();
    trackingNumberController.dispose();
    widthController.dispose();
    heightController.dispose();
  });
}
