import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_purchase/purchase_list_item/purchase_list_item.dart';
import 'package:stockall/classes/temp_storage_product/temp_storage_products.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/purchases/create_purchase/components/select_product_purchase.dart';

void selectProductsForPurchaseBottomSheet({
  required BuildContext context,
  Function()? action,
  required TextEditingController searchController,
  required TextEditingController priceController,
  required TextEditingController quantityController,
}) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(18),
      ),
    ),
    backgroundColor: Colors.white,
    builder: (BuildContext sheetContext) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        builder: (context, scrollController) {
          final bool manageStorage =
              returnShopProvider()
                  .userShop()
                  ?.manageInventoryStorage ==
              true;
          bool showStorageItems = manageStorage;
          bool triggeredStorageFetch = false;
          bool isLoadingStorage = false;

          return StatefulBuilder(
            builder: (context, setState) {
              final theme = returnTheme(context, listen: false);
              final prColor = theme.lightModeColor.prColor300;
              final canViewCost =
                  authorization(
                    authorized: Authorizations().manageCostPrice,
                  ) ||
                  authorization(
                    authorized:
                        Authorizations().viewStorageFinance,
                  );

              final storageProv = returnStorageProductProvider(
                context: context,
              );
              if (manageStorage &&
                  showStorageItems &&
                  storageProv.storageProductListMain.isEmpty &&
                  !triggeredStorageFetch) {
                triggeredStorageFetch = true;
                isLoadingStorage = true;
                storageProv
                    .getStorageProducts(shopId())
                    .then((_) {
                      if (context.mounted) {
                        setState(() {
                          isLoadingStorage = false;
                        });
                      }
                    });
              }

              final query =
                  searchController.text.trim().toLowerCase();

              final List<TempProductClass> products =
                  returnData(context: context).productListMain
                      .where((item) {
                        final notInCart =
                            returnPurchaseActionProvider()
                                .purchaseListItems
                                .where(
                                  (purch) =>
                                      purch.itemUuid ==
                                      item.uuid,
                                )
                                .isEmpty;
                        if (!notInCart) return false;
                        if (query.isEmpty) return true;
                        return item.name
                            .toLowerCase()
                            .contains(query);
                      })
                      .toList()
                    ..sort(
                      (a, b) => a.name
                          .toLowerCase()
                          .compareTo(b.name.toLowerCase()),
                    );

              final List<TempStorageProducts> storageProducts =
                  manageStorage
                      ? (storageProv.storageProductListMain
                          .where((item) {
                            final notInCart =
                                returnPurchaseActionProvider()
                                    .purchaseListItems
                                    .where(
                                      (purch) =>
                                          purch
                                              .storageItemUuid ==
                                          item.uuid,
                                    )
                                    .isEmpty;
                            if (!notInCart) return false;
                            if (query.isEmpty) return true;
                            return item.name
                                .toLowerCase()
                                .contains(query);
                          })
                          .toList()
                        ..sort(
                          (a, b) => a.name
                              .toLowerCase()
                              .compareTo(b.name.toLowerCase()),
                        ))
                      : [];

              final visibleCount =
                  showStorageItems
                      ? storageProducts.length
                      : products.length;

              return Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  10,
                  16,
                  MediaQuery.of(context).viewInsets.bottom + 18,
                ),
                child: Column(
                  children: [
                    Center(
                      child: Container(
                        height: 4,
                        width: 44,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: Colors.grey.shade300,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          spacing: 8,
                          children: [
                            const Text(
                              'Select Item to Purchase',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                            ),
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                              decoration: BoxDecoration(
                                color: prColor.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius:
                                    BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$visibleCount',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: prColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          mouseCursor: SystemMouseCursors.click,
                          borderRadius: BorderRadius.circular(
                            18,
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            FocusScope.of(context).unfocus();
                          },
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 17,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (manageStorage) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: Colors.grey.shade200,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _SourceTab(
                                label: 'Storage Items',
                                icon: Icons.warehouse_outlined,
                                selected: showStorageItems,
                                activeColor: prColor,
                                onTap: () {
                                  setState(() {
                                    showStorageItems = true;
                                  });
                                },
                              ),
                            ),
                            Expanded(
                              child: _SourceTab(
                                label: 'Sales Items',
                                icon: Icons.inventory_2_outlined,
                                selected: !showStorageItems,
                                activeColor: prColor,
                                onTap: () {
                                  setState(() {
                                    showStorageItems = false;
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 38,
                      child: TextField(
                        controller: searchController,
                        onChanged: (_) => setState(() {}),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black87,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFF7F8FA),
                          hintText:
                              showStorageItems
                                  ? 'Search storage items...'
                                  : 'Search sales items...',
                          hintStyle: TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey.shade500,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            size: 17,
                            color: Colors.grey.shade500,
                          ),
                          prefixIconConstraints:
                              const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                          suffixIcon:
                              searchController.text.isNotEmpty
                                  ? InkWell(
                                    mouseCursor:
                                        SystemMouseCursors.click,
                                    onTap: () {
                                      searchController.clear();
                                      setState(() {});
                                    },
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color:
                                          Colors.grey.shade600,
                                    ),
                                  )
                                  : null,
                          contentPadding:
                              const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              9,
                            ),
                            borderSide: BorderSide(
                              color: Colors.grey.shade300,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              9,
                            ),
                            borderSide: BorderSide(
                              color: prColor,
                              width: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAFAFB),
                          borderRadius: BorderRadius.circular(
                            10,
                          ),
                          border: Border.all(
                            color: Colors.grey.shade200,
                          ),
                        ),
                        child:
                            isLoadingStorage
                                ? const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child:
                                        CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                        ),
                                  ),
                                )
                                : visibleCount == 0
                                ? Center(
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize:
                                          MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons
                                              .inventory_2_outlined,
                                          size: 28,
                                          color:
                                              Colors
                                                  .grey
                                                  .shade400,
                                        ),
                                        const SizedBox(
                                          height: 8,
                                        ),
                                        Text(
                                          query.isNotEmpty
                                              ? 'No matching items found'
                                              : (showStorageItems
                                                  ? 'No storage items available'
                                                  : 'No sales items available'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight:
                                                FontWeight.w600,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                : ListView.separated(
                                  controller: scrollController,
                                  padding: const EdgeInsets.all(
                                    8,
                                  ),
                                  itemCount: visibleCount,
                                  separatorBuilder:
                                      (_, __) =>
                                          const SizedBox(
                                            height: 6,
                                          ),
                                  itemBuilder: (context, index) {
                                    if (showStorageItems) {
                                      final pro =
                                          storageProducts[index];
                                      final primaryUnit =
                                          pro.getProductUnit();
                                      final primaryQty =
                                          primaryUnit
                                              .getQuantityEquivDivided(
                                                index: 4,
                                                newQuantity:
                                                    pro.getActualQuantity() ??
                                                    0,
                                              );
                                      final primaryUnitName =
                                          primaryUnit
                                                  .name
                                                  .isNotEmpty
                                              ? primaryUnit.name
                                              : 'Unit(s)';
                                      return _PurchaseItemSelectTile(
                                        name: pro.name,
                                        stockText:
                                            'In Stock: ${formatLargeNumberDouble(primaryQty)} $primaryUnitName',
                                        costText:
                                            canViewCost &&
                                                    pro.costPrice !=
                                                        null
                                                ? formatMoneyBig(
                                                  amount:
                                                      pro.costPrice!,
                                                  context:
                                                      context,
                                                )
                                                : null,
                                        isStorage: true,
                                        accentColor: prColor,
                                        onTap: () {
                                          final units =
                                              pro.getUnitListFinal();
                                          final primaryUnitUuid =
                                              units
                                                  .where(
                                                    (u) =>
                                                        u.isPrimary,
                                                  )
                                                  .firstOrNull
                                                  ?.uuid ??
                                              units
                                                  .firstOrNull
                                                  ?.uuid ??
                                              pro
                                                  .getPrimaryUnit()
                                                  .uuid;
                                          selectProductPurchase(
                                            isEdit: false,
                                            purchaseItem:
                                                PurchaseListItem(
                                                  itemName:
                                                      pro.name,
                                                  itemUuid: null,
                                                  totalPrice:
                                                      null,
                                                  quantity: 0,
                                                  unit: pro.unit,
                                                  customPrice:
                                                      null,
                                                  originalPrice:
                                                      pro.costPrice,
                                                  storageItemUuid:
                                                      pro.uuid,
                                                  isGroup: false,
                                                  qttyPerGroup:
                                                      pro.qttyPerGroup,
                                                  unitsList:
                                                      units,
                                                  unitUuid:
                                                      primaryUnitUuid,
                                                ),
                                            closeAction: () {},
                                            priceController:
                                                priceController,
                                            quantityController:
                                                quantityController,
                                            context: context,
                                          );
                                        },
                                      );
                                    } else {
                                      final pro =
                                          products[index];
                                      final primaryUnit =
                                          pro.getProductUnit();
                                      final primaryQty =
                                          primaryUnit
                                              .getQuantityEquivDivided(
                                                index: 1,
                                                product: pro,
                                                newQuantity:
                                                    pro.getActualQuantity() ??
                                                    0,
                                              );
                                      final primaryUnitName =
                                          primaryUnit
                                                  .name
                                                  .isNotEmpty
                                              ? primaryUnit.name
                                              : 'Unit(s)';
                                      return _PurchaseItemSelectTile(
                                        name: pro.name,
                                        stockText:
                                            'In Stock: ${formatLargeNumberDouble(primaryQty)} $primaryUnitName',
                                        costText:
                                            canViewCost
                                                ? formatMoneyBig(
                                                  amount:
                                                      pro.costPrice,
                                                  context:
                                                      context,
                                                )
                                                : null,
                                        isStorage: false,
                                        accentColor: prColor,
                                        onTap: () {
                                          final units =
                                              pro.getUnitListFinal();
                                          final primaryUnitUuid =
                                              units
                                                  .where(
                                                    (u) =>
                                                        u.isPrimary,
                                                  )
                                                  .firstOrNull
                                                  ?.uuid ??
                                              units
                                                  .firstOrNull
                                                  ?.uuid ??
                                              pro
                                                  .getPrimaryUnit()
                                                  .uuid;
                                          selectProductPurchase(
                                            isEdit: false,
                                            purchaseItem:
                                                PurchaseListItem(
                                                  itemName:
                                                      pro.name,
                                                  itemUuid:
                                                      pro.uuid,
                                                  totalPrice:
                                                      null,
                                                  quantity: 0,
                                                  unit: pro.unit,
                                                  customPrice:
                                                      null,
                                                  originalPrice:
                                                      pro.costPrice,
                                                  storageItemUuid:
                                                      null,
                                                  isGroup: false,
                                                  qttyPerGroup:
                                                      pro.qttyPerGroup,
                                                  unitsList:
                                                      units,
                                                  unitUuid:
                                                      primaryUnitUuid,
                                                ),
                                            closeAction: () {},
                                            priceController:
                                                priceController,
                                            quantityController:
                                                quantityController,
                                            context: context,
                                          );
                                        },
                                      );
                                    }
                                  },
                                ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  ).then((_) {
    searchController.clear();
  });
  action?.call();
}

class _SourceTab extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  const _SourceTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      borderRadius: BorderRadius.circular(7),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(
          vertical: 7,
          horizontal: 8,
        ),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          boxShadow:
              selected
                  ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: 0.05,
                      ),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                  : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 5,
          children: [
            Icon(
              icon,
              size: 14,
              color:
                  selected ? activeColor : Colors.grey.shade600,
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight:
                    selected ? FontWeight.w700 : FontWeight.w500,
                color:
                    selected
                        ? Colors.black87
                        : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PurchaseItemSelectTile extends StatelessWidget {
  final String name;
  final String stockText;
  final String? costText;
  final bool isStorage;
  final Color accentColor;
  final VoidCallback onTap;

  const _PurchaseItemSelectTile({
    required this.name,
    required this.stockText,
    required this.costText,
    required this.isStorage,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 9,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color:
                      isStorage
                          ? Colors.amber.shade50
                          : accentColor.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(
                  isStorage
                      ? Icons.warehouse_outlined
                      : Icons.inventory_2_outlined,
                  size: 15,
                  color:
                      isStorage
                          ? Colors.amber.shade800
                          : accentColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      children: [
                        Text(
                          stockText,
                          style: TextStyle(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        if (costText != null)
                          Text(
                            '• Cost: $costText',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: accentColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
