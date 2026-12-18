import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:bluetooth_print_plus/bluetooth_print_plus.dart';
import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_quantity_label.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_orders/order_items.dart';
import 'package:stockall/classes/temp_orders/orders.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart'
    show buildReceiptRollPdf, generateAndPreviewPdfRoll;
import 'package:stockall/constants/generate_barcode.dart';
import 'package:stockall/constants/invoice_print_and_download.dart'
    show buildInvoiceRollPdf, generateAndPreviewPdfRollInvoice;
import 'package:stockall/constants/order_print_and_download.dart'
    show buildOrderRollPdf, generateAndPreviewPdfRollOrder;
import 'package:stockall/constants/subscription/branding_watermark.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/pos_printer/device_service.dart';
import 'package:stockall/services/pos_printing/bluetooth_permission_helper.dart'
    show ensureBluetoothPermissions;
import 'package:stockall/services/documents/document_line_groups.dart';
import 'package:stockall/services/printing/escpos_builder.dart';
import 'package:stockall/services/printing/escpos_receipt.dart';
import 'package:stockall/services/printing/pdf_escpos_raster.dart';

// true: build ESC/POS text from the receipt data (fast).
// false: rasterise the roll PDF, as before. Needs a full restart.
const bool useDirectEscPos = true;

class BluetoothDevicesPage extends StatefulWidget {
  const BluetoothDevicesPage({super.key});

  @override
  State<BluetoothDevicesPage> createState() =>
      _BluetoothDevicesPageState();
}

