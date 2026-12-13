import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_storage_product/temp_storage_products.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/storage_page/storage_details/storage_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Card-style tile for a storage item with a clean header (thumbnail/icon,
/// name, metadata, status & price) and a structured 3-column stock breakdown
/// (In Storage, In Sales, Total).
class StorageProductTile extends StatefulWidget {
  const StorageProductTile({
    super.key,
    required this.theme,
    required this.product,
  });

  final ThemeProvider theme;
  final TempStorageProducts product;

  @override
  State<StorageProductTile> createState() =>
      _StorageProductTileState();
}

class _StorageProductTileState
    extends State<StorageProductTile> {
  bool _isHovered = false;

  double _getTotalInStorage() {
    return widget.product
        .getProductUnit()
        .getQuantityEquivDivided(index: 4);
  }

  double _getTotalInSales() {
    final List<TempProductClass> items =
        returnData().productListMain
            .where(
              (item) =>
                  item.storageUuid == widget.product.uuid,
            )
            .toList();

    final double totalSalesActual = items
        .map((item) => item.getActualQuantity() ?? 0)
        .fold(0.0, (a, b) => a + b);

    return widget.product
        .getProductUnit()
        .getQuantityEquivDivided(
          index: 4,
          newQuantity: totalSalesActual,
        );
  }

  void _openDetails(BuildContext context) {
    if (screenWidth(context) > mobileScreen) {
      returnData().unFocusSearchNode();
      returnData().removeSearchNodeListener();
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) {
          return StorageDetailsPage(
            productUuid: widget.product.uuid!,
          );
        },
      ),
    ).then((_) {
      if (context.mounted &&
          screenWidth(context) > mobileScreen) {
        returnData().requestFocusSearchNode();
        returnData().addSearchNodeListener();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final colors = theme.lightModeColor;
    final product = widget.product;

    final unitName = product.getProductUnit().name;
    final inStorage = _getTotalInStorage();
    final inSales = _getTotalInSales();
    final overallTotal = inStorage + inSales;
    final canViewQty = authorization(
      authorized: Authorizations().viewItemQuantity,
    );
    final isOutOfStock = inStorage <= 0;

    final dimensionLabel =
        (product.hasDimensions &&
                product.widthDimension != null &&
                product.heightDimension != null)
            ? '${formatLargeNumberDouble(product.widthDimension!)} × ${formatLargeNumberDouble(product.heightDimension!)} ${product.dimensionUnit ?? ''}'
                .trim()
            : null;

    final description =
        (product.desc != null &&
                product.desc!.trim().isNotEmpty)
            ? product.desc!.trim()
            : null;

    final useItemImages =
        returnShopProvider(
          context: context,
        ).isUseItemImagesEnabled();

    final borderColor =
        _isHovered
            ? colors.prColor250.withValues(alpha: 0.45)
            : Colors.grey.shade200;

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 4,
        vertical: 5,
      ),
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color:
                    _isHovered
                        ? colors.prColor300.withValues(
                          alpha: 0.08,
                        )
                        : Colors.black.withValues(
                          alpha: 0.035,
                        ),
                blurRadius: _isHovered ? 12 : 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(12),
              hoverColor: colors.prColor50.withValues(
                alpha: 0.35,
              ),
              splashColor: colors.prColor50,
              onTap: () => _openDetails(context),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    // Header: Thumbnail + Title/Meta + Status/Price + Chevron
                    Row(
                      crossAxisAlignment:
                          CrossAxisAlignment.center,
                      children: [
                        _buildLeadingVisual(
                          useItemImages: useItemImages,
                          canViewQty: canViewQty,
                          isOutOfStock: isOutOfStock,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                product.name,
                                maxLines: 1,
                                overflow:
                                    TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b3
                                          .fontSize +
                                      0.5,
                                  fontWeight:
                                      FontWeight.w700,
                                  color: const Color(
                                    0xFF1A1D26,
                                  ),
                                  letterSpacing: -0.1,
                                ),
                              ),
                              if (dimensionLabel != null ||
                                  description != null) ...[
                                const SizedBox(height: 3),
                                _buildMetaRow(
                                  dimensionLabel:
                                      dimensionLabel,
                                  description: description,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildStatusBadge(
                              canViewQty: canViewQty,
                              isOutOfStock: isOutOfStock,
                            ),
                            if (product.sellingPrice !=
                                null) ...[
                              const SizedBox(height: 4),
                              Text(
                                formatMoneyMid(
                                  amount:
                                      product.sellingPrice!,
                                  context: context,
                                ),
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b3
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.w700,
                                  color: colors.prColor300,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color:
                              _isHovered
                                  ? colors.prColor300
                                  : Colors.grey.shade400,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Structured 3-column inventory metrics strip
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F9FC),
                        borderRadius: BorderRadius.circular(
                          8,
                        ),
                        border: Border.all(
                          color: Colors.grey.shade200
                              .withValues(alpha: 0.85),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildMetricCell(
                              icon:
                                  Icons.warehouse_outlined,
                              label: 'In Storage',
                              value:
                                  canViewQty
                                      ? formatLargeNumberDouble(
                                        inStorage,
                                      )
                                      : '****',
                              unit:
                                  canViewQty
                                      ? unitName
                                      : null,
                              valueColor:
                                  !canViewQty
                                      ? Colors.grey.shade600
                                      : isOutOfStock
                                      ? colors.errorColor200
                                      : const Color(
                                        0xFF1A1D26,
                                      ),
                              iconColor:
                                  !canViewQty
                                      ? Colors.grey.shade500
                                      : isOutOfStock
                                      ? colors.errorColor200
                                      : colors.prColor200,
                            ),
                          ),
                          _buildVerticalDivider(),
                          Expanded(
                            child: _buildMetricCell(
                              icon:
                                  Icons.storefront_outlined,
                              label: 'In Sales',
                              value:
                                  canViewQty
                                      ? formatLargeNumberDouble(
                                        inSales,
                                      )
                                      : '****',
                              unit:
                                  canViewQty
                                      ? unitName
                                      : null,
                              valueColor:
                                  Colors.grey.shade800,
                              iconColor:
                                  Colors.grey.shade500,
                            ),
                          ),
                          _buildVerticalDivider(),
                          Expanded(
                            child: _buildMetricCell(
                              icon: Icons.layers_outlined,
                              label: 'Total',
                              value:
                                  canViewQty
                                      ? formatLargeNumberDouble(
                                        overallTotal,
                                      )
                                      : '****',
                              unit:
                                  canViewQty
                                      ? unitName
                                      : null,
                              valueColor: colors.prColor300,
                              iconColor: colors.prColor250,
                              emphasize: true,
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildLeadingVisual({
    required bool useItemImages,
    required bool canViewQty,
    required bool isOutOfStock,
  }) {
    final colors = widget.theme.lightModeColor;
    final product = widget.product;

    if (useItemImages) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Colors.grey.shade200,
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: ItemImageWidget(
            itemUuid: product.uuid,
            imageUrl: product.imageUrl,
            allImageUrls: product.effectiveImageUrls,
            itemName: product.name,
            width: 42,
            height: 42,
            borderRadius: 9,
          ),
        ),
      );
    }

    final showAlert = canViewQty && isOutOfStock;
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color:
            showAlert
                ? colors.errorColor50
                : colors.prColor50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color:
              showAlert
                  ? colors.errorColor100.withValues(
                    alpha: 0.7,
                  )
                  : colors.prColor100.withValues(
                    alpha: 0.35,
                  ),
          width: 1,
        ),
      ),
      child: Icon(
        Icons.inventory_2_outlined,
        size: 19,
        color:
            showAlert
                ? colors.errorColor200
                : colors.prColor300,
      ),
    );
  }

  Widget _buildMetaRow({
    required String? dimensionLabel,
    required String? description,
  }) {
    final theme = widget.theme;
    final colors = theme.lightModeColor;

    return Row(
      children: [
        if (dimensionLabel != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: colors.secColor50,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: colors.secColor100.withValues(
                  alpha: 0.35,
                ),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.straighten_rounded,
                  size: 10,
                  color: colors.secColor100,
                ),
                const SizedBox(width: 3),
                Text(
                  dimensionLabel,
                  style: TextStyle(
                    fontSize:
                        theme.mobileTexts.b5.fontSize +
                        0.5,
                    fontWeight: FontWeight.w600,
                    color: colors.secColor100,
                  ),
                ),
              ],
            ),
          ),
          if (description != null) const SizedBox(width: 6),
        ],
        if (description != null)
          Expanded(
            child: Text(
              description,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.w400,
                color: Colors.grey.shade600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStatusBadge({
    required bool canViewQty,
    required bool isOutOfStock,
  }) {
    final theme = widget.theme;
    final colors = theme.lightModeColor;

    final Color bgColor;
    final Color fgColor;
    final Color borderColor;
    final String label;

    if (!canViewQty) {
      bgColor = Colors.grey.shade100;
      fgColor = Colors.grey.shade600;
      borderColor = Colors.grey.shade300;
      label = 'Hidden';
    } else if (isOutOfStock) {
      bgColor = colors.errorColor50;
      fgColor = colors.errorColor200;
      borderColor = colors.errorColor100;
      label = 'Stock Out';
    } else {
      bgColor = colors.succColor50;
      fgColor = colors.succColor200;
      borderColor = colors.succColor100;
      label = 'In Stock';
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 2.5,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: fgColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: theme.mobileTexts.b5.fontSize + 0.5,
              fontWeight: FontWeight.w700,
              color: fgColor,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalDivider() {
    return Container(
      width: 1,
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: Colors.grey.shade200,
    );
  }

  Widget _buildMetricCell({
    required IconData icon,
    required String label,
    required String value,
    required String? unit,
    required Color valueColor,
    required Color iconColor,
    bool emphasize = false,
  }) {
    final theme = widget.theme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: iconColor),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize:
                      theme.mobileTexts.b5.fontSize + 0.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: value,
                style: TextStyle(
                  fontSize:
                      emphasize
                          ? theme.mobileTexts.b3.fontSize
                          : theme.mobileTexts.b4.fontSize +
                              0.5,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
              if (unit != null && unit.isNotEmpty)
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    fontSize:
                        theme.mobileTexts.b5.fontSize +
                        0.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade600,
                  ),
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
