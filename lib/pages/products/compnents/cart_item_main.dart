import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/deleted_cart_item_tile.dart';
import 'package:stockall/pages/services/components/service_status_control.dart';
import 'package:stockall/providers/theme_provider.dart';

class CartItemMain extends StatefulWidget {
  final TempCartItem cartItem;
  final Function()? editAction;
  final Function()? deleteCartItem;
  const CartItemMain({
    super.key,
    required this.theme,
    required this.cartItem,
    this.editAction,
    this.deleteCartItem,
  });

  final ThemeProvider theme;

  @override
  State<CartItemMain> createState() => _CartItemMainState();
}

class _CartItemMainState extends State<CartItemMain> {
  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    if (widget.cartItem.isVoid == true) {
      return DeletedCartItemTile(
        cartItem: widget.cartItem,
        theme: theme,
      );
    }
    // A service on an order being edited shows its status. One that
    // was called off isn't in the total until it is booked again.
    final sales = returnSalesProvider();
    final savedLine =
        widget.cartItem.isServiceLine
            ? sales.savedOrderLineOf(
              sales.currentCart(),
              widget.cartItem,
            )
            : null;
    // On an invoice or receipt being edited, a cancelled service whose
    // money was settled can't be changed here.
    final settlement = widget.cartItem.settlement;
    final locked = sales.lockedLineError(widget.cartItem);
    final newStart = widget.cartItem.scheduledStart;
    // A new time in this cart books the service again when saved, so
    // the saved status no longer applies.
    final showStatus =
        savedLine?.serviceStatus != null &&
        (newStart == null ||
            savedLine!.scheduledStart?.isAtSameMomentAs(newStart) ==
                true);
    final chargedShare =
        savedLine == null && settlement == null
            ? 1.0
            : sales.chargedShareOf(
              sales.currentCart(),
              widget.cartItem,
            );
    final calledOff =
        (savedLine != null || settlement != null) &&
        sales.isCalledOffLine(sales.currentCart(), widget.cartItem);
    return Padding(
      padding: const EdgeInsets.all(5.0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: const Color.fromARGB(
                41,
                158,
                158,
                158,
              ),
              blurRadius: 5,
            ),
          ],
        ),
        child: Material(
          borderRadius: BorderRadius.circular(5),
          elevation: 0,
          color: Colors.white,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 5,
              vertical: 5,
            ),

            child: Row(
              children: [
                (widget.cartItem.isVoid != true &&
                        returnShopProvider(
                          context: context,
                        ).isUseItemImagesEnabled())
                    ? Builder(
                      builder: (context) {
                        final liveProduct =
                            widget.cartItem.itemUuid != null
                                ? returnData(
                                      context: context,
                                    ).productListMain
                                    .where(
                                      (p) =>
                                          p.uuid ==
                                          widget
                                              .cartItem
                                              .itemUuid,
                                    )
                                    .firstOrNull
                                : null;
                        final displayProduct =
                            liveProduct ??
                            widget.cartItem.item;
                        return ItemImageWidget(
                          itemUuid: displayProduct.uuid,
                          imageUrl: displayProduct.imageUrl,
                          allImageUrls:
                              displayProduct
                                  .effectiveImageUrls,
                          itemName: displayProduct.name,
                          width: 45,
                          height: 50,
                          borderRadius: 5,
                        );
                      },
                    )
                    : Container(
                      height: 50,
                      width: 30,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          5,
                        ),
                        color: Colors.grey.shade200,
                      ),
                      child: const Icon(
                        Icons.shopping_bag_outlined,
                      ),
                    ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        // crossAxisAlignment:
                        //     CrossAxisAlignment.end,
                        children: [
                          Flexible(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .start,
                                    children: [
                                      Text(
                                        style: TextStyle(
                                          fontSize:
                                              widget
                                                  .theme
                                                  .mobileTexts
                                                  .b2
                                                  .fontSize,
                                          fontWeight:
                                              FontWeight
                                                  .bold,
                                          decoration:
                                              calledOff
                                                  ? TextDecoration.lineThrough
                                                  : null,
                                          color:
                                              calledOff ? Colors.grey : null,
                                        ),
                                        '${widget.cartItem.getItem()?.name ?? 'Item Name'}${widget.cartItem.dimensionsLabel()}',
                                      ),
                                      if (widget
                                                  .cartItem
                                                  .isVoid ==
                                              true &&
                                          (widget
                                                      .cartItem
                                                      .voidReason ??
                                                  '')
                                              .isNotEmpty)
                                        Text(
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color:
                                                Colors
                                                    .red
                                                    .shade600,
                                            fontStyle:
                                                FontStyle
                                                    .italic,
                                          ),
                                          'Reason: ${widget.cartItem.voidReason}',
                                        ),
                                      if (serviceLineDetailsText(
                                        widget.cartItem,
                                      ).isNotEmpty)
                                        Text(
                                          style: TextStyle(
                                            fontSize:
                                                theme.mobileTexts.b4.fontSize,
                                            color: Colors.grey.shade700,
                                          ),
                                          serviceLineDetailsText(
                                            widget.cartItem,
                                          ),
                                        ),
                                      if (settlement != null)
                                        Text(
                                          style: TextStyle(
                                            fontSize:
                                                theme.mobileTexts.b4.fontSize,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.orange.shade800,
                                          ),
                                          [
                                            'Cancelled',
                                            settlementText(
                                              settlement,
                                              (amount) => formatMoneyBig(
                                                amount: amount,
                                                context: context,
                                              ),
                                            ),
                                          ].where((t) => t.isNotEmpty).join(
                                            ' - ',
                                          ),
                                        ),
                                      if (showStatus)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                          ),
                                          child: ServiceStatusControl(
                                            line: savedLine!.copyWith(),
                                            orderUuid:
                                                sales
                                                    .currentCart()
                                                    .orderUuidEdit,
                                            theme: theme,
                                          ),
                                        ),
                                      Visibility(
                                        visible:
                                            widget.cartItem
                                                .wastageNote()
                                                .isNotEmpty,
                                        child: Text(
                                          style: TextStyle(
                                            fontSize: 10,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade700,
                                          ),
                                          widget.cartItem
                                              .wastageNote(),
                                        ),
                                      ),
                                      Visibility(
                                        visible:
                                            widget.cartItem
                                                    .getItem()
                                                    ?.color !=
                                                null ||
                                            widget.cartItem
                                                    .getItem()
                                                    ?.sizeType !=
                                                null ||
                                            widget.cartItem
                                                    .getItem()
                                                    ?.size !=
                                                null,
                                        child: Text(
                                          [
                                            if (widget
                                                    .cartItem
                                                    .getItem()
                                                    ?.color !=
                                                null)
                                              widget
                                                  .cartItem
                                                  .getItem()
                                                  ?.color,
                                            if (widget
                                                    .cartItem
                                                    .getItem()
                                                    ?.sizeType !=
                                                null)
                                              widget
                                                  .cartItem
                                                  .getItem()
                                                  ?.sizeType,
                                            if (widget
                                                    .cartItem
                                                    .getItem()
                                                    ?.size !=
                                                null)
                                              widget
                                                  .cartItem
                                                  .getItem()
                                                  ?.size,
                                          ].join('  |  '),
                                          style: TextStyle(
                                            fontSize:
                                                widget
                                                    .theme
                                                    .mobileTexts
                                                    .b3
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .w600,
                                            color:
                                                widget
                                                    .theme
                                                    .lightModeColor
                                                    .secColor200,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Stack(
                            children: [
                              Visibility(
                                visible:
                                    widget.deleteCartItem !=
                                        null &&
                                    locked == null &&
                                    widget
                                            .cartItem
                                            .isVoid !=
                                        true,
                                child: IconButton(
                                  mouseCursor:
                                      SystemMouseCursors
                                          .click,
                                  onPressed:
                                      widget.deleteCartItem,
                                  icon: Icon(
                                    Icons.delete_outline,
                                  ),
                                ),
                              ),
                              Visibility(
                                visible:
                                    widget
                                        .cartItem
                                        .isVoid ==
                                    true,
                                child: Container(
                                  padding:
                                      EdgeInsets.symmetric(
                                        vertical: 1,
                                        horizontal: 5,
                                      ),
                                  decoration: BoxDecoration(
                                    color:
                                        Colors
                                            .grey
                                            .shade100,
                                    borderRadius:
                                        BorderRadius.circular(
                                          2,
                                        ),
                                  ),
                                  child: Text(
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b5
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.bold,
                                      fontStyle:
                                          FontStyle.italic,
                                      color:
                                          Colors
                                              .red
                                              .shade400,
                                    ),
                                    'Deleted',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      SizedBox(height: 10),
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Row(
                            spacing: 5,
                            children: [
                              // What was delivered before it was
                              // called off.
                              if (calledOff && chargedShare > 0)
                                Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme.mobileTexts.b2.fontSize,
                                    fontWeight: FontWeight.bold,
                                    color: theme.lightModeColor.prColor300,
                                  ),
                                  formatMoneyMid(
                                    amount:
                                        widget.cartItem.totalCost() *
                                        chargedShare,
                                    context: context,
                                  ),
                                ),
                              Text(
                                style: TextStyle(
                                  fontSize:
                                      widget
                                          .theme
                                          .mobileTexts
                                          .b2
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.bold,
                                  decoration:
                                      calledOff
                                          ? TextDecoration.lineThrough
                                          : null,
                                  color:
                                      calledOff
                                          ? Colors.grey
                                          : widget
                                              .theme
                                              .lightModeColor
                                              .prColor300,
                                ),
                                formatMoneyMid(
                                  amount:
                                      widget.cartItem
                                          .getItemDiscountedRemainingCost(),
                                  context: context,
                                ),
                              ),
                              Visibility(
                                visible:
                                    widget.cartItem
                                            .getItem()
                                            ?.discount !=
                                        null &&
                                    widget
                                            .cartItem
                                            .customPrice ==
                                        null,
                                child: Text('/'),
                              ),
                              Visibility(
                                visible:
                                    widget.cartItem
                                            .getItem()
                                            ?.discount !=
                                        null &&
                                    widget
                                            .cartItem
                                            .customPrice ==
                                        null,
                                child: Text(
                                  style: TextStyle(
                                    decoration:
                                        TextDecoration
                                            .lineThrough,
                                    fontSize:
                                        widget
                                            .theme
                                            .mobileTexts
                                            .b2
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                    color: Colors.grey,
                                  ),
                                  formatMoneyMid(
                                    amount:
                                        widget.cartItem
                                            .totalCost(),
                                    context: context,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Visibility(
                            visible:
                                widget.editAction != null &&
                                locked == null,
                            child: Material(
                              color: Colors.transparent,
                              child: Ink(
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(
                                        5,
                                      ),
                                  color:
                                      Colors.grey.shade100,
                                ),
                                child: InkWell(
                                  mouseCursor:
                                      SystemMouseCursors
                                          .click,
                                  borderRadius:
                                      BorderRadius.circular(
                                        5,
                                      ),
                                  onTap:
                                      widget
                                                  .cartItem
                                                  .isVoid ==
                                              true
                                          ? () {}
                                          : widget
                                              .editAction,
                                  child: Container(
                                    height: 30,
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 10,
                                        ),

                                    child: Row(
                                      children: [
                                        Visibility(
                                          visible:
                                              widget
                                                  .cartItem
                                                  .isVoid !=
                                              true,
                                          child: Row(
                                            children: [
                                              SvgPicture.asset(
                                                height: 16,
                                                editIconSvg,
                                              ),
                                              SizedBox(
                                                width: 10,
                                              ),
                                            ],
                                          ),
                                        ),
                                        Center(
                                          child: Row(
                                            spacing: 2,
                                            children: [
                                              Text(
                                                style: TextStyle(
                                                  color:
                                                      theme
                                                          .lightModeColor
                                                          .prColor300,
                                                  fontSize:
                                                      18,
                                                  fontWeight:
                                                      FontWeight
                                                          .bold,
                                                ),
                                                formatLargeNumberDouble(
                                                  widget
                                                      .cartItem
                                                      .displayQuantity(),
                                                ),
                                              ),
                                              Text(
                                                style: TextStyle(
                                                  color:
                                                      theme
                                                          .lightModeColor
                                                          .prColor300,
                                                  fontSize:
                                                      10,
                                                  fontWeight:
                                                      FontWeight
                                                          .bold,
                                                ),
                                                cutLongText(
                                                  widget
                                                      .cartItem
                                                      .displayUnitName(),
                                                  7,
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
                        ],
                      ),
                    ],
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
