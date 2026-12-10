import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/small_button_main.dart';
import 'package:stockall/components/buttons/toggle_total_price.dart';
import 'package:stockall/components/cart_queue/cart_queue_desktop.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/components/major/empty_widget_display.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/my_calculator.dart';
import 'package:stockall/components/pin_code_widget/my_pin_code_widget.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/sales_docket_print_download.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/alt_display/alt_display.dart';
import 'package:stockall/pages/products/add_product_one/add_product.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/barcode_and_search_text_field.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/docket_list_tile_widget.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/project_display_widget.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/right_bar_section.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/sub_staff_selection_widget.dart';
import 'package:stockall/pages/sales/make_sales/page2/make_sales_two.dart';
import 'package:stockall/pages/sales/total_sales/total_sales_page.dart';
import 'package:stockall/components/drafts/drafts_list_sheet.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/cart_sections.dart';
import 'package:stockall/pages/services/sell_service/service_sale_dialog.dart';

class MakeSalesDesktop extends StatefulWidget {
  final TextEditingController searchController;
  final bool? isMain;
  const MakeSalesDesktop({
    super.key,
    required this.searchController,
    this.isMain,
  });

  @override
  State<MakeSalesDesktop> createState() =>
      _MakeSalesDesktopState();
}

class _MakeSalesDesktopState
    extends State<MakeSalesDesktop> {
  bool isLoading = false;
  TextEditingController quantityController =
      TextEditingController();
  TextEditingController priceController =
      TextEditingController();
  TextEditingController discountPercentController =
      TextEditingController();

  final FocusNode qttyNode = FocusNode();

  final FocusNode priceNode = FocusNode();

  double currentValue = 0;
  double qqty = 0;

  TextEditingController pName = TextEditingController();
  TextEditingController pQuantity = TextEditingController();
  TextEditingController costPriceC =
      TextEditingController();
  TextEditingController sellingPriceC =
      TextEditingController();
  TextEditingController wholeSalePriceC =
      TextEditingController();
  TextEditingController nameC = TextEditingController();
  bool resultOn = false;

  String formatSellingPrice() {
    if (sellingPriceC.text.isNotEmpty) {
      if (returnSalesProviderContext(
        context,
      ).setTotalPrice) {
        return sellingPriceC.text.replaceAll(',', '');
      } else {
        return (double.parse(
                  sellingPriceC.text.isNotEmpty
                      ? sellingPriceC.text.replaceAll(
                        ',',
                        '',
                      )
                      : '0',
                ) *
                qqty.toDouble())
            .toString();
      }
    } else {
      return '0.0';
    }
  }

  bool isNormalEdit = true;

  FocusNode nameEditNode = FocusNode();

  void makeCustomSale({
    required TempCartItem editCartItem,
    required Function() closeAction,
  }) {
    SalesAuthAction().addCustomItemToCartAction(
      context: context,
      action: () {
        var theme = returnTheme(context, listen: false);
        TempCartItem cartItem = editCartItem.copyWith();
        double existingQtty = cartItem.quantity;

        if (returnData()
                .productList()
                .where(
                  (product) =>
                      product.uuid == cartItem.item.uuid,
                )
                .isEmpty &&
            returnSalesProvider()
                .currentCart()
                .cartItems
                .where(
                  (item) =>
                      item.item.uuid == cartItem.item.uuid,
                )
                .isNotEmpty) {
          isNormalEdit = false;
          nameC.text = cartItem.item.name;
          qqty = cartItem.quantity;
          pQuantity.text = cartItem.quantity.toString();
          sellingPriceC.text =
              (cartItem.customPrice ?? 0).toString();
          returnSalesProvider().toggleAddToStock(
            cartItem.addToStock,
            context,
          );
          returnSalesProvider().toggleSetTotalPrice(
            cartItem.setTotalPrice,
          );
        }
        // returnSalesProvider().removeListenerScanBarcode();
        nameEditNode.requestFocus();
        showDialog(
          context: context,
          builder: (context) {
            return GestureDetector(
              onTap:
                  () =>
                      FocusManager.instance.primaryFocus
                          ?.unfocus(),
              child: StatefulBuilder(
                builder: (context, setState) {
                  return AlertDialog(
                    insetPadding: EdgeInsets.symmetric(
                      horizontal: 15,
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 20,
                    ),
                    backgroundColor: Colors.white,
                    title: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Enter Item Sales',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .h4
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 10),
                        Divider(
                          color: Colors.grey.shade300,
                        ),
                      ],
                    ),
                    content: SingleChildScrollView(
                      child: Stack(
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Column(
                                children: [
                                  GeneralTextField(
                                    focusNode: nameEditNode,
                                    title: 'Item Name',
                                    hint: 'Enter Item name',
                                    controller: nameC,
                                    lines: 1,
                                    theme: theme,
                                    onChanged: (value) {},
                                  ),

                                  SizedBox(height: 10),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment
                                            .end,
                                    spacing: 10,
                                    children: [
                                      Expanded(
                                        child:
                                            ToggleTotalPriceWidget(
                                              theme: theme,
                                            ),
                                      ),
                                      Expanded(
                                        child: MoneyTextfield(
                                          title:
                                              returnSalesProviderContext(
                                                    context,
                                                  ).setTotalPrice
                                                  ? 'Total Price'
                                                  : 'Individual Price',
                                          hint:
                                              'Enter Price',
                                          controller:
                                              sellingPriceC,
                                          theme: theme,
                                          onChanged: (p0) {
                                            setState(() {});
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 20),
                                  Container(
                                    padding:
                                        EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                    decoration: BoxDecoration(
                                      borderRadius:
                                          BorderRadius.circular(
                                            5,
                                          ),
                                      color:
                                          Colors
                                              .grey
                                              .shade200,
                                    ),
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.symmetric(
                                            horizontal:
                                                50.0,
                                          ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment
                                                .spaceBetween,
                                        children: [
                                          Text(
                                            style: TextStyle(
                                              fontWeight:
                                                  FontWeight
                                                      .bold,
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b3
                                                      .fontSize,
                                            ),
                                            'Total Cost',
                                          ),
                                          Text(
                                            style: TextStyle(
                                              fontWeight:
                                                  FontWeight
                                                      .bold,
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b2
                                                      .fontSize,
                                            ),
                                            formatMoneyMid(
                                              amount:
                                                  double.tryParse(
                                                    formatSellingPrice(),
                                                  ) ??
                                                  0,
                                              context:
                                                  context,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 20),
                                ],
                              ),
                              SizedBox(
                                width: 450,
                                child: EditCartTextField(
                                  onChanged: (value) {
                                    double entered =
                                        double.tryParse(
                                          value.replaceAll(
                                            ',',
                                            '',
                                          ),
                                        ) ??
                                        0;

                                    if (value.isEmpty) {
                                      setState(() {
                                        pQuantity.text =
                                            '0';
                                      });
                                    }

                                    setState(() {
                                      qqty = entered;
                                    });
                                  },

                                  title:
                                      'Enter Item Quantity',
                                  hint: 'Quantity',
                                  controller: pQuantity,
                                  theme: theme,
                                ),
                              ),
                              Column(
                                children: [
                                  SizedBox(height: 20),
                                  Padding(
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 20.0,
                                        ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment
                                              .spaceBetween,
                                      children: [
                                        Text(
                                          style: TextStyle(
                                            fontWeight:
                                                FontWeight
                                                    .bold,
                                          ),
                                          'Add Item to your Stock?',
                                        ),
                                        MyToggleButton(
                                          // isSmall: true,
                                          boolValue:
                                              returnSalesProvider()
                                                  .addToStock,
                                          toggle: () {
                                            var salesProvider =
                                                returnSalesProvider();
                                            showDialog(
                                              context:
                                                  context,
                                              builder: (
                                                context,
                                              ) {
                                                return ConfirmationAlert(
                                                  theme:
                                                      theme,
                                                  message:
                                                      salesProvider.addToStock
                                                          ? 'This item will not be added to your stock after this sale, are you sure you want to proceed?'
                                                          : 'This item will be automatically added to your stock after this sale, are you sure you want to proceed?',
                                                  title:
                                                      !salesProvider.addToStock
                                                          ? 'Add to Stock?'
                                                          : 'Are you Sure?',
                                                  action: () async {
                                                    Navigator.of(
                                                      context,
                                                    ).pop();
                                                    salesProvider.toggleAddToStock(
                                                      salesProvider.addToStock
                                                          ? false
                                                          : true,
                                                      context,
                                                    );
                                                  },
                                                );
                                              },
                                            );
                                          },
                                          theme: theme,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 20),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(
                                      horizontal: 20.0,
                                    ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .center,
                                  spacing: 15,
                                  children: [
                                    Ink(
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(
                                              5,
                                            ),
                                        color:
                                            Colors
                                                .grey
                                                .shade100,
                                      ),
                                      child: InkWell(
                                        mouseCursor:
                                            SystemMouseCursors
                                                .click,
                                        borderRadius:
                                            BorderRadius.circular(
                                              5,
                                            ),
                                        onTap: () {
                                          setState(() {
                                            if (qqty > 0) {
                                              qqty--;
                                            }
                                            pQuantity.text =
                                                qqty.toString();
                                          });
                                        },
                                        child: SizedBox(
                                          height: 30,
                                          width: 50,
                                          child: Icon(
                                            Icons.remove,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatLargeNumberDouble(
                                        qqty,
                                      ),
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .h4
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.bold,
                                      ),
                                    ),
                                    Ink(
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(
                                              5,
                                            ),
                                        color:
                                            Colors
                                                .grey
                                                .shade100,
                                      ),
                                      child: InkWell(
                                        mouseCursor:
                                            SystemMouseCursors
                                                .click,
                                        borderRadius:
                                            BorderRadius.circular(
                                              5,
                                            ),
                                        onTap: () {
                                          setState(() {
                                            qqty++;
                                            pQuantity.text =
                                                qqty.toString();
                                          });
                                        },

                                        child: SizedBox(
                                          height: 30,
                                          width: 50,
                                          child: Center(
                                            child: Icon(
                                              Icons.add,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: 20),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment
                                        .center,
                                spacing: 5,
                                children: [
                                  MaterialButton(
                                    mouseCursor:
                                        SystemMouseCursors
                                            .click,
                                    onPressed: () {
                                      Navigator.of(
                                        context,
                                      ).pop();
                                      costPriceC.clear();
                                      nameC.clear();
                                      pQuantity.clear();
                                      qqty = 0;
                                    },
                                    child: Text('Cancel'),
                                  ),
                                  SmallButtonMain(
                                    theme: theme,
                                    action: () async {
                                      var productIndex = returnData()
                                          .productList()
                                          .indexWhere((
                                            item,
                                          ) {
                                            return item.name
                                                    .toLowerCase() ==
                                                nameC.text
                                                    .toLowerCase();
                                          });
                                      var cartItems =
                                          returnSalesProvider()
                                              .currentCart()
                                              .cartItems;
                                      final index = cartItems
                                          .indexWhere((
                                            item,
                                          ) {
                                            return item
                                                    .item
                                                    .name
                                                    .toLowerCase() ==
                                                nameC.text
                                                    .toLowerCase();
                                          });
                                      if (nameC
                                          .text
                                          .isEmpty) {
                                        showDialog(
                                          context: context,
                                          builder: (
                                            context,
                                          ) {
                                            return InfoAlert(
                                              theme: theme,
                                              message:
                                                  'Item Name must be set before item can be added to cart.',
                                              title:
                                                  'Item not set.',
                                            );
                                          },
                                        );
                                      } else if (index !=
                                              -1 &&
                                          isNormalEdit ==
                                              true) {
                                        showDialog(
                                          context: context,
                                          builder: (
                                            context,
                                          ) {
                                            return InfoAlert(
                                              theme: theme,
                                              message:
                                                  'Item Already Available in cart. Please Edit the Item to increase quantity or change prince.',
                                              title:
                                                  'Duplicate Item.',
                                            );
                                          },
                                        );
                                      } else if (pQuantity
                                              .text
                                              .isEmpty ||
                                          qqty == 0) {
                                        // Navigator.of(context).pop();

                                        showDialog(
                                          context: context,
                                          builder: (
                                            context,
                                          ) {
                                            return InfoAlert(
                                              theme: theme,
                                              message:
                                                  'Item quantity cannot be set to (0)',
                                              title:
                                                  'Invalid Quantity',
                                            );
                                          },
                                        );
                                      } else if (productIndex !=
                                              -1 &&
                                          isNormalEdit ==
                                              true) {
                                        showDialog(
                                          context: context,
                                          builder: (
                                            context,
                                          ) {
                                            return InfoAlert(
                                              theme: theme,
                                              message:
                                                  'This Item is already available in your Store. Please select the Item from your stock and proceed to make sale.',
                                              title:
                                                  'Duplicate Item.',
                                            );
                                          },
                                        );
                                      } else {
                                        if (sellingPriceC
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
                                                    'Selling Price Must be set before sales can be recorded.',
                                                title:
                                                    'Selling Price not set.',
                                              );
                                            },
                                          );
                                        } else {
                                          if (existingQtty >
                                              qqty) {
                                            if (returnSalesProvider()
                                                .currentCart()
                                                .cartItems
                                                .isEmpty) {
                                              cartItem
                                                  .customPrice = double.tryParse(
                                                sellingPriceC
                                                    .text
                                                    .replaceAll(
                                                      ',',
                                                      '',
                                                    ),
                                              );
                                              cartItem.quantity =
                                                  qqty.toDouble();
                                              cartItem.setCustomPrice =
                                                  true;
                                              cartItem.setTotalPrice =
                                                  returnSalesProvider()
                                                      .setTotalPrice;
                                              cartItem
                                                      .item
                                                      .name =
                                                  nameC
                                                      .text;
                                              cartItem
                                                      .item
                                                      .costPrice =
                                                  (double.tryParse(
                                                        costPriceC.text.replaceAll(
                                                          ',',
                                                          '',
                                                        ),
                                                      ) ??
                                                      0);
                                              // cartItem.item.uuid =
                                              //     uuidGen();
                                              cartItem.addToStock =
                                                  returnSalesProvider()
                                                      .addToStock;

                                              returnSalesProvider().addItemToCart(
                                                // isEdit:
                                                //     false,
                                                context:
                                                    context,
                                                newItem:
                                                    cartItem,
                                                isCustomEdit:
                                                    returnData()
                                                        .productList()
                                                        .where(
                                                          (
                                                            product,
                                                          ) =>
                                                              product.uuid ==
                                                              cartItem.item.uuid,
                                                        )
                                                        .isEmpty,
                                              );
                                              closeAction();
                                            } else {
                                              var res = await pinCodeActionWithComment(
                                                isMain:
                                                    false,
                                                context:
                                                    context,
                                              );
                                              if (res
                                                  .verified) {
                                                cartItem
                                                    .customPrice = double.tryParse(
                                                  sellingPriceC
                                                      .text
                                                      .replaceAll(
                                                        ',',
                                                        '',
                                                      ),
                                                );
                                                cartItem.quantity =
                                                    qqty.toDouble();
                                                cartItem.setCustomPrice =
                                                    true;
                                                cartItem.setTotalPrice =
                                                    returnSalesProvider()
                                                        .setTotalPrice;
                                                cartItem
                                                        .item
                                                        .name =
                                                    nameC
                                                        .text;
                                                cartItem
                                                        .item
                                                        .costPrice =
                                                    (double.tryParse(
                                                          costPriceC.text.replaceAll(
                                                            ',',
                                                            '',
                                                          ),
                                                        ) ??
                                                        0);
                                                // cartItem.item.uuid =
                                                //     uuidGen();
                                                cartItem.addToStock =
                                                    returnSalesProvider()
                                                        .addToStock;

                                                editCartItem
                                                        .item
                                                        .name =
                                                    cartItem
                                                        .item
                                                        .name;
                                                editCartItem
                                                        .item
                                                        .costPrice =
                                                    cartItem
                                                        .item
                                                        .costPrice;
                                                editCartItem
                                                        .addToStock =
                                                    cartItem
                                                        .addToStock;
                                                await returnSalesProvider().editCartItemQuantity(
                                                  cartItem:
                                                      editCartItem,
                                                  number:
                                                      cartItem
                                                          .quantity,
                                                  customPrice:
                                                      cartItem
                                                          .customPrice,
                                                  setTotalPrice:
                                                      cartItem
                                                          .setTotalPrice,
                                                  setCustomPrice:
                                                      cartItem
                                                          .setCustomPrice,
                                                  voidReason:
                                                      res.comment,
                                                );
                                                closeAction();
                                              }
                                            }
                                          } else {
                                            cartItem.customPrice =
                                                double.tryParse(
                                                  sellingPriceC
                                                      .text
                                                      .replaceAll(
                                                        ',',
                                                        '',
                                                      ),
                                                );
                                            cartItem.quantity =
                                                qqty.toDouble();
                                            cartItem.setCustomPrice =
                                                true;
                                            cartItem.setTotalPrice =
                                                returnSalesProvider()
                                                    .setTotalPrice;
                                            cartItem
                                                    .item
                                                    .name =
                                                nameC.text;
                                            cartItem
                                                    .item
                                                    .costPrice =
                                                (double.tryParse(
                                                      costPriceC.text.replaceAll(
                                                        ',',
                                                        '',
                                                      ),
                                                    ) ??
                                                    0);
                                            // cartItem.item.uuid =
                                            //     uuidGen();
                                            cartItem.addToStock =
                                                returnSalesProvider()
                                                    .addToStock;

                                            editCartItem
                                                    .item
                                                    .name =
                                                cartItem
                                                    .item
                                                    .name;
                                            editCartItem
                                                    .item
                                                    .costPrice =
                                                cartItem
                                                    .item
                                                    .costPrice;
                                            editCartItem
                                                    .addToStock =
                                                cartItem
                                                    .addToStock;
                                            await returnSalesProvider().editCartItemQuantity(
                                              cartItem:
                                                  editCartItem,
                                              number:
                                                  cartItem
                                                      .quantity,
                                              customPrice:
                                                  cartItem
                                                      .customPrice,
                                              setTotalPrice:
                                                  cartItem
                                                      .setTotalPrice,
                                              setCustomPrice:
                                                  cartItem
                                                      .setCustomPrice,
                                            );
                                            closeAction();
                                          }
                                        }
                                      }
                                    },
                                    buttonText:
                                        isNormalEdit == true
                                            ? 'Add To Cart'
                                            : 'Update Item',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ).then((value) {
          qqty = 0;
          // returnSalesProvider().addListenerScanBarcode();
          returnSalesProvider().requestFocusScanBarcode();

          nameC.clear();
          pQuantity.clear();
          costPriceC.clear();
          sellingPriceC.clear();
          if (context.mounted) {
            setState(() {
              resultOn = false;
              isNormalEdit = true;
            });
            returnSalesProvider().closeCustomPrice();
            returnSalesProvider().toggleSetTotalPrice(
              false,
            );
          }
        });
      },
    );
  }

  bool showBottomPanel = false;

  List<TempProductClass> productsResult = [];
  String? searchResult;
  bool isFocus = false;
  bool listEmpty = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      returnSalesProvider().requestFocusScanBarcode();
      returnSalesProvider().toggleSetDiscount(
        false,
        context,
      );
      for (var cart
          in returnSalesProvider()
              .currentMainCart()
              .cartQueue) {
        await returnMultiDisplayProvider().updateWindow(
          cartClass: AltCartClass(
            manageCustomerReward:
                returnShopProvider()
                    .userShop()!
                    .manageCustomerReward ??
                false,
            cashBack:
                returnShopProvider()
                            .userShop()!
                            .manageCustomerReward ==
                        true
                    ? returnShopProvider()
                        .userShop()!
                        .customerPercentageReward
                    : 0,
            cartId: cart.id!,
            currency:
                returnShopProvider().userShop()!.currency,
            cartItems: cart.cartItems.reversed.toList(),
            vat:
                returnShopProvider().userShop()!.applyVAT!
                    ? vat
                    : 0,
            fixedDiscount: cart.fixedDiscount,
            percentDiscount: cart.discount,
          ),
        );
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await returnMultiDisplayProvider().updateWindow(
        showCart: false,
        cartClass: AltCartClass(
          manageCustomerReward:
              returnShopProvider()
                  .userShop()!
                  .manageCustomerReward ??
              false,
          cartId: returnSalesProvider().currentCart().id!,
          currency:
              returnShopProvider().userShop()!.currency,
          cartItems:
              returnSalesProvider()
                  .currentCart()
                  .cartItems
                  .reversed
                  .toList(),
          fixedDiscount:
              returnSalesProvider()
                  .currentCart()
                  .fixedDiscount,
          percentDiscount:
              returnSalesProvider().currentCart().discount,
          vat:
              returnShopProvider().userShop()!.applyVAT!
                  ? vat
                  : 0,
          cashBack:
              returnShopProvider()
                          .userShop()!
                          .manageCustomerReward ==
                      true
                  ? returnShopProvider()
                      .userShop()!
                      .customerPercentageReward
                  : 0,
        ),
      );
    });
    // _node.dispose();
    qttyNode.dispose();
    nameEditNode.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    var products = returnData().productList();
    return GestureDetector(
      onTap:
          () =>
              returnSalesProvider()
                  .requestFocusScanBarcode(),
      child: PopScope(
        canPop:
            widget.isMain != true &&
            !returnSalesProviderContext(
              context,
            ).currentCart().isReceiptEdit,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (returnSalesProvider()
              .currentCart()
              .isReceiptEdit) {
            returnSalesProvider().cancelReceiptEdit(
              context,
            );
          }
        },
        child: Container(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage(backGroundImage),
              fit: BoxFit.cover,
            ),
          ),
          child: Stack(
            children: [
              Container(
                color: const Color.fromARGB(
                  201,
                  255,
                  255,
                  255,
                ),
              ),
              Center(
                child: Container(
                  margin: EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 10,
                  ),
                  padding: EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: const Color.fromARGB(
                          46,
                          0,
                          0,
                          0,
                        ),
                        blurRadius: 10,
                        spreadRadius: 5,
                        offset: Offset(0, 0),
                      ),
                    ],
                  ),
                  child: Scaffold(
                    body: Row(
                      // spacing: 15,
                      children: [
                        Visibility(
                          visible:
                              screenWidth(context) >
                              tabletScreen,
                          child: Expanded(
                            flex: 5,
                            child: RightBarSection(),
                          ),
                        ),
                        Visibility(
                          visible:
                              screenWidth(context) >
                              tabletScreen,
                          child: SizedBox(width: 15),
                        ),
                        Expanded(
                          flex: 10,
                          child: Container(
                            margin: EdgeInsets.fromLTRB(
                              0,
                              10,
                              0,
                              0,
                            ),
                            padding: EdgeInsets.symmetric(
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius:
                                  BorderRadius.circular(15),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color.fromARGB(
                                        39,
                                        4,
                                        1,
                                        41,
                                      ),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                            child: Scaffold(
                              appBar: appBar(
                                turnOff:
                                    isWaitressRole() &&
                                    widget.isMain == true &&
                                    !returnSalesProvider()
                                        .currentCart()
                                        .isReceiptEdit,
                                backAction:
                                    returnSalesProvider()
                                            .currentCart()
                                            .isReceiptEdit
                                        ? () {
                                          returnSalesProvider()
                                              .cancelReceiptEdit(
                                                context,
                                              );
                                        }
                                        : null,
                                // isMain: widget.isMain,
                                context: context,
                                title:
                                    currentCart(
                                      context: context,
                                    ).getEditText(),
                                widget: Row(
                                  mainAxisSize:
                                      MainAxisSize.min,
                                  children: [
                                    Visibility(
                                      visible:
                                          returnSalesProviderContext(
                                                context,
                                              )
                                              .currentCart()
                                              .cartItems
                                              .isNotEmpty,
                                      child: InkWell(
                                        mouseCursor:
                                            SystemMouseCursors
                                                .click,
                                        onTap: () {
                                          showDialog(
                                            context:
                                                context,
                                            builder: (
                                              context,
                                            ) {
                                              return ConfirmationAlert(
                                                theme:
                                                    theme,
                                                message:
                                                    'You are about to clear the items in your cart, are you sure you want to proceed?',
                                                title:
                                                    'Are you sure?',
                                                action: () async {
                                                  if (returnSalesProvider()
                                                      .currentCart()
                                                      .cartItems
                                                      .isNotEmpty) {
                                                    if (returnShopProvider().userShop()?.trackCart ==
                                                        true) {
                                                      var res = await pinCodeActionWithComment(
                                                        isMain:
                                                            true,
                                                        context:
                                                            context,
                                                      );
                                                      if (res
                                                          .verified) {
                                                        returnSalesProvider().clearCart();
                                                        Navigator.of(
                                                          context,
                                                        ).pop();
                                                      }
                                                    } else {
                                                      returnSalesProvider()
                                                          .clearCart();
                                                      Navigator.of(
                                                        context,
                                                      ).pop();
                                                    }
                                                  } else {
                                                    returnSalesProvider()
                                                        .clearCart();
                                                    Navigator.of(
                                                      context,
                                                    ).pop();
                                                  }
                                                },
                                              );
                                            },
                                          );
                                        },
                                        child: Container(
                                          height: 35,
                                          margin:
                                              EdgeInsets.only(
                                                right: 10,
                                              ),
                                          padding:
                                              EdgeInsets.only(
                                                // vertical: 10,
                                                left: 10,
                                                right: 5,
                                              ),
                                          decoration: BoxDecoration(
                                            border: Border.all(
                                              color:
                                                  Colors
                                                      .grey
                                                      .shade100,
                                            ),
                                          ),
                                          child: Center(
                                            child: Row(
                                              children: [
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b3.fontSize,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                  ),
                                                  'Clear Cart',
                                                ),
                                                Icon(
                                                  size: 18,
                                                  color:
                                                      Colors
                                                          .grey
                                                          .shade600,
                                                  Icons
                                                      .clear,
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (isWaitressRole())
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(
                                              right: 10,
                                            ),
                                        child: InkWell(
                                          mouseCursor:
                                              SystemMouseCursors
                                                  .click,
                                          borderRadius:
                                              BorderRadius.circular(
                                                8,
                                              ),
                                          onTap: () {
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder:
                                                    (
                                                      _,
                                                    ) => const TotalSalesPage(
                                                      turnOff:
                                                          true,
                                                      isMainTab:
                                                          true,
                                                    ),
                                              ),
                                            );
                                          },
                                          child: Container(
                                            height: 35,
                                            padding:
                                                const EdgeInsets.symmetric(
                                                  horizontal:
                                                      12,
                                                ),
                                            decoration: BoxDecoration(
                                              color: theme
                                                  .lightModeColor
                                                  .prColor300
                                                  .withValues(
                                                    alpha:
                                                        0.12,
                                                  ),
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    8,
                                                  ),
                                              border: Border.all(
                                                color: theme
                                                    .lightModeColor
                                                    .prColor300
                                                    .withValues(
                                                      alpha:
                                                          0.35,
                                                    ),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize:
                                                  MainAxisSize
                                                      .min,
                                              spacing: 6,
                                              children: [
                                                Icon(
                                                  Icons
                                                      .receipt_long_rounded,
                                                  size: 16,
                                                  color:
                                                      theme
                                                          .lightModeColor
                                                          .prColor300,
                                                ),
                                                Text(
                                                  'View Records',
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b3.fontSize,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                    color:
                                                        theme.lightModeColor.prColor300,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              body: Builder(
                                builder: (context) {
                                  if (products.isEmpty &&
                                      returnSalesProviderContext(
                                            context,
                                          )
                                          .currentCart()
                                          .cartItems
                                          .isEmpty) {
                                    return Column(
                                      children: [
                                        const Padding(
                                          padding:
                                              EdgeInsets.fromLTRB(
                                                15,
                                                12,
                                                15,
                                                0,
                                              ),
                                          child:
                                              ProjectDisplayWidget(),
                                        ),
                                        Expanded(
                                          child: Builder(
                                            builder: (
                                              context,
                                            ) {
                                              if (!authorization(
                                                authorized:
                                                    Authorizations()
                                                        .addProduct,
                                              )) {
                                                return EmptyWidgetDisplayOnly(
                                                  title:
                                                      'No Products',
                                                  subText:
                                                      'No Items have been added to your stock.',
                                                  theme:
                                                      theme,
                                                  height:
                                                      30,
                                                  icon:
                                                      Icons
                                                          .clear,
                                                  altAction: () {
                                                    returnSalesProvider().toggleAddToStock(
                                                      false,
                                                      context,
                                                    );
                                                    makeCustomSale(
                                                      closeAction: () {
                                                        Navigator.of(
                                                          context,
                                                        ).pop();
                                                      },
                                                      editCartItem: TempCartItem(
                                                        isPercentageWastage:
                                                            null,
                                                        wastageAmount:
                                                            null,
                                                        manageSalesWastage:
                                                            null,
                                                        heightDimension:
                                                            null,
                                                        widthDimension:
                                                            null,
                                                        quantityType:
                                                            1,
                                                        priceUuid:
                                                            null,
                                                        unitUuid:
                                                            null,
                                                        itemUuid:
                                                            null,
                                                        uuid:
                                                            uuidGen(),
                                                        isVoid:
                                                            false,
                                                        qttyPerGroup:
                                                            null,
                                                        useGroupQuantity:
                                                            false,
                                                        useWholeSalePrice:
                                                            false,
                                                        setTotalPrice:
                                                            returnSalesProvider().setTotalPrice,
                                                        item: TempProductClass(
                                                          manageSalesWastage:
                                                              null,
                                                          heightDimension:
                                                              null,
                                                          widthDimension:
                                                              null,
                                                          quantityType:
                                                              1,
                                                          pricesList:
                                                              null,
                                                          unitsList:
                                                              [],
                                                          useGroupUnit:
                                                              false,
                                                          categories:
                                                              [],
                                                          storageUuid:
                                                              null,
                                                          departmentName:
                                                              returnDepartmentProvider().currentDepartment()?.name,
                                                          departmentUuid:
                                                              returnDepartmentProvider().currentDepartment()?.uuid,
                                                          groupUnit:
                                                              'Group(s)',
                                                          qttyPerGroup:
                                                              null,
                                                          isManaged:
                                                              false,
                                                          uuid:
                                                              uuidGen(),
                                                          name:
                                                              nameC.text,
                                                          unit:
                                                              'Unit(s)',
                                                          isRefundable:
                                                              false,
                                                          costPrice:
                                                              double.tryParse(
                                                                costPriceC.text.replaceAll(
                                                                  ',',
                                                                  '',
                                                                ),
                                                              ) ??
                                                              0,
                                                          sellingPrice: double.tryParse(
                                                            sellingPriceC.text.replaceAll(
                                                              ',',
                                                              '',
                                                            ),
                                                          ),
                                                          wholeSalePrice: double.tryParse(
                                                            wholeSalePriceC.text.replaceAll(
                                                              ',',
                                                              '',
                                                            ),
                                                          ),
                                                          quantity:
                                                              0,
                                                          shopId:
                                                              returnShopProvider().userShop()!.shopId!,
                                                          setCustomPrice:
                                                              true,
                                                        ),
                                                        addToStock:
                                                            false,
                                                        quantity:
                                                            0,
                                                        discount:
                                                            null,
                                                        setCustomPrice:
                                                            true,
                                                      ),
                                                    );
                                                  },
                                                  altActionText:
                                                      'Add Custom Item',
                                                  altIcon:
                                                      Icons
                                                          .add,
                                                );
                                              } else {
                                                return Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal:
                                                        10.0,
                                                  ),
                                                  child: EmptyWidgetDisplay(
                                                    title:
                                                        'No items',
                                                    subText:
                                                        'You currently do not have have any item. Add items to start making sales.',
                                                    theme:
                                                        theme,
                                                    height:
                                                        30,
                                                    svg:
                                                        productIconSvg,
                                                    buttonText:
                                                        'Add Item',
                                                    action: () {
                                                      Navigator.push(
                                                        context,
                                                        MaterialPageRoute(
                                                          builder: (
                                                            context,
                                                          ) {
                                                            return AddProduct();
                                                          },
                                                        ),
                                                      ).then((
                                                        _,
                                                      ) {
                                                        setState(
                                                          () {},
                                                        );
                                                      });
                                                    },
                                                    altAction: () {
                                                      returnSalesProvider().toggleAddToStock(
                                                        false,
                                                        context,
                                                      );
                                                      makeCustomSale(
                                                        closeAction: () {
                                                          Navigator.of(
                                                            context,
                                                          ).pop();
                                                        },
                                                        editCartItem: TempCartItem(
                                                          isPercentageWastage:
                                                              null,
                                                          wastageAmount:
                                                              null,
                                                          manageSalesWastage:
                                                              null,
                                                          heightDimension:
                                                              null,
                                                          widthDimension:
                                                              null,
                                                          quantityType:
                                                              1,
                                                          priceUuid:
                                                              null,
                                                          unitUuid:
                                                              null,
                                                          itemUuid:
                                                              null,
                                                          uuid:
                                                              uuidGen(),
                                                          isVoid:
                                                              false,
                                                          qttyPerGroup:
                                                              null,
                                                          useGroupQuantity:
                                                              false,
                                                          useWholeSalePrice:
                                                              false,
                                                          setTotalPrice:
                                                              returnSalesProvider().setTotalPrice,
                                                          item: TempProductClass(
                                                            manageSalesWastage:
                                                                null,
                                                            heightDimension:
                                                                null,
                                                            widthDimension:
                                                                null,
                                                            quantityType:
                                                                1,
                                                            pricesList:
                                                                [],
                                                            unitsList:
                                                                [],
                                                            useGroupUnit:
                                                                false,
                                                            categories:
                                                                [],
                                                            storageUuid:
                                                                null,
                                                            departmentName:
                                                                returnDepartmentProvider().currentDepartment()?.name,
                                                            departmentUuid:
                                                                returnDepartmentProvider().currentDepartment()?.uuid,
                                                            groupUnit:
                                                                'Group(s)',
                                                            qttyPerGroup:
                                                                null,
                                                            isManaged:
                                                                false,
                                                            uuid:
                                                                uuidGen(),
                                                            name:
                                                                nameC.text,
                                                            unit:
                                                                'Unit(s)',
                                                            isRefundable:
                                                                false,
                                                            costPrice:
                                                                double.tryParse(
                                                                  costPriceC.text.replaceAll(
                                                                    ',',
                                                                    '',
                                                                  ),
                                                                ) ??
                                                                0,
                                                            sellingPrice: double.tryParse(
                                                              sellingPriceC.text.replaceAll(
                                                                ',',
                                                                '',
                                                              ),
                                                            ),
                                                            wholeSalePrice: double.tryParse(
                                                              wholeSalePriceC.text.replaceAll(
                                                                ',',
                                                                '',
                                                              ),
                                                            ),
                                                            quantity:
                                                                0,
                                                            shopId:
                                                                returnShopProvider().userShop()!.shopId!,
                                                            setCustomPrice:
                                                                true,
                                                          ),
                                                          addToStock:
                                                              true,
                                                          quantity:
                                                              0,
                                                          discount:
                                                              null,
                                                          setCustomPrice:
                                                              true,
                                                        ),
                                                      );
                                                    },
                                                    altActionText:
                                                        'Add Custom Item',
                                                    altIcon:
                                                        Icons.add,
                                                  ),
                                                );
                                              }
                                            },
                                          ),
                                        ),
                                      ],
                                    );
                                  } else {
                                    return Stack(
                                      children: [
                                        Padding(
                                          padding:
                                              const EdgeInsets.symmetric(
                                                horizontal:
                                                    0.0,
                                              ),
                                          child: Column(
                                            children: [
                                              SizedBox(
                                                height: 10,
                                              ),
                                              Expanded(
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal:
                                                        10.0,
                                                  ),
                                                  child: Column(
                                                    children: [
                                                      SizedBox(
                                                        height:
                                                            10,
                                                      ),
                                                      Expanded(
                                                        child: Builder(
                                                          builder: (
                                                            context,
                                                          ) {
                                                            List<
                                                              TempCartItem
                                                            >
                                                            allItems =
                                                                returnSalesProviderContext(
                                                                  context,
                                                                ).currentCart().getCartItemsAll().reversed.toList();

                                                            List<
                                                              TempCartItem
                                                            >
                                                            items =
                                                                returnSalesProviderContext(
                                                                  context,
                                                                ).currentCart().getCartItems().reversed.toList();
                                                            List<
                                                              TempCartItem
                                                            >
                                                            voidItems =
                                                                returnSalesProviderContext(
                                                                  context,
                                                                ).currentCart().getCartItemsVoid().reversed.toList();

                                                            if (allItems.isEmpty) {
                                                              return EmptyWidgetDisplay(
                                                                title:
                                                                    'Cart List Empty',
                                                                subText:
                                                                    'Start Adding Items to Cart To make Sales',
                                                                buttonText:
                                                                    'Add Item',
                                                                svg:
                                                                    productIconSvg,
                                                                theme:
                                                                    theme,
                                                                height:
                                                                    35,
                                                                action: () {
                                                                  // returnSalesProvider().removeListenerScanBarcode();
                                                                  showGeneralDialog(
                                                                    context:
                                                                        context,
                                                                    pageBuilder: (
                                                                      context,
                                                                      animation,
                                                                      secondaryAnimation,
                                                                    ) {
                                                                      return CustomBottomPanel(
                                                                        searchController:
                                                                            widget.searchController,
                                                                        close: () {
                                                                          Navigator.of(
                                                                            context,
                                                                          ).pop();
                                                                          widget.searchController.clear();
                                                                        },
                                                                        // products:
                                                                        //     products,
                                                                      );
                                                                    },
                                                                  ).then(
                                                                    (
                                                                      _,
                                                                    ) {
                                                                      returnSalesProvider().requestFocusScanBarcode();
                                                                      // returnSalesProvider().resetMultipleAddProcess();
                                                                    },
                                                                  );
                                                                },
                                                                altAction: () {
                                                                  returnSalesProvider().toggleAddToStock(
                                                                    false,
                                                                    context,
                                                                  );
                                                                  makeCustomSale(
                                                                    closeAction: () {
                                                                      Navigator.of(
                                                                        context,
                                                                      ).pop();
                                                                    },
                                                                    editCartItem: TempCartItem(
                                                                      isPercentageWastage:
                                                                          null,
                                                                      wastageAmount:
                                                                          null,
                                                                      manageSalesWastage:
                                                                          null,
                                                                      heightDimension:
                                                                          null,
                                                                      widthDimension:
                                                                          null,
                                                                      quantityType:
                                                                          1,
                                                                      priceUuid:
                                                                          null,
                                                                      unitUuid:
                                                                          null,
                                                                      itemUuid:
                                                                          null,
                                                                      uuid:
                                                                          uuidGen(),
                                                                      isVoid:
                                                                          false,
                                                                      qttyPerGroup:
                                                                          null,
                                                                      useGroupQuantity:
                                                                          false,
                                                                      useWholeSalePrice:
                                                                          false,
                                                                      setTotalPrice:
                                                                          returnSalesProvider().setTotalPrice,
                                                                      item: TempProductClass(
                                                                        manageSalesWastage:
                                                                            null,
                                                                        heightDimension:
                                                                            null,
                                                                        widthDimension:
                                                                            null,
                                                                        quantityType:
                                                                            1,
                                                                        pricesList:
                                                                            [],
                                                                        unitsList:
                                                                            [],
                                                                        useGroupUnit:
                                                                            false,
                                                                        categories:
                                                                            [],
                                                                        storageUuid:
                                                                            null,
                                                                        departmentName:
                                                                            returnDepartmentProvider().currentDepartment()?.name,
                                                                        departmentUuid:
                                                                            returnDepartmentProvider().currentDepartment()?.uuid,
                                                                        groupUnit:
                                                                            'Group(s)',
                                                                        qttyPerGroup:
                                                                            null,
                                                                        isManaged:
                                                                            false,
                                                                        uuid:
                                                                            uuidGen(),
                                                                        name:
                                                                            nameC.text,
                                                                        unit:
                                                                            'Unit(s)',
                                                                        isRefundable:
                                                                            false,
                                                                        costPrice:
                                                                            double.tryParse(
                                                                              costPriceC.text.replaceAll(
                                                                                ',',
                                                                                '',
                                                                              ),
                                                                            ) ??
                                                                            0,
                                                                        sellingPrice: double.tryParse(
                                                                          sellingPriceC.text.replaceAll(
                                                                            ',',
                                                                            '',
                                                                          ),
                                                                        ),
                                                                        wholeSalePrice: double.tryParse(
                                                                          wholeSalePriceC.text.replaceAll(
                                                                            ',',
                                                                            '',
                                                                          ),
                                                                        ),
                                                                        quantity:
                                                                            0,
                                                                        shopId:
                                                                            returnShopProvider().userShop()!.shopId!,
                                                                        setCustomPrice:
                                                                            true,
                                                                      ),
                                                                      addToStock:
                                                                          true,
                                                                      quantity:
                                                                          0,
                                                                      discount:
                                                                          null,
                                                                      setCustomPrice:
                                                                          true,
                                                                    ),
                                                                  );
                                                                },
                                                                altActionText:
                                                                    'Add Custom Item',
                                                                altIcon:
                                                                    Icons.add,
                                                              );
                                                            } else {
                                                              return ListView(
                                                                children: [
                                                                  Column(
                                                                    children:
                                                                        cartSectionEntries(items).map(
                                                                          (
                                                                            entry,
                                                                          ) {
                                                                            if (entry.isHeading) {
                                                                              return CartSectionHeading(
                                                                                title: entry.heading!,
                                                                                theme: theme,
                                                                              );
                                                                            }
                                                                            final item = entry.line!;
                                                                            return CartItemMain(
                                                                              deleteCartItem: () async {
                                                                                showDialog(
                                                                                  context:
                                                                                      context,
                                                                                  builder: (
                                                                                    confirmContext,
                                                                                  ) {
                                                                                    return ConfirmationAlert(
                                                                                      theme:
                                                                                          theme,
                                                                                      message:
                                                                                          'You want to remove an Item from the List, are you sure you want to proceed?',
                                                                                      title:
                                                                                          'Remove Item?',
                                                                                      action: () async {
                                                                                        if (returnShopProvider().userShop()?.trackCart ==
                                                                                            true) {
                                                                                          var res = await pinCodeActionWithComment(
                                                                                            isMain:
                                                                                                false,
                                                                                            context:
                                                                                                context,
                                                                                          );
                                                                                          if (res.verified &&
                                                                                              context.mounted) {
                                                                                            Navigator.of(
                                                                                              confirmContext,
                                                                                            ).pop();
                                                                                            returnSalesProvider().removeItemFromCart(
                                                                                              item,
                                                                                              context,
                                                                                              voidReason:
                                                                                                  res.comment,
                                                                                            );
                                                                                          }
                                                                                        } else {
                                                                                          Navigator.of(
                                                                                            confirmContext,
                                                                                          ).pop();
                                                                                          returnSalesProvider().removeItemFromCart(
                                                                                            item,
                                                                                            context,
                                                                                          );
                                                                                        }
                                                                                      },
                                                                                    );
                                                                                  },
                                                                                );
                                                                              },
                                                                              editAction: () {
                                                                                // A service line opens the service dialog,
                                                                                // never the custom-item dialog.
                                                                                if (item.isServiceLine) {
                                                                                  editServiceLine(
                                                                                    context: context,
                                                                                    line: item,
                                                                                  );
                                                                                  return;
                                                                                }
                                                                                if (returnData()
                                                                                    .productList()
                                                                                    .where(
                                                                                      (
                                                                                        product,
                                                                                      ) =>
                                                                                          product.uuid ==
                                                                                          (item.itemUuid ??
                                                                                              item.item.uuid),
                                                                                    )
                                                                                    .isNotEmpty) {
                                                                                  selectProductSales(
                                                                                    useTempCart:
                                                                                        false,
                                                                                    priceNode:
                                                                                        priceNode,
                                                                                    isEdit:
                                                                                        true,
                                                                                    theme:
                                                                                        theme,
                                                                                    closeAction:
                                                                                        () {},
                                                                                    priceController:
                                                                                        priceController,
                                                                                    qttyNode:
                                                                                        qttyNode,
                                                                                    quantityController:
                                                                                        quantityController,
                                                                                    searchController:
                                                                                        widget.searchController,
                                                                                    // productQuantity:
                                                                                    //     item.quantity,
                                                                                    context:
                                                                                        context,
                                                                                    cartItemTemp:
                                                                                        item.copyWith(),
                                                                                  );
                                                                                } else {
                                                                                  returnSalesProvider().toggleAddToStock(
                                                                                    false,
                                                                                    context,
                                                                                  );
                                                                                  makeCustomSale(
                                                                                    closeAction: () {
                                                                                      Navigator.of(
                                                                                        context,
                                                                                      ).pop();
                                                                                    },
                                                                                    editCartItem:
                                                                                        item,
                                                                                  );
                                                                                }
                                                                              },
                                                                              theme:
                                                                                  theme,
                                                                              cartItem:
                                                                                  item,
                                                                            );
                                                                          },
                                                                        ).toList(),
                                                                  ),
                                                                  Visibility(
                                                                    visible:
                                                                        returnSalesProviderContext(
                                                                          context,
                                                                        ).currentCart().getCartItemsVoid().isNotEmpty,
                                                                    child: Column(
                                                                      children: [
                                                                        Divider(
                                                                          height:
                                                                              20,
                                                                        ),
                                                                        Column(
                                                                          children:
                                                                              voidItems.map(
                                                                                (
                                                                                  item,
                                                                                ) {
                                                                                  return CartItemMain(
                                                                                    deleteCartItem: () async {
                                                                                      showDialog(
                                                                                        context:
                                                                                            context,
                                                                                        builder: (
                                                                                          confirmContext,
                                                                                        ) {
                                                                                          return ConfirmationAlert(
                                                                                            theme:
                                                                                                theme,
                                                                                            message:
                                                                                                'You want to remove an Item from the List, are you sure you want to proceed?',
                                                                                            title:
                                                                                                'Remove Item?',
                                                                                            action: () async {
                                                                                              if (returnShopProvider().userShop()?.trackCart ==
                                                                                                  true) {
                                                                                                var res = await pinCodeActionWithComment(
                                                                                                  isMain:
                                                                                                      false,
                                                                                                  context:
                                                                                                      context,
                                                                                                );
                                                                                                if (res.verified &&
                                                                                                    context.mounted) {
                                                                                                  Navigator.of(
                                                                                                    confirmContext,
                                                                                                  ).pop();
                                                                                                  returnSalesProvider().removeItemFromCart(
                                                                                                    item,
                                                                                                    context,
                                                                                                    voidReason:
                                                                                                        res.comment,
                                                                                                  );
                                                                                                }
                                                                                              } else {
                                                                                                Navigator.of(
                                                                                                  confirmContext,
                                                                                                ).pop();
                                                                                                returnSalesProvider().removeItemFromCart(
                                                                                                  item,
                                                                                                  context,
                                                                                                );
                                                                                              }
                                                                                            },
                                                                                          );
                                                                                        },
                                                                                      );
                                                                                    },
                                                                                    editAction: () {
                                                                                      // Removed service lines aren't edited.
                                                                                      if (item.isServiceLine) return;
                                                                                      if (returnData()
                                                                                          .productList()
                                                                                          .where(
                                                                                            (
                                                                                              product,
                                                                                            ) =>
                                                                                                product.uuid ==
                                                                                                (item.itemUuid ??
                                                                                                    item.item.uuid),
                                                                                          )
                                                                                          .isNotEmpty) {
                                                                                        selectProductSales(
                                                                                          useTempCart:
                                                                                              false,
                                                                                          priceNode:
                                                                                              priceNode,
                                                                                          isEdit:
                                                                                              true,
                                                                                          theme:
                                                                                              theme,
                                                                                          closeAction:
                                                                                              () {},
                                                                                          priceController:
                                                                                              priceController,
                                                                                          qttyNode:
                                                                                              qttyNode,
                                                                                          quantityController:
                                                                                              quantityController,
                                                                                          searchController:
                                                                                              widget.searchController,
                                                                                          // productQuantity:
                                                                                          //     item.quantity,
                                                                                          context:
                                                                                              context,
                                                                                          cartItemTemp:
                                                                                              item.copyWith(),
                                                                                        );
                                                                                      } else {
                                                                                        returnSalesProvider().toggleAddToStock(
                                                                                          false,
                                                                                          context,
                                                                                        );
                                                                                        makeCustomSale(
                                                                                          closeAction: () {
                                                                                            Navigator.of(
                                                                                              context,
                                                                                            ).pop();
                                                                                          },
                                                                                          editCartItem:
                                                                                              item,
                                                                                        );
                                                                                      }
                                                                                    },
                                                                                    theme:
                                                                                        theme,
                                                                                    cartItem:
                                                                                        item,
                                                                                  );
                                                                                },
                                                                              ).toList(),
                                                                        ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                ],
                                                              );
                                                            }
                                                          },
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              SalesTypeSwitchContainer(),
                                            ],
                                          ),
                                        ),
                                        Visibility(
                                          visible:
                                              showBottomPanel,
                                          child: CustomBottomPanel(
                                            searchController:
                                                widget
                                                    .searchController,
                                            close: () {
                                              setState(() {
                                                showBottomPanel =
                                                    false;
                                                widget
                                                    .searchController
                                                    .clear();
                                                // returnSalesProvider()
                                                //     .resetMultipleAddProcess();
                                              });
                                            },
                                          ),
                                        ),
                                        Visibility(
                                          visible:
                                              returnSalesProviderContext(
                                                    context,
                                                  )
                                                  .currentCart()
                                                  .cartItems
                                                  .isNotEmpty &&
                                              screenWidth(
                                                    context,
                                                  ) <
                                                  tabletScreen,
                                          child: Align(
                                            alignment:
                                                Alignment(
                                                  0.9,
                                                  0.1,
                                                ),
                                            child: Material(
                                              color:
                                                  Colors
                                                      .transparent,
                                              child: Ink(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        15,
                                                      ),
                                                  boxShadow: [
                                                    BoxShadow(
                                                      color: const Color.fromARGB(
                                                        35,
                                                        0,
                                                        0,
                                                        0,
                                                      ),
                                                      blurRadius:
                                                          10,
                                                    ),
                                                  ],
                                                ),
                                                child: InkWell(
                                                  mouseCursor:
                                                      SystemMouseCursors
                                                          .click,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        15,
                                                      ),
                                                  onTap: () {
                                                    showGeneralDialog(
                                                      context:
                                                          context,
                                                      pageBuilder: (
                                                        context,
                                                        animation,
                                                        secondaryAnimation,
                                                      ) {
                                                        return MyCalculator();
                                                      },
                                                    );
                                                  },
                                                  child: Container(
                                                    height:
                                                        60,
                                                    width:
                                                        60,
                                                    decoration: BoxDecoration(
                                                      borderRadius: BorderRadius.circular(
                                                        15,
                                                      ),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: const Color.fromARGB(
                                                            35,
                                                            0,
                                                            0,
                                                            0,
                                                          ),
                                                          blurRadius:
                                                              10,
                                                        ),
                                                      ],
                                                      color:
                                                          Colors.white,
                                                    ),
                                                    child: Center(
                                                      child: Icon(
                                                        size:
                                                            30,
                                                        Icons.calculate_outlined,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 15),
                        Expanded(
                          flex:
                              screenWidth(context) <
                                      tabletScreen
                                  ? 6
                                  : 5,
                          child: Container(
                            height: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius:
                                  BorderRadius.only(
                                    topLeft:
                                        Radius.circular(15),
                                    topRight:
                                        Radius.circular(15),
                                  ),
                            ),
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(
                                    15,
                                    20,
                                    15,
                                    15,
                                  ),
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .start,
                                  children: [
                                    ProjectDisplayWidget(),
                                    Container(
                                      height: 40,
                                      padding:
                                          EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 5,
                                          ),
                                      width:
                                          double.infinity,
                                      decoration: BoxDecoration(
                                        borderRadius:
                                            BorderRadius.circular(
                                              8,
                                            ),
                                        color: Colors.white,
                                      ),
                                      child: Row(
                                        children: [
                                          CartQueueDesktop(
                                            theme: theme,
                                          ),
                                          SizedBox(
                                            width: 10,
                                          ),
                                          Visibility(
                                            child: SubWrapper(
                                              isVisible:
                                                  !SalesAuthAction().numberOfCartsAction(
                                                    context:
                                                        context,
                                                  ),
                                              mainWidget: Material(
                                                color:
                                                    Colors
                                                        .transparent,
                                                child: Ink(
                                                  decoration: BoxDecoration(
                                                    color:
                                                        theme.lightModeColor.prColor300,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          5,
                                                        ),
                                                  ),
                                                  child: InkWell(
                                                    mouseCursor:
                                                        SystemMouseCursors.click,
                                                    onTap: () async {
                                                      await returnSalesProvider().addNewCart(
                                                        context,
                                                        TempCart(
                                                          tempCartItems:
                                                              null,
                                                          comment:
                                                              null,
                                                          timeOfDay:
                                                              null,
                                                          hasPrintedDocket:
                                                              false,
                                                          subStaffName:
                                                              null,
                                                          customDate:
                                                              null,
                                                          departmentName:
                                                              null,
                                                          departmentUuid:
                                                              null,
                                                          staffId:
                                                              currentUser().userId,
                                                          staffName:
                                                              "${currentUser().name} ${currentUser().lastName}",
                                                          cartItems:
                                                              [],
                                                          cartItemTypeIndex:
                                                              1,
                                                          orderUuidEdit:
                                                              null,
                                                        ),
                                                      );
                                                      returnSalesProvider()
                                                          .requestFocusScanBarcode();
                                                    },
                                                    child: Container(
                                                      padding:
                                                          EdgeInsets.all(
                                                            4,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(
                                                          5,
                                                        ),
                                                      ),
                                                      child: Icon(
                                                        color:
                                                            Colors.white,
                                                        size:
                                                            15,
                                                        Icons.add,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SubStaffSelectionWidget(),
                                    Padding(
                                      padding:
                                          const EdgeInsets.only(
                                            top: 10.0,
                                          ),
                                      child: BarcodeAndSearchTextField(
                                        searchController:
                                            widget
                                                .searchController,
                                        theme: theme,
                                        priceNode:
                                            priceNode,
                                        qtyNode: qttyNode,
                                        priceController:
                                            priceController,
                                        quantityController:
                                            quantityController,
                                        close: () {},
                                      ),
                                    ),
                                    SizedBox(height: 10),
                                    Material(
                                      color:
                                          Colors
                                              .transparent,
                                      child: Column(
                                        mainAxisSize:
                                            MainAxisSize
                                                .min,
                                        spacing: 10,
                                        children: [
                                          Visibility(
                                            visible:
                                                returnData()
                                                    .productList()
                                                    .isNotEmpty,
                                            child: Ink(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      5,
                                                    ),
                                                color:
                                                    theme
                                                        .lightModeColor
                                                        .prColor300,
                                              ),
                                              child: InkWell(
                                                mouseCursor:
                                                    SystemMouseCursors
                                                        .click,
                                                onTap: () async {
                                                  // returnSalesProvider()
                                                  //     .removeListenerScanBarcode();
                                                  showGeneralDialog(
                                                    context:
                                                        context,
                                                    pageBuilder: (
                                                      context,
                                                      animation,
                                                      secondaryAnimation,
                                                    ) {
                                                      return CustomBottomPanel(
                                                        searchController:
                                                            widget.searchController,
                                                        close: () {
                                                          Navigator.of(
                                                            context,
                                                          ).pop();
                                                        },
                                                      );
                                                    },
                                                  ).then((
                                                    _,
                                                  ) {
                                                    // returnSalesProvider()
                                                    //     .addListenerScanBarcode();
                                                    setState(() {
                                                      returnSalesProvider()
                                                          .requestFocusScanBarcode();
                                                      // returnSalesProvider()
                                                      //     .resetMultipleAddProcess();
                                                    });
                                                  });
                                                },
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(
                                                    vertical:
                                                        11,
                                                  ),
                                                  child: Center(
                                                    child: Text(
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme.mobileTexts.b3.fontSize,
                                                        color:
                                                            Colors.white,
                                                      ),
                                                      'Add Item',
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          SubWrapper(
                                            isVisible:
                                                !SalesAuthAction()
                                                    .addCustomItemToCartAction(
                                                      context:
                                                          context,
                                                    ),
                                            mainWidget: Ink(
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      5,
                                                    ),
                                                border: Border.all(
                                                  color:
                                                      theme
                                                          .lightModeColor
                                                          .prColor300,
                                                ),
                                              ),
                                              child: InkWell(
                                                mouseCursor:
                                                    SystemMouseCursors
                                                        .click,
                                                onTap: () {
                                                  SalesAuthAction().printReceiptAction(
                                                    context:
                                                        context,
                                                    action: () {
                                                      returnSalesProvider().toggleAddToStock(
                                                        false,
                                                        context,
                                                      );
                                                      makeCustomSale(
                                                        closeAction: () {
                                                          Navigator.of(
                                                            context,
                                                          ).pop();
                                                        },
                                                        editCartItem: TempCartItem(
                                                          isPercentageWastage:
                                                              null,
                                                          wastageAmount:
                                                              null,
                                                          manageSalesWastage:
                                                              null,
                                                          heightDimension:
                                                              null,
                                                          widthDimension:
                                                              null,
                                                          quantityType:
                                                              1,
                                                          priceUuid:
                                                              null,
                                                          unitUuid:
                                                              null,
                                                          itemUuid:
                                                              null,
                                                          uuid:
                                                              uuidGen(),
                                                          isVoid:
                                                              false,
                                                          qttyPerGroup:
                                                              null,
                                                          useGroupQuantity:
                                                              false,
                                                          useWholeSalePrice:
                                                              false,
                                                          setTotalPrice:
                                                              returnSalesProvider().setTotalPrice,
                                                          item: TempProductClass(
                                                            manageSalesWastage:
                                                                null,
                                                            heightDimension:
                                                                null,
                                                            widthDimension:
                                                                null,
                                                            quantityType:
                                                                1,
                                                            pricesList:
                                                                [],
                                                            unitsList:
                                                                [],
                                                            categories:
                                                                [],
                                                            useGroupUnit:
                                                                false,
                                                            storageUuid:
                                                                null,
                                                            departmentName:
                                                                returnDepartmentProvider().currentDepartment()?.name,
                                                            departmentUuid:
                                                                returnDepartmentProvider().currentDepartment()?.uuid,
                                                            groupUnit:
                                                                'Group(s)',
                                                            qttyPerGroup:
                                                                null,
                                                            isManaged:
                                                                false,
                                                            uuid:
                                                                uuidGen(),
                                                            name:
                                                                nameC.text,
                                                            unit:
                                                                'Unit(s)',
                                                            isRefundable:
                                                                false,
                                                            costPrice:
                                                                double.tryParse(
                                                                  costPriceC.text.replaceAll(
                                                                    ',',
                                                                    '',
                                                                  ),
                                                                ) ??
                                                                0,
                                                            sellingPrice: double.tryParse(
                                                              sellingPriceC.text.replaceAll(
                                                                ',',
                                                                '',
                                                              ),
                                                            ),
                                                            wholeSalePrice: double.tryParse(
                                                              wholeSalePriceC.text.replaceAll(
                                                                ',',
                                                                '',
                                                              ),
                                                            ),
                                                            quantity:
                                                                0,
                                                            shopId:
                                                                returnShopProvider().userShop()!.shopId!,
                                                            setCustomPrice:
                                                                true,
                                                          ),
                                                          addToStock:
                                                              true,
                                                          quantity:
                                                              0,
                                                          discount:
                                                              null,
                                                          setCustomPrice:
                                                              true,
                                                        ),
                                                      );
                                                    },
                                                  );
                                                },
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(
                                                    vertical:
                                                        9,
                                                  ),
                                                  child: Center(
                                                    child: Text(
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme.mobileTexts.b3.fontSize,
                                                      ),
                                                      'Add Custom Item',
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                          Visibility(
                                            visible:
                                                returnShopProvider()
                                                    .userShop()
                                                    ?.printSalesDocket ==
                                                true,
                                            child: SubWrapper(
                                              isVisible:
                                                  !SalesAuthAction().printReceiptAction(
                                                    context:
                                                        context,
                                                  ),
                                              mainWidget: Ink(
                                                decoration: BoxDecoration(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        5,
                                                      ),
                                                  border: Border.all(
                                                    color:
                                                        theme.lightModeColor.prColor300,
                                                  ),
                                                ),
                                                child: InkWell(
                                                  mouseCursor:
                                                      SystemMouseCursors
                                                          .click,
                                                  onTap: () {
                                                    if (returnSalesProvider()
                                                        .currentCart()
                                                        .cartItems
                                                        .isNotEmpty) {
                                                      SalesAuthAction().printReceiptAction(
                                                        context:
                                                            context,
                                                        action: () {
                                                          List<
                                                            TempCartItem
                                                          >
                                                          list =
                                                              [];
                                                          bool
                                                          showTotal =
                                                              false;
                                                          int
                                                          selectAllVersion =
                                                              0;
                                                          showDialog(
                                                            context:
                                                                context,
                                                            builder: (
                                                              firstContext,
                                                            ) {
                                                              return StatefulBuilder(
                                                                builder: (
                                                                  secondContext,
                                                                  setState,
                                                                ) {
                                                                  return DialogTemplate(
                                                                    theme:
                                                                        theme,
                                                                    actionButtonText:
                                                                        'Print Docket',
                                                                    message:
                                                                        'Select items and quantities to print for this docket',
                                                                    title:
                                                                        'Select Item(s)',
                                                                    action: () {
                                                                      showDialog(
                                                                        context:
                                                                            context,
                                                                        builder: (
                                                                          confirmContext,
                                                                        ) {
                                                                          return ConfirmationAlert(
                                                                            theme:
                                                                                theme,
                                                                            message:
                                                                                'You are about to print docket slip for this cart. Are you sure you want to proceed?',
                                                                            title:
                                                                                'Print Docket Slip',
                                                                            action: () async {
                                                                              Navigator.of(
                                                                                confirmContext,
                                                                              ).pop();
                                                                              final itemsToPrint =
                                                                                  list
                                                                                      .where(
                                                                                        (
                                                                                          i,
                                                                                        ) =>
                                                                                            i.quantity >
                                                                                            0,
                                                                                      )
                                                                                      .toList();
                                                                              if (itemsToPrint.isEmpty) {
                                                                                itemsToPrint.addAll(
                                                                                  returnSalesProvider().currentCart().cartItems.where(
                                                                                    (
                                                                                      i,
                                                                                    ) =>
                                                                                        i.quantity >
                                                                                        0,
                                                                                  ),
                                                                                );
                                                                              }
                                                                              final ts =
                                                                                  DateTime.now().microsecondsSinceEpoch.toString();
                                                                              final fileName =
                                                                                  'DocketSlip${ts.length > 5 ? ts.substring(ts.length - 5) : ts}';
                                                                              final waiterName =
                                                                                  returnSalesProvider().currentMainCart().subStaff?.staffName ??
                                                                                  'Not Set';
                                                                              if (kIsWeb) {
                                                                                var res = await downloadDocket(
                                                                                  setTotal:
                                                                                      showTotal,
                                                                                  items:
                                                                                      itemsToPrint,
                                                                                  cart:
                                                                                      returnSalesProvider().currentCart(),
                                                                                  context:
                                                                                      context,
                                                                                  fileName:
                                                                                      fileName,
                                                                                  waiter:
                                                                                      waiterName,
                                                                                );
                                                                                if (res &&
                                                                                    firstContext.mounted) {
                                                                                  Navigator.of(
                                                                                    firstContext,
                                                                                  ).pop();
                                                                                }
                                                                              } else {
                                                                                var res = await printDocket(
                                                                                  setTotal:
                                                                                      showTotal,
                                                                                  items:
                                                                                      itemsToPrint,
                                                                                  cart:
                                                                                      returnSalesProvider().currentCart(),
                                                                                  context:
                                                                                      context,
                                                                                  fileName:
                                                                                      fileName,
                                                                                  waiter:
                                                                                      waiterName,
                                                                                );
                                                                                if (res &&
                                                                                    firstContext.mounted) {
                                                                                  Navigator.of(
                                                                                    firstContext,
                                                                                  ).pop();
                                                                                }
                                                                              }
                                                                            },
                                                                          );
                                                                        },
                                                                      );
                                                                    },
                                                                    widget: SizedBox(
                                                                      width:
                                                                          460,
                                                                      height: (screenHeight(
                                                                                context,
                                                                              ) -
                                                                              280)
                                                                          .clamp(
                                                                            280.0,
                                                                            460.0,
                                                                          ),
                                                                      child: Column(
                                                                        children: [
                                                                          Builder(
                                                                            builder: (
                                                                              context,
                                                                            ) {
                                                                              final cartItems =
                                                                                  returnSalesProvider().currentCart().cartItems;
                                                                              final selectedCount =
                                                                                  list.length;
                                                                              final totalCount =
                                                                                  cartItems.length;
                                                                              final allSelected =
                                                                                  totalCount >
                                                                                      0 &&
                                                                                  selectedCount >=
                                                                                      totalCount;
                                                                              return Padding(
                                                                                padding: const EdgeInsets.fromLTRB(
                                                                                  10,
                                                                                  12,
                                                                                  10,
                                                                                  8,
                                                                                ),
                                                                                child: Row(
                                                                                  mainAxisAlignment:
                                                                                      MainAxisAlignment.spaceBetween,
                                                                                  children: [
                                                                                    Container(
                                                                                      padding: const EdgeInsets.symmetric(
                                                                                        horizontal:
                                                                                            10,
                                                                                        vertical:
                                                                                            5,
                                                                                      ),
                                                                                      decoration: BoxDecoration(
                                                                                        color: theme.lightModeColor.prColor300.withValues(
                                                                                          alpha:
                                                                                              0.10,
                                                                                        ),
                                                                                        borderRadius: BorderRadius.circular(
                                                                                          20,
                                                                                        ),
                                                                                      ),
                                                                                      child: Text(
                                                                                        '$selectedCount of $totalCount selected',
                                                                                        style: TextStyle(
                                                                                          fontSize:
                                                                                              theme.mobileTexts.b4.fontSize,
                                                                                          fontWeight:
                                                                                              FontWeight.bold,
                                                                                          color:
                                                                                              theme.lightModeColor.prColor300,
                                                                                        ),
                                                                                      ),
                                                                                    ),
                                                                                    TextButton(
                                                                                      onPressed: () {
                                                                                        setState(
                                                                                          () {
                                                                                            if (allSelected) {
                                                                                              list.clear();
                                                                                              showTotal =
                                                                                                  false;
                                                                                            } else {
                                                                                              list
                                                                                                ..clear()
                                                                                                ..addAll(
                                                                                                  cartItems.map(
                                                                                                    (
                                                                                                      e,
                                                                                                    ) =>
                                                                                                        e.copyWith(),
                                                                                                  ),
                                                                                                );
                                                                                            }
                                                                                            selectAllVersion++;
                                                                                          },
                                                                                        );
                                                                                      },
                                                                                      child: Text(
                                                                                        allSelected
                                                                                            ? 'Clear All'
                                                                                            : 'Select All',
                                                                                        style: TextStyle(
                                                                                          fontSize:
                                                                                              theme.mobileTexts.b4.fontSize,
                                                                                          fontWeight:
                                                                                              FontWeight.bold,
                                                                                          color:
                                                                                              theme.lightModeColor.prColor300,
                                                                                        ),
                                                                                      ),
                                                                                    ),
                                                                                  ],
                                                                                ),
                                                                              );
                                                                            },
                                                                          ),
                                                                          Expanded(
                                                                            child: SingleChildScrollView(
                                                                              padding: const EdgeInsets.fromLTRB(
                                                                                10,
                                                                                4,
                                                                                10,
                                                                                12,
                                                                              ),
                                                                              child: Column(
                                                                                spacing:
                                                                                    8,
                                                                                children:
                                                                                    cartSectionEntries(
                                                                                      returnSalesProvider()
                                                                                          .currentCart()
                                                                                          .cartItems,
                                                                                    )
                                                                                        .map(
                                                                                          (
                                                                                            entry,
                                                                                          ) => entry.isHeading
                                                                                              ? CartSectionHeading(
                                                                                                title: entry.heading!,
                                                                                                theme: theme,
                                                                                              )
                                                                                              : DocketListTileWidget(
                                                                                            item:
                                                                                                entry.line!,
                                                                                            list:
                                                                                                list,
                                                                                            theme:
                                                                                                theme,
                                                                                            selectAllVersion:
                                                                                                selectAllVersion,
                                                                                            onSelectionChanged:
                                                                                                () => setState(
                                                                                                  () {},
                                                                                                ),
                                                                                          ),
                                                                                        )
                                                                                        .toList(),
                                                                              ),
                                                                            ),
                                                                          ),
                                                                          Container(
                                                                            margin: const EdgeInsets.fromLTRB(
                                                                              10,
                                                                              4,
                                                                              10,
                                                                              12,
                                                                            ),
                                                                            padding: const EdgeInsets.symmetric(
                                                                              horizontal:
                                                                                  14,
                                                                              vertical:
                                                                                  10,
                                                                            ),
                                                                            decoration: BoxDecoration(
                                                                              color:
                                                                                  Colors.grey.shade50,
                                                                              borderRadius: BorderRadius.circular(
                                                                                10,
                                                                              ),
                                                                              border: Border.all(
                                                                                color:
                                                                                    Colors.grey.shade200,
                                                                              ),
                                                                            ),
                                                                            child: Row(
                                                                              spacing:
                                                                                  10,
                                                                              children: [
                                                                                Icon(
                                                                                  Icons.receipt_long_rounded,
                                                                                  size:
                                                                                      18,
                                                                                  color:
                                                                                      theme.lightModeColor.prColor300,
                                                                                ),
                                                                                Expanded(
                                                                                  child: Column(
                                                                                    crossAxisAlignment:
                                                                                        CrossAxisAlignment.start,
                                                                                    mainAxisSize:
                                                                                        MainAxisSize.min,
                                                                                    children: [
                                                                                      Text(
                                                                                        'Print Total Bill',
                                                                                        style: TextStyle(
                                                                                          fontSize:
                                                                                              theme.mobileTexts.b3.fontSize,
                                                                                          fontWeight:
                                                                                              FontWeight.bold,
                                                                                        ),
                                                                                      ),
                                                                                      Text(
                                                                                        'Select all items and show total amount on docket',
                                                                                        style: TextStyle(
                                                                                          fontSize:
                                                                                              theme.mobileTexts.b4.fontSize,
                                                                                          color:
                                                                                              Colors.grey.shade600,
                                                                                        ),
                                                                                      ),
                                                                                    ],
                                                                                  ),
                                                                                ),
                                                                                MyToggleButton(
                                                                                  boolValue:
                                                                                      showTotal,
                                                                                  toggle: () {
                                                                                    setState(
                                                                                      () {
                                                                                        if (showTotal ==
                                                                                            true) {
                                                                                          showTotal =
                                                                                              false;
                                                                                          list.clear();
                                                                                        } else {
                                                                                          showTotal =
                                                                                              true;
                                                                                          list.clear();
                                                                                          list.addAll(
                                                                                            returnSalesProvider().currentCart().cartItems.map(
                                                                                              (
                                                                                                e,
                                                                                              ) =>
                                                                                                  e.copyWith(),
                                                                                            ),
                                                                                          );
                                                                                        }
                                                                                        selectAllVersion++;
                                                                                      },
                                                                                    );
                                                                                  },
                                                                                  theme:
                                                                                      theme,
                                                                                ),
                                                                              ],
                                                                            ),
                                                                          ),
                                                                        ],
                                                                      ),
                                                                    ),
                                                                  );
                                                                },
                                                              );
                                                            },
                                                          ).then(
                                                            (
                                                              _,
                                                            ) {
                                                              returnSalesProvider().requestFocusScanBarcode();
                                                              // returnSalesProvider().addListenerScanBarcode();
                                                            },
                                                          );
                                                        },
                                                      );
                                                    }
                                                  },
                                                  child: Container(
                                                    padding: EdgeInsets.symmetric(
                                                      vertical:
                                                          9,
                                                    ),
                                                    child: Center(
                                                      child: Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment.center,
                                                        spacing:
                                                            5,
                                                        children: [
                                                          Text(
                                                            style: TextStyle(
                                                              fontSize:
                                                                  theme.mobileTexts.b3.fontSize,
                                                            ),
                                                            'Print Docket',
                                                          ),
                                                          Icon(
                                                            size:
                                                                18,
                                                            color:
                                                                Colors.grey,
                                                            Icons.print_rounded,
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment
                                              .spaceBetween,
                                      children: [
                                        Text(
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b4
                                                    .fontSize,
                                          ),
                                          'Subtotal',
                                        ),
                                        Text(
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b4
                                                    .fontSize,
                                            // fontWeight: FontWeight.bold,
                                          ),
                                          formatMoneyBig(
                                            amount:
                                                returnSalesProviderContext(
                                                  context,
                                                ).calcSubTotal(),
                                            context:
                                                context,
                                          ),
                                        ),
                                      ],
                                    ),
                                    Visibility(
                                      visible:
                                          returnSalesProviderContext(
                                                    context,
                                                  )
                                                  .currentCart()
                                                  .discount !=
                                              null ||
                                          returnSalesProviderContext(
                                                    context,
                                                  )
                                                  .currentCart()
                                                  .fixedDiscount !=
                                              null,
                                      child: Column(
                                        children: [
                                          SizedBox(
                                            height: 5,
                                          ),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment
                                                    .spaceBetween,
                                            children: [
                                              Row(
                                                children: [
                                                  Text(
                                                    style: TextStyle(
                                                      fontSize:
                                                          theme.mobileTexts.b4.fontSize,
                                                      // fontWeight: FontWeight.bold,
                                                    ),
                                                    'Discount',
                                                  ),
                                                  Visibility(
                                                    visible:
                                                        returnSalesProviderContext(
                                                          context,
                                                        ).currentCart().discount !=
                                                        null,
                                                    child: Text(
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme.mobileTexts.b4.fontSize,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        // fontWeight: FontWeight.bold,
                                                      ),
                                                      ' (${returnSalesProviderContext(context).currentCart().discount?.toString()}%)',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Text(
                                                style: TextStyle(
                                                  fontSize:
                                                      theme
                                                          .mobileTexts
                                                          .b4
                                                          .fontSize,
                                                  // fontWeight: FontWeight.bold,
                                                ),
                                                '- ${formatMoney(returnSalesProviderContext(context).calcDiscountMain(), context)}',
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      children: [
                                        SizedBox(height: 5),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment
                                                  .spaceBetween,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b4.fontSize,
                                                    // fontWeight: FontWeight.bold,
                                                  ),
                                                  'VAT',
                                                ),
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b4.fontSize,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                    // fontWeight: FontWeight.bold,
                                                  ),
                                                  ' (${returnShopProvider().getVat()}%)',
                                                ),
                                              ],
                                            ),
                                            Text(
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b4
                                                        .fontSize,
                                                // fontWeight: FontWeight.bold,
                                              ),
                                              formatMoney(
                                                returnSalesProviderContext(
                                                  context,
                                                ).calcVatAmount(),
                                                context,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    Visibility(
                                      visible:
                                          returnShopProvider(
                                            context:
                                                context,
                                          ).getServiceChargePercent() >
                                          0,
                                      child: Padding(
                                        padding:
                                            const EdgeInsets.only(
                                              top: 4,
                                            ),
                                        child: Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment
                                                  .spaceBetween,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b4.fontSize,
                                                  ),
                                                  'Service Charge',
                                                ),
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b4.fontSize,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                  ),
                                                  ' (${returnShopProvider(context: context).getServiceChargePercent()}%)',
                                                ),
                                              ],
                                            ),
                                            Text(
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b4
                                                        .fontSize,
                                              ),
                                              formatMoney(
                                                returnSalesProviderContext(
                                                  context,
                                                ).calcServiceChargeAmount(),
                                                context,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: 5),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment
                                              .spaceBetween,
                                      children: [
                                        Text(
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b2
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .bold,
                                          ),
                                          'Total',
                                        ),
                                        Text(
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b2
                                                    .fontSize,
                                            fontWeight:
                                                FontWeight
                                                    .bold,
                                          ),
                                          formatMoneyBig(
                                            amount:
                                                returnSalesProviderContext(
                                                  context,
                                                ).calcFinalTotal(),
                                            context:
                                                context,
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 5),

                                    DiscountSetterWidget(
                                      discountPercentController:
                                          discountPercentController,
                                      addListener: () {
                                        returnSalesProvider()
                                            .requestFocusScanBarcode();
                                      },
                                      removeListener: () {},
                                    ),
                                    SizedBox(height: 10),
                                    MainButtonP(
                                      themeProvider: theme,
                                      action: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (
                                              context,
                                            ) {
                                              return MakeSalesTwo();
                                            },
                                          ),
                                        ).then((_) {
                                          if (context
                                              .mounted) {
                                            // returnSalesProvider()
                                            //     .addListenerScanBarcode();
                                            setState(() {
                                              returnSalesProvider()
                                                  .requestFocusScanBarcode();
                                            });
                                          }
                                        });
                                      },
                                      text: 'Proceed',
                                    ),
                                    SizedBox(height: 20),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    // return Scaffold(appBar: AppBar());
  }
}

class SalesTypeSwitchContainer extends StatefulWidget {
  const SalesTypeSwitchContainer({super.key});

  @override
  State<SalesTypeSwitchContainer> createState() =>
      _SalesTypeSwitchContainerState();
}

class _SalesTypeSwitchContainerState
    extends State<SalesTypeSwitchContainer> {
  ScrollController scrollController = ScrollController();
  @override
  Widget build(BuildContext context) {
    return Visibility(
      visible: !currentCart(context: context).isReceiptEdit,
      child: Scrollbar(
        controller: scrollController,
        trackVisibility: true,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(
            10,
            10,
            10,
            10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            color: Colors.grey.shade100,
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            scrollDirection: Axis.horizontal,
            child: Material(
              color: Colors.transparent,
              child: Row(
                spacing: 8,
                children: [
                  SalesTypeSwitchButton(
                    action: null,
                    index: 1,
                  ),
                  SalesTypeSwitchButton(
                    action: null,
                    index: 2,
                  ),
                  Visibility(
                    visible: authorization(
                      authorized:
                          Authorizations().manageOrders,
                    ),
                    child: SalesTypeSwitchButton(
                      action: null,
                      index: 3,
                    ),
                  ),
                  Visibility(
                    visible:
                        currentCart(
                          context: context,
                        ).canUseDraft(),
                    child: SalesTypeSwitchButton(
                      action: null,
                      index: 4,
                    ),
                  ),
                  DraftsButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SalesTypeSwitchButton extends StatelessWidget {
  final int index;
  final Function()? action;
  final String? title;
  const SalesTypeSwitchButton({
    super.key,
    required this.action,
    this.title,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return SubWrapper(
      mainWidget: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            color: currentCart(
              context: context,
            ).getCartColor(index: index, theme: theme),
          ),
          child: InkWell(
            onTap: () {
              if (action != null) {
                action!();
              }
              // print(
              //   'Main Cart Length: ${returnSalesProvider().mainCartQueue.length}',
              // );
              // for (var cartItem
              //     in returnSalesProvider().mainCartQueue) {
              //   print(
              //     'Main Cart: ${cartItem.cartQueue.length}',
              //   );
              //   for (var item in cartItem.cartQueue.where(
              //     (item) => item.cartItemTypeIndex != 3,
              //   )) {
              //     print(item.cartItems.length);
              //     print('Type: ${item.cartItemTypeIndex}');
              //   }
              // }

              returnSalesProvider().switchInvoiceSale(
                value: index,
                context: context,
              );
            },
            mouseCursor: SystemMouseCursors.click,
            child: Container(
              padding: EdgeInsets.symmetric(
                vertical: 5,
                horizontal: 15,
              ),
              child: Row(
                children: [
                  Text(
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      color: currentCart(
                        context: context,
                      ).getCartTextColor(
                        index: index,
                        theme: theme,
                      ),
                      fontWeight:
                          currentCart(
                                    context: context,
                                  ).cartItemTypeIndex ==
                                  index
                              ? FontWeight.bold
                              : FontWeight.normal,
                    ),
                    title ??
                        currentCart(
                          context: context,
                        ).getSpecificSalesType(
                          index: index,
                        ),
                  ),
                  Visibility(
                    visible:
                        currentCart().cartItemTypeIndex ==
                        index,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 10.0,
                      ),
                      child: Icon(
                        size: 16,
                        color: Colors.white,
                        Icons.check,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      isVisible:
          index == 2
              ? !SalesAuthAction().invoiceManagementAction(
                context: context,
              )
              : index == 3
              ? !SalesAuthAction().manageOrdersAction(
                context: context,
              )
              : false,
    );
  }
}





// 
