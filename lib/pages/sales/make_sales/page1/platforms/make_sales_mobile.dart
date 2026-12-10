import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/small_button_main.dart';
import 'package:stockall/components/buttons/toggle_total_price.dart';
import 'package:stockall/components/cart_queue/cart_queue_mobile.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/components/major/empty_widget_display.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/my_calculator.dart';
import 'package:stockall/components/pin_code_widget/my_pin_code_widget.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/scan_barcode.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/add_product_one/add_product.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/project_display_widget.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/sub_staff_selection_widget.dart';
import 'package:stockall/pages/sales/make_sales/page2/make_sales_two.dart';
import 'package:stockall/pages/sales/total_sales/total_sales_page.dart';
import 'package:stockall/components/drafts/drafts_list_sheet.dart';

class MakeSalesMobile extends StatefulWidget {
  final TextEditingController searchController;
  final bool? isMain;
  // final bool? isInvoice;
  const MakeSalesMobile({
    super.key,
    required this.searchController,
    this.isMain,
    // this.isInvoice,
  });

  @override
  State<MakeSalesMobile> createState() =>
      _MakeSalesMobileState();
}

class _MakeSalesMobileState extends State<MakeSalesMobile> {
  bool isLoading = false;
  TextEditingController quantityController =
      TextEditingController();
  TextEditingController priceController =
      TextEditingController();
  final discountPercentController = TextEditingController();

