import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:universal_html/html.dart' as html;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:stockall/services/documents/docket_document.dart';
import 'package:stockall/services/documents/document_line_groups.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_quantity_label.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/pdf_document_kit.dart';
import 'package:stockall/services/documents/roll_pdf_header.dart';
import 'package:stockall/services/pos_printing/pos_print_dispatcher.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/printing/app_printer_service.dart';
import 'package:flutter/services.dart' show rootBundle;

Future<bool> downloadDocket({
  required BuildContext context,
  required String fileName,
  required TempCart cart,
  required String waiter,
  required List<TempCartItem> items,
  required bool setTotal,
}) async {
  try {
    await mainLocalLog('Begin Download');
    final pdfBytes = await _buildDocketPdf(
      context: context,
      fileName: fileName,
      waiter: waiter,
      cart: cart,
      items: items,
      setTotal: setTotal,
    );

    // ✅ Ensure Uint8List
    final pdfUint8 = Uint8List.fromList(pdfBytes);

    // Step 1: Download
    final blob = html.Blob([pdfUint8], 'application/pdf');
    final url = html.Url.createObjectUrlFromBlob(blob);

    final anchor =
        html.AnchorElement(href: url)
          ..download = fileName
          ..style.display = 'none';

    html.document.body?.append(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(url);

    // Step 2: Print (make sure this runs in same click event if possible)
    var res = await AppPrinterService.printPdf(
      onLayout: (format) async => pdfUint8,
    );
    if (res) {
      await returnSalesProvider()
          .updateCurrentCartIsPrintedDocket();
    }

    if (context.mounted) {
      returnReceiptProvider(
        context,
        listen: false,
      ).toggleIsLoading(false);
    }
    return res;
    // return pdfUint8;
  } catch (e, stackTrace) {
    await mainLocalLog(
      '❌ Error downloading/printing PDF: $e\n$stackTrace',
    );
    return false;
  }
}

Future<bool> printDocket({
  required BuildContext context,
  required String fileName,
  required TempCart cart,
  required String waiter,
  required List<TempCartItem> items,
  required bool setTotal,
}) async {
  final settings = await AppPrinterService.loadSettings();
  if (settings.documentType == AppPrintDocumentType.a4) {
    final Uint8List pdfBytes = await _buildPdfA4Docket(
      cart: cart,
      waiter: waiter,
      items: items,
      setTotal: setTotal,
    );
    final res = await AppPrinterService.printPdf(
      onLayout: (_) async => pdfBytes,
    );
    if (res) {
      await returnSalesProvider().updateCurrentCartIsPrintedDocket();
    }
    return res;
  }

  if (!context.mounted) return false;
  await printRollPdfBytes(
    context: context,
    shopPrintType: settings.paper.printerType,
    rollPdf:
        (printerType) => _buildPdfRoll(
          context: context,
          fileName: fileName,
          waiter: waiter,
          cart: cart,
          items: items,
          setTotal: setTotal,
          paper: paperFromPrinterType(printerType),
        ),
  );
  await returnSalesProvider().updateCurrentCartIsPrintedDocket();
  return true;
}

// The docket as Printer Settings sets it: an A4 page when the printer
// is set to A4 documents (desktop), otherwise the roll at the paper
// width chosen there (mobile always prints the roll).
Future<Uint8List> _buildDocketPdf({
  required BuildContext context,
  required String fileName,
  required TempCart cart,
  required String waiter,
  required List<TempCartItem> items,
  required bool setTotal,
}) async {
  final settings = await AppPrinterService.loadSettings();
  if (settings.documentType == AppPrintDocumentType.a4) {
    return _buildPdfA4Docket(
      cart: cart,
      waiter: waiter,
      items: items,
      setTotal: setTotal,
    );
  }
  return _buildPdfRoll(
    // ignore: use_build_context_synchronously
    context: context,
    fileName: fileName,
    waiter: waiter,
    cart: cart,
    items: items,
    setTotal: setTotal,
    paper: settings.paper,
  );
}

String _ticketNo(TempCart cart) {
  final id = cart.id;
  if (id == null || id.isEmpty) return 'Not Set';
  return (id.length > 5 ? id.substring(0, 5) : id).toUpperCase();
}

class _DocketSummary {
  final double subtotal;
  final double discount;
  final String discountLabel;
  final bool hasDocumentDiscount;
  final double vatRate;
  final double vatAmount;
  final double serviceChargeRate;
  final double serviceChargeAmount;
  final double total;

  const _DocketSummary({
    required this.subtotal,
    required this.discount,
    required this.discountLabel,
    required this.hasDocumentDiscount,
    required this.vatRate,
    required this.vatAmount,
    required this.serviceChargeRate,
    required this.serviceChargeAmount,
    required this.total,
  });

  factory _DocketSummary.compute({
    required TempCart cart,
    required List<TempCartItem> items,
  }) {
    final fixedDiscount = returnSalesProvider().chargedFixedDiscount(
      cart,
    );
    final subtotal = items.fold<double>(
      0.0,
      (sum, item) => sum + item.totalCost(),
    );
    double discount = 0.0;
    String discountLabel = 'Discount';
    final hasDocDiscount =
        cart.fixedDiscount != null || cart.discount != null;

    if (subtotal > 0) {
      if (cart.fixedDiscount != null) {
        discount = (fixedDiscount ?? 0).clamp(0.0, subtotal);
      } else if (cart.discount != null) {
        final pct = (cart.discount ?? 0).clamp(0.0, 100.0);
        final rateStr =
            pct == pct.truncateToDouble() ? pct.toInt().toString() : '$pct';
        discountLabel = 'Discount ($rateStr%)';
        discount = (subtotal * (pct / 100)).clamp(0.0, subtotal);
      } else {
        final itemDiscounts = items.fold<double>(
          0.0,
          (sum, item) => sum + item.discountCost(),
        );
        discount = itemDiscounts.clamp(0.0, subtotal);
        discountLabel = 'Item Discounts';
      }
    }

    final net = (subtotal - discount).clamp(0.0, double.infinity);
    final shopProvider = returnShopProvider();
    final vatRate = shopProvider.getVat();
    final vatAmount = vatRate > 0 ? net * (vatRate / 100.0) : 0.0;
    final scRate = shopProvider.getServiceChargePercent();
    final scAmount = scRate > 0 ? net * (scRate / 100.0) : 0.0;
    final total = (net + vatAmount + scAmount).clamp(0.0, double.infinity);

    return _DocketSummary(
      subtotal: subtotal,
      discount: discount,
      discountLabel: discountLabel,
      hasDocumentDiscount: hasDocDiscount,
      vatRate: vatRate,
      vatAmount: vatAmount,
      serviceChargeRate: scRate,
      serviceChargeAmount: scAmount,
      total: total,
    );
  }
}

// The A4 docket (docketA4Layout): a bill with the Dockets A4
// template's header, totals and remark, or a kitchen ticket.
// A cart line as the docket lists it; a service keeps its unit, so it
// reads "2.5 Hours".
DocketLine docketLineOf(TempCartItem record) => DocketLine(
  name: record.getItem()?.name ?? 'Item Name',
  quantity: record.quantity,
  amount: record.revenue(),
  isService: record.isServiceLine,
  unit: record.isServiceLine ? record.getSelectedUnit().name : null,
  notes: serviceLineNotes(record),
);

// The docket PDF without printing it: the A4 page, or the roll at
// [paper].
@visibleForTesting
Future<Uint8List> buildDocketPdfForTesting({
  required BuildContext context,
  required TempCart cart,
  required String waiter,
  required List<TempCartItem> items,
  required bool setTotal,
  PosPaper? paper,
}) =>
    paper == null
        ? _buildPdfA4Docket(
          cart: cart,
          waiter: waiter,
          items: items,
          setTotal: setTotal,
        )
        : _buildPdfRoll(
          context: context,
          fileName: 'docket',
          cart: cart,
          waiter: waiter,
          items: items,
          setTotal: setTotal,
          paper: paper,
        );

Future<Uint8List> _buildPdfA4Docket({
  required TempCart cart,
  required String waiter,
  required List<TempCartItem> items,
  required bool setTotal,
}) async {
  final shop = returnShopProvider().userShop();
  final template = currentTemplate(
    TemplateDocType.docket,
    TemplateFormat.a4,
  );
  final fmt = DocFormat(currency: shop?.currency ?? '');
  // A service that was called off isn't billed.
  items = returnSalesProvider().chargedLines(cart, items);
  final summary = _DocketSummary.compute(cart: cart, items: items);
  final layout = docketA4Layout(
    withTotals: setTotal,
    shop:
        shop == null
            ? const DocShop(name: '')
            : templateDocShop(shop, DocShopAssets.current(), template),
    info: DocketInfo(
      department:
          returnDepartmentProvider().currentDepartment()?.name ?? '',
      staff: cart.staffName ?? '',
      waiter: waiter,
      table: cart.cartName?.toUpperCase() ?? '',
      ticketNo: _ticketNo(cart),
      date: DateTime.now(),
    ),
    lines: [for (final record in items) docketLineOf(record)],
    totals: [
      DocTotalRow('Subtotal', fmt.money(summary.subtotal)),
      if (summary.discount > 0.0005)
        DocTotalRow(
          summary.discountLabel,
          fmt.minus(summary.discount),
        ),
      if (summary.vatRate > 0)
        DocTotalRow(
          'VAT (${fmt.rate(summary.vatRate)})',
          fmt.money(summary.vatAmount),
        ),
      if (summary.serviceChargeRate > 0)
        DocTotalRow(
          'Service Charge (${fmt.rate(summary.serviceChargeRate)})',
          fmt.money(summary.serviceChargeAmount),
        ),
      DocTotalRow(
        'Total',
        fmt.money(summary.total),
        emphasize: true,
      ),
    ],
    remark: template.closingRemark,
    fmt: fmt,
  );
  return buildA4LayoutDocument(
    layout,
    fonts: await DocFonts.load(),
  ).save();
}

Future<Uint8List> _buildPdfRoll({
  required BuildContext context,
  required String fileName,
  required TempCart cart,
  required String waiter,
  required List<TempCartItem> items,
  required bool setTotal,
  required PosPaper paper,
}) async {
  final narrow = paper == PosPaper.mm58;
  // The Dockets roll template: header and closing remark (bills only;
  // a kitchen ticket keeps the department and ticket details).
  final shop = returnShopProvider().userShop();
  final rollTemplate = currentTemplate(
    TemplateDocType.docket,
    TemplateFormat.roll,
  );
  final rollShop =
      shop == null
          ? const DocShop(name: '')
          : templateDocShop(shop, DocShopAssets.current(), rollTemplate);
  double parText = narrow ? 7 : 9;
  // double parTextAlt =
  //     returnShopProvider().userShop()?.printType == 1
  //         ? 5
  //         : 7;
  double totalText = narrow ? 8 : 10;
  // A service that was called off isn't billed.
  items = returnSalesProvider().chargedLines(cart, items);
  final summary = _DocketSummary.compute(cart: cart, items: items);
  final pdf = pw.Document();

  // Load Plus Jakarta Sans from assets
  final fontRegular = pw.Font.ttf(
    await rootBundle.load(
      'assets/fonts/PlusJakartaSans-Regular.ttf',
    ),
  );
  final fontBold = pw.Font.ttf(
    await rootBundle.load(
      'assets/fonts/PlusJakartaSans-Bold.ttf',
    ),
  );

  pdf.addPage(
    pw.Page(
      pageFormat:
          narrow ? PdfPageFormat.roll57 : PdfPageFormat.roll80,
      margin: pw.EdgeInsets.only(
        left: kIsWeb ? 2 : 0,
        top: 5,
        right: kIsWeb ? 15 : 20,
        bottom: 10,
      ),

      // 🔹 HEADER
      build:
          (pw.Context pdfContext) => pw.DefaultTextStyle(
            style: pw.TextStyle(
              font: fontRegular,
              fontSize: 10,
            ),
            child: pw.Column(
              crossAxisAlignment:
                  pw.CrossAxisAlignment.center,
              children: [
                pw.Column(
                  crossAxisAlignment:
                      pw.CrossAxisAlignment.center,
                  children: [
                    pw.Column(
                      children: [
                        if (setTotal)
                          rollPdfHeader(
                            rollShop,
                            regular: fontRegular,
                            bold: fontBold,
                            narrow: narrow,
                          ),
                        pw.Column(
                          children: [
                            pw.SizedBox(height: 1),
                            pw.Text(
                              textAlign:
                                  pw.TextAlign.center,

                              returnDepartmentProvider()
                                      .currentDepartment()
                                      ?.name
                                      .toUpperCase() ??
                                  'Department Name'
                                      .toUpperCase(),
                              style: pw.TextStyle(
                                font: fontBold,
                                fontSize: parText,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    pw.SizedBox(height: 3),
                    pw.Divider(
                      color: PdfColor.fromHex('#1C1C1C'),
                      thickness: 0.5,
                      height: 4,
                    ),
                  ],
                ),
                pw.SizedBox(height: 2),
                pw.Builder(
                  builder: (beansContext) {
                    if (setTotal) {
                      return pw.Column(
                        children: [
                          pw.Row(
                            mainAxisAlignment:
                                pw
                                    .MainAxisAlignment
                                    .spaceEvenly,
                            children: [
                              pw.Expanded(
                                child: pw.Column(
                                  crossAxisAlignment:
                                      pw
                                          .CrossAxisAlignment
                                          .start,
                                  children: [
                                    pw.Text(
                                      style: pw.TextStyle(
                                        font: fontRegular,
                                        fontSize: parText,
                                      ),
                                      'Staff Name:',
                                    ),
                                    pw.SizedBox(height: 1),
                                    pw.Text(
                                      style: pw.TextStyle(
                                        font: fontBold,
                                        fontSize: parText,
                                      ),
                                      cart.staffName ??
                                          'Staff',
                                    ),
                                  ],
                                ),
                              ),
                              pw.Expanded(
                                child: pw.Column(
                                  crossAxisAlignment:
                                      pw
                                          .CrossAxisAlignment
                                          .start,
                                  children: [
                                    pw.Text(
                                      style: pw.TextStyle(
                                        font: fontRegular,
                                        fontSize: parText,
                                      ),
                                      'Waiter:',
                                    ),
                                    pw.SizedBox(height: 1),
                                    pw.Text(
                                      style: pw.TextStyle(
                                        font: fontBold,
                                        fontSize: parText,
                                      ),
                                      waiter,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    } else {
                      return pw.Container();
                    }
                  },
                ),
                pw.Column(
                  children: [
                    pw.SizedBox(height: 3),
                    pw.Row(
                      mainAxisAlignment:
                          pw.MainAxisAlignment.spaceEvenly,
                      children: [
                        pw.Expanded(
                          child: pw.Builder(
                            builder: (beansContext) {
                              if (setTotal) {
                                return pw.Expanded(
                                  child: pw.Column(
                                    crossAxisAlignment:
                                        pw
                                            .CrossAxisAlignment
                                            .start,
                                    children: [
                                      pw.Text(
                                        style: pw.TextStyle(
                                          font: fontRegular,
                                          fontSize: parText,
                                        ),
                                        'Table:',
                                      ),
                                      pw.SizedBox(
                                        height: 1,
                                      ),
                                      pw.Text(
                                        style: pw.TextStyle(
                                          font: fontBold,
                                          fontSize: parText,
                                        ),
                                        cart.cartName
                                                ?.toUpperCase() ??
                                            'Not Set',
                                      ),
                                    ],
                                  ),
                                );
                              } else {
                                return pw.Expanded(
                                  child: pw.Column(
                                    crossAxisAlignment:
                                        pw
                                            .CrossAxisAlignment
                                            .start,
                                    children: [
                                      pw.Text(
                                        style: pw.TextStyle(
                                          font: fontRegular,
                                          fontSize: parText,
                                        ),
                                        'Waiter:',
                                      ),
                                      pw.SizedBox(
                                        height: 1,
                                      ),
                                      pw.Text(
                                        style: pw.TextStyle(
                                          font: fontBold,
                                          fontSize: parText,
                                        ),
                                        waiter,
                                      ),
                                    ],
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment:
                                pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                style: pw.TextStyle(
                                  font: fontRegular,
                                  fontSize: parText,
                                ),
                                'Ticket No.:',
                              ),
                              pw.SizedBox(height: 1),
                              pw.Text(
                                style: pw.TextStyle(
                                  font: fontBold,
                                  fontSize: parText,
                                ),
                                (cart.id?.substring(
                                      0,
                                      5,
                                    ))?.toUpperCase() ??
                                    'Not Set',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.SizedBox(height: 3),
                    pw.Row(
                      mainAxisAlignment:
                          pw.MainAxisAlignment.spaceEvenly,
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment:
                                pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                style: pw.TextStyle(
                                  font: fontRegular,
                                  fontSize: parText,
                                ),
                                'Date:',
                              ),
                              pw.SizedBox(height: 1),
                              pw.Text(
                                style: pw.TextStyle(
                                  font: fontBold,
                                  fontSize: parText,
                                ),
                                formatDateTime(
                                  DateTime.now(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment:
                                pw.CrossAxisAlignment.start,
                            children: [
                              pw.Text(
                                style: pw.TextStyle(
                                  font: fontRegular,
                                  fontSize: parText,
                                ),
                                'Time:',
                              ),
                              pw.SizedBox(height: 1),
                              pw.Text(
                                style: pw.TextStyle(
                                  font: fontBold,
                                  fontSize: parText,
                                ),
                                formatTime(DateTime.now()),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 3),
                pw.Divider(thickness: 0.6, height: 6),

                pw.Builder(
                  builder: (beansContext) {
                    if (setTotal) {
                      return pw.Row(
                        children: [
                          pw.Expanded(
                            flex: 4,
                            child: pw.Text(
                              'Items:',
                              style: pw.TextStyle(
                                fontSize: parText,
                                font: fontBold,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 2,
                            child: pw.Text(
                              'Qty:',
                              style: pw.TextStyle(
                                fontSize: parText,
                                font: fontBold,
                              ),
                            ),
                          ),
                          pw.Expanded(
                            flex: 4,
                            child: pw.Text(
                              'Price:',
                              style: pw.TextStyle(
                                fontSize: parText,
                                font: fontBold,
                              ),
                            ),
                          ),
                        ],
                      );
                    } else {
                      return pw.Container();
                    }
                  },
                ),
                pw.SizedBox(height: 1),

                for (final group in docLineGroups(items, (r) => r.isServiceLine)) ...[
                  if (group.heading != null)
                    rollPdfLineHeading(group.heading!, bold: fontBold, fontSize: parText),
                  ...group.lines.map(
                  (record) => pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(
                      vertical: 2,
                    ),
                    child: pw.Row(
                      mainAxisAlignment:
                          pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Expanded(
                          flex: 4,
                          child: pw.Text(
                            style: pw.TextStyle(
                              fontSize: parText,
                            ),
                            '${record.getItem()?.name ?? 'Item Name'} ${serviceLineNotes(record).map((note) => '\n$note').join()}',
                          ),
                        ),
                        pw.Expanded(
                          flex: 2,
                          child: pw.Text(
                            style: pw.TextStyle(
                              fontSize: parText,
                            ),
                            '[ ${record.isServiceLine ? serviceQuantityLabel(record.quantity, record.getSelectedUnit().name) : formatLargeNumberDouble(record.quantity)} ] ',
                          ),
                        ),
                        if (setTotal)
                          pw.Expanded(
                            flex: 4,
                            child: pw.Text(
                              style: pw.TextStyle(
                                fontSize: parText,
                                fontWeight:
                                    pw.FontWeight.bold,
                              ),
                              '[ ${formatLargeNumberDouble(record.revenue())} ] ',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                ],

                pw.Divider(thickness: 0.6, height: 10),

                pw.Builder(
                  builder: (beansContext) {
                    if (setTotal) {
                      return pw.Column(
                        children: [
                          pw.Row(
                            mainAxisAlignment:
                                pw
                                    .MainAxisAlignment
                                    .spaceEvenly,
                            children: [
                              pw.Expanded(
                                flex: 9,
                                child: pw.Text(
                                  style: pw.TextStyle(
                                    font: fontRegular,
                                    fontSize: parText,
                                  ),
                                  'Subtotal:',
                                ),
                              ),
                              pw.Expanded(
                                flex: 7,
                                child: pw.Text(
                                  style: pw.TextStyle(
                                    font: fontRegular,
                                    fontSize: parText,
                                  ),
                                  formatMoneyMid(
                                    amount: summary.subtotal,
                                    context: context,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          pw.Builder(
                            builder: (pdfContext) {
                              if (summary.discount > 0.0005) {
                                return pw.Column(
                                  children: [
                                    pw.SizedBox(height: 1),
                                    pw.Row(
                                      mainAxisAlignment:
                                          pw
                                              .MainAxisAlignment
                                              .spaceEvenly,
                                      children: [
                                        pw.Expanded(
                                          flex: 9,
                                          child: pw.Text(
                                            style: pw.TextStyle(
                                              font: fontRegular,
                                              fontSize: parText,
                                            ),
                                            '${summary.discountLabel}:',
                                          ),
                                        ),
                                        pw.Expanded(
                                          flex: 7,
                                          child: pw.Text(
                                            style: pw.TextStyle(
                                              font: fontRegular,
                                              fontSize: parText,
                                            ),
                                            formatMoneyMid(
                                              amount: summary.discount,
                                              context: context,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                );
                              } else {
                                return pw.Container();
                              }
                            },
                          ),
                          pw.SizedBox(height: 1),
                          pw.Builder(
                            builder: (pdfContext) {
                              if (summary.vatRate > 0) {
                                final vatStr =
                                    summary.vatRate ==
                                            summary.vatRate.truncateToDouble()
                                        ? summary.vatRate.toInt().toString()
                                        : summary.vatRate.toString();
                                return pw.Column(
                                  children: [
                                    pw.Row(
                                      mainAxisAlignment:
                                          pw
                                              .MainAxisAlignment
                                              .spaceEvenly,
                                      children: [
                                        pw.Expanded(
                                          flex: 9,
                                          child: pw.Text(
                                            style: pw.TextStyle(
                                              font: fontRegular,
                                              fontSize: parText,
                                            ),
                                            'VAT ($vatStr%):',
                                          ),
                                        ),
                                        pw.Expanded(
                                          flex: 7,
                                          child: pw.Text(
                                            style: pw.TextStyle(
                                              font: fontRegular,
                                              fontSize: parText,
                                            ),
                                            formatMoneyMid(
                                              amount: summary.vatAmount,
                                              context: context,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    pw.SizedBox(height: 1),
                                  ],
                                );
                              } else {
                                return pw.Container();
                              }
                            },
                          ),
                          pw.Builder(
                            builder: (pdfContext) {
                              if (summary.serviceChargeRate > 0) {
                                final scStr =
                                    summary.serviceChargeRate ==
                                            summary.serviceChargeRate
                                                .truncateToDouble()
                                        ? summary.serviceChargeRate
                                            .toInt()
                                            .toString()
                                        : summary.serviceChargeRate.toString();
                                return pw.Column(
                                  children: [
                                    pw.Row(
                                      mainAxisAlignment:
                                          pw
                                              .MainAxisAlignment
                                              .spaceEvenly,
                                      children: [
                                        pw.Expanded(
                                          flex: 9,
                                          child: pw.Text(
                                            style: pw.TextStyle(
                                              font: fontRegular,
                                              fontSize: parText,
                                            ),
                                            'Service Charge ($scStr%):',
                                          ),
                                        ),
                                        pw.Expanded(
                                          flex: 7,
                                          child: pw.Text(
                                            style: pw.TextStyle(
                                              font: fontRegular,
                                              fontSize: parText,
                                            ),
                                            formatMoneyMid(
                                              amount:
                                                  summary.serviceChargeAmount,
                                              context: context,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    pw.SizedBox(height: 1),
                                  ],
                                );
                              } else {
                                return pw.Container();
                              }
                            },
                          ),
                          pw.Row(
                            mainAxisAlignment:
                                pw
                                    .MainAxisAlignment
                                    .spaceEvenly,
                            children: [
                              pw.Expanded(
                                flex: 9,
                                child: pw.Text(
                                  style: pw.TextStyle(
                                    font: fontRegular,
                                    fontSize: parText,
                                  ),
                                  'Total:',
                                ),
                              ),
                              pw.Expanded(
                                flex: 7,
                                child: pw.Text(
                                  style: pw.TextStyle(
                                    font: fontBold,
                                    fontSize: totalText,
                                  ),
                                  formatMoneyMid(
                                    amount: summary.total,
                                    context: context,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 5),
                          pw.Divider(),
                        ],
                      );
                    } else {
                      return pw.Container();
                    }
                  },
                ),
                pw.SizedBox(height: 3),
                if (setTotal)
                  rollPdfRemark(
                    rollTemplate.closingRemark,
                    rollShop,
                    bold: fontBold,
                    narrow: narrow,
                  ),
                pw.SizedBox(height: 20),

                // pw.SizedBox(height: 5),
                pw.Text(
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: totalText,
                    fontWeight: pw.FontWeight.bold,
                    // color: PdfColor(50, 50, 050),
                  ),
                  '------------',
                ),
                pw.Builder(
                  builder: (beansContext) {
                    if (items.length > 15) {
                      return pw.Text(
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: totalText,
                          fontWeight: pw.FontWeight.bold,
                          // color: PdfColor(50, 50, 050),
                        ),
                        '------------',
                      );
                    } else {
                      return pw.Container();
                    }
                  },
                ),
              ],
            ),
          ),

      // pw.Expanded(child: pw.Spacer()),
    ),
  );

  return pdf.save();
}
