import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/my_calculator_desktop.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/product_tile_cart_search.dart';
import 'package:stockall/pages/services/sell_service/items_services_switch.dart';
import 'package:stockall/pages/services/sell_service/service_sale_dialog.dart';
import 'package:stockall/pages/services/sell_service/service_tile_cart_search.dart';

class RightBarSection extends StatefulWidget {
  const RightBarSection({super.key});

  @override
  State<RightBarSection> createState() =>
      _RightBarSectionState();
}

class _RightBarSectionState extends State<RightBarSection> {
  int currentIndex = 1;

  void switchCurrentIndex(int value) {
    setState(() {
      currentIndex = value;
    });
  }

  FocusNode qttyNode = FocusNode();
  FocusNode priceNode = FocusNode();

  TextEditingController quantityController =
      TextEditingController(text: '');
  TextEditingController priceController =
      TextEditingController();
  TextEditingController searchController =
      TextEditingController();

  String? currentCat;

  void selectCat(String uuid) {
    setState(() {
      if (currentCat == uuid) {
        currentCat = null;
      } else {
        currentCat = uuid;
      }
    });
  }

  final ScrollController horizontalController =
      ScrollController();

  // Services in the current department and chosen category.
  List<ServiceModel> paneServices(BuildContext context) {
    return returnServicesProvider(context: context)
        .servicesInCurrentDepartment
        .where(
          (service) =>
              currentCat == null ||
              (service.categories ?? []).contains(currentCat),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    final showsServices =
        ItemsServicesSwitch.showsServicesNow();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            5.0,
            20,
            5,
            10,
          ),
          child: Row(
            children: [
              ToggleButton(
                index: currentIndex,
                myIndex: 1,
                action: () {
                  switchCurrentIndex(1);
                },
              ),
              ToggleButton(
                index: currentIndex,
                myIndex: 2,
                action: () {
                  switchCurrentIndex(2);
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Visibility(
                visible: currentIndex == 2,
                child: ListView(
                  children: [
                    SizedBox(
                      height: screenHeight(context) - 100,
                      child: MyCalculatorDesktop(
                        showHeader: false,
                      ),
                    ),
                  ],
                ),
              ),
              Visibility(
                visible: currentIndex == 1,
                child: Column(
                  children: [
                    Visibility(
                      visible:
                          returnCategoriesProvider(
                            context: context,
                          ).categories().isNotEmpty,
                      child: Column(
                        children: [
                          Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              mouseCursor:
                                  SystemMouseCursors.click,
                              onTap: () {
                                returnSalesProvider()
                                    .toggleCategory();
                              },
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(
                                      vertical: 3.0,
                                    ),
                                child: Row(
                                  spacing: 5,
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .spaceBetween,
                                  children: [
                                    Container(
                                      padding:
                                          EdgeInsets.all(5),
                                      decoration: BoxDecoration(
                                        shape:
                                            BoxShape.circle,
                                        color:
                                            returnSalesProviderContext(
                                                  context,
                                                ).openCategory
                                                ? Colors
                                                    .grey
                                                : Colors
                                                    .amber,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        style: TextStyle(
                                          fontSize:
                                              theme
                                                  .mobileTexts
                                                  .b4
                                                  .fontSize,
                                          fontWeight:
                                              FontWeight
                                                  .bold,
                                        ),
                                        returnSalesProviderContext(
                                              context,
                                            ).openCategory
                                            ? 'Hide Categories'
                                            : 'Show Categories',
                                      ),
                                    ),
                                    Icon(
                                      size: 20,
                                      returnSalesProviderContext(
                                            context,
                                          ).openCategory
                                          ? Icons
                                              .keyboard_double_arrow_up_rounded
                                          : Icons
                                              .keyboard_double_arrow_down_rounded,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Visibility(
                            visible:
                                !returnSalesProviderContext(
                                  context,
                                ).openCategory,
                            child: Divider(),
                          ),
                          Visibility(
                            visible:
                                returnSalesProviderContext(
                                  context,
                                ).openCategory,
                            child: Padding(
                              padding:
                                  const EdgeInsets.only(
                                    bottom: 10.0,
                                  ),
                              child: Center(
                                child: Scrollbar(
                                  controller:
                                      horizontalController,
                                  thumbVisibility: true,
                                  trackVisibility: true,
                                  child: Padding(
                                    padding:
                                        EdgeInsets.only(
                                          bottom: 15,
                                        ),
                                    child: SingleChildScrollView(
                                      controller:
                                          horizontalController,
                                      scrollDirection:
                                          Axis.horizontal,
                                      child: Row(
                                        mainAxisSize:
                                            MainAxisSize
                                                .min,
                                        spacing: 3,
                                        children:
                                            returnCategoriesProvider(
                                                  context:
                                                      context,
                                                )
                                                .categories()
                                                .map(
                                                  (
                                                    item,
                                                  ) => Material(
                                                    type:
                                                        MaterialType.transparency,
                                                    child: Ink(
                                                      decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(
                                                          5,
                                                        ),
                                                        color:
                                                            currentCat ==
                                                                    item.uuid
                                                                ? theme.lightModeColor.tertColor200
                                                                : theme.lightModeColor.tertColor50,
                                                      ),
                                                      child: InkWell(
                                                        onTap: () {
                                                          selectCat(
                                                            item.uuid,
                                                          );
                                                        },
                                                        mouseCursor:
                                                            SystemMouseCursors.click,
                                                        child: Container(
                                                          padding: EdgeInsets.symmetric(
                                                            vertical:
                                                                7,
                                                            horizontal:
                                                                10,
                                                          ),
                                                          child: Center(
                                                            child: Text(
                                                              style: TextStyle(
                                                                fontSize:
                                                                    theme.mobileTexts.b4.fontSize,
                                                                color:
                                                                    currentCat ==
                                                                            item.uuid
                                                                        ? Colors.white
                                                                        : Colors.grey.shade600,
                                                              ),
                                                              item.name,
                                                            ),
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
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          // Items/Services, when Services is on.
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: 8.0,
                            ),
                            child: ItemsServicesSwitch(
                              theme: theme,
                              onChanged:
                                  (_) => setState(() {}),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: 5.0,
                            ),
                            child: Row(
                              spacing: 3,
                              children: [
                                Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                  showsServices
                                      ? 'Services Found:'
                                      : 'Items Found:',
                                ),
                                Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                  showsServices
                                      ? '[ ${paneServices(context).length} ]'
                                      : "[ ${returnData().productList().where((item) {
                                        if (currentCat == null) {
                                          return true;
                                        } else {
                                          return item.categories?.contains(currentCat) == true;
                                        }
                                      }).length} ]",
                                ),
                              ],
                            ),
                          ),
                          if (showsServices)
                            Expanded(
                              child: ScrollConfiguration(
                                behavior: ScrollConfiguration.of(
                                  context,
                                ).copyWith(
                                  dragDevices: {
                                    PointerDeviceKind.touch,
                                    PointerDeviceKind.mouse,
                                    PointerDeviceKind.trackpad,
                                  },
                                ),
                                child: RefreshIndicator(
                                  onRefresh: () async {
                                    await returnServicesProvider()
                                        .fetchServices(
                                          shopId: shopId(),
                                          forceRemote: true,
                                        );
                                    if (mounted) setState(() {});
                                  },
                                  child: ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    children:
                                        paneServices(context)
                                            .map(
                                              (service) =>
                                                  ServiceTileCartSearch(
                                                    service: service,
                                                    theme: theme,
                                                    action: () {
                                                      addServiceToCartFromList(
                                                        context: context,
                                                        service: service,
                                                      );
                                                    },
                                                  ),
                                            )
                                            .toList(),
                                  ),
                                ),
                              ),
                            )
                          else
                            Expanded(
                              child: ScrollConfiguration(
                                behavior: ScrollConfiguration.of(
                                  context,
                                ).copyWith(
                                  dragDevices: {
                                    PointerDeviceKind.touch,
                                    PointerDeviceKind.mouse,
                                    PointerDeviceKind.trackpad,
                                  },
                                ),
                                child: RefreshIndicator(
                                  onRefresh: () async {
                                    await returnData().getProducts(
                                      shopId(),
                                    );
                                    if (mounted) setState(() {});
                                  },
                                  child: ListView(
                                    physics:
                                        const AlwaysScrollableScrollPhysics(),
                                    children:
                                        returnData()
                                            .productList()
                                            .where((item) {
                                              if (currentCat == null) {
                                                return true;
                                              } else {
                                                return item.categories
                                                        ?.contains(
                                                          currentCat,
                                                        ) ==
                                                    true;
                                              }
                                            })
                                            .map(
                                              (product) =>
                                                  ProductTileCartSearch(
                                                    theme: theme,
                                                    product: product,
                                                    action: () {
                                                      addItemToCartFromCartItemList(
                                                        useTempCart: false,
                                                        closeAction: () {},
                                                        context: context,
                                                        priceController:
                                                            priceController,
                                              priceNode:
                                                  priceNode,
                                              product:
                                                  product
                                                      .copyWith(),
                                              qttyNode:
                                                  qttyNode,
                                              quantityController:
                                                  quantityController,
                                              searchController:
                                                  searchController,
                                            );
                                          },
                                        ),
                                      )
                                            .toList(),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

void addItemToCartFromCartItemList({
  required bool useTempCart,
  required TempProductClass product,
  required BuildContext context,
  required FocusNode qttyNode,
  required FocusNode priceNode,
  required TextEditingController quantityController,
  required TextEditingController searchController,
  required Function() closeAction,
  required TextEditingController priceController,
}) {
  var theme = returnTheme(context, listen: false);
  TempCartItem? cartItemTemp = returnSalesProvider()
      .existingLineForAdd(
        returnSalesProvider().currentCart(),
        product,
      );

  void openProductForSelection() {
    selectProductSales(
      useTempCart: useTempCart,
      isEdit: false,
      context: context,
      qttyNode: qttyNode,
      priceNode: priceNode,
      quantityController: quantityController,
      searchController: searchController,
      theme: theme,
      cartItemTemp: TempCartItem(
        isPercentageWastage: null,
        wastageAmount: null,
        manageSalesWastage: null,
        heightDimension: null,
        widthDimension: null,
        quantityType: product.quantityType,
        priceUuid: null,
        unitUuid: null,
        uuid: cartItemTemp?.uuid ?? uuidGen(),
        itemUuid: product.uuid,
        isVoid: false,
        qttyPerGroup:
            cartItemTemp?.qttyPerGroup ??
            product.qttyPerGroup,
        useGroupQuantity:
            cartItemTemp?.useGroupQuantity ?? false,
        setTotalPrice: returnSalesProvider().setTotalPrice,
        useWholeSalePrice:
            cartItemTemp?.useWholeSalePrice ?? false,
        addToStock: false,
        discount: product.discount,
        item: product,
        quantity:
            cartItemTemp?.quantity ??
            double.tryParse(
              quantityController.text
                  .replaceAll(',', '')
                  .trim(),
            ) ??
            0.0,
      ),
      closeAction: closeAction,
      priceController: priceController,
    );
  }

  final bool isDraftCart =
      returnSalesProvider().currentCart().cartItemTypeIndex == 4;
  final bool isOutOfStock =
      product.isManaged &&
      (product.getActualQuantity() == null ||
          (product.getActualQuantity() ?? 0) <= 0);

  if (isDraftCart && isOutOfStock) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Item Out of Stock',
          message:
              'This item is out of stock. You won\'t be able to sell this item unless you restock. Do you still want to add it to the draft?',
          action: () {
            Navigator.of(dialogContext).pop();
            openProductForSelection();
          },
        );
      },
    );
  } else if (isDraftCart && product.isExpiredReal()) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Item Expired',
          message:
              'This item is already expired. You won\'t be able to sell this item unless you update its expiry date or turn off Is-Managed. Do you still want to add it to the draft?',
          action: () {
            Navigator.of(dialogContext).pop();
            openProductForSelection();
          },
        );
      },
    );
  } else if (!product.canSelectForCart()) {
    showDialog(
      context: context,
      builder: (context) {
        var theme = returnTheme(context, listen: false);
        return InfoAlert(
          theme: theme,
          message:
              'Item Quantity is Zero, Therefore, this item cannot be sold',
          title: 'Item out of Stock',
        );
      },
    );
  } else if (product.isExpired()) {
    showDialog(
      context: context,
      builder: (context) {
        var theme = returnTheme(context, listen: false);
        return InfoAlert(
          theme: theme,
          message:
              'This Item is Already Expired,therefore cannot be sold',
          title: 'Item Expired',
        );
      },
    );
  } else {
    openProductForSelection();
  }
}

class ToggleButton extends StatelessWidget {
  const ToggleButton({
    super.key,
    required this.index,
    required this.myIndex,
    required this.action,
  });

  final int index;
  final int myIndex;
  final Function()? action;

  @override
  Widget build(BuildContext context) {
    var isTrue = index == myIndex;
    var theme = returnTheme(context);
    return Expanded(
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: action,
        child: Container(
          padding: EdgeInsets.symmetric(
            vertical: 5,
            horizontal: 10,
          ),
          decoration: BoxDecoration(
            border: Border.all(
              color:
                  isTrue
                      ? Colors.amber
                      : Colors.grey.shade200,
            ),
            color:
                isTrue
                    ? const Color.fromARGB(50, 255, 193, 7)
                    : Colors.grey.shade100,
            borderRadius:
                myIndex == 1
                    ? BorderRadius.only(
                      topLeft: Radius.circular(5),
                      bottomLeft: Radius.circular(5),
                    )
                    : BorderRadius.only(
                      topRight: Radius.circular(5),
                      bottomRight: Radius.circular(5),
                    ),
          ),
          child: Center(
            child: Text(
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: isTrue ? FontWeight.bold : null,
              ),
              myIndex == 1 ? 'Items' : "Calculator",
            ),
          ),
        ),
      ),
    );
  }
}
