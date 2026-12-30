import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_departments_class/department_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_storage_product/storage_transfer.dart';
import 'package:stockall/classes/temp_storage_product/temp_storage_products.dart';
import 'package:stockall/classes/temp_storage_records/storage_record.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/product_details/platforms/components/unit_selection_widget.dart';
import 'package:stockall/pages/products/storage_page/storage_records/components/linked_sales_items_chips.dart';
import 'package:stockall/providers/storage_records_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

void _disposeControllerAfterTransition(
  TextEditingController controller,
) {
  Future<void>.delayed(
    const Duration(milliseconds: 500),
    controller.dispose,
  );
}

/// Opens a bulk Storage Record creation dialog (one movement type per receipt:
/// Stock-Out, Stock-In, or Return). Returns the newly created [StorageRecord]
/// or null if cancelled.
Future<StorageRecord?> showCreateStorageRecordDialog({
  required BuildContext context,
  required ThemeProvider theme,
  int initialRecordType = StorageRecordType.stockOut,
}) async {
  final userProvider = returnUserProvider(
    context,
    listen: false,
  );
  if (userProvider.usersMain.isEmpty) {
    await userProvider.fetchUsersByShopOffline();
  }
  final deptProvider = returnDepartmentProvider();
  if (deptProvider.departments.isEmpty) {
    await deptProvider.getDepartmentsOffline();
  }
  if (!context.mounted) return null;

  int recordType = initialRecordType;
  final draftItems = <StorageRecordDraftItem>[];
  String? collectorUuid;
  String? collectorName;
  bool isCollectorSubStaff = false;
  String? departmentUuid =
      deptProvider.currentDepartment()?.uuid;
  String? departmentName =
      deptProvider.currentDepartment()?.name;
  final commentController = TextEditingController();
  bool isSaving = false;

  final manageDepts =
      returnShopProvider().userShop()?.manageDepartments ==
      true;

  double maxBodyHeight(BuildContext ctx) {
    final mq = MediaQuery.of(ctx);
    final isMobile = screenWidth(ctx) < mobileScreen;
    final safeHeight =
        mq.size.height -
        mq.padding.top -
        mq.padding.bottom -
        mq.viewInsets.bottom;
    return isMobile
        ? (safeHeight - 250).clamp(160.0, 500.0)
        : (safeHeight - 240).clamp(200.0, 680.0);
  }

  Future<TempStorageProducts?> pickStorageItem(
    BuildContext hostCtx,
  ) async {
    final searchCtrl = TextEditingController();
    final allItems = List<TempStorageProducts>.from(
      returnStorageProductProvider().storageProductListMain,
    )..sort(
      (a, b) => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    );

    final picked = await showDialog<TempStorageProducts>(
      context: hostCtx,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered =
                allItems.where((item) {
                  if (q.isEmpty) return true;
                  return item.name.toLowerCase().contains(
                        q,
                      ) ||
                      (item.unit ?? '')
                          .toLowerCase()
                          .contains(q);
                }).toList();

            return DialogTemplate(
              theme: theme,
              title: 'Select Storage Item',
              message:
                  'Pick an item from storage to add to this record.',
              showBottomActionButtons: false,
              topRightWidget: IconButton(
                tooltip: 'Close',
                onPressed:
                    () => Navigator.of(pickerCtx).pop(),
                icon: const Icon(Icons.clear, size: 20),
              ),
              action: () {},
              widget: SizedBox(
                width: 440,
                height: (maxBodyHeight(pickerCtx) - 10)
                    .clamp(180.0, 660.0),
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      GeneralTextfieldOnly(
                        hint: 'Search storage item...',
                        controller: searchCtrl,
                        lines: 1,
                        theme: theme,
                        autoFocus: false,
                        onChanged:
                            (_) => setPickerState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child:
                            filtered.isEmpty
                                ? Center(
                                  child: Text(
                                    'No storage items found.',
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                      color:
                                          Colors
                                              .grey
                                              .shade600,
                                    ),
                                  ),
                                )
                                : ListView.separated(
                                  itemCount:
                                      filtered.length,
                                  separatorBuilder:
                                      (_, __) => Divider(
                                        height: 1,
                                        color:
                                            Colors
                                                .grey
                                                .shade200,
                                      ),
                                  itemBuilder: (_, i) {
                                    final item =
                                        filtered[i];
                                    final qtyText =
                                        '${formatLargeNumberDouble(item.getActualQuantity() ?? 0)} ${item.unit}';
                                    return Material(
                                      type:
                                          MaterialType
                                              .transparency,
                                      child: ListTile(
                                        dense: true,
                                        onTap:
                                            () =>
                                                Navigator.of(
                                                  pickerCtx,
                                                ).pop(item),
                                        title: Text(
                                          item.name,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b3
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .w600,
                                          ),
                                        ),
                                        subtitle: Text(
                                          'In stock: $qtyText',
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
                                        trailing: const Icon(
                                          Icons
                                              .add_circle_outline_rounded,
                                          size: 20,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    _disposeControllerAfterTransition(searchCtrl);
    return picked;
  }

  // Null when closed without choosing; product is null for
  // "None (Storage Only)".
  Future<({bool chosen, TempProductClass? product})?>
  pickDestinationProduct(
    BuildContext hostCtx, {
    required TempStorageProducts storageItem,
    String? currentUuid,
  }) async {
    if (returnData().productListMain.isEmpty) {
      await returnData().getProductsOffline(shopId());
    }
    if (!hostCtx.mounted) return null;

    final searchCtrl = TextEditingController();
    final salesItems =
        returnData().productListMain
            .where((p) => storageCanManage(storageItem, p))
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(
              b.name.toLowerCase(),
            ),
          );
    const noneSentinel = '__none__';

    final picked = await showDialog<
      ({bool chosen, TempProductClass? product})
    >(
      context: hostCtx,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered =
                salesItems.where((p) {
                  if (q.isEmpty) return true;
                  return p.name.toLowerCase().contains(q) ||
                      (p.brand ?? '')
                          .toLowerCase()
                          .contains(q) ||
                      (p.barcode ?? '')
                          .toLowerCase()
                          .contains(q) ||
                      (p.departmentName ?? '')
                          .toLowerCase()
                          .contains(q);
                }).toList();

            return DialogTemplate(
              theme: theme,
              title: 'Destination Sales Item',
              message:
                  'Optional: link a sales product to transfer stock with.',
              showBottomActionButtons: false,
              topRightWidget: IconButton(
                tooltip: 'Close',
                onPressed:
                    () => Navigator.of(pickerCtx).pop(),
                icon: const Icon(Icons.clear, size: 20),
              ),
              action: () {},
              widget: SizedBox(
                width: 440,
                height: (maxBodyHeight(pickerCtx) - 10)
                    .clamp(180.0, 660.0),
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      GeneralTextfieldOnly(
                        hint: 'Search destination item...',
                        controller: searchCtrl,
                        lines: 1,
                        theme: theme,
                        autoFocus: false,
                        onChanged:
                            (_) => setPickerState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView.separated(
                          itemCount: filtered.length + 1,
                          separatorBuilder:
                              (_, __) => Divider(
                                height: 1,
                                color: Colors.grey.shade200,
                              ),
                          itemBuilder: (_, i) {
                            if (i == 0) {
                              final isSel =
                                  currentUuid == null ||
                                  currentUuid ==
                                      noneSentinel;
                              return Material(
                                type:
                                    MaterialType
                                        .transparency,
                                child: ListTile(
                                  dense: true,
                                  onTap:
                                      () => Navigator.of(
                                        pickerCtx,
                                      ).pop((
                                        chosen: true,
                                        product: null,
                                      )),
                                  title: Text(
                                    'None (Storage Only)',
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                      fontWeight:
                                          isSel
                                              ? FontWeight
                                                  .bold
                                              : FontWeight
                                                  .w500,
                                    ),
                                  ),
                                  trailing:
                                      isSel
                                          ? const Icon(
                                            Icons.check,
                                            size: 18,
                                          )
                                          : null,
                                ),
                              );
                            }
                            final p = filtered[i - 1];
                            final isSel =
                                p.uuid == currentUuid;
                            return Material(
                              type:
                                  MaterialType.transparency,
                              child: ListTile(
                                dense: true,
                                onTap:
                                    () => Navigator.of(
                                      pickerCtx,
                                    ).pop((
                                      chosen: true,
                                      product: p,
                                    )),
                                title: Text(
                                  p.name,
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        isSel
                                            ? FontWeight
                                                .bold
                                            : FontWeight
                                                .w500,
                                  ),
                                ),
                                subtitle: Text(
                                  'Stock: ${formatLargeNumberDouble(p.getActualQuantity() ?? 0)} ${p.unit}'
                                  '${p.departmentName?.isNotEmpty == true ? ' · ${p.departmentName}' : ''}',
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
                                trailing:
                                    isSel
                                        ? const Icon(
                                          Icons.check,
                                          size: 18,
                                        )
                                        : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    _disposeControllerAfterTransition(searchCtrl);
    if (picked == null || !picked.chosen) return null;
    return picked;
  }

  Future<StorageRecordDraftItem?> configureItemEntry(
    BuildContext hostCtx,
    TempStorageProducts item,
    int currentType,
  ) async {
    if (returnData().productListMain.isEmpty) {
      await returnData().getProductsOffline(shopId());
    }
    if (!hostCtx.mounted) return null;

    final linkedItems = linkedSalesItems(
      storage: item,
      products: returnData().productListMain,
    );
    final qtyController = TextEditingController();
    String? unitUuid = item.getProductUnit().uuid;
    TempProductClass? destinationProduct;

    final result = await showDialog<StorageRecordDraftItem>(
      context: hostCtx,
      builder: (entryCtx) {
        return StatefulBuilder(
          builder: (ctx, setEntryState) {
            final selectedUnit = item.getProductUnit(
              unitUuid: unitUuid,
            );
            final primaryUnit = item.getProductUnit();
            final double rawAvailableActual =
                item.getActualQuantity() ?? 0.0;
            final double alreadyQueuedStorageActual =
                currentType == StorageRecordType.stockOut
                    ? draftItems
                        .where((d) => d.storageProduct.uuid == item.uuid)
                        .fold<double>(0.0, (sum, d) {
                          final u = d.storageProduct.getProductUnit(
                            unitUuid: d.unitUuid,
                          );
                          return sum +
                              d.storageProduct.actualFromUnit(u, d.quantity);
                        })
                    : 0.0;
            final double availableActual = (rawAvailableActual -
                    alreadyQueuedStorageActual)
                .clamp(0.0, double.infinity);
            final double availablePrimary = primaryUnit
                .getQuantityEquivDivided(
                  index: 4,
                  newQuantity: availableActual,
                );
            final double availableInSelected = selectedUnit
                .getQuantityEquivDivided(
                  index: 4,
                  newQuantity: availableActual,
                );
            final bool isDifferentUnit =
                selectedUnit.uuid != primaryUnit.uuid &&
                selectedUnit.name != primaryUnit.name;
            final double enteredQty =
                parseRoomAmount(qtyController.text) ?? 0;
            final double convertedActual =
                enteredQty > 0
                    ? item.actualFromUnit(
                      selectedUnit,
                      enteredQty,
                    )
                    : 0;
            final double convertedPrimary = primaryUnit
                .getQuantityEquivDivided(
                  index: 4,
                  newQuantity: convertedActual,
                );
            final showDest =
                currentType == StorageRecordType.stockOut ||
                currentType == StorageRecordType.returnItem;

            return DialogTemplate(
              theme: theme,
              title: item.name,
              message:
                  isDifferentUnit
                      ? 'In stock: ${formatLargeNumberDouble(availableInSelected)} ${selectedUnit.name} (${formatLargeNumberDouble(availablePrimary)} ${primaryUnit.name})'
                      : 'In stock: ${formatLargeNumberDouble(availablePrimary)} ${primaryUnit.name}',
              actionButtonText: 'Add to List',
              cancelText: 'Cancel',
              cancelAction:
                  () => Navigator.of(entryCtx).pop(),
              action: () {
                final qty =
                    parseRoomAmount(qtyController.text) ??
                    0;
                if (qty <= 0) {
                  showDialog(
                    context: entryCtx,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'Invalid Quantity',
                          message:
                              'Enter a quantity greater than 0.',
                        ),
                  );
                  return;
                }
                final actualDelta = item.actualFromUnit(
                  selectedUnit,
                  qty,
                );
                if (currentType ==
                        StorageRecordType.stockOut &&
                    actualDelta >
                        availableActual + 0.0001) {
                  showDialog(
                    context: entryCtx,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'Insufficient Stock',
                          message:
                              'Only ${formatLargeNumberDouble(availableInSelected)} ${selectedUnit.name} '
                              '(${formatLargeNumberDouble(availablePrimary)} ${primaryUnit.name}) available in storage.',
                        ),
                  );
                  return;
                }
                if (currentType ==
                        StorageRecordType.returnItem &&
                    destinationProduct != null &&
                    destinationProduct!.isManaged) {
                  final double rawDestAvailable =
                      destinationProduct!
                          .getActualQuantity() ??
                      0.0;
                  final double alreadyQueuedSalesActual = draftItems
                      .where(
                        (d) =>
                            d.destinationProduct?.uuid ==
                            destinationProduct!.uuid,
                      )
                      .fold<double>(0.0, (sum, d) {
                        final u = d.storageProduct.getProductUnit(
                          unitUuid: d.unitUuid,
                        );
                        return sum +
                            d.storageProduct.actualFromUnit(u, d.quantity);
                      });
                  final double destAvailable = (rawDestAvailable -
                          alreadyQueuedSalesActual)
                      .clamp(0.0, double.infinity);
                  if (actualDelta >
                      destAvailable + 0.0001) {
                    final destPrimary =
                        destinationProduct!
                            .getProductUnit();
                    final destDisplay = destPrimary
                        .getQuantityEquivDivided(
                          index: 1,
                          newQuantity: destAvailable,
                        );
                    showDialog(
                      context: entryCtx,
                      builder:
                          (_) => InfoAlert(
                            theme: theme,
                            title:
                                'Insufficient Sales Stock',
                            message:
                                '${destinationProduct!.name} only has ${formatLargeNumberDouble(destDisplay)} ${destPrimary.name} remaining in sales.',
                          ),
                    );
                    return;
                  }
                }
                Navigator.of(entryCtx).pop(
                  StorageRecordDraftItem(
                    storageProduct: item,
                    quantity: qty,
                    unitUuid: selectedUnit.uuid,
                    unitName: selectedUnit.name,
                    destinationProduct: destinationProduct,
                    destinationDepartmentUuid:
                        destinationProduct?.departmentUuid,
                    destinationDepartmentName:
                        destinationProduct?.departmentName,
                  ),
                );
              },
              widget: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    EditCartTextField(
                      title:
                          'Quantity (${selectedUnit.name})',
                      hint: 'Enter quantity',
                      controller: qtyController,
                      theme: theme,
                      showTitle: true,
                      autoFocus: true,
                      onChanged:
                          (_) => setEntryState(() {}),
                    ),
                    UnitSelectionWidget(
                      product: null,
                      storageProduct: item,
                      productionItem: null,
                      material: null,
                      theme: theme,
                      unitUuid: unitUuid,
                      setUnitUuid:
                          (u) => setEntryState(
                            () => unitUuid = u,
                          ),
                    ),
                    if (isDifferentUnit && enteredQty > 0)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: theme
                              .lightModeColor
                              .prColor300
                              .withValues(alpha: 0.07),
                          borderRadius:
                              BorderRadius.circular(6),
                          border: Border.all(
                            color: theme
                                .lightModeColor
                                .prColor300
                                .withValues(alpha: 0.2),
                          ),
                        ),
                        child: Text(
                          'Conversion: ${formatLargeNumberDouble(enteredQty)} ${selectedUnit.name} = ${formatLargeNumberDouble(convertedPrimary)} ${primaryUnit.name}',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b4
                                    .fontSize,
                            fontWeight: FontWeight.w600,
                            color:
                                theme
                                    .lightModeColor
                                    .prColor300,
                          ),
                        ),
                      ),
                    if (showDest && linkedItems.isNotEmpty)
                      LinkedSalesItemsChips(
                        items: linkedItems,
                        selectedUuid:
                            destinationProduct?.uuid,
                        theme: theme,
                        onSelected:
                            (product) => setEntryState(
                              () =>
                                  destinationProduct =
                                      product,
                            ),
                      ),
                    if (showDest)
                      Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        spacing: 5,
                        children: [
                          Text(
                            'Destination Sales Item (Optional):',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius:
                                  BorderRadius.circular(4),
                              onTap: () async {
                                final picked =
                                    await pickDestinationProduct(
                                      entryCtx,
                                      storageItem: item,
                                      currentUuid:
                                          destinationProduct
                                              ?.uuid,
                                    );
                                if (picked == null ||
                                    !entryCtx.mounted) {
                                  return;
                                }
                                setEntryState(
                                  () =>
                                      destinationProduct =
                                          picked.product,
                                );
                              },
                              child: Container(
                                width: double.infinity,
                                padding:
                                    const EdgeInsets.fromLTRB(
                                      10,
                                      9,
                                      8,
                                      9,
                                    ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color:
                                        Colors
                                            .grey
                                            .shade300,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(
                                        4,
                                      ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        destinationProduct
                                                ?.name ??
                                            'None (Storage Only)',
                                        maxLines: 1,
                                        overflow:
                                            TextOverflow
                                                .ellipsis,
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b3
                                                  .fontSize,
                                          fontWeight:
                                              FontWeight
                                                  .w600,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons
                                          .keyboard_arrow_down,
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
            );
          },
        );
      },
    );
    _disposeControllerAfterTransition(qtyController);
    return result;
  }

  Future<({String? uuid, String? name, bool isSubStaff})?>
  pickStaff(BuildContext hostCtx) async {
    final searchCtrl = TextEditingController();
    bool isRefreshingStaff = false;

    List<
      ({
        String? uuid,
        String label,
        String subtitle,
        bool isSub,
      })
    >
    buildOptions() {
      final subStaffs =
          returnSubStaffProvider().storageSubStaffs();
      final users =
          userProvider.usersMain
              .where(
                (u) =>
                    u.userId != null &&
                    u.userId!.isNotEmpty,
              )
              .toList();
      return [
        (
          uuid: null,
          label: 'None (Optional)',
          subtitle: '',
          isSub: false,
        ),
        for (final s in subStaffs)
          if (s.uuid != null)
            (
              uuid: s.uuid,
              label: s.staffName ?? 'Sub Staff',
              subtitle: 'Sub-Staff',
              isSub: true,
            ),
        for (final u in users)
          (
            uuid: u.userId,
            label: '${u.name} ${u.lastName ?? ''}'.trim(),
            subtitle: u.role,
            isSub: false,
          ),
      ];
    }

    final picked = await showDialog<
      ({String? uuid, String? name, bool isSubStaff})
    >(
      context: hostCtx,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final options = buildOptions();
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered =
                options.where((o) {
                  if (q.isEmpty) return true;
                  return o.label.toLowerCase().contains(
                        q,
                      ) ||
                      o.subtitle.toLowerCase().contains(q);
                }).toList();

            Future<void> refreshStaffList() async {
              if (isRefreshingStaff) return;
              setPickerState(
                () => isRefreshingStaff = true,
              );
              try {
                await Future.wait([
                  userProvider.fetchUsersByShop(),
                  returnSubStaffProvider().getSubStaffs(),
                ]);
              } catch (_) {}
              if (pickerCtx.mounted) {
                setPickerState(
                  () => isRefreshingStaff = false,
                );
              }
            }

            return DialogTemplate(
              theme: theme,
              title: 'Select Staff',
              message:
                  'Choose the staff or sub-staff for this record.',
              showBottomActionButtons: false,
              topLeftWidget: IconButton(
                tooltip: 'Close',
                onPressed:
                    () => Navigator.of(pickerCtx).pop(),
                icon: const Icon(Icons.clear, size: 20),
              ),
              topRightWidget:
                  isRefreshingStaff
                      ? Padding(
                        padding: const EdgeInsets.all(10),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color:
                                theme
                                    .lightModeColor
                                    .prColor300,
                          ),
                        ),
                      )
                      : IconButton(
                        tooltip:
                            'Refresh Staff & Sub-Staff',
                        onPressed: refreshStaffList,
                        icon: const Icon(
                          Icons.refresh_rounded,
                          size: 20,
                        ),
                      ),
              action: () {},
              widget: SizedBox(
                width: 440,
                height: (maxBodyHeight(pickerCtx) - 10)
                    .clamp(180.0, 660.0),
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      GeneralTextfieldOnly(
                        hint: 'Search staff...',
                        controller: searchCtrl,
                        lines: 1,
                        theme: theme,
                        autoFocus: false,
                        onChanged:
                            (_) => setPickerState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder:
                              (_, __) => Divider(
                                height: 1,
                                color: Colors.grey.shade200,
                              ),
                          itemBuilder: (_, i) {
                            final o = filtered[i];
                            final isSel =
                                o.uuid == collectorUuid;
                            return Material(
                              type:
                                  MaterialType.transparency,
                              child: ListTile(
                                dense: true,
                                onTap:
                                    () => Navigator.of(
                                      pickerCtx,
                                    ).pop((
                                      uuid: o.uuid,
                                      name:
                                          o.uuid == null
                                              ? null
                                              : o.label,
                                      isSubStaff: o.isSub,
                                    )),
                                title: Text(
                                  o.label,
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        isSel
                                            ? FontWeight
                                                .bold
                                            : FontWeight
                                                .w500,
                                  ),
                                ),
                                subtitle:
                                    o.subtitle.isNotEmpty
                                        ? Text(
                                          o.subtitle,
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
                                        )
                                        : null,
                                trailing:
                                    isSel
                                        ? const Icon(
                                          Icons.check,
                                          size: 18,
                                        )
                                        : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    _disposeControllerAfterTransition(searchCtrl);
    return picked;
  }

  Future<({String? uuid, String? name})?> pickDepartment(
    BuildContext hostCtx,
  ) async {
    final searchCtrl = TextEditingController();
    final depts = List<DepartmentClass>.from(
      deptProvider.departments,
    )..sort(
      (a, b) => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
    );

    final picked = await showDialog<
      ({String? uuid, String? name})
    >(
      context: hostCtx,
      builder: (pickerCtx) {
        return StatefulBuilder(
          builder: (ctx, setPickerState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final filtered =
                depts
                    .where(
                      (d) =>
                          q.isEmpty ||
                          d.name.toLowerCase().contains(q),
                    )
                    .toList();

            return DialogTemplate(
              theme: theme,
              title: 'Select Department',
              message: 'Choose a department (optional).',
              showBottomActionButtons: false,
              topRightWidget: IconButton(
                tooltip: 'Close',
                onPressed:
                    () => Navigator.of(pickerCtx).pop(),
                icon: const Icon(Icons.clear, size: 20),
              ),
              action: () {},
              widget: SizedBox(
                width: 440,
                height: (maxBodyHeight(pickerCtx) - 10)
                    .clamp(180.0, 660.0),
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      GeneralTextfieldOnly(
                        hint: 'Search department...',
                        controller: searchCtrl,
                        lines: 1,
                        theme: theme,
                        autoFocus: false,
                        onChanged:
                            (_) => setPickerState(() {}),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView.separated(
                          itemCount: filtered.length + 1,
                          separatorBuilder:
                              (_, __) => Divider(
                                height: 1,
                                color: Colors.grey.shade200,
                              ),
                          itemBuilder: (_, i) {
                            if (i == 0) {
                              final isSel =
                                  departmentUuid == null;
                              return Material(
                                type:
                                    MaterialType
                                        .transparency,
                                child: ListTile(
                                  dense: true,
                                  onTap:
                                      () => Navigator.of(
                                        pickerCtx,
                                      ).pop((
                                        uuid: null,
                                        name: null,
                                      )),
                                  title: Text(
                                    'No Department',
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                      fontWeight:
                                          isSel
                                              ? FontWeight
                                                  .bold
                                              : FontWeight
                                                  .w500,
                                    ),
                                  ),
                                  trailing:
                                      isSel
                                          ? const Icon(
                                            Icons.check,
                                            size: 18,
                                          )
                                          : null,
                                ),
                              );
                            }
                            final d = filtered[i - 1];
                            final isSel =
                                d.uuid == departmentUuid;
                            return Material(
                              type:
                                  MaterialType.transparency,
                              child: ListTile(
                                dense: true,
                                onTap:
                                    () => Navigator.of(
                                      pickerCtx,
                                    ).pop((
                                      uuid: d.uuid,
                                      name: d.name,
                                    )),
                                title: Text(
                                  d.name,
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        isSel
                                            ? FontWeight
                                                .bold
                                            : FontWeight
                                                .w500,
                                  ),
                                ),
                                trailing:
                                    isSel
                                        ? const Icon(
                                          Icons.check,
                                          size: 18,
                                        )
                                        : null,
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    _disposeControllerAfterTransition(searchCtrl);
    return picked;
  }

  final created = await showDialog<StorageRecord>(
    context: context,
    barrierDismissible: false,
    builder: (dialogCtx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final isMobile = screenWidth(ctx) < mobileScreen;
          final hasItems = draftItems.isNotEmpty;
          final totalQty = draftItems.fold<double>(
            0.0,
            (sum, i) => sum + i.quantity,
          );

          Future<void> addItemFlow() async {
            if (isSaving) return;
            final picked = await pickStorageItem(dialogCtx);
            if (picked == null || !dialogCtx.mounted)
              return;
            final configured = await configureItemEntry(
              dialogCtx,
              picked,
              recordType,
            );
            if (configured == null || !dialogCtx.mounted)
              return;
            setDialogState(
              () => draftItems.add(configured),
            );
          }

          Future<void> clearAllItems() async {
            if (isSaving || !hasItems) return;
            final ok = await showDialog<bool>(
              context: dialogCtx,
              builder:
                  (confirmCtx) => ConfirmationAlert(
                    theme: theme,
                    title: 'Clear Items?',
                    message:
                        'All items will be removed from this storage record. Are you sure you want to proceed?',
                    action:
                        () => Navigator.of(
                          confirmCtx,
                        ).pop(true),
                  ),
            );
            if (ok == true && dialogCtx.mounted) {
              setDialogState(() {
                draftItems.clear();
              });
            }
          }

          Future<void> submitRecord() async {
            if (isSaving) return;
            if (!hasItems) {
              showDialog(
                context: dialogCtx,
                builder:
                    (_) => InfoAlert(
                      theme: theme,
                      title: 'No Items Added',
                      message:
                          'Add at least one storage item before proceeding.',
                    ),
              );
              return;
            }
            final bool isStockIn =
                recordType == StorageRecordType.stockIn;
            final currentDept = returnDepartmentProvider().currentDepartment();
            final String? sessionDeptUuid =
                !isStockIn && manageDepts
                    ? (departmentUuid ?? currentDept?.uuid)
                    : currentDept?.uuid;
            final String? sessionDeptName =
                !isStockIn && manageDepts
                    ? (departmentName ?? currentDept?.name)
                    : currentDept?.name;
            final isOpen = await ensureBusinessOpenForRecord(
              dialogCtx,
              recordType: BusinessSessionRecordTypes.storageRecords,
              departmentUuid: sessionDeptUuid,
              departmentName: sessionDeptName,
            );
            if (!isOpen || !dialogCtx.mounted) return;

            final ok = await showDialog<bool>(
              context: dialogCtx,
              builder:
                  (confirmCtx) => ConfirmationAlert(
                    theme: theme,
                    title:
                        'Confirm ${StorageRecordType.label(recordType)}?',
                    message:
                        'Record ${StorageRecordType.label(recordType)} for ${draftItems.length} '
                        '${draftItems.length == 1 ? 'item' : 'items'}'
                        '${!isStockIn && collectorName != null ? '\nStaff: $collectorName' : ''}'
                        '${!isStockIn && manageDepts && departmentName != null ? '\nDepartment: $departmentName' : ''}'
                        '\n\nStock quantities and histories will be updated.',
                    actionButtonText: 'Confirm',
                    action:
                        () => Navigator.of(
                          confirmCtx,
                        ).pop(true),
                  ),
            );
            if (ok != true || !dialogCtx.mounted) return;

            setDialogState(() => isSaving = true);
            final res = await returnStorageRecordsProvider()
                .createStorageRecordWithItems(
                  recordType: recordType,
                  draftItems: draftItems,
                  collectorUuid:
                      isStockIn ? null : collectorUuid,
                  collectorName:
                      isStockIn ? null : collectorName,
                  isCollectorSubStaff:
                      isStockIn
                          ? false
                          : isCollectorSubStaff,
                  departmentUuid:
                      !isStockIn && manageDepts
                          ? departmentUuid
                          : null,
                  departmentName:
                      !isStockIn && manageDepts
                          ? departmentName
                          : null,
                  comment: commentController.text,
                );
            if (!dialogCtx.mounted) return;
            setDialogState(() => isSaving = false);
            if (!res.isOk || res.record == null) {
              showDialog(
                context: dialogCtx,
                builder:
                    (_) => InfoAlert(
                      theme: theme,
                      title: 'Failed',
                      message:
                          res.error ??
                          'Could not save storage record.',
                    ),
              );
              return;
            }
            Navigator.of(dialogCtx).pop(res.record);
          }

          Widget recordTypeBar() {
            const types = [
              (StorageRecordType.stockOut, 'Stock-Out'),
              (StorageRecordType.stockIn, 'Stock-In'),
              (StorageRecordType.returnItem, 'Return'),
            ];
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                16,
                12,
                16,
                4,
              ),
              child: Row(
                spacing: 8,
                children: [
                  for (final (type, label) in types)
                    Expanded(
                      child: InkWell(
                        mouseCursor:
                            SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(
                          6,
                        ),
                        onTap:
                            isSaving || recordType == type
                                ? null
                                : () => setDialogState(
                                  () => recordType = type,
                                ),
                        child: Container(
                          padding:
                              const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(6),
                            color:
                                recordType == type
                                    ? theme
                                        .lightModeColor
                                        .prColor300
                                    : Colors.grey.shade100,
                          ),
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                              color:
                                  recordType == type
                                      ? Colors.white
                                      : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          }

          Widget inlineMetaCard({
            required IconData icon,
            required String label,
            required String placeholder,
            required String? value,
            required VoidCallback onSelect,
            required VoidCallback onClear,
          }) {
            final bool isSet =
                value != null && value.trim().isNotEmpty;
            final Color primary =
                theme.lightModeColor.prColor300;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                mouseCursor: SystemMouseCursors.click,
                borderRadius: BorderRadius.circular(5),
                onTap: isSaving ? null : onSelect,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color:
                        isSet
                            ? primary.withValues(
                              alpha: 0.05,
                            )
                            : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color:
                          isSet
                              ? primary.withValues(
                                alpha: 0.35,
                              )
                              : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    children: [
                      if (!isMobile) ...[
                        Container(
                          width: 25,
                          height: 25,
                          decoration: BoxDecoration(
                            color:
                                isSet
                                    ? primary.withValues(
                                      alpha: 0.12,
                                    )
                                    : Colors.grey.shade200,
                            borderRadius:
                                BorderRadius.circular(8),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            icon,
                            size: 14,
                            color:
                                isSet
                                    ? primary
                                    : Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.3,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              isSet ? value : placeholder,
                              maxLines: 1,
                              overflow:
                                  TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                                fontWeight:
                                    isSet
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                color:
                                    isSet
                                        ? Colors.black87
                                        : Colors
                                            .grey
                                            .shade500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      if (isSet)
                        InkWell(
                          mouseCursor:
                              SystemMouseCursors.click,
                          borderRadius:
                              BorderRadius.circular(8),
                          onTap: isSaving ? null : onClear,
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        )
                      else
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: Colors.grey.shade600,
                        ),
                    ],
                  ),
                ),
              ),
            );
          }

          final body = Material(
            color: Colors.white,
            child: Stack(
              children: [
                Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    // Header (matching BookingOrderDialog)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        8,
                        4,
                        8,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Create Storage Record',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b1
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${StorageRecordType.label(recordType)}  |  ${draftItems.length} ${draftItems.length == 1 ? 'item' : 'items'}',
                                  maxLines: 1,
                                  overflow:
                                      TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                    color:
                                        Colors
                                            .grey
                                            .shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Close',
                            mouseCursor:
                                SystemMouseCursors.click,
                            onPressed:
                                isSaving
                                    ? null
                                    : () =>
                                        Navigator.of(
                                          dialogCtx,
                                        ).pop(),
                            icon: const Icon(
                              Icons.clear,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(
                      height: 1,
                      color: Colors.grey.shade300,
                    ),
                    // Movement type selector + inline Staff / Department cards
                    // (hidden on Stock-In, since Stock-In is recorded directly
                    // under the storekeeper without a collecting staff or department).
                    recordTypeBar(),
                    if (recordType !=
                        StorageRecordType.stockIn)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          16,
                          8,
                          16,
                          4,
                        ),
                        child: Row(
                          spacing: 10,
                          children: [
                            Expanded(
                              child: inlineMetaCard(
                                icon:
                                    Icons
                                        .person_outline_rounded,
                                label: 'STAFF (OPTIONAL)',
                                placeholder: 'Select Staff',
                                value: collectorName,
                                onSelect: () async {
                                  final picked =
                                      await pickStaff(
                                        dialogCtx,
                                      );
                                  if (picked == null ||
                                      !dialogCtx.mounted) {
                                    return;
                                  }
                                  setDialogState(() {
                                    collectorUuid =
                                        picked.uuid;
                                    collectorName =
                                        picked.name;
                                    isCollectorSubStaff =
                                        picked.isSubStaff;
                                  });
                                },
                                onClear: () {
                                  setDialogState(() {
                                    collectorUuid = null;
                                    collectorName = null;
                                    isCollectorSubStaff =
                                        false;
                                  });
                                },
                              ),
                            ),
                            if (manageDepts)
                              Expanded(
                                child: inlineMetaCard(
                                  icon:
                                      Icons
                                          .apartment_rounded,
                                  label:
                                      'DEPARTMENT (OPTIONAL)',
                                  placeholder:
                                      'Select Dept',
                                  value: departmentName,
                                  onSelect: () async {
                                    final picked =
                                        await pickDepartment(
                                          dialogCtx,
                                        );
                                    if (picked == null ||
                                        !dialogCtx
                                            .mounted) {
                                      return;
                                    }
                                    setDialogState(() {
                                      departmentUuid =
                                          picked.uuid;
                                      departmentName =
                                          picked.name;
                                    });
                                  },
                                  onClear: () {
                                    setDialogState(() {
                                      departmentUuid = null;
                                      departmentName = null;
                                    });
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    // Main Items List (matching BookingOrderDialog _cartStep)
                    Expanded(
                      child:
                          !hasItems
                              ? Center(
                                child: SingleChildScrollView(
                                  padding:
                                      const EdgeInsets.all(
                                        20,
                                      ),
                                  child: Column(
                                    mainAxisSize:
                                        MainAxisSize.min,
                                    spacing: 8,
                                    children: [
                                      Icon(
                                        Icons
                                            .inventory_2_outlined,
                                        size: 40,
                                        color:
                                            Colors
                                                .grey
                                                .shade400,
                                      ),
                                      Text(
                                        'No items yet',
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b1
                                                  .fontSize,
                                          fontWeight:
                                              FontWeight
                                                  .bold,
                                        ),
                                      ),
                                      Text(
                                        'Add storage items: pick an item, then set the quantity, unit, and optional destination.',
                                        textAlign:
                                            TextAlign
                                                .center,
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b3
                                                  .fontSize,
                                          color:
                                              Colors
                                                  .grey
                                                  .shade700,
                                        ),
                                      ),
                                      const SizedBox(
                                        height: 4,
                                      ),
                                      SizedBox(
                                        width: 200,
                                        child: MainButtonP(
                                          themeProvider:
                                              theme,
                                          text: 'Add Item',
                                          action:
                                              isSaving
                                                  ? null
                                                  : addItemFlow,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                              : ListView(
                                padding:
                                    const EdgeInsets.fromLTRB(
                                      16,
                                      4,
                                      16,
                                      16,
                                    ),
                                children: [
                                  Align(
                                    alignment:
                                        Alignment
                                            .centerRight,
                                    child: TextButton.icon(
                                      onPressed:
                                          isSaving
                                              ? null
                                              : addItemFlow,
                                      icon: const Icon(
                                        Icons.add,
                                        size: 18,
                                      ),
                                      label: Text(
                                        'Add Item',
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b3
                                                  .fontSize,
                                        ),
                                      ),
                                    ),
                                  ),
                                  for (
                                    var i = 0;
                                    i < draftItems.length;
                                    i++
                                  )
                                    Container(
                                      margin:
                                          const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors
                                                .grey
                                                .shade50,
                                        borderRadius:
                                            BorderRadius.circular(
                                              8,
                                            ),
                                        border: Border.all(
                                          color:
                                              Colors
                                                  .grey
                                                  .shade200,
                                        ),
                                      ),
                                      child: Material(
                                        type:
                                            MaterialType
                                                .transparency,
                                        child: ListTile(
                                          dense: true,
                                          title: Text(
                                            draftItems[i]
                                                .storageProduct
                                                .name,
                                            style: TextStyle(
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b3
                                                      .fontSize,
                                              fontWeight:
                                                  FontWeight
                                                      .w600,
                                            ),
                                          ),
                                          subtitle: Builder(
                                            builder: (_) {
                                              final dItem =
                                                  draftItems[i];
                                              final selUnit = dItem
                                                  .storageProduct
                                                  .getProductUnit(
                                                    unitUuid:
                                                        dItem.unitUuid,
                                                  );
                                              final priUnit =
                                                  dItem
                                                      .storageProduct
                                                      .getProductUnit();
                                              final diffUnit =
                                                  selUnit.uuid !=
                                                      priUnit
                                                          .uuid &&
                                                  selUnit.name !=
                                                      priUnit
                                                          .name;
                                              final primaryQty = priUnit.getQuantityEquivDivided(
                                                index: 4,
                                                newQuantity: dItem
                                                    .storageProduct
                                                    .actualFromUnit(
                                                      selUnit,
                                                      dItem
                                                          .quantity,
                                                    ),
                                              );
                                              final convText =
                                                  diffUnit
                                                      ? ' (= ${formatLargeNumberDouble(primaryQty)} ${priUnit.name})'
                                                      : '';
                                              return Text(
                                                '${formatLargeNumberDouble(dItem.quantity)} ${dItem.unitName}$convText'
                                                '${dItem.destinationProduct != null ? ' → ${dItem.destinationProduct!.name}' : ''}',
                                                style: TextStyle(
                                                  fontSize:
                                                      theme
                                                          .mobileTexts
                                                          .b4
                                                          .fontSize,
                                                  color:
                                                      Colors
                                                          .grey
                                                          .shade700,
                                                ),
                                              );
                                            },
                                          ),
                                          trailing: IconButton(
                                            tooltip:
                                                'Remove',
                                            mouseCursor:
                                                SystemMouseCursors
                                                    .click,
                                            onPressed:
                                                isSaving
                                                    ? null
                                                    : () => setDialogState(
                                                      () => draftItems.removeAt(
                                                        i,
                                                      ),
                                                    ),
                                            icon: Icon(
                                              Icons
                                                  .delete_outline,
                                              size: 19,
                                              color:
                                                  Colors
                                                      .red
                                                      .shade600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                    ),
                    Divider(
                      height: 1,
                      color: Colors.grey.shade300,
                    ),
                    // Footer (Comment with GeneralTextfieldOnly lines: 2 + Summary + Clear/Proceed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        16,
                        10,
                        16,
                        14,
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.stretch,
                        spacing: 8,
                        children: [
                          GeneralTextfieldOnly(
                            hint:
                                'Comment / Note (Optional)...',
                            controller: commentController,
                            lines: 2,
                            autoFocus: false,
                            theme: theme,
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Total (${draftItems.length} ${draftItems.length == 1 ? 'item' : 'items'})',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b2
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                ),
                              ),
                              Text(
                                '${formatLargeNumberDouble(totalQty)} qty',
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b2
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            spacing: 10,
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed:
                                      isSaving || !hasItems
                                          ? null
                                          : clearAllItems,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor:
                                        Colors.red.shade600,
                                    side: BorderSide(
                                      color:
                                          hasItems
                                              ? Colors
                                                  .red
                                                  .shade600
                                              : Colors
                                                  .grey
                                                  .shade300,
                                    ),
                                    padding:
                                        const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                          BorderRadius.circular(
                                            5,
                                          ),
                                    ),
                                  ),
                                  child: Text(
                                    'Clear',
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: MainButtonP(
                                  themeProvider: theme,
                                  text: 'Proceed',
                                  action:
                                      isSaving || !hasItems
                                          ? null
                                          : submitRecord,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (isSaving)
                  Positioned.fill(
                    child: Container(
                      color: const Color.fromARGB(
                        120,
                        255,
                        255,
                        255,
                      ),
                      alignment: Alignment.center,
                      child: CircularProgressIndicator(
                        color:
                            theme.lightModeColor.prColor300,
                      ),
                    ),
                  ),
              ],
            ),
          );

          if (isMobile) {
            return Dialog.fullscreen(
              child: SafeArea(child: body),
            );
          }
          return Dialog(
            backgroundColor: Colors.white,
            clipBehavior: Clip.antiAlias,
            insetPadding: const EdgeInsets.all(24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 720,
                maxHeight: screenHeight(ctx) * 0.9,
              ),
              child: body,
            ),
          );
        },
      );
    },
  );

  _disposeControllerAfterTransition(commentController);
  return created;
}
