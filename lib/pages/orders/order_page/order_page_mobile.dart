import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/temp_customers/temp_customers_class.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/constants/order_print_and_download.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/home/home.dart';
import 'package:stockall/pages/orders/order_list/order_list_page.dart';
import 'package:stockall/pages/orders/order_page/components/order_item_list_tile_order_page.dart';
import 'package:stockall/pages/orders/order_page/deliver_order_items/deliver_order_page.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/services/auth_service.dart';
import 'package:stockall/services/printing/app_printer_service.dart';
import 'package:stockall/services/printing/printer_service_mobile.dart'
    show scanBluetoothPrintersOrder;
import 'package:stockall/pages/services/components/document_line_sections.dart';
import 'package:stockall/providers/services_provider.dart';

class OrderPageMobile extends StatefulWidget {
  final CheckoutResponse checkoutResponse;
  const OrderPageMobile({
    super.key,
    required this.checkoutResponse,
  });

  @override
  State<OrderPageMobile> createState() =>
      _OrderPageMobileState();
}

class _OrderPageMobileState extends State<OrderPageMobile> {
  int? paymentSelected;

  void selectPayment(int index) {
    paymentController.clear();
    setState(() {
      if (paymentSelected == index) {
        paymentSelected = null;
      } else {
        paymentSelected = index;
        if (index == 2) {
          Orders order = returnOrdersProvider().orders
              .firstWhere(
                (inv) =>
                    inv.uuid ==
                    widget.checkoutResponse.order?.uuid,
              );
          paymentController.text = order
              .getCalculatedRemainingBalance()
              .toStringAsFixed(0);
        }
        paymentNode.requestFocus();
      }
    });
  }

  final paymentController = TextEditingController();

  FocusNode paymentNode = FocusNode();