  String formatSellingPriceEdit(TempCartItem cartItem) {
    if (priceController.text.isNotEmpty) {
      if (returnSalesProvider().setTotalPrice) {
        return priceController.text.replaceAll(',', '');
      } else {
        return (double.parse(
                  priceController.text.isNotEmpty
                      ? priceController.text.replaceAll(
                        ',',
                        '',
                      )
                      : '0',
                ) *
                qqty.toDouble())
            .toString();
      }
    } else {
      return (qqty *
              (cartItem
                      .getItem()
                      ?.getPrimaryPrice()
                      .priceValue ??
                  1))
          .toString();
    }
  }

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
      if (returnSalesProvider().setTotalPrice) {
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

  void makeCustomSale({
    required TempCartItem editCartItem,
    required Function() closeAction,
  }) {
    SalesAuthAction().addCustomItemToCartAction(
      context: context,
      action: () {
        double existingQtty = editCartItem.quantity;
        var theme = returnTheme(context, listen: false);
        TempCartItem cartItem = editCartItem.copyWith();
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
                                            FontWeight.bold,
                                      ),
                                      'Add Item to your Stock?',
                                    ),
                                    InkWell(
                                      mouseCursor:
                                          SystemMouseCursors
                                              .click,
                                      onTap: () {
                                        var salesProvider =
                                            returnSalesProvider();
                                        showDialog(
                                          context: context,
                                          builder: (
                                            context,
                                          ) {
                                            return ConfirmationAlert(
                                              theme: theme,
                                              message:
                                                  salesProvider
                                                          .addToStock
                                                      ? 'This item will not be added to your stock after this sale, are you sure you want to proceed?'
                                                      : 'This item will be automatically added to your stock after this sale, are you sure you want to proceed?',
                                              title:
                                                  !salesProvider
                                                          .addToStock
                                                      ? 'Add to Stock?'
                                                      : 'Are you Sure?',
                                              action: () async {
                                                Navigator.of(
                                                  context,
                                                ).pop();
                                                salesProvider.toggleAddToStock(
                                                  salesProvider
                                                          .addToStock
                                                      ? false
                                                      : true,
                                                  context,
                                                );
                                              },
                                            );
                                          },
                                        );
                                      },
                                      child: Container(
                                        width: 50,
                                        padding:
                                            EdgeInsets.symmetric(
                                              horizontal:
                                                  10,
                                              vertical: 5,
                                            ),
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(
                                                20,
                                              ),
                                          border: Border.all(
                                            color:
                                                returnSalesProviderContext(
                                                      context,
                                                    ).addToStock
                                                    ? theme
                                                        .lightModeColor
                                                        .prColor250
                                                    : Colors
                                                        .grey,
                                          ),
                                          color:
                                              returnSalesProviderContext(
                                                    context,
                                                  ).addToStock
                                                  ? theme
                                                      .lightModeColor
                                                      .prColor250
                                                  : Colors
                                                      .grey
                                                      .shade200,
                                        ),
                                        child: Row(
                                          mainAxisAlignment:
                                              returnSalesProviderContext(
                                                    context,
                                                  ).addToStock
                                                  ? MainAxisAlignment
                                                      .end
                                                  : MainAxisAlignment
                                                      .start,
                                          children: [
                                            Container(
                                              padding:
                                                  EdgeInsets.all(
                                                    5,
                                                  ),
                                              decoration: BoxDecoration(
                                                shape:
                                                    BoxShape
                                                        .circle,
                                                color:
                                                    returnSalesProviderContext(
                                                          context,
                                                        ).addToStock
                                                        ? Colors.white
                                                        : Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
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

          nameC.clear();
          pQuantity.clear();
          costPriceC.clear();
          sellingPriceC.clear();
          if (context.mounted) {
            setState(() {
              resultOn = false;
              isNormalEdit = true;
            });
            if (!context.mounted) {
              return;
            }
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
  }

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    var products = returnData().productList();
    return GestureDetector(
      onTap:
          () =>
              FocusManager.instance.primaryFocus?.unfocus(),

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
                          .cancelReceiptEdit(context);
                    }
                    : null,
            // isMain: widget.isMain,
            context: context,
            title:
                currentCart(context: context).getEditText(),
            widget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Visibility(
                  visible:
                      returnSalesProviderContext(
                        context,
                      ).currentCart().cartItems.isNotEmpty,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (context) {
                          return ConfirmationAlert(
                            theme: theme,
                            message:
                                'You are about to clear the items in your cart, are you sure you want to proceed?',
                            title: 'Are you sure?',
                            action: () async {
                              if (returnSalesProvider()
                                  .currentCart()
                                  .cartItems
                                  .isNotEmpty) {
                                if (returnShopProvider()
                                        .userShop()
                                        ?.trackCart ==
                                    true) {
                                  var res =
                                      await pinCodeActionWithComment(
                                        isMain: true,
                                        context: context,
                                      );
                                  if (res.verified) {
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
                              } else {
                                returnSalesProvider()
                                    .clearCart();
                                Navigator.of(context).pop();
                              }
                            },
                          );
                        },
                      );
                    },
                    child: Container(
                      height: 35,
                      margin: EdgeInsets.only(right: 10),
                      padding: EdgeInsets.only(
                        // vertical: 10,
                        left: 10,
                        right: 5,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Colors.grey.shade100,
                        ),
                      ),
                      child: Center(
                        child: Row(
                          children: [
                            Text(
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b3
                                        .fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                              'Clear Cart',
                            ),
                            Icon(
                              size: 18,
                              color: Colors.grey.shade600,
                              Icons.clear,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (isWaitressRole())
                  Padding(
                    padding: const EdgeInsets.only(
                      right: 10,
                    ),
                    child: InkWell(
                      mouseCursor: SystemMouseCursors.click,
                      borderRadius: BorderRadius.circular(
                        8,
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder:
                                (_) => const TotalSalesPage(
                                  turnOff: true,
                                  isMainTab: true,
                                ),
                          ),
                        );
                      },
                      child: Container(
                        height: 35,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                        ),
                        decoration: BoxDecoration(
                          color: theme
                              .lightModeColor
                              .prColor300
                              .withValues(alpha: 0.12),
                          borderRadius:
                              BorderRadius.circular(8),
                          border: Border.all(
                            color: theme
                                .lightModeColor
                                .prColor300
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 5,
                          children: [
                            Icon(
                              Icons.receipt_long_rounded,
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
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                                fontWeight: FontWeight.bold,
                                color:
                                    theme
                                        .lightModeColor
                                        .prColor300,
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
          body: SafeArea(
            child: Stack(
              children: [
                Builder(
                  builder: (context) {
                    if (products.isEmpty &&
                        returnSalesProviderContext(
                          context,
                        ).currentCart().cartItems.isEmpty) {
                      return Column(
                        children: [
                          const Padding(
                            padding: EdgeInsets.fromLTRB(
                              12,
                              6,
                              12,
                              0,
                            ),
                            child: ProjectDisplayWidget(
                              showProjectButton: false,
                            ),
                          ),
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                if (!authorization(
                                  authorized:
                                      Authorizations()
                                          .addProduct,
                                )) {
                                  return Column(
                                    children: [
                                      Expanded(
                                        child: EmptyWidgetDisplayOnly(
                                          title: 'No Items',
                                          subText:
                                              'No Items have been added to your stock.',
                                          theme: theme,
                                          height: 30,
                                          icon: Icons.clear,
                                          altAction: () {
                                            returnSalesProvider()
                                                .toggleAddToStock(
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
                                                    returnSalesProvider()
                                                        .setTotalPrice,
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
                                                      returnDepartmentProvider()
                                                          .currentDepartment()
                                                          ?.name,
                                                  departmentUuid:
                                                      returnDepartmentProvider()
                                                          .currentDepartment()
                                                          ?.uuid,
                                                  groupUnit:
                                                      'Group(s)',
                                                  qttyPerGroup:
                                                      null,
                                                  isManaged:
                                                      false,
                                                  uuid:
                                                      uuidGen(),
                                                  name:
                                                      nameC
                                                          .text,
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
                                                    sellingPriceC
                                                        .text
                                                        .replaceAll(
                                                          ',',
                                                          '',
                                                        ),
                                                  ),
                                                  wholeSalePrice: double.tryParse(
                                                    wholeSalePriceC
                                                        .text
                                                        .replaceAll(
                                                          ',',
                                                          '',
                                                        ),
                                                  ),
                                                  quantity:
                                                      0,
                                                  shopId:
                                                      returnShopProvider()
                                                          .userShop()!
                                                          .shopId!,
                                                  setCustomPrice:
                                                      true,
                                                ),
                                                addToStock:
                                                    false,
                                                quantity: 0,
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
                                      ),
                                      EmptyCartBottomWidget(
                                        action: () {
                                          returnSalesProvider()
                                              .toggleAddToStock(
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
                                              isVoid: false,
                                              qttyPerGroup:
                                                  null,
                                              useGroupQuantity:
                                                  false,
                                              useWholeSalePrice:
                                                  false,
                                              setTotalPrice:
                                                  returnSalesProvider()
                                                      .setTotalPrice,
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
                                                    returnDepartmentProvider()
                                                        .currentDepartment()
                                                        ?.name,
                                                departmentUuid:
                                                    returnDepartmentProvider()
                                                        .currentDepartment()
                                                        ?.uuid,
                                                groupUnit:
                                                    'Group(s)',
                                                qttyPerGroup:
                                                    null,
                                                isManaged:
                                                    false,
                                                uuid:
                                                    uuidGen(),
                                                name:
                                                    nameC
                                                        .text,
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
                                                  sellingPriceC
                                                      .text
                                                      .replaceAll(
                                                        ',',
                                                        '',
                                                      ),
                                                ),
                                                wholeSalePrice: double.tryParse(
                                                  wholeSalePriceC
                                                      .text
                                                      .replaceAll(
                                                        ',',
                                                        '',
                                                      ),
                                                ),
                                                quantity: 0,
                                                shopId:
                                                    returnShopProvider()
                                                        .userShop()!
                                                        .shopId!,
                                                setCustomPrice:
                                                    true,
                                              ),
                                              addToStock:
                                                  true,
                                              quantity: 0,
                                              discount:
                                                  null,
                                              setCustomPrice:
                                                  true,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  );
                                } else {
                                  return Column(
                                    children: [
                                      Expanded(
                                        child: Padding(
                                          padding:
                                              const EdgeInsets.symmetric(
                                                horizontal:
                                                    10.0,
                                              ),
                                          child: SingleChildScrollView(
                                            child: EmptyWidgetDisplay(
                                              title:
                                                  'No items',
                                              subText:
                                                  'You currently do not have have any item. Add items to start making sales.',
                                              theme: theme,
                                              height: 30,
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
                                                ).then((_) {
                                                  setState(
                                                    () {},
                                                  );
                                                });
                                              },
                                              altAction: () {
                                                returnSalesProvider()
                                                    .toggleAddToStock(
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
                                          ),
                                        ),
                                      ),
                                      EmptyCartBottomWidget(
                                        action: () {
                                          returnSalesProvider()
                                              .toggleAddToStock(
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
                                              isVoid: false,
                                              qttyPerGroup:
                                                  null,
                                              useGroupQuantity:
                                                  false,
                                              useWholeSalePrice:
                                                  false,
                                              setTotalPrice:
                                                  returnSalesProvider()
                                                      .setTotalPrice,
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
                                                    returnDepartmentProvider()
                                                        .currentDepartment()
                                                        ?.name,
                                                departmentUuid:
                                                    returnDepartmentProvider()
                                                        .currentDepartment()
                                                        ?.uuid,
                                                groupUnit:
                                                    'Group(s)',
                                                qttyPerGroup:
                                                    null,
                                                isManaged:
                                                    false,
                                                uuid:
                                                    uuidGen(),
                                                name:
                                                    nameC
                                                        .text,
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
                                                  sellingPriceC
                                                      .text
                                                      .replaceAll(
                                                        ',',
                                                        '',
                                                      ),
                                                ),
                                                wholeSalePrice: double.tryParse(
                                                  wholeSalePriceC
                                                      .text
                                                      .replaceAll(
                                                        ',',
                                                        '',
                                                      ),
                                                ),
                                                quantity: 0,
                                                shopId:
                                                    returnShopProvider()
                                                        .userShop()!
                                                        .shopId!,
                                                setCustomPrice:
                                                    true,
                                              ),
                                              addToStock:
                                                  true,
                                              quantity: 0,
                                              discount:
                                                  null,
                                              setCustomPrice:
                                                  true,
                                            ),
                                          );
                                        },
                                      ),
                                    ],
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
                                  horizontal: 0.0,
                                ),
                            child: Column(
                              children: [
                                SizedBox(height: 10),
                                Expanded(
                                  flex:
                                      returnSalesProviderContext(
                                            context,
                                          ).isSubStaffSelectionMobileOpen
                                          ? 3
                                          : 9,
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(
                                          horizontal: 10.0,
                                        ),
                                    child: Column(
                                      children: [
                                        SizedBox(
                                          height: 10,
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
                                                      )
                                                      .currentCart()
                                                      .getCartItemsAll()
                                                      .reversed
                                                      .toList();

                                              List<
                                                TempCartItem
                                              >
                                              items =
                                                  returnSalesProviderContext(
                                                        context,
                                                      )
                                                      .currentCart()
                                                      .getCartItems()
                                                      .reversed
                                                      .toList();
                                              List<
                                                TempCartItem
                                              >
                                              voidItems =
                                                  returnSalesProviderContext(
                                                        context,
                                                      )
                                                      .currentCart()
                                                      .getCartItemsVoid()
                                                      .reversed
                                                      .toList();

                                              if (allItems
                                                  .isEmpty) {
                                                return Center(
                                                  child: SingleChildScrollView(
                                                    child: EmptyWidgetDisplay(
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
                                                    ),
                                                  ),
                                                );
                                              } else {
                                                return ListView(
                                                  children: [
                                                    Column(
                                                      children:
                                                          items.map((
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
                                                                        FocusNode(),
                                                                    isEdit:
                                                                        true,
                                                                    theme:
                                                                        theme,
                                                                    closeAction:
                                                                        () {},
                                                                    priceController:
                                                                        priceController,
                                                                    qttyNode:
                                                                        FocusNode(),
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
                                                          }).toList(),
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
                                                                                FocusNode(),
                                                                            isEdit:
                                                                                true,
                                                                            theme:
                                                                                theme,
                                                                            closeAction:
                                                                                () {},
                                                                            priceController:
                                                                                priceController,
                                                                            qttyNode:
                                                                                FocusNode(),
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
                                Expanded(
                                  flex:
                                      returnSalesProviderContext(
                                            context,
                                          ).isSubStaffSelectionMobileOpen
                                          ? 15
                                          : 6,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color:
                                          Colors
                                              .grey
                                              .shade100,
                                      borderRadius:
                                          BorderRadius.only(
                                            topLeft:
                                                Radius.circular(
                                                  30,
                                                ),
                                            topRight:
                                                Radius.circular(
                                                  30,
                                                ),
                                          ),
                                    ),
                                    child: Padding(
                                      padding:
                                          const EdgeInsets.fromLTRB(
                                            15,
                                            10,
                                            15,
                                            0,
                                          ),
                                      child: SingleChildScrollView(
                                        child: Column(
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                SubWrapper(
                                                  isVisible:
                                                      !SalesAuthAction().useBarcodeAction(
                                                        context:
                                                            context,
                                                      ),
                                                  mainWidget: Material(
                                                    color:
                                                        Colors.transparent,
                                                    child: InkWell(
                                                      mouseCursor:
                                                          SystemMouseCursors.click,
                                                      onTap: () async {
                                                        SalesAuthAction().useBarcodeAction(
                                                          context:
                                                              context,
                                                          action: () async {
                                                            String?
                                                            result = await scanCode(
                                                              context,
                                                              'Failed',
                                                            );
                                                            if (result !=
                                                                null) {
                                                              var prod =
                                                                  returnData()
                                                                      .productList()
                                                                      .where(
                                                                        (
                                                                          pro,
                                                                        ) =>
                                                                            pro.barcode ==
                                                                            result,
                                                                      )
                                                                      .toList();
                                                              if (prod.isNotEmpty) {
                                                                var pro =
                                                                    prod.first;
                                                                returnSalesProvider().addItemToCart(
                                                                  // isEdit:
                                                                  //     false,
                                                                  // ignore: use_build_context_synchronously
                                                                  context:
                                                                      context,
                                                                  newItem: TempCartItem.forProduct(
                                                                    pro,
                                                                  ),
                                                                  isCustomEdit:
                                                                      false,
                                                                );

                                                                setState(
                                                                  () {},
                                                                );
                                                              } else {
                                                                showDialog(
                                                                  // ignore: use_build_context_synchronously
                                                                  context:
                                                                      context,
                                                                  builder:
                                                                      (
                                                                        _,
                                                                      ) => InfoAlert(
                                                                        title:
                                                                            "Item Not Registered",
                                                                        message:
                                                                            "No Item is registered with this barcode on your inventory.",
                                                                        theme: returnTheme(
                                                                          context,
                                                                          listen:
                                                                              false,
                                                                        ),
                                                                      ),
                                                                );
                                                              }
                                                            }
                                                          },
                                                        );
                                                      },
                                                      child: Padding(
                                                        padding: EdgeInsets.symmetric(
                                                          vertical:
                                                              6,
                                                          horizontal:
                                                              10,
                                                        ),
                                                        child: Row(
                                                          spacing:
                                                              5,
                                                          children: [
                                                            Text(
                                                              style: TextStyle(
                                                                fontSize:
                                                                    theme.mobileTexts.b3.fontSize,
                                                                fontWeight:
                                                                    FontWeight.bold,
                                                              ),
                                                              'Barcode',
                                                            ),
                                                            Icon(
                                                              size:
                                                                  20,
                                                              color:
                                                                  theme.lightModeColor.secColor200,
                                                              Icons.qr_code_scanner,
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                SwitchSaleTypeWidgetMobile(),
                                                DiscountSetterWidget(
                                                  discountPercentController:
                                                      discountPercentController,
                                                  addListener:
                                                      () {},
                                                  removeListener:
                                                      () {},
                                                ),
                                              ],
                                            ),
                                            SizedBox(
                                              height: 3,
                                            ),
                                            const Align(
                                              alignment:
                                                  Alignment
                                                      .center,
                                              child: ProjectDisplayWidget(
                                                showProjectButton:
                                                    false,
                                              ),
                                            ),
                                            Row(
                                              spacing: 5,
                                              children: [
                                                Expanded(
                                                  child: CartQueueMobile(
                                                    isFirst:
                                                        true,
                                                  ),
                                                ),
                                                SubStaffToggleButtonMobile(
                                                  isFirst:
                                                      true,
                                                ),
                                              ],
                                            ),
                                            Visibility(
                                              visible:
                                                  returnSalesProviderContext(
                                                    context,
                                                  ).isSubStaffSelectionMobileOpen,
                                              child: Column(
                                                children: [
                                                  SizedBox(
                                                    height:
                                                        2,
                                                  ),
                                                  SubStaffSelectionWidget(),
                                                ],
                                              ),
                                            ),
                                            SizedBox(
                                              height: 10,
                                            ),
                                            Material(
                                              color:
                                                  Colors
                                                      .transparent,
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                spacing: 10,
                                                children: [
                                                  Visibility(
                                                    visible:
                                                        returnData().productList().isNotEmpty,
                                                    child: Expanded(
                                                      child: Ink(
                                                        decoration: BoxDecoration(
                                                          color:
                                                              theme.lightModeColor.prColor300,
                                                          borderRadius: BorderRadius.circular(
                                                            5,
                                                          ),
                                                        ),
                                                        child: InkWell(
                                                          mouseCursor:
                                                              SystemMouseCursors.click,
                                                          onTap: () {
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
                                                            );
                                                          },
                                                          child: Container(
                                                            padding: EdgeInsets.symmetric(
                                                              vertical:
                                                                  8,
                                                            ),

                                                            child: Row(
                                                              spacing:
                                                                  5,
                                                              mainAxisSize:
                                                                  MainAxisSize.min,
                                                              mainAxisAlignment:
                                                                  MainAxisAlignment.center,
                                                              children: [
                                                                Visibility(
                                                                  visible:
                                                                      MediaQuery.of(
                                                                        context,
                                                                      ).size.width >
                                                                      300,
                                                                  child: Icon(
                                                                    color:
                                                                        Colors.white,
                                                                    size:
                                                                        15,
                                                                    Icons.add_rounded,
                                                                  ),
                                                                ),
                                                                Text(
                                                                  style: TextStyle(
                                                                    color:
                                                                        Colors.white,
                                                                    fontWeight:
                                                                        FontWeight.w500,
                                                                    fontSize:
                                                                        theme.mobileTexts.b3.fontSize,
                                                                  ),
                                                                  'Add Item',
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  Expanded(
                                                    child: SubWrapper(
                                                      isVisible:
                                                          !SalesAuthAction().addCustomItemToCartAction(
                                                            context:
                                                                context,
                                                          ),
                                                      mainWidget: Ink(
                                                        decoration: BoxDecoration(
                                                          borderRadius: BorderRadius.circular(
                                                            2,
                                                          ),
                                                          border: Border.all(
                                                            color:
                                                                theme.lightModeColor.prColor300,
                                                          ),
                                                        ),
                                                        child: InkWell(
                                                          mouseCursor:
                                                              SystemMouseCursors.click,
                                                          onTap: () {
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
                                                          child: Container(
                                                            padding: EdgeInsets.symmetric(
                                                              vertical:
                                                                  7,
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
                                                  ),
                                                ],
                                              ),
                                            ),
                                            SizedBox(
                                              height: 10,
                                            ),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b4.fontSize,
                                                    // fontWeight: FontWeight.bold,
                                                  ),
                                                  'Subtotal',
                                                ),
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b4.fontSize,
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
                                                      ).currentCart().discount !=
                                                      null ||
                                                  returnSalesProviderContext(
                                                        context,
                                                      ).currentCart().fixedDiscount !=
                                                      null,
                                              child: Column(
                                                children: [
                                                  SizedBox(
                                                    height:
                                                        0,
                                                  ),
                                                  Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.spaceBetween,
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
                                                              theme.mobileTexts.b4.fontSize,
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
                                                SizedBox(
                                                  height: 0,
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
                                                            theme.mobileTexts.b4.fontSize,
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
                                                      top:
                                                          4,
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
                                                            theme.mobileTexts.b4.fontSize,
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
                                            SizedBox(
                                              height: 0,
                                            ),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b1.fontSize,
                                                    fontWeight:
                                                        FontWeight.bold,
                                                  ),
                                                  'Total',
                                                ),
                                                Text(
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme.mobileTexts.b1.fontSize,
                                                    fontWeight:
                                                        FontWeight.bold,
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
                                            SizedBox(
                                              height: 10,
                                            ),
                                            MainButtonP(
                                              themeProvider:
                                                  theme,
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
                                                );
                                              },
                                              text:
                                                  'Proceed to Check Out',
                                            ),
                                            SizedBox(
                                              height: 20,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Visibility(
                            visible: showBottomPanel,
                            child: CustomBottomPanel(
                              // products: products,
                              searchController:
                                  widget.searchController,
                              close: () {
                                setState(() {
                                  showBottomPanel = false;
                                  widget.searchController
                                      .clear();
                                });
                              },
                            ),
                          ),
                        ],
                      );
                    }
                  },
                ),
                Visibility(
                  visible: false,
                  // returnSalesProvider(
                  //   context,
                  // ).currentCart().cartItems.isNotEmpty,
                  child: Align(
                    alignment: Alignment(0.9, 0.06),
                    child: Material(
                      color: Colors.transparent,
                      child: Ink(
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: const Color.fromARGB(
                                35,
                                0,
                                0,
                                0,
                              ),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: InkWell(
                          mouseCursor:
                              SystemMouseCursors.click,
                          borderRadius:
                              BorderRadius.circular(15),
                          onTap: () {
                            showGeneralDialog(
                              context: context,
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
                            height: 60,
                            width: 60,
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(15),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color.fromARGB(
                                        35,
                                        0,
                                        0,
                                        0,
                                      ),
                                  blurRadius: 10,
                                ),
                              ],
                              color: Colors.white,
                            ),
                            child: Center(
                              child: Icon(
                                size: 30,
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
            ),
          ),
        ),
      ),
    );
  }
}

class SubStaffToggleButtonMobile extends StatefulWidget {
  final bool isFirst;
  const SubStaffToggleButtonMobile({
    super.key,
    required this.isFirst,
  });

  @override
  State<SubStaffToggleButtonMobile> createState() =>
      _SubStaffToggleButtonMobileState();
}

class _SubStaffToggleButtonMobileState
    extends State<SubStaffToggleButtonMobile> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      returnSalesProvider().toggleSubStaffSelectionMobile(
        false,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final plan =
        returnSubcsription(context).subscription?.plan;
    final planAllowsBulkSale =
        plan != null &&
        subPlans
            .where((pl) => pl.plan == plan)
            .any((pl) => pl.salesAuth.bulkSale);
    return Visibility(
      visible:
          returnShopProvider(
                context: context,
              ).userShop()?.bulkSale ==
              true &&
          planAllowsBulkSale,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            color:
                widget.isFirst
                    ? Colors.white
                    : Colors.grey.shade100,
            borderRadius: BorderRadius.circular(5),
          ),
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              returnSalesProvider()
                  .toggleSubStaffSelectionMobile(
                    !returnSalesProvider()
                        .isSubStaffSelectionMobileOpen,
                  );
            },
            child: Container(
              padding: EdgeInsets.all(7),

              child: Icon(
                size: 24,
                color:
                    widget.isFirst
                        ? Colors.grey
                        : Colors.grey.shade800,
                returnSalesProvider()
                        .isSubStaffSelectionMobileOpen
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmptyCartBottomWidget extends StatelessWidget {
  final Function()? action;
  const EmptyCartBottomWidget({
    super.key,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
        child: Column(
          children: [
            SizedBox(height: 10),
            Row(
              spacing: 5,
              children: [
                Expanded(
                  child: CartQueueMobile(isFirst: true),
                ),
                SubStaffToggleButtonMobile(isFirst: true),
              ],
            ),
            Visibility(
              visible:
                  returnSalesProviderContext(
                    context,
                  ).isSubStaffSelectionMobileOpen,
              child: Column(
                children: [
                  SizedBox(height: 2),
                  SubStaffSelectionWidget(),
                ],
              ),
            ),
            SizedBox(height: 20),
            Material(
              color: Colors.transparent,
              child: SubWrapper(
                isVisible:
                    !SalesAuthAction()
                        .addCustomItemToCartAction(
                          context: context,
                        ),
                mainWidget: Ink(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(
                      color:
                          theme.lightModeColor.prColor300,
                    ),
                  ),
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: action,
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        vertical: 7,
                      ),
                      child: Center(
                        child: Text(
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                          ),
                          'Add Custom Item',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

class SwitchSaleTypeWidgetMobile extends StatefulWidget {
  const SwitchSaleTypeWidgetMobile({super.key});

  @override
  State<SwitchSaleTypeWidgetMobile> createState() =>
      _SwitchSaleTypeWidgetMobileState();
}

class _SwitchSaleTypeWidgetMobileState
    extends State<SwitchSaleTypeWidgetMobile> {
  void switchAction(int index) {
    returnSalesProvider().switchInvoiceSale(
      value: index,
      context: context,
    );
  }

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context, listen: false);
    return Visibility(
      visible: !currentCart(context: context).isReceiptEdit,
      child: Container(
        margin: EdgeInsets.only(bottom: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(3),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: PopupMenuButton(
            offset: Offset(-100, 10),
            color: Colors.white,
            itemBuilder: (context) {
              return [
                PopupMenuItem(
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    switchAction(1);
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 5.0,
                      right: 15,
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          size: 16,
                          color:
                              theme
                                  .lightModeColor
                                  .prColor250,
                          Icons.receipt_outlined,
                        ),
                        Expanded(
                          child: Text(
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                            'Create Real Sales',
                          ),
                        ),
                        Visibility(
                          visible:
                              currentCart()
                                  .cartItemTypeIndex ==
                              1,
                          child: Icon(
                            size: 16,
                            color:
                                theme
                                    .lightModeColor
                                    .prColor250,
                            Icons.check,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuItem(
                  enabled: SalesAuthAction()
                      .invoiceManagementAction(
                        context: context,
                      ),
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    switchAction(2);
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 5.0,
                      right: 15,
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          size: 16,
                          color:
                              theme
                                  .lightModeColor
                                  .secColor200,
                          Icons.receipt_long_rounded,
                        ),
                        Expanded(
                          child: Text(
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                            'Create Credit/Invoice Sales',
                          ),
                        ),
                        Visibility(
                          visible:
                              currentCart()
                                  .cartItemTypeIndex ==
                              2,
                          child: Icon(
                            size: 16,
                            color:
                                theme
                                    .lightModeColor
                                    .secColor200,
                            Icons.check,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuItem(
                  enabled:
                      authorization(
                        authorized:
                            Authorizations().manageOrders,
                      ) &&
                      SalesAuthAction().manageOrdersAction(
                        context: context,
                      ),
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    switchAction(3);
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 5.0,
                      right: 15,
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          size: 16,
                          color:
                              theme
                                  .lightModeColor
                                  .tertColor200,
                          Icons.view_in_ar_rounded,
                        ),
                        Expanded(
                          child: Text(
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                            'Create Order',
                          ),
                        ),
                        Visibility(
                          visible:
                              currentCart()
                                  .cartItemTypeIndex ==
                              3,
                          child: Icon(
                            size: 16,
                            color:
                                theme
                                    .lightModeColor
                                    .tertColor200,
                            Icons.check,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuItem(
                  enabled: currentCart().canUseDraft(),
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    switchAction(4);
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 5.0,
                      right: 15,
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          size: 16,
                          color:
                              theme
                                  .lightModeColor
                                  .warningColor200,
                          Icons.edit_note,
                        ),
                        Expanded(
                          child: Text(
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                            'Create Draft',
                          ),
                        ),
                        Visibility(
                          visible:
                              currentCart()
                                  .cartItemTypeIndex ==
                              4,
                          child: Icon(
                            size: 16,
                            color:
                                theme
                                    .lightModeColor
                                    .warningColor200,
                            Icons.check,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                PopupMenuItem(
                  enabled: currentCart().canUseDraft(),
                  mouseCursor: SystemMouseCursors.click,
                  onTap: () {
                    DraftsListSheet.show(context);
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: 5.0,
                      right: 15,
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          size: 16,
                          color:
                              returnDraftsProvider()
                                      .drafts
                                      .isNotEmpty
                                  ? theme
                                      .lightModeColor
                                      .warningColor200
                                  : Colors.grey,
                          Icons.visibility,
                        ),
                        Expanded(
                          child: Text(
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                            'View Drafts: ${returnDraftsProvider().drafts.length}',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ];
            },
            child: Container(
              padding: EdgeInsets.fromLTRB(10, 5, 5, 5),
              child: Row(
                spacing: 5,
                children: [
                  Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                        'Sale Type',
                      ),
                      Text(
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b5.fontSize,
                          fontWeight: FontWeight.normal,
                          color:
                              theme
                                  .lightModeColor
                                  .secColor200,
                        ),
                        "[ ${currentCart().getGeneralSalesType()} ]",
                      ),
                    ],
                  ),
                  Icon(Icons.keyboard_arrow_down_rounded),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
