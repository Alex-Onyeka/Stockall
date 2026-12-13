import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_purchase/temp_purchase.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/purchases/create_purchase/components/purchase_bottom_total_section.dart';
import 'package:stockall/pages/purchases/create_purchase/components/purchase_cart_list_item_widget.dart';
import 'package:stockall/pages/purchases/create_purchase/components/purchase_select_supplier_widget.dart';
import 'package:stockall/pages/purchases/create_purchase/components/purchase_tracking_number_widget.dart';
import 'package:stockall/pages/purchases/create_purchase/components/select_products_for_purchase_bottom_sheet.dart';

class CreatePurchaseMobile extends StatefulWidget {
  final TempPurchase? purchase;
  final TextEditingController searchController;
  final TextEditingController priceController;
  final TextEditingController quantityController;

  const CreatePurchaseMobile({
    super.key,
    required this.searchController,
    required this.priceController,
    required this.quantityController,
    this.purchase,
  });

  @override
  State<CreatePurchaseMobile> createState() =>
      CreatePurchaseMobileState();
}

class CreatePurchaseMobileState
    extends State<CreatePurchaseMobile> {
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

    return Stack(
      children: [
        Scaffold(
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
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.purchase != null
                      ? 'Edit Purchase'
                      : 'New Purchase',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  widget.purchase != null
                      ? 'Update purchase details'
                      : 'Add items to record purchase',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Material(
                  color: prColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(8),
                    onTap: _openSelectItemsSheet,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 3,
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 14,
                            color: prColor,
                          ),
                          Text(
                            'Add Item',
                            style: TextStyle(
                              fontSize: 11,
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
                  10,
                  10,
                  10,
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
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const PurchaseSelectSupplierWidget(),
                    const SizedBox(height: 8),
                    const PurchaseTrackingNumberWidget(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  12,
                  6,
                  12,
                  4,
                ),
                child: Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'PURCHASE ITEMS (${items.length})',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (items.isNotEmpty)
                      InkWell(
                        mouseCursor: SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(6),
                        onTap: _openSelectItemsSheet,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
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
                                  fontWeight: FontWeight.w600,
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
                            margin: const EdgeInsets.symmetric(
                              horizontal: 24,
                            ),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.grey.shade200,
                              ),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(
                                    11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: prColor.withValues(
                                      alpha: 0.08,
                                    ),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.shopping_bag_outlined,
                                    size: 24,
                                    color: prColor,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'No Items Added Yet',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Tap "Add Item" to start selecting items for this purchase.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: prColor,
                                    foregroundColor:
                                        Colors.white,
                                    elevation: 0,
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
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
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'Add Item',
                                    style: TextStyle(
                                      fontSize: 11.5,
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
                          padding: const EdgeInsets.fromLTRB(
                            10,
                            4,
                            10,
                            10,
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
                quantityController: widget.quantityController,
              ),
            ],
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
    );
  }
}