class _BluetoothDevicesPageState
    extends State<BluetoothDevicesPage> {
  BluetoothDevice? _device;
  late StreamSubscription<bool> _isScanningSubscription;
  late StreamSubscription<BlueState> _blueStateSubscription;
  late StreamSubscription<ConnectState>
  _connectStateSubscription;
  late StreamSubscription<Uint8List>
  _receivedDataSubscription;
  late StreamSubscription<List<BluetoothDevice>>
  _scanResultsSubscription;
  List<BluetoothDevice> _scanResults = [];

  Widget buildBlueOffWidget() {
    return Center(
      child: Text(
        "Bluetooth is turned off\nPlease turn on Bluetooth...",
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 16,
          color: Colors.red,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget buildScanButton(BuildContext context) {
    if (BluetoothPrintPlus.isScanningNow) {
      return FloatingActionButton(
        onPressed: onStopPressed,
        backgroundColor: Colors.grey.shade300,
        child: Icon(Icons.stop),
      );
    } else {
      return FloatingActionButton(
        onPressed: onScanPressed,
        backgroundColor: Colors.grey,
        child: Text("SCAN"),
      );
    }
  }

  Future onScanPressed() async {
    try {
      final hasPermission = await ensureBluetoothPermissions();
      if (!hasPermission) return;
      await BluetoothPrintPlus.startScan(
        timeout: Duration(seconds: 10),
      );
    } catch (e) {
      await mainLocalLog("onScanPressed error: $e");
    }
  }

  Future onStopPressed() async {
    try {
      BluetoothPrintPlus.stopScan();
    } catch (e) {
      await mainLocalLog("onStopPressed error: $e");
    }
  }

  @override
  void initState() {
    super.initState();
    initBluetoothPrintPlusListen();
    // await mainLocalLog(BluetoothPrintPlus.isBlueOn);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_scanResults.isEmpty) {
        onScanPressed();
      }
    });
  }

  @override
  void dispose() {
    super.dispose();
    _isScanningSubscription.cancel();
    _blueStateSubscription.cancel();
    _connectStateSubscription.cancel();
    _receivedDataSubscription.cancel();
    _scanResultsSubscription.cancel();
    _scanResults.clear();
  }

  Future<void> initBluetoothPrintPlusListen() async {
    /// listen scanResults
    _scanResultsSubscription = BluetoothPrintPlus
        .scanResults
        .listen((event) {
          if (mounted) {
            setState(() {
              _scanResults = event;
            });
          }
        });

    /// listen isScanning
    _isScanningSubscription = BluetoothPrintPlus.isScanning
        .listen((event) {
          // await mainLocalLog('********** isScanning: $event **********');
          // if (mounted) {
          //   setState(() {});
          // }
        });

    /// listen blue state
    _blueStateSubscription = BluetoothPrintPlus.blueState
        .listen((event) {
          // await mainLocalLog(
          //   '********** blueState change: $event **********',
          // );
          if (mounted) {
            setState(() {});
          }
        });

    /// listen connect state
    _connectStateSubscription = BluetoothPrintPlus
        .connectState
        .listen((event) {
          // await mainLocalLog(
          //   '********** connectState change: $event **********',
          // );
          switch (event) {
            case ConnectState.connected:
              if (!mounted) return;
              setState(() {
                if (_device == null) return;
              });
              break;
            case ConnectState.disconnected:
              if (!mounted) return;
              setState(() {
                _device = null;
              });
              break;
          }
        });

    /// listen received data
    _receivedDataSubscription = BluetoothPrintPlus
        .receivedData
        .listen((data) {
          // await mainLocalLog(
          //   '********** received data: $data **********',
          // );

          /// do something...
        });
  }

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Material(
      color: Colors.transparent,
      child: Builder(
        builder: (context) {
          if (BluetoothPrintPlus.isBlueOn) {
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    15,
                  ),
                  height:
                      MediaQuery.of(context).size.height -
                      200,
                  width: 300,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white,
                  ),
                  child: Stack(
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment
                                    .spaceBetween,
                            children: [
                              Opacity(
                                opacity: 0,
                                child: Container(
                                  padding: EdgeInsets.all(
                                    10,
                                  ),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    size: 18,
                                    Icons.clear,
                                  ),
                                ),
                              ),
                              Text(
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .h4
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.bold,
                                ),
                                'Available Devices',
                              ),
                              Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  mouseCursor:
                                      SystemMouseCursors
                                          .click,
                                  borderRadius:
                                      BorderRadius.circular(
                                        30,
                                      ),
                                  onTap: () {
                                    Navigator.of(
                                      context,
                                    ).pop();
                                  },
                                  child: Container(
                                    padding: EdgeInsets.all(
                                      15,
                                    ),
                                    decoration:
                                        BoxDecoration(
                                          shape:
                                              BoxShape
                                                  .circle,
                                        ),
                                    child: Icon(
                                      size: 18,
                                      Icons.clear,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          Divider(
                            color: Colors.grey.shade400,
                            height: 30,
                          ),
                          Builder(
                            builder: (context) {
                              if (_scanResults.isEmpty) {
                                return Expanded(
                                  child: Center(
                                    child: Column(
                                      spacing: 10,
                                      mainAxisSize:
                                          MainAxisSize.max,
                                      mainAxisAlignment:
                                          MainAxisAlignment
                                              .center,
                                      children: [
                                        Icon(
                                          size: 25,
                                          Icons
                                              .print_disabled_rounded,
                                        ),
                                        InkWell(
                                          mouseCursor:
                                              SystemMouseCursors
                                                  .click,
                                          onTap:
                                              onScanPressed,
                                          child: Text(
                                            style: TextStyle(
                                              fontWeight:
                                                  FontWeight
                                                      .bold,
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .h4
                                                      .fontSize,
                                            ),
                                            'No Printer Found',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              } else {
                                return Expanded(
                                  child: ListView(
                                    children:
                                        _scanResults
                                            .map(
                                              (
                                                device,
                                              ) => Padding(
                                                padding:
                                                    const EdgeInsets.only(
                                                      top:
                                                          5.0,
                                                    ),
                                                child: Material(
                                                  color:
                                                      Colors
                                                          .transparent,
                                                  child: ListTile(
                                                    tileColor:
                                                        Colors.grey.shade100,
                                                    contentPadding: EdgeInsets.symmetric(
                                                      vertical:
                                                          5,
                                                      horizontal:
                                                          10,
                                                    ),
                                                    shape: Border(
                                                      top: BorderSide(
                                                        color:
                                                            Colors.grey.shade200,
                                                      ),
                                                    ),
                                                    title: Row(
                                                      spacing:
                                                          10,
                                                      children: [
                                                        Builder(
                                                          builder: (
                                                            context,
                                                          ) {
                                                            if (device.type ==
                                                                3) {
                                                              return Icon(
                                                                size:
                                                                    17,
                                                                Icons.print_rounded,
                                                              );
                                                            } else {
                                                              return Icon(
                                                                size:
                                                                    17,
                                                                Icons.device_hub_outlined,
                                                              );
                                                            }
                                                          },
                                                        ),
                                                        Flexible(
                                                          child: Column(
                                                            crossAxisAlignment:
                                                                CrossAxisAlignment.start,
                                                            spacing:
                                                                2,
                                                            children: [
                                                              Text(
                                                                style: TextStyle(
                                                                  fontWeight:
                                                                      FontWeight.bold,
                                                                  fontSize:
                                                                      returnTheme(
                                                                        context,
                                                                        listen:
                                                                            false,
                                                                      ).mobileTexts.b1.fontSize,
                                                                ),
                                                                device.name,
                                                              ),
                                                              Text(
                                                                style: TextStyle(
                                                                  fontWeight:
                                                                      FontWeight.bold,
                                                                  fontSize:
                                                                      theme.mobileTexts.b4.fontSize,
                                                                ),
                                                                device.address,
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                    onTap: () async {
                                                      await BluetoothPrintPlus.connect(
                                                        device,
                                                      );
                                                      Navigator.pop(
                                                        context,
                                                      );
                                                    },
                                                  ),
                                                ),
                                              ),
                                            )
                                            .toList(),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
                      Align(
                        alignment: AlignmentGeometry.xy(
                          1,
                          1,
                        ),
                        child: Material(
                          color: Colors.transparent,
                          child: Ink(
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(5),
                              color: Colors.grey.shade200,
                            ),
                            child: InkWell(
                              mouseCursor:
                                  SystemMouseCursors.click,
                              borderRadius:
                                  BorderRadius.circular(5),
                              onTap: () {
                                if (BluetoothPrintPlus
                                    .isScanningNow) {
                                  onStopPressed();
                                } else {
                                  onScanPressed();
                                }
                              },
                              child: Container(
                                height: 50,
                                width: 50,
                                padding: EdgeInsets.all(10),
                                child: Center(
                                  child: Builder(
                                    builder: (context) {
                                      if (BluetoothPrintPlus
                                          .isScanningNow) {
                                        return SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            color:
                                                Colors
                                                    .grey
                                                    .shade600,
                                            strokeWidth: 3,
                                          ),
                                        );
                                      } else {
                                        return Icon(
                                          size: 22,
                                          color:
                                              Colors
                                                  .grey
                                                  .shade800,
                                          Icons.refresh,
                                        );
                                      }
                                    },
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
              ],
            );
          } else {
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.max,
              children: [
                Container(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    15,
                  ),
                  height:
                      MediaQuery.of(context).size.height -
                      200,
                  width: 300,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: Colors.white,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      spacing: 12,
                      children: [
                        Icon(
                          size: 35,
                          color: Colors.grey,
                          Icons.bluetooth_disabled,
                        ),
                        Text(
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b2
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                          'Bluetooth Is Not Turned On',
                        ),
                        Material(
                          color: Colors.transparent,
                          child: Ink(
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                            ),
                            child: InkWell(
                              mouseCursor:
                                  SystemMouseCursors.click,
                              borderRadius:
                                  BorderRadius.circular(4),
                              onTap: () {
                                Navigator.of(context).pop();
                              },
                              child: Container(
                                width: 150,
                                padding:
                                    EdgeInsetsGeometry.all(
                                      10,
                                    ),
                                child: Center(
                                  child: Text(
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b4
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.bold,
                                      color:
                                          theme
                                              .lightModeColor
                                              .secColor200,
                                    ),
                                    'Cancel',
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
              ],
            );
          }
        },
      ),
    );
  }
}

// Prints on the POS printer saved on this device (reconnecting to it, or
// asking for one and printing straight after). See pos_printing.
void scanBluetoothPrinters({
  required TempMainReceipt receipt,
  required List<TempProductSaleRecord> records,
  required TempShopClass shop,
  required String staffName,
  required BuildContext context,
}) async {
  await generateAndPreviewPdfRoll(
    receipt: receipt,
    records: records,
    staffName: staffName,
    shop: shop,
    context: context,
    printerType: shop.printType ?? 1,
  );
}

void connectToPrinter({
  required BuildContext safeContext,
  required TempMainReceipt receipt,
  required List<TempProductSaleRecord> records,
  required TempShopClass shop,
  required String staffName,
}) async {
  try {
    if (safeContext.mounted) {
      final printerType = shop.printType ?? 1;
      await _sendToPrinter('receipt', () async {
        if (useDirectEscPos) {
          return _escPosChunks(
            buildReceiptEscPos(
              receipt: receipt,
              records: records,
              staffName: staffName,
              shop: shop,
              context: safeContext,
              printerType: printerType,
            ),
          );
        }
        // Same roll PDF as desktop, rasterized for the thermal printer.
        final pdfBytes = await buildReceiptRollPdf(
          receipt: receipt,
          records: records,
          staffName: staffName,
          shop: shop,
          context: safeContext,
          printerType: printerType,
        );
        return pdfToEscPosRaster(
          pdfBytes,
          printerType: printerType,
        );
      });
    }
  } finally {
    if (safeContext.mounted) {
      returnReceiptProvider(
        safeContext,
        listen: false,
      ).toggleIsLoading(false);
    }
  }
}

// Builds the print data, writes it in order, and logs how long each step
// took so the ESC/POS and PDF raster paths can be compared.
Future<void> _sendToPrinter(
  String document,
  Future<List<Uint8List>> Function() buildChunks,
) async {
  final stopwatch = Stopwatch()..start();
  final chunks = await buildChunks();
  final buildMs = stopwatch.elapsedMilliseconds;
  for (final chunk in chunks) {
    await BluetoothPrintPlus.write(chunk);
  }
  final bytes = chunks.fold<int>(0, (a, c) => a + c.length);
  await mainLocalLog(
    '${useDirectEscPos ? 'ESC/POS' : 'PDF raster'} $document: '
    'build ${buildMs}ms, send ${stopwatch.elapsedMilliseconds - buildMs}ms, '
    '$bytes bytes in ${chunks.length} writes',
  );
}

List<Uint8List> _escPosChunks(EscPosBuilder builder) {
  if (kDebugMode) debugPrint(builder.preview);
  return builder.build();
}

Uint8List generateStyledReceipt({
  required TempMainReceipt receipt,
  required List<TempProductSaleRecord> records,
  required TempShopClass shop,
  required BuildContext context,
}) {
  final builder = ReceiptBuilder();
  if (!DeviceService.isPos) {
    builder.addBlank();
  }

  builder.addTextMiddle('#Shop ID: ${shopRef()}');

  builder.addTitle(shop.name);

  if (shop.showEmail!) {
    builder.addTextMiddle(shop.email ?? 'Email Not Set');
  }

  if (shop.showPhone!) {
    builder.addTextMiddle(shop.phoneNumber!);
  }

  if (shop.showAddress!) {
    builder.addTextMiddle(
      shop.shopAddress ?? 'Address Not Set',
    );
  }

  if (shop.showFacebookTop!) {
    builder.addTextMiddle(
      shop.faceBookHandle ?? 'Facebook Not Set',
    );
  }

  if (shop.showInstaTop!) {
    builder.addTextMiddle(
      shop.instaHandle ?? 'Instagram Not Set',
    );
  }

  builder.addSeparator();

  if (shop.showFirst!) {
    builder.addTextMiddle("Staff: ${receipt.staffName}");
  }

  if (shop.showSecond! && receipt.customerName != null) {
    builder.addTextMiddle(
      "Customer: ${receipt.customerName ?? 'Customer Not Set'}",
    );
    if (receipt.customerPhone?.trim().isNotEmpty ?? false) {
      builder.addTextMiddle("Phone: ${receipt.customerPhone!.trim()}");
    }
    if (receipt.customerIdNumber?.trim().isNotEmpty ?? false) {
      builder.addTextMiddle(
        "Customer ID: ${receipt.customerIdNumber!.trim()}",
      );
    }
  }
  builder.addTextMiddle(
    'Date: ${formatDateTime(receipt.createdAt)} | ${formatTime(receipt.createdAt)}',
  );
  if (shop.showFirst!) {
    builder.addTextMiddle(
      "Ticket Id: ${receipt.barcode ?? returnOnlyDigits(receipt.uuid ?? '')}",
    );
  }

  builder.addSeparator();
  builder.addTextMiddle('Payment Receipt');
  builder.addSeparator();
  // builder.addBlank();
  // builder.addTextBold('Items:'.toUpperCase());
  builder.addRowStyled(
    'Items:'.toUpperCase(),
    'Qty',
    'Price',
    rightBold: true,
  );

  if (!DeviceService.isPos) {
    builder.addSmallSpace(10);
  }

  for (final item in _styledWithHeadings(builder, records)) {
    builder.addRowStyled(
      '${item.productName}${item.dimensionsLabel()}',
      formatLargeNumberDouble(item.displayQuantity()),
      formatMoneyMid(
        amount:
            (receipt.fixedDiscount == null &&
                        receipt.generalDiscount == null) &&
                    item.discount != null
                ? ((item.originalCost ?? 0) -
                    (item.discountedAmount ?? 0))
                : (item.originalCost ?? 0),
        context: context,
        isR: true,
      ).split('.').first,
      rightBold: false,
    );
    if (item.isServiceLine) {
      builder.addText('  ${serviceQuantityLabel(item.quantity, item.unit)}');
    }
    if (item.wastageNote().isNotEmpty) {
      builder.addText('  ${item.wastageNote()}');
    }
    if (!DeviceService.isPos) {
      builder.addSmallSpace(5);
    }
  }
  // builder.addBlank();
  builder.addSeparator();
  builder.addBlank();
  final subtotal = returnReceiptProvider(
    context,
    listen: false,
  ).getOriginalCostReceipt(receipt);
  final total = returnReceiptProvider(
    context,
    listen: false,
  ).getTotalMainRevenueReceipt(receipt);
  final discount = returnReceiptProvider(
    context,
    listen: false,
  ).getDiscountAmountForReceipt(receipt);

  builder.addLeftRight(
    'Subtotal:',
    formatMoneyMid(
      amount: subtotal,
      context: context,
      isR: true,
    ),
  );
  if ((receipt.fixedDiscount != null || receipt.generalDiscount != null) &&
      discount > 0.0005) {
    final pctStr =
        receipt.generalDiscount != null
            ? (receipt.generalDiscount! ==
                    receipt.generalDiscount!.truncateToDouble()
                ? receipt.generalDiscount!.toInt().toString()
                : receipt.generalDiscount!.toString())
            : null;
    builder.addLeftRight(
      pctStr != null ? "Discount [$pctStr%]:" : 'Discount:',
      formatMoneyMid(
        amount: discount,
        context: context,
        isR: true,
      ),
    );
  } else {
    final itemDiscounts = records.fold<double>(
      0.0,
      (sum, r) => sum + (r.discountedAmount ?? 0),
    );
    if (itemDiscounts > 0.0005) {
      builder.addLeftRight(
        'Item Discounts:',
        formatMoneyMid(
          amount: itemDiscounts,
          context: context,
          isR: true,
        ),
      );
    }
  }

  if ((receipt.vat ?? 0) > 0) {
    final vatRateStr =
        receipt.vat! == receipt.vat!.truncateToDouble()
            ? receipt.vat!.toInt().toString()
            : receipt.vat!.toString();
    builder.addLeftRight(
      "VAT [$vatRateStr%]:",
      formatMoneyMid(
        amount: returnReceiptProvider(
          context,
          listen: false,
        ).getVATForReceipt(receipt),
        context: context,
        isR: true,
      ),
    );
  }

  if ((receipt.serviceCharge ?? 0) > 0) {
    final scRateStr =
        receipt.serviceCharge! == receipt.serviceCharge!.truncateToDouble()
            ? receipt.serviceCharge!.toInt().toString()
            : receipt.serviceCharge!.toString();
    builder.addLeftRight(
      "Service Charge [$scRateStr%]:",
      formatMoneyMid(
        amount: returnReceiptProvider(
          context,
          listen: false,
        ).getServiceChargeForReceipt(receipt),
        context: context,
        isR: true,
      ),
    );
  }

  builder.addLeftRight(
    'TOTAL:',
    formatMoneyMid(
      amount: total,
      context: context,
      isR: true,
    ),
    bold: true,
  );

  if (receipt.balance != null) {
    builder.addLeftRight(
      "Balance:",
      formatMoneyMid(
        amount: (receipt.balance ?? 0),
        context: context,
        isR: true,
      ),
    );
  }

  builder.addBlank();

  final barcode =
      receipt.barcode ??
      returnOnlyDigits(receipt.uuid ?? '');

  builder.addBarcode(barcode);

  if (shouldShowBrandingWatermark()) {
    builder.addTextMiddle(
      'Created by $appName Solutions - ( www.stockallapp.com )',
    );
  }
  builder.addBlank();
  builder.addBlank();
  if (DeviceService.isPos) {
    builder.addBlank();
  }

  return builder.build();
}

// [records] in their groups (docLineGroups): with items and services,
// "ITEMS" is added before the items and "SERVICES" before the
// services, as each group is reached.
Iterable<TempProductSaleRecord> _styledWithHeadings(
  ReceiptBuilder builder,
  List<TempProductSaleRecord> records,
) sync* {
  for (final group in docLineGroups(records, (r) => r.isServiceLine)) {
    if (group.heading != null) {
      builder.addTextBold(group.heading!.toUpperCase());
    }
    yield* group.lines;
  }
}

class ReceiptBuilder {
  final StringBuffer _buffer = StringBuffer();
  final int lineWidth;

  ReceiptBuilder({this.lineWidth = 32});

  void addTitle(String text) {
    // Center align
    _buffer.write(String.fromCharCodes([0x1B, 0x61, 0x01]));

    // Bold ON
    _buffer.write(String.fromCharCodes([0x1B, 0x45, 0x01]));

    // Double width (not height)
    _buffer.write(String.fromCharCodes([0x1D, 0x21, 0x30]));

    _buffer.writeln(text.toUpperCase());

    // Reset size
    _buffer.write(String.fromCharCodes([0x1D, 0x21, 0x00]));

    // Bold OFF
    _buffer.write(String.fromCharCodes([0x1B, 0x45, 0x00]));

    // _buffer.writeln(""); // spacing
  }

  void addTextMiddle(String text) {
    _buffer.write(String.fromCharCodes([0x1B, 0x61, 0x01]));
    _buffer.writeln(text);
    _buffer.write(String.fromCharCodes([0x1B, 0x61, 0x00]));
  }

  void addTextBold(String text) {
    _buffer.write(String.fromCharCodes([0x1B, 0x45, 0x01]));
    _buffer.writeln(text);
    _buffer.write(String.fromCharCodes([0x1B, 0x45, 0x00]));
  }

  void addText(String text) {
    _buffer.writeln(text);
  }

  void addSeparator() {
    _buffer.writeln('-' * lineWidth);
  }

  void addRowStyled(
    String left,
    String middle,
    String right, {
    bool rightBold = false,
  }) {
    final spaceBetween =
        4; // padding around center quantity
    final leftMax = 15;
    final middleMax = 4;
    final rightMax =
        lineWidth - leftMax - middleMax - spaceBetween;

    final l =
        left.length > leftMax
            ? left.substring(0, leftMax)
            : left.padRight(leftMax);
    final m =
        middle.length > middleMax
            ? middle.substring(0, middleMax)
            : middle
                .padLeft((middleMax + spaceBetween ~/ 2))
                .padRight(middleMax + spaceBetween);
    final r =
        right.length > rightMax
            ? right.substring(0, rightMax)
            : right.padLeft(rightMax);

    if (rightBold)
      // ignore: curly_braces_in_flow_control_structures
      _buffer.write(
        String.fromCharCodes([0x1B, 0x21, 0x08]),
      );
    _buffer.writeln('$l$m$r');
    if (rightBold)
      // ignore: curly_braces_in_flow_control_structures
      _buffer.write(
        String.fromCharCodes([0x1B, 0x21, 0x00]),
      );
  }

  void addLeftRight(
    String label,
    String value, {
    bool bold = false,
  }) {
    if (bold)
      // ignore: curly_braces_in_flow_control_structures
      _buffer.write(
        String.fromCharCodes([0x1B, 0x21, 0x08]),
      ); // Bold

    final l = label.padRight(16);
    final r = value.padLeft(lineWidth - 16);
    _buffer.writeln('$l$r');

    if (bold)
      // ignore: curly_braces_in_flow_control_structures
      _buffer.write(
        String.fromCharCodes([0x1B, 0x21, 0x00]),
      );
  }

  void addBlank() => _buffer.writeln();
  void addSmallSpace([int dots = 10]) {
    _buffer.write(String.fromCharCodes([0x1B, 0x4A, dots]));
  }

  void addBarcode(String data) {
    final clean = data.replaceAll(RegExp(r'\D'), '');

    final ean =
        clean.length >= 12
            ? clean.substring(0, 12)
            : clean.padLeft(12, '0');

    // Center align
    _buffer.write(String.fromCharCodes([0x1B, 0x61, 0x01]));

    // Shorter barcode height
    _buffer.write(String.fromCharCodes([0x1D, 0x68, 60]));

    // Wider bars (better scanning)
    _buffer.write(String.fromCharCodes([0x1D, 0x77, 3]));

    // HRI text BELOW barcode
    _buffer.write(String.fromCharCodes([0x1D, 0x48, 0x02]));

    // EAN13 mode
    _buffer.write(String.fromCharCodes([0x1D, 0x6B, 0x43]));

    // 12-digit requirement
    _buffer.writeCharCode(12);

    _buffer.write(ean);

    _buffer.writeln();

    // Reset alignment
    _buffer.write(String.fromCharCodes([0x1B, 0x61, 0x00]));
  }

  Uint8List build() =>
      Uint8List.fromList(utf8.encode(_buffer.toString()));
}

//
//
//
//
//
//
//
//
//
//
//
//
////////////////////////////////////////////////////////////////////////////////////
// INVOICE PRINTING

// Prints on the POS printer saved on this device. See pos_printing.
void scanBluetoothPrintersinvoice({
  required TempInvoice invoice,
  required List<TempMainReceipt> receipts,
  required List<TempProductSaleRecord> records,
  required TempShopClass shop,
  required BuildContext context,
}) async {
  await generateAndPreviewPdfRollInvoice(
    invoice: invoice,
    receipts: receipts,
    records: records,
    staffName: invoice.staffName,
    shop: shop,
    context: context,
    printerType: shop.printType ?? 1,
  );
}

void connectToPrinterInvoice({
  required BuildContext safeContext,
  required TempInvoice invoice,
  required List<TempMainReceipt> receipts,
  required List<TempProductSaleRecord> records,
  required TempShopClass shop,
}) async {
  if (safeContext.mounted) {
    final printerType = shop.printType ?? 1;
    await _sendToPrinter('invoice', () async {
      if (useDirectEscPos) {
        return _escPosChunks(
          buildInvoiceEscPos(
            invoice: invoice,
            records: records,
            staffName: invoice.staffName,
            shop: shop,
            context: safeContext,
            printerType: printerType,
          ),
        );
      }
      // Same roll PDF as desktop, rasterized for the thermal printer.
      final pdfBytes = await buildInvoiceRollPdf(
        invoice: invoice,
        receipts: receipts,
        records: records,
        staffName: invoice.staffName,
        shop: shop,
        context: safeContext,
        printerType: printerType,
      );
      return pdfToEscPosRaster(
        pdfBytes,
        printerType: printerType,
      );
    });
  }
}

// ORDER PRINTING

// Prints on the POS printer saved on this device. See pos_printing.
void scanBluetoothPrintersOrder({
  required Orders order,
  required List<OrderItems> records,
  required TempShopClass shop,
  required BuildContext context,
}) async {
  await generateAndPreviewPdfRollOrder(
    order: order,
    records: records,
    staffName: order.staffName ?? 'Not Set',
    shop: shop,
    context: context,
    printerType: shop.printType ?? 1,
  );
}

void connectToPrinterOrder({
  required BuildContext safeContext,
  required Orders order,
  required List<OrderItems> records,
  required TempShopClass shop,
}) async {
  if (safeContext.mounted) {
    final printerType = shop.printType ?? 1;
    await _sendToPrinter('order', () async {
      if (useDirectEscPos) {
        return _escPosChunks(
          buildOrderEscPos(
            order: order,
            records: records,
            staffName: order.staffName ?? 'Not Set',
            shop: shop,
            context: safeContext,
            printerType: printerType,
          ),
        );
      }
      final pdfBytes = await buildOrderRollPdf(
        order: order,
        records: records,
        staffName: order.staffName ?? 'Not Set',
        shop: shop,
        context: safeContext,
        printerType: printerType,
      );
      return pdfToEscPosRaster(
        pdfBytes,
        printerType: printerType,
      );
    });
  }
}

Uint8List generateStyledInvoice({
  // required TempMainReceipt receipt,
  required TempInvoice invoice,
  required List<TempProductSaleRecord> records,
  required TempShopClass shop,
  required BuildContext context,
}) {
  final builder = ReceiptBuilder();

  if (!DeviceService.isPos) {
    builder.addBlank();
  }

  builder.addTextMiddle('#Shop ID: ${shopRef()}');

  if (shop.showShopName!) {
    builder.addTitle(shop.name);
  }

  if (shop.showEmail!) {
    builder.addTextMiddle(shop.email ?? 'Email Not Set');
  }

  if (shop.showPhone!) {
    builder.addTextMiddle(shop.phoneNumber!);
  }

  if (shop.showAddress!) {
    builder.addTextMiddle(
      shop.shopAddress ?? 'Address Not Set',
    );
  }

  if (shop.showFacebookTop!) {
    builder.addTextMiddle(
      shop.faceBookHandle ?? 'Facebook Not Set',
    );
  }

  if (shop.showInstaTop!) {
    builder.addTextMiddle(
      shop.instaHandle ?? 'Instagram Not Set',
    );
  }

  builder.addSeparator();

  if (shop.showFirst!) {
    builder.addTextMiddle("Staff: ${invoice.staffName}");
  }

  if (shop.showSecond! && invoice.customerName != null) {
    builder.addTextMiddle(
      "Customer: ${invoice.customerName ?? 'Customer Not Set'}",
    );
  }
  builder.addTextMiddle(
    'Date: ${formatDateTime(invoice.createdAt)} | ${formatTime(invoice.createdAt)}',
  );
  if (shop.showFirst!) {
    builder.addTextMiddle(
      "Ticket Id: ${invoice.barcode ?? returnOnlyDigits(invoice.uuid ?? '')}",
    );
  }

  builder.addSeparator();

  if (invoice.getBalance() != 0) {
    builder.addTextMiddle('Invoice Receipt');
  } else {
    builder.addTextMiddle('PAID INVOICE');
  }
  builder.addSeparator();
  builder.addBlank();
  builder.addTextBold('Items:'.toUpperCase());

  if (!DeviceService.isPos) {
    builder.addSmallSpace(10);
  }

  for (final item in _styledWithHeadings(builder, records)) {
    builder.addRowStyled(
      '${item.productName}${item.dimensionsLabel()}',
      formatLargeNumberDouble(item.displayQuantity()),
      formatMoneyMid(
        amount:
            (invoice.fixedDiscount == null &&
                        invoice.generalDiscount == null) &&
                    item.discount != null
                ? ((item.originalCost ?? 0) -
                    (item.discountedAmount ?? 0))
                : (item.originalCost ?? 0),
        context: context,
        isR: true,
      ).split('.').first,
      rightBold: false,
    );
    if (item.isServiceLine) {
      builder.addText('  ${serviceQuantityLabel(item.quantity, item.unit)}');
    }
    if (item.wastageNote().isNotEmpty) {
      builder.addText('  ${item.wastageNote()}');
    }

    if (!DeviceService.isPos) {
      builder.addSmallSpace(5);
    }
  }
  builder.addBlank();
  builder.addSeparator();
  builder.addBlank();
  final subtotal = invoice.getOriginalCostInvoice();
  final total = invoice.getTotalMainRevenueInvoice();
  final discount = invoice.getDiscountAmountForInvoice();

  builder.addLeftRight(
    'Subtotal:',
    formatMoneyMid(
      amount: subtotal,
      context: context,
      isR: true,
    ),
  );
  if ((invoice.fixedDiscount != null || invoice.generalDiscount != null) &&
      discount > 0.0005) {
    final pctStr =
        invoice.generalDiscount != null
            ? (invoice.generalDiscount! ==
                    invoice.generalDiscount!.truncateToDouble()
                ? invoice.generalDiscount!.toInt().toString()
                : invoice.generalDiscount!.toString())
            : null;
    builder.addLeftRight(
      pctStr != null ? "Discount [$pctStr%]:" : 'Discount:',
      formatMoneyMid(
        amount: discount,
        context: context,
        isR: true,
      ),
    );
  } else {
    final itemDiscounts = records.fold<double>(
      0.0,
      (sum, r) => sum + (r.discountedAmount ?? 0),
    );
    if (itemDiscounts > 0.0005) {
      builder.addLeftRight(
        'Item Discounts:',
        formatMoneyMid(
          amount: itemDiscounts,
          context: context,
          isR: true,
        ),
      );
    }
  }

  if ((invoice.vat ?? 0) > 0) {
    final vatRateStr =
        invoice.vat! == invoice.vat!.truncateToDouble()
            ? invoice.vat!.toInt().toString()
            : invoice.vat!.toString();
    builder.addLeftRight(
      "VAT [$vatRateStr%]:",
      formatMoneyMid(
        amount: invoice.getVATInvoice(),
        context: context,
        isR: true,
      ),
    );
  }
  builder.addLeftRight(
    'TOTAL:',
    formatMoneyMid(
      amount: total,
      context: context,
      isR: true,
    ),
    bold: true,
  );
  builder.addLeftRight(
    "Paid:",
    formatMoneyMid(
      amount: (invoice.getAmountPaid()),
      context: context,
      isR: true,
    ),
  );

  builder.addLeftRight(
    "Balance:",
    formatMoneyMid(
      amount: (invoice.getBalance()),
      context: context,
      isR: true,
    ),
  );

  builder.addBlank();

  final barcode =
      invoice.barcode ??
      returnOnlyDigits(invoice.uuid ?? '');

  builder.addBarcode(barcode);

  if (shouldShowBrandingWatermark()) {
    builder.addTextMiddle(
      'Created by $appName Solutions - ( www.stockallapp.com )',
    );
  }
  builder.addBlank();
  builder.addBlank();
  if (DeviceService.isPos) {
    builder.addBlank();
  }

  return builder.build();
}