  bool isLoading = false;
  bool isDeleteLoading = false;
  bool isPrintLoading = false;
  bool isDownloadLoading = false;
  bool isPrintingOrder = false;

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);

    Orders? order = returnOrdersProvider().orders
        .firstWhere(
          (inv) =>
              inv.uuid ==
              widget.checkoutResponse.order?.uuid,
          orElse: () {
            return Orders(
              fixedDiscount: null,
              updatedAt: DateTime.now(),
              vat: 0,
              originalCost: 0,
              generalDiscount: 0,
              subStaffUuid: '',
              orderItems: [],
              comment: null,
              subStaffName: null,
              departmentName:
                  returnDepartmentProvider()
                      .currentDepartment()
                      ?.name,
              departmentUuid:
                  returnDepartmentProvider()
                      .currentDepartment()
                      ?.uuid,
              createdAt: DateTime.now(),
              uuid: '1',
              shopId: shopId(),
              staffId: AuthService().currentUser!,
              staffName: 'Staff Name',
              balance: 0,
              barcode: '',
              customerName: 'Customer Name',
              cartName: 'Cart 1',
            );
          },
        );
    List<OrderItems> saleRecords =
        order.orderItems.toList();

    String? customer;
    TempCustomersClass? customersClass;

    var customers = returnCustomers(context)
        .customersMain()
        .where((c) => c.uuid == order.customerId);
    if (customers.isNotEmpty) {
      customersClass = customers.first;
    } else {
      customer = order.customerName;
    }

    return Builder(
      builder: (context) {
        return SafeArea(
          child: Scaffold(
            backgroundColor: const Color.fromARGB(
              255,
              253,
              254,
              255,
            ),
            body: Column(
              spacing: 10,
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 15,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.grey.shade200,
                      ),
                    ),
                    color: Colors.white,
                  ),
                  child: Row(
                    mainAxisAlignment:
                        MainAxisAlignment.spaceBetween,
                    // spacing: 10,
                    children: [
                      Row(
                        spacing: 6,
                        children: [
                          Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              mouseCursor:
                                  SystemMouseCursors.click,
                              onTap: () {
                                if (Navigator.canPop(
                                  context,
                                )) {
                                  Navigator.pop(context);
                                } else {
                                  returnNavProvider(
                                    context,
                                    listen: false,
                                  ).navigate(0);
                                  Navigator.pushAndRemoveUntil(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => const Home(),
                                    ),
                                    (_) => false,
                                  );
                                }
                              },
                              borderRadius:
                                  BorderRadius.circular(30),
                              child: Container(
                                padding: EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color:
                                        Colors
                                            .grey
                                            .shade200,
                                    width: 1,
                                  ),
                                ),
                                child: Icon(
                                  size: 16,
                                  color:
                                      Colors.grey.shade700,
                                  Icons
                                      .arrow_back_ios_new_outlined,
                                ),
                              ),
                            ),
                          ),
                          Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Row(
                                spacing: 2,
                                children: [
                                  Text(
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                    ),
                                    'Order',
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
                                    "[ #${order.barcode ?? returnOnlyDigits(order.uuid ?? '')} ]",
                                  ),
                                ],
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
                                customersClass?.name ??
                                    customer ??
                                    'Customer Name',
                              ),
                            ],
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(
                          right: 15.0,
                        ),
                        child: PopupMenuButton(
                          offset: Offset(-20, 30),
                          color: Colors.white,
                          itemBuilder: (context) {
                            return [
                              PopupMenuItem(
                                enabled:
                                    returnReceiptProvider(
                                          context,
                                          listen: false,
                                        )
                                        .returnOwnReceiptsByDayOrWeek()
                                        .where(
                                          (rec) =>
                                              rec.orderUuid ==
                                              widget
                                                  .checkoutResponse
                                                  .order
                                                  ?.uuid,
                                        )
                                        .isEmpty &&
                                    authorization(
                                      authorized:
                                          Authorizations()
                                              .updateOrders,
                                    ),
                                height: 35,
                                onTap: () {
                                  showDialog(
                                    context: context,
                                    builder: (
                                      confirmDialog,
                                    ) {
                                      return ConfirmationAlert(
                                        theme: returnTheme(
                                          context,
                                          listen: false,
                                        ),
                                        message:
                                            'You are about to edit this Order. Are you sure you want to proceed?',
                                        title: 'Edit Order',
                                        action: () {
                                          Navigator.of(
                                            confirmDialog,
                                          ).pop();
                                          returnOrdersProvider()
                                              .onEditOrder(
                                                order:
                                                    order,
                                                context:
                                                    context,
                                              );
                                        },
                                      );
                                    },
                                  );
                                },
                                child: Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                  'Edit',
                                ),
                              ),
                              PopupMenuItem(
                                enabled: !kIsWeb,
                                height: 35,
                                onTap: () {
                                  SalesAuthAction().printReceiptAction(
                                    context: context,
                                    action: () async {
                                      var safeContext =
                                          context;
                                      final printerSettings =
                                          await AppPrinterService
                                              .loadSettings();
                                      if (!safeContext.mounted) {
                                        return;
                                      }
                                      if (!printerSettings
                                              .hasPrinter &&
                                          returnShopProvider()
                                                  .userShop()!
                                                  .printType ==
                                              null) {
                                        final saved =
                                            await showPrinterSettingsDialog(
                                              safeContext,
                                            );
                                        if (saved == null ||
                                            !safeContext
                                                .mounted) {
                                          return;
                                        }
                                      }
                                      if (!safeContext.mounted) {
                                        return;
                                      }
                                      showDialog(
                                        context: safeContext,
                                        builder: (
                                          confirmDialog,
                                        ) {
                                          return ConfirmationAlert(
                                            theme: theme,
                                            message:
                                                'You are about to Print This Order. Are you sure you want to Proceed?',
                                            title:
                                                'Print Order',
                                            action: () async {
                                              setState(() {
                                                isPrintingOrder =
                                                    true;
                                              });
                                              Navigator.of(
                                                confirmDialog,
                                              ).pop();
                                              final activeSettings =
                                                  await AppPrinterService
                                                      .loadSettings();
                                              if (activeSettings
                                                      .documentType ==
                                                  AppPrintDocumentType
                                                      .a4) {
                                                final receipts =
                                                    returnReceiptProviderSingle()
                                                        .receipts
                                                        .where(
                                                          (
                                                            rec,
                                                          ) =>
                                                              rec.orderUuid ==
                                                              order.uuid,
                                                        )
                                                        .toList();
                                                await printOrderA4Pdf(
                                                  order: order,
                                                  items:
                                                      saleRecords,
                                                  receipts:
                                                      receipts,
                                                );
                                              } else if (usesSystemPrintDialog()) {
                                                if (safeContext
                                                    .mounted) {
                                                  await generateAndPreviewPdfRollOrder(
                                                    order:
                                                        order,
                                                    printerType:
                                                        activeSettings
                                                            .printerTypeInt,
                                                    staffName:
                                                        order.staffName ??
                                                        'Not Set',
                                                    context:
                                                        safeContext,
                                                    records:
                                                        saleRecords,
                                                    shop:
                                                        returnShopProvider()
                                                            .userShop()!,
                                                  );
                                                }
                                              } else {
                                                if (safeContext
                                                    .mounted) {
                                                  scanBluetoothPrintersOrder(
                                                    order:
                                                        order,
                                                    records:
                                                        saleRecords,
                                                    shop:
                                                        shopSingle()!,
                                                    context:
                                                        safeContext,
                                                  );
                                                }
                                              }
                                            },
                                          );
                                        },
                                      ).then((_) {
                                        if (safeContext
                                            .mounted) {
                                          setState(() {
                                            isPrintingOrder =
                                                false;
                                          });
                                        }
                                      });
                                    },
                                  );
                                },
                                child: Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                  'Print',
                                ),
                              ),
                              PopupMenuItem(
                                height: 35,
                                onTap: () {
                                  showPrinterSettingsDialog(
                                    context,
                                  );
                                },
                                child: Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                  'Printer Settings',
                                ),
                              ),
                              PopupMenuItem(
                                height: 35,
                                onTap: () {
                                  SalesAuthAction().downloadReceiptAction(
                                    context: context,
                                    action: () async {
                                      var safeContext =
                                          context;
                                      final receipts =
                                          returnReceiptProviderSingle()
                                              .receipts
                                              .where(
                                                (rec) =>
                                                    rec.orderUuid ==
                                                    order.uuid,
                                              )
                                              .toList();
                                      Future<void> showFailure() async {
                                        if (safeContext.mounted) {
                                          await actionResultDialog(
                                            context: safeContext,
                                            message:
                                                'Could not download this order',
                                            isSuccess: false,
                                          );
                                        }
                                      }

                                      if (!kIsWeb) {
                                        final shared =
                                            await generateAndPreviewPdfOrder(
                                              order: order,
                                              items: saleRecords,
                                              receipts: receipts,
                                            );
                                        if (!shared) await showFailure();
                                      } else {
                                        showDialog(
                                          context: context,
                                          builder: (
                                            confirmDialog,
                                          ) {
                                            return ConfirmationAlert(
                                              theme: theme,
                                              message:
                                                  'You are about to download This Order. Are you sure you want to Proceed?',
                                              title:
                                                  'Download Order',
                                              action: () async {
                                                setState(() {
                                                  isDownloadLoading =
                                                      true;
                                                });
                                                Navigator.of(
                                                  confirmDialog,
                                                ).pop();
                                                final downloaded =
                                                    await downloadPdfWebOrder(
                                                      order: order,
                                                      items: saleRecords,
                                                      receipts: receipts,
                                                    );
                                                if (safeContext.mounted) {
                                                  setState(() {
                                                    isDownloadLoading =
                                                        false;
                                                  });
                                                }
                                                if (!downloaded) {
                                                  await showFailure();
                                                }
                                              },
                                            );
                                          },
                                        );
                                      }
                                      if (safeContext
                                          .mounted) {
                                        setState(() {
                                          isDownloadLoading =
                                              false;
                                        });
                                      }
                                    },
                                  );
                                },
                                child: Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                  ),
                                  kIsWeb
                                      ? 'Download'
                                      : 'Share',
                                ),
                              ),
                              PopupMenuItem(
                                enabled: authorization(
                                  authorized:
                                      Authorizations()
                                          .deleteOrders,
                                ),
                                height: 35,
                                onTap: () {
                                  final settlementBlock = ServicesProvider()
                                      .orderSettlementDeleteError(order.uuid);
                                  if (settlementBlock != null) {
                                    showDialog(
                                      context: context,
                                      builder:
                                          (_) => InfoAlert(
                                            theme: theme,
                                            title: 'Undo the Settlement First',
                                            message: settlementBlock,
                                          ),
                                    );
                                    return;
                                  }
                                  showDialog(
                                    context: context,
                                    builder: (
                                      confirmDialog,
                                    ) {
                                      return ConfirmationAlert(
                                        theme: theme,
                                        message:
                                            'You are about to delete this Order, are you sure you want to proceed?',
                                        title:
                                            'Delete Order?',
                                        action: () async {
                                          Navigator.of(
                                            confirmDialog,
                                          ).pop();
                                          setState(() {
                                            isDeleteLoading =
                                                true;
                                          });
                                          var res = await returnOrdersProvider()
                                              .deleteOrder(
                                                order,
                                                saleRecords
                                                    .map(
                                                      (
                                                        rec,
                                                      ) =>
                                                          rec.productName,
                                                    )
                                                    .toList(),
                                              );
                                          await actionResultDialog(
                                            // ignore: use_build_context_synchronously
                                            context:
                                                context,
                                            message:
                                                res == 1
                                                    ? 'Deleted Successfully'
                                                    : 'Failed',
                                            isSuccess:
                                                res == 1
                                                    ? true
                                                    : false,
                                          );
                                          setState(() {
                                            isDeleteLoading =
                                                false;
                                          });
                                          if (res == 1 &&
                                              context
                                                  .mounted) {
                                            if (Navigator.of(
                                              context,
                                            ).canPop()) {
                                              Navigator.of(
                                                context,
                                              ).pop();
                                            } else {
                                              Navigator.pushReplacement(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (
                                                    context,
                                                  ) {
                                                    return OrderListPage();
                                                  },
                                                ),
                                              );
                                            }
                                          }
                                        },
                                      );
                                    },
                                  );
                                },
                                child: Text(
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                    color: Colors.red,
                                  ),
                                  'Delete',
                                ),
                              ),
                            ];
                          },
                          child: Icon(
                            Icons.more_vert_rounded,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Builder(
                  builder: (context) {
                    if (isDeleteLoading ||
                        isDownloadLoading ||
                        isLoading ||
                        isPrintLoading) {
                      return Expanded(
                        child: Center(
                          child: returnCompProvider(
                            context,
                          ).showLoader(message: ''),
                        ),
                      );
                    } else {
                      return Expanded(
                        child: ListView(
                          children: [
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 15.0,
                                  ),
                              child: Column(
                                spacing: 15,
                                children: [
                                  Container(
                                    padding:
                                        EdgeInsets.symmetric(
                                          horizontal: 18,
                                          vertical: 30,
                                        ),
                                    decoration: BoxDecoration(
                                      border: Border.all(
                                        color:
                                            Colors
                                                .grey
                                                .shade100,
                                      ),
                                      borderRadius:
                                          BorderRadius.circular(
                                            3,
                                          ),
                                      boxShadow: [
                                        BoxShadow(
                                          color:
                                              const Color.fromARGB(
                                                20,
                                                0,
                                                0,
                                                0,
                                              ),
                                          blurRadius: 20,
                                          spreadRadius: 5,
                                        ),
                                      ],
                                      color: Colors.white,
                                    ),
                                    child: Column(
                                      spacing: 5,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment
                                                  .start,
                                          mainAxisAlignment:
                                              MainAxisAlignment
                                                  .spaceBetween,
                                          spacing: 5,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment
                                                        .start,
                                                spacing: 5,
                                                children: [
                                                  Text(
                                                    style: TextStyle(
                                                      fontSize:
                                                          theme.mobileTexts.b3.fontSize,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    'Cashier:',
                                                  ),
                                                  Text(
                                                    style: TextStyle(
                                                      fontSize:
                                                          theme.mobileTexts.b3.fontSize,
                                                      fontWeight:
                                                          FontWeight.normal,
                                                    ),
                                                    order.staffName ??
                                                        'Not Set',
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment
                                                        .start,
                                                spacing: 5,
                                                children: [
                                                  Text(
                                                    style: TextStyle(
                                                      fontSize:
                                                          theme.mobileTexts.b3.fontSize,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    'Date:',
                                                  ),
                                                  Row(
                                                    spacing:
                                                        5,
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          style: TextStyle(
                                                            fontSize:
                                                                theme.mobileTexts.b3.fontSize,
                                                            fontWeight:
                                                                FontWeight.normal,
                                                          ),
                                                          "${formatDateTime(order.createdAt)}  |  ${formatTime(order.createdAt)}",
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        Divider(
                                          color:
                                              Colors
                                                  .grey
                                                  .shade200,
                                          height: 50,
                                        ),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment
                                                  .spaceBetween,
                                          spacing: 10,
                                          children: [
                                            Expanded(
                                              flex: 10,
                                              child: Text(
                                                style: TextStyle(
                                                  fontSize:
                                                      theme
                                                          .mobileTexts
                                                          .b3
                                                          .fontSize,
                                                  fontWeight:
                                                      FontWeight
                                                          .bold,
                                                ),
                                                'Items',
                                              ),
                                            ),
                                            Expanded(
                                              flex: 5,
                                              child: Text(
                                                style: TextStyle(
                                                  fontSize:
                                                      theme
                                                          .mobileTexts
                                                          .b3
                                                          .fontSize,
                                                  fontWeight:
                                                      FontWeight
                                                          .bold,
                                                ),
                                                'Price',
                                              ),
                                            ),
                                          ],
                                        ),
                                        Divider(
                                          color:
                                              Colors
                                                  .grey
                                                  .shade400,
                                          height: 5,
                                        ),
                                        Column(
                                          children:
                                              documentLineSections(
                                                lines: saleRecords,
                                                isService: (line) => line.isServiceLine,
                                                theme: theme,
                                                line:
                                                  (
                                                      record,
                                                    ) => OrderItemListTileOrderPage(
                                                      orderUuid: order.uuid,
                                                      onChanged: () {
                                                        if (mounted) setState(() {});
                                                      },
                                                      theme:
                                                          theme,
                                                      record:
                                                          record,
                                                    ),
                                                  ),
                                        ),
                                        SizedBox(
                                          height: 15,
                                        ),
                                        Divider(
                                          color:
                                              Colors
                                                  .grey
                                                  .shade400,
                                          height: 5,
                                        ),
                                        SizedBox(
                                          height: 15,
                                        ),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment
                                                  .start,
                                          spacing: 3,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .end,
                                              spacing: 20,
                                              children: [
                                                Expanded(
                                                  flex: 6,
                                                  child: Text(
                                                    style: TextStyle(
                                                      fontSize:
                                                          theme.mobileTexts.b4.fontSize,
                                                      fontWeight:
                                                          FontWeight.normal,
                                                    ),
                                                    'Subtotal:',
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 5,
                                                  child: Text(
                                                    style: TextStyle(
                                                      fontSize:
                                                          theme.mobileTexts.b4.fontSize,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    formatMoneyBig(
                                                      amount:
                                                          order.originalCost ??
                                                          0,
                                                      context:
                                                          context,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            Visibility(
                                              visible:
                                                  order
                                                      .vat !=
                                                  null,
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .end,
                                                spacing: 20,
                                                children: [
                                                  Expanded(
                                                    flex: 6,
                                                    child: Row(
                                                      children: [
                                                        Text(
                                                          style: TextStyle(
                                                            fontSize:
                                                                theme.mobileTexts.b4.fontSize,
                                                            fontWeight:
                                                                FontWeight.normal,
                                                          ),
                                                          'VAT: ',
                                                        ),
                                                        Text(
                                                          style: TextStyle(
                                                            fontSize:
                                                                theme.mobileTexts.b4.fontSize,
                                                            fontWeight:
                                                                FontWeight.normal,
                                                          ),
                                                          '[ ${order.vat ?? 0}% ]',
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 5,
                                                    child: Text(
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme.mobileTexts.b4.fontSize,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                      formatMoneyBig(
                                                        amount: returnOrdersProvider().getVATForOrder(
                                                          order,
                                                        ),
                                                        context:
                                                            context,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Visibility(
                                              visible:
                                                  order.fixedDiscount !=
                                                      null ||
                                                  order.generalDiscount !=
                                                      null,
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .end,
                                                spacing: 20,
                                                children: [
                                                  Expanded(
                                                    flex: 6,
                                                    child: Row(
                                                      children: [
                                                        Text(
                                                          style: TextStyle(
                                                            fontSize:
                                                                theme.mobileTexts.b4.fontSize,
                                                            fontWeight:
                                                                FontWeight.normal,
                                                          ),
                                                          'Discount: ',
                                                        ),
                                                        Visibility(
                                                          visible:
                                                              order.generalDiscount !=
                                                              null,
                                                          child: Text(
                                                            style: TextStyle(
                                                              fontSize:
                                                                  theme.mobileTexts.b4.fontSize,
                                                              fontWeight:
                                                                  FontWeight.normal,
                                                            ),
                                                            '[ ${order.generalDiscount}% ]',
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 5,
                                                    child: Text(
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme.mobileTexts.b4.fontSize,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                      formatMoneyBig(
                                                        amount: returnOrdersProvider().getDiscountAmountForOrder(
                                                          order,
                                                        ),
                                                        context:
                                                            context,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Divider(
                                              color:
                                                  Colors
                                                      .grey
                                                      .shade200,
                                              height: 5,
                                            ),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .end,
                                              spacing: 20,
                                              children: [
                                                Expanded(
                                                  flex: 6,
                                                  child: Text(
                                                    style: TextStyle(
                                                      fontSize:
                                                          theme.mobileTexts.b3.fontSize,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    'Total:',
                                                  ),
                                                ),
                                                Expanded(
                                                  flex: 5,
                                                  child: Text(
                                                    style: TextStyle(
                                                      fontSize:
                                                          theme.mobileTexts.b2.fontSize,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                    formatMoneyBig(
                                                      amount: returnOrdersProvider().getTotalMainRevenueOrder(
                                                        order:
                                                            order,
                                                      ),
                                                      context:
                                                          context,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        // SizedBox(height: 20),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    // width: 300,
                                    padding:
                                        EdgeInsets.symmetric(
                                          // horizontal: 20,
                                          vertical: 10,
                                        ),
                                    child: Column(
                                      spacing: 5,
                                      children: [
                                        Container(
                                          width:
                                              double
                                                  .infinity,
                                          padding:
                                              EdgeInsets.all(
                                                15,
                                              ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(
                                                  5,
                                                ),
                                            border: Border.all(
                                              color:
                                                  const Color.fromARGB(
                                                    118,
                                                    134,
                                                    155,
                                                    173,
                                                  ),
                                            ),
                                            color:
                                                const Color.fromARGB(
                                                  31,
                                                  173,
                                                  182,
                                                  209,
                                                ),
                                          ),
                                          child: Column(
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .spaceBetween,
                                                children: [
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment.start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          SizedBox(
                                                            width:
                                                                50,
                                                            child: Text(
                                                              style: TextStyle(
                                                                fontSize:
                                                                    theme.mobileTexts.b4.fontSize,
                                                                fontWeight:
                                                                    FontWeight.normal,
                                                                // color:
                                                                //     Colors
                                                                //         .green,
                                                              ),
                                                              'Amount:',
                                                            ),
                                                          ),
                                                          Text(
                                                            style: TextStyle(
                                                              fontSize:
                                                                  theme.mobileTexts.b4.fontSize,
                                                              fontWeight:
                                                                  FontWeight.bold,
                                                              // color:
                                                              //     Colors
                                                              //         .green,
                                                            ),
                                                            formatMoneyMid(
                                                              amount: returnOrdersProvider().getTotalMainRevenueOrder(
                                                                order:
                                                                    order,
                                                              ),
                                                              context:
                                                                  context,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      Row(
                                                        children: [
                                                          SizedBox(
                                                            width:
                                                                50,
                                                            child: Text(
                                                              style: TextStyle(
                                                                fontSize:
                                                                    theme.mobileTexts.b4.fontSize,
                                                                fontWeight:
                                                                    FontWeight.normal,
                                                                // color:
                                                                //     Colors
                                                                //         .green,
                                                              ),
                                                              'Paid:',
                                                            ),
                                                          ),
                                                          Text(
                                                            style: TextStyle(
                                                              fontSize:
                                                                  theme.mobileTexts.b4.fontSize,
                                                              fontWeight:
                                                                  FontWeight.bold,
                                                              // color:
                                                              //     Colors
                                                              //         .green,
                                                            ),
                                                            formatMoneyMid(
                                                              amount: returnOrdersProvider().getAmountPaid(
                                                                order:
                                                                    order,
                                                              ),
                                                              context:
                                                                  context,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                      Row(
                                                        children: [
                                                          SizedBox(
                                                            width:
                                                                50,
                                                            child: Text(
                                                              style: TextStyle(
                                                                fontSize:
                                                                    theme.mobileTexts.b4.fontSize,
                                                                fontWeight:
                                                                    FontWeight.normal,
                                                                // color:
                                                                //     Colors
                                                                //         .green,
                                                              ),
                                                              'Balance:',
                                                            ),
                                                          ),
                                                          Text(
                                                            style: TextStyle(
                                                              fontSize:
                                                                  theme.mobileTexts.b4.fontSize,
                                                              fontWeight:
                                                                  FontWeight.bold,
                                                              // color:
                                                              //     Colors
                                                              //         .green,
                                                            ),
                                                            formatMoneyMid(
                                                              amount:
                                                                  order.getCalculatedRemainingBalance(),
                                                              context:
                                                                  context,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                  Container(
                                                    padding: EdgeInsets.symmetric(
                                                      vertical:
                                                          3,
                                                      horizontal:
                                                          10,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            3,
                                                          ),
                                                      border: Border.all(
                                                        color:
                                                            order.getOrderStatus() ==
                                                                    0
                                                                ? Colors.red
                                                                : order.getOrderStatus() ==
                                                                    1
                                                                ? const Color.fromARGB(
                                                                  255,
                                                                  255,
                                                                  223,
                                                                  126,
                                                                )
                                                                : Colors.green,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      style: TextStyle(
                                                        fontSize:
                                                            theme.mobileTexts.b4.fontSize,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        color:
                                                            order.getOrderStatus() ==
                                                                    0
                                                                ? Colors.red
                                                                : order.getOrderStatus() ==
                                                                    1
                                                                ? const Color.fromARGB(
                                                                  255,
                                                                  245,
                                                                  185,
                                                                  6,
                                                                )
                                                                : Colors.green,
                                                      ),
                                                      order.isCancelled
                                                          ? 'Cancelled'
                                                          : order.getOrderStatus() ==
                                                              0
                                                          ? 'Unpaid'
                                                          : order.getOrderStatus() ==
                                                              1
                                                          ? 'Partial'
                                                          : 'Paid',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              SizedBox(
                                                height: 10,
                                              ),
                                              Divider(
                                                color:
                                                    Colors
                                                        .grey
                                                        .shade300,
                                                height: 1,
                                              ),
                                              SizedBox(
                                                height: 10,
                                              ),
                                              Column(
                                                spacing: 7,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment
                                                        .start,
                                                children: [
                                                  Row(
                                                    spacing:
                                                        10,
                                                    children: [
                                                      Icon(
                                                        size:
                                                            16,
                                                        color:
                                                            Colors.grey.shade600,
                                                        Icons.person,
                                                      ),
                                                      Text(
                                                        style: TextStyle(
                                                          fontSize:
                                                              theme.mobileTexts.b4.fontSize,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                        customersClass?.name ??
                                                            customer ??
                                                            'Name',
                                                      ),
                                                    ],
                                                  ),
                                                  Row(
                                                    spacing:
                                                        10,
                                                    children: [
                                                      Icon(
                                                        size:
                                                            16,
                                                        color:
                                                            Colors.grey,
                                                        Icons.phone,
                                                      ),
                                                      Text(
                                                        style: TextStyle(
                                                          fontSize:
                                                              theme.mobileTexts.b4.fontSize,
                                                          fontWeight:
                                                              FontWeight.normal,
                                                        ),
                                                        customersClass?.phone ??
                                                            'Phone Number',
                                                      ),
                                                    ],
                                                  ),
                                                  Visibility(
                                                    visible:
                                                        customersClass?.email !=
                                                            null &&
                                                        customersClass?.email.isEmpty ==
                                                            false,
                                                    child: Row(
                                                      spacing:
                                                          10,
                                                      children: [
                                                        Icon(
                                                          size:
                                                              16,
                                                          color:
                                                              Colors.grey,
                                                          Icons.email_outlined,
                                                        ),
                                                        Text(
                                                          style: TextStyle(
                                                            fontSize:
                                                                theme.mobileTexts.b4.fontSize,
                                                            fontWeight:
                                                                FontWeight.normal,
                                                          ),
                                                          customersClass?.email ??
                                                              'Email',
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Visibility(
                                                visible:
                                                    order.comment !=
                                                        null &&
                                                    order.comment?.isNotEmpty ==
                                                        true,
                                                child: Column(
                                                  spacing:
                                                      5,
                                                  children: [
                                                    Divider(
                                                      color:
                                                          Colors.grey.shade300,
                                                      height:
                                                          10,
                                                    ),
                                                    Row(
                                                      children: [
                                                        Text(
                                                          style: TextStyle(
                                                            fontSize:
                                                                theme.mobileTexts.b3.fontSize,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                          'Comment:',
                                                        ),
                                                      ],
                                                    ),
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            style: TextStyle(
                                                              fontSize:
                                                                  theme.mobileTexts.b4.fontSize,
                                                            ),
                                                            order.comment ??
                                                                'Comment Not Set',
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
                                        SizedBox(
                                          height: 15,
                                        ),
                                        Ink(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(
                                                  2,
                                                ),

                                            gradient:
                                                theme
                                                    .lightModeColor
                                                    .prGradient,
                                          ),
                                          child: InkWell(
                                            mouseCursor:
                                                SystemMouseCursors
                                                    .click,
                                            onTap: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (
                                                    context,
                                                  ) {
                                                    return DeliverOrdersPage(
                                                      order:
                                                          order,
                                                    );
                                                  },
                                                ),
                                              ).then((_) {
                                                setState(
                                                  () {},
                                                );
                                              });
                                            },
                                            child: Container(
                                              padding:
                                                  EdgeInsets.symmetric(
                                                    vertical:
                                                        9,
                                                    horizontal:
                                                        25,
                                                  ),
                                              child: Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment
                                                        .center,
                                                children: [
                                                  Builder(
                                                    builder: (
                                                      context,
                                                    ) {
                                                      if (!isLoading) {
                                                        return Text(
                                                          style: TextStyle(
                                                            fontSize:
                                                                theme.mobileTexts.b3.fontSize,
                                                            color:
                                                                Colors.white,
                                                          ),
                                                          'Deliver Items',
                                                        );
                                                      } else {
                                                        return SizedBox(
                                                          height:
                                                              15,
                                                          width:
                                                              15,
                                                          child: CircularProgressIndicator(
                                                            color:
                                                                Colors.white,
                                                            strokeWidth:
                                                                2,
                                                          ),
                                                        );
                                                      }
                                                    },
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                        Divider(
                                          color:
                                              Colors
                                                  .grey
                                                  .shade200,
                                          height: 10,
                                        ),
                                        SizedBox(height: 5),
                                        Row(
                                          children: [
                                            Text(
                                              style: TextStyle(
                                                fontSize:
                                                    theme
                                                        .mobileTexts
                                                        .b3
                                                        .fontSize,
                                                fontWeight:
                                                    FontWeight
                                                        .bold,
                                              ),
                                              'Records',
                                            ),
                                          ],
                                        ),
                                        Divider(
                                          color:
                                              Colors
                                                  .grey
                                                  .shade200,
                                          height: 10,
                                        ),
                                        Builder(
                                          builder: (
                                            context,
                                          ) {
                                            if (returnReceiptProvider(
                                                  context,
                                                ).receipts
                                                .where(
                                                  (rec) =>
                                                      rec.orderUuid ==
                                                      widget
                                                          .checkoutResponse
                                                          .order
                                                          ?.uuid,
                                                )
                                                .isEmpty) {
                                              return SizedBox(
                                                height: 100,
                                                child: Center(
                                                  child: Column(
                                                    spacing:
                                                        5,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.center,
                                                    children: [
                                                      Container(
                                                        padding: EdgeInsets.all(
                                                          15,
                                                        ),
                                                        decoration: BoxDecoration(
                                                          shape:
                                                              BoxShape.circle,
                                                          color:
                                                              Colors.grey.shade100,
                                                        ),
                                                        child: Icon(
                                                          Icons.clear,
                                                          color:
                                                              Colors.grey,
                                                        ),
                                                      ),
                                                      Text(
                                                        style: TextStyle(
                                                          fontSize:
                                                              10,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color:
                                                              Colors.grey.shade600,
                                                        ),
                                                        'No Records Found',
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            }
                                            return Column(
                                              spacing: 4,
                                              children:
                                                  returnReceiptProvider(
                                                        context,
                                                      )
                                                      .receipts
                                                      .where(
                                                        (
                                                          rec,
                                                        ) =>
                                                            rec.orderUuid ==
                                                            widget.checkoutResponse.order?.uuid,
                                                      )
                                                      .map(
                                                        (
                                                          receipt,
                                                        ) => InkWell(
                                                          mouseCursor:
                                                              SystemMouseCursors.click,
                                                          onTap: () {
                                                            Navigator.push(
                                                              context,
                                                              MaterialPageRoute(
                                                                builder: (
                                                                  context,
                                                                ) {
                                                                  return ReceiptPage(
                                                                    response: CheckoutResponse(
                                                                      receipt:
                                                                          receipt,
                                                                    ),
                                                                    isMain:
                                                                        false,
                                                                  );
                                                                },
                                                              ),
                                                            );
                                                          },
                                                          child: Padding(
                                                            padding: EdgeInsetsGeometry.symmetric(
                                                              vertical:
                                                                  5,
                                                              horizontal:
                                                                  10,
                                                            ),
                                                            child: Row(
                                                              mainAxisAlignment:
                                                                  MainAxisAlignment.spaceBetween,
                                                              spacing:
                                                                  5,
                                                              children: [
                                                                Expanded(
                                                                  child: Row(
                                                                    spacing:
                                                                        2,
                                                                    children: [
                                                                      RotatedBox(
                                                                        quarterTurns:
                                                                            90,
                                                                        child: Icon(
                                                                          size:
                                                                              30,
                                                                          Icons.arrow_left_rounded,
                                                                        ),
                                                                      ),
                                                                      Text(
                                                                        style: TextStyle(
                                                                          fontSize:
                                                                              theme.mobileTexts.b3.fontSize,
                                                                          fontWeight:
                                                                              FontWeight.bold,
                                                                        ),
                                                                        formatMoneyBig(
                                                                          amount: returnReceiptProvider(
                                                                            context,
                                                                          ).getTotalMainRevenueReceipt(
                                                                            receipt,
                                                                          ),
                                                                          context:
                                                                              context,
                                                                        ),
                                                                      ),
                                                                    ],
                                                                  ),
                                                                ),
                                                                Text(
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        theme.mobileTexts.b4.fontSize,
                                                                    fontWeight:
                                                                        FontWeight.bold,
                                                                  ),
                                                                  formatDateTime(
                                                                    receipt.createdAt,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      )
                                                      .toList(),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                  },
                ),
                SizedBox(height: 20),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<dynamic> actionResultDialog({
    required BuildContext context,
    required String message,
    required bool isSuccess,
  }) async {
    await showDialog(
      barrierDismissible: false,
      // ignore: use_build_context_synchronously
      context: context,
      builder: (dialogContext) {
        Future.delayed(const Duration(seconds: 3), () {
          if (dialogContext.mounted) {
            if (Navigator.of(dialogContext).canPop()) {
              Navigator.of(dialogContext).pop();
            }
          }
        });

        return AlertDialog(
          contentPadding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 10,
          ),
          backgroundColor: Colors.white,
          content: Container(
            height: 400,
            width: 400,
            color: Colors.white,
            child: Builder(
              builder: (context) {
                if (!isSuccess) {
                  return returnCompProvider(
                    context,
                    listen: false,
                  ).showError(message);
                } else {
                  return returnCompProvider(
                    context,
                    listen: false,
                  ).showSuccess(message);
                }
              },
            ),
          ),
        );
      },
    );
  }
}
