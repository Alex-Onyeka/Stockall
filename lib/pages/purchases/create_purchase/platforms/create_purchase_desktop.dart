import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_purchase/temp_purchase.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/purchases/create_purchase/components/purchase_bottom_total_section.dart';
import 'package:stockall/pages/purchases/create_purchase/components/purchase_cart_list_item_widget.dart';
import 'package:stockall/pages/purchases/create_purchase/components/purchase_select_supplier_widget.dart';
import 'package:stockall/pages/purchases/create_purchase/components/purchase_tracking_number_widget.dart';
import 'package:stockall/pages/purchases/create_purchase/components/select_products_for_purchase_bottom_sheet.dart';

class CreatePurchaseDesktop extends StatefulWidget {
  final TempPurchase? purchase;
  final TextEditingController searchController;
  final TextEditingController priceController;
  final TextEditingController quantityController;

  const CreatePurchaseDesktop({
    super.key,
    this.purchase,
    required this.searchController,
    required this.priceController,
    required this.quantityController,
  });

  @override
  State<CreatePurchaseDesktop> createState() =>
      _CreatePurchaseDesktopState();
}

class _CreatePurchaseDesktopState
    extends State<CreatePurchaseDesktop> {
  bool isLoading = false;
  bool showSuccess = false;

  void _openSelectItemsSheet() {
    selectProductsForPurchaseBottomSheet(
      priceController: widget.priceController,
      quantityController: widget.quantityController,
      context: context,
      action: () {
        if (mounted) setState(() {});
      },
      searchController: widget.searchController,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final prColor = theme.lightModeColor.prColor300;
    final purchaseAction = returnPurchaseActionProvider(
      context: context,
    );
    final items = purchaseAction.purchaseItemReversed();

    return Scaffold(
      body: Stack(
        children: [
          DesktopCenterContainer(
            width: 680,
            mainWidget: Scaffold(
              backgroundColor: const Color(0xFFF7F8FA),
              appBar: AppBar(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.white,
                scrolledUnderElevation: 0,
                elevation: 0,
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: Container(
                    height: 1,
                    color: Colors.grey.shade200,
                  ),
                ),
                centerTitle: false,
                title: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.purchase != null
                          ? 'Edit Purchase'
                          : 'New Purchase',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      widget.purchase != null
                          ? 'Update items, supplier, or tracking details'
                          : 'Select supplier and add items to record purchase',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Material(
                      color: prColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        mouseCursor: SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(8),
                        onTap: _openSelectItemsSheet,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 4,
                            children: [
                              Icon(
                                Icons.add_rounded,
                                size: 15,
                                color: prColor,
                              ),
                              Text(
                                'Add Item',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: prColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              body: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(
                      12,
                      10,
                      12,
                      6,
                    ),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.grey.shade200,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: 0.03,
                          ),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PURCHASE DETAILS',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Row(
                          spacing: 10,
                          children: [
                            Expanded(
                              child:
                                  PurchaseSelectSupplierWidget(),
                            ),
                            Expanded(
                              child:
                                  PurchaseTrackingNumberWidget(),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      14,
                      6,
                      14,
                      4,
                    ),
                    child: Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'PURCHASE ITEMS (${items.length})',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        if (items.isNotEmpty)
                          InkWell(
                            mouseCursor:
                                SystemMouseCursors.click,
                            borderRadius:
                                BorderRadius.circular(6),
                            onTap: _openSelectItemsSheet,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 3,
                                  ),
                              child: Row(
                                spacing: 3,
                                children: [
                                  Icon(
                                    Icons.add_circle_outline,
                                    size: 13,
                                    color: prColor,
                                  ),
                                  Text(
                                    'Add More',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight:
                                          FontWeight.w600,
                                      color: prColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child:
                        items.isEmpty
                            ? Center(
                              child: Container(
                                width: 320,
                                padding: const EdgeInsets.all(
                                  24,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius:
                                      BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.grey.shade200,
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize:
                                      MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding:
                                          const EdgeInsets.all(
                                            12,
                                          ),
                                      decoration: BoxDecoration(
                                        color: prColor
                                            .withValues(
                                              alpha: 0.08,
                                            ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons
                                            .shopping_bag_outlined,
                                        size: 26,
                                        color: prColor,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'No Items Added Yet',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight:
                                            FontWeight.w700,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Add storage or sales items to build your purchase list.',
                                      textAlign:
                                          TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color:
                                            Colors
                                                .grey
                                                .shade600,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    ElevatedButton.icon(
                                      style:
                                          ElevatedButton.styleFrom(
                                            backgroundColor:
                                                prColor,
                                            foregroundColor:
                                                Colors.white,
                                            elevation: 0,
                                            padding:
                                                const EdgeInsets.symmetric(
                                                  horizontal:
                                                      16,
                                                  vertical: 9,
                                                ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    8,
                                                  ),
                                            ),
                                          ),
                                      onPressed:
                                          _openSelectItemsSheet,
                                      icon: const Icon(
                                        Icons.add_rounded,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Add Item',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight:
                                              FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(
                                    12,
                                    4,
                                    12,
                                    12,
                                  ),
                              itemCount: items.length,
                              itemBuilder: (context, index) {
                                final item = items[index];
                                return PurchaseCartListItemWidget(
                                  item: item,
                                  priceController:
                                      widget.priceController,
                                  quantityController:
                                      widget.quantityController,
                                );
                              },
                            ),
                  ),
                  PurchaseBottomTotalSection(
                    toggleIsLoading: (value) {
                      setState(() {
                        isLoading = value;
                      });
                    },
                    showSuccess: (value) {
                      setState(() {
                        showSuccess = value;
                      });
                    },
                    priceController: widget.priceController,
                    purchase: widget.purchase,
                    quantityController:
                        widget.quantityController,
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
                  widget.purchase != null
                      ? 'Updating Purchase'
                      : 'Creating Purchase',
            ),
          ),
          Visibility(
            visible: showSuccess,
            child: returnCompProvider(
              context,
              listen: false,
            ).showSuccess(
              widget.purchase != null
                  ? 'Purchase Updated Successfully'
                  : 'Purchase Created Successfully',
            ),
          ),
        ],
      ),
    );
  }
}
