import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
// ignore: implementation_imports
import 'package:printing/src/interface.dart' show PrintingPlatform;
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/classes/temp_expenses/temp_expenses_class.dart';
import 'package:stockall/classes/temp_storage_records/storage_record.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/booking_print_and_download.dart';
import 'package:stockall/constants/customer_account_balance_print_and_download.dart';
import 'package:stockall/constants/expense_print_and_download.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/invoice_print_and_download.dart';
import 'package:stockall/constants/order_print_and_download.dart';
import 'package:stockall/constants/purchase_payment_print_and_download.dart';
import 'package:stockall/constants/purchase_print_and_download.dart';
import 'package:stockall/constants/sales_docket_print_download.dart';
import 'package:stockall/constants/service_record_print_and_download.dart';
import 'package:stockall/constants/storage_record_print_and_download.dart';
import 'package:stockall/local_database/document_templates/document_templates_func.dart';
import 'package:stockall/pages/report/components/export/report_export_actions.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/documents/document_template_rules.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/pos_printer_store.dart';
import 'package:stockall/services/printing/app_printer_service.dart';

import '../hotel_screen_harness.dart';
import '../report_export_fixtures.dart' as report;
import 'document_fixtures.dart';

// Download always gives the A4 document from its type's A4 template,
// whatever Printer Settings says and on every platform. Only Print
// follows Printer Settings (A4 or the receipt roll).
//
// The real download and print functions run here; the printing plugin
// is a fake that keeps what it is given, and files the desktop save
// writes go to a temp folder.

const _bookingUuid = '61112222-3333-4444-5555-666677778888';

final _booking = BookingRecord(
  uuid: _bookingUuid,
  shopId: 1,
  roomUuid: 'room-1',
  roomName: 'Room 101',
  customerName: 'Ada Bello',
  start: DateTime(2026, 12, 3, 12),
  end: DateTime(2026, 12, 5, 12),
  bookingType: BookingType.fullTime,
  billedHours: 48,
  subtotal: 100000,
  amount: 100000,
  createdAt: DateTime(2026, 12, 1),
  amountPaid: 40000,
);

final _serviceRecord = ServiceRecord(
  uuid: 'a1b2c3d4-3333-4444-5555-666677778888',
  shopId: 1,
  serviceUuid: 'svc-1',
  serviceName: 'Hair Braiding',
  customerName: 'Ada Bello',
  start: DateTime(2026, 12, 3, 12),
  endedAt: DateTime(2026, 12, 3, 14),
  subtotal: 5000,
  amount: 5000,
  amountPaid: 2000,
  createdAt: DateTime(2026, 12, 3),
);

final _storageRecord = StorageRecord(
  uuid: 'abcdef12-3456-7890-abcd-ef1234567890',
  shopId: 1,
  recordType: StorageRecordType.stockOut,
  items: [
    StorageRecordItem(
      storageProductUuid: 'sp-1',
      storageProductName: 'Bottled Water',
      quantity: 5,
      actualQuantity: 60,
      unitName: 'Pack',
      primaryUnit: 'Bottle',
      oldQuantity: 100,
      newQuantity: 40,
    ),
  ],
  createdAt: DateTime(2026, 12, 27, 14, 30),
  staffName: 'Ada',
);

final _payment = purchasePayment(500, 'Cash', soldAt);
final _purchase = purchaseOf(total: 2000, payments: [_payment]);
final _purchaseItems = [
  purchaseLine(name: 'Plywood', quantity: 1, total: 2000, unitName: 'Sheet'),
];

final _expense = TempExpensesClass(
  uuid: '51112222-3333-4444-5555-666677778888',
  name: 'Diesel',
  amount: 15000,
  creator: 'Ada',
  shopId: 1,
  createdDate: soldAt,
  userId: 'staff-1',
  departmentName: null,
  departmentUuid: null,
);

final _cart = TempCart(
  cartItems: [],
  tempCartItems: [],
  id: '3f2a1000-0000-0000-0000-000000000000',
  staffName: 'Ada',
  staffId: 'staff-1',
  departmentName: null,
  departmentUuid: null,
  customDate: null,
  hasPrintedDocket: false,
  subStaffName: null,
  timeOfDay: null,
  comment: null,
  cartItemTypeIndex: null,
  orderUuidEdit: null,
);

const _bookingMoney = BookingMoney(
  room: 100000,
  roomPaid: 40000,
  items: 0,
  itemsPaid: 0,
  invoicesOwed: 0,
  isCancelled: false,
);

const _serviceMoney = ServiceRecordMoney(
  serviceAmount: 5000,
  servicePaid: 2000,
  itemsTotal: 0,
  itemsPaid: 0,
  invoicesOwed: 0,
);

List<PaymentEntry> _cash(double amount) => [
  PaymentEntry(method: PaymentMethods.cash, amount: amount),
];

final _bookingPayment = buildBookingPaymentReceipt(
  booking: _booking,
  entries: _cash(40000),
  uuid: '71112222-3333-4444-5555-666677778888',
  createdAt: soldAt,
  staffId: 'staff-1',
  staffName: 'Ada',
);

final _bookingRefund = buildBookingRefundReceipt(
  booking: _booking,
  amount: 2500,
  method: PaymentMethods.cash,
  uuid: '81112222-3333-4444-5555-666677778888',
  createdAt: soldAt,
  staffId: 'staff-1',
  staffName: 'Ada',
);

final _servicePayment = buildServiceRecordPaymentReceipt(
  uuid: '91112222-3333-4444-5555-666677778888',
  record: _serviceRecord,
  payments: _cash(2000),
  createdAt: soldAt,
);

// One record's button. [run] is what the page calls; [dialog] when that
// function asks for confirmation itself.
class _Action {
  final String name;
  final TemplateDocType type;
  final String fileName;
  final bool dialog;
  final Object? Function(BuildContext context) run;

  const _Action(
    this.name,
    this.type,
    this.run, {
    this.fileName = '',
    this.dialog = false,
  });
}

_Action _receipt(
  String name,
  TemplateDocType type,
  dynamic receipt,
  String fileName,
) => _Action(
  name,
  type,
  (context) => generateAndPreviewPdf(
    receipt: receipt,
    staffName: 'Ada',
    records: receipt.salesTypeIndex == 1 ? [sodaCrates()] : const [],
    shop: ShopProvider().userShop()!,
    context: context,
  ),
  fileName: fileName,
);

final _saleReceipt = receiptOf(cash: 12000, originalCost: 12000);
final _invoice = invoiceOf(total: 12000, originalCost: 12000);
final _order = orderOf(items: [], total: 18000, originalCost: 18000);

final _downloads = [
  _receipt(
    'sale receipt',
    TemplateDocType.receipt,
    _saleReceipt,
    r'^downloaded_receipt_11112\.\d+\.pdf$',
  ),
  _receipt(
    'booking payment receipt',
    TemplateDocType.booking,
    _bookingPayment,
    r'^downloaded_receipt_71112\.\d+\.pdf$',
  ),
  _receipt(
    'booking refund receipt',
    TemplateDocType.booking,
    _bookingRefund,
    r'^downloaded_receipt_81112\.\d+\.pdf$',
  ),
  _receipt(
    'service payment receipt',
    TemplateDocType.service,
    _servicePayment,
    r'^downloaded_receipt_91112\.\d+\.pdf$',
  ),
  _Action(
    'invoice',
    TemplateDocType.invoice,
    (context) => generateAndPreviewPdfInvoice(
      invoice: _invoice,
      receipts: const [],
      staffName: 'Ada',
      records: [sodaCrates()],
      context: context,
    ),
    fileName: r'^downloaded_invoice_21112\.\d+\.pdf$',
  ),
  _Action(
    'order',
    TemplateDocType.order,
    (_) => generateAndPreviewPdfOrder(
      order: _order,
      items: const [],
      receipts: const [],
    ),
    fileName: r'^downloaded_order_31112\.\d+\.pdf$',
  ),
  _Action(
    'purchase',
    TemplateDocType.purchase,
    (context) => generateAndPreviewPdfPurchase(
      purchase: _purchase,
      records: _purchaseItems,
      context: context,
    ),
    fileName: r'^downloaded_purchase_41112\.\d+\.pdf$',
  ),
  _Action(
    'purchase payment',
    TemplateDocType.purchase,
    (context) => generateAndPreviewPdfPurchasePayment(
      purchase: _purchase,
      payment: _payment,
      context: context,
    ),
    fileName: r'^downloaded_purchase_payment_41112\.\d+\.pdf$',
  ),
  _Action(
    'expense',
    TemplateDocType.expense,
    (_) => generateAndPreviewPdfExpense(expense: _expense),
    fileName: r'^downloaded_expense_51112\.\d+\.pdf$',
  ),
  _Action(
    'customer balance',
    TemplateDocType.report,
    (context) => generateAndPreviewPdfCustomerAccountBalance(
      customer: customerFixture(),
      context: context,
    ),
    fileName: r'^Stockall_Customer_Account_cust-\.\d+\.pdf$',
  ),
  _Action(
    'booking summary',
    TemplateDocType.booking,
    (context) => downloadBookingDetailsPdf(
      context: context,
      theme: ThemeProvider(),
      booking: _booking,
      money: _bookingMoney,
      payments: [_bookingPayment, _bookingRefund],
      orders: const [],
      services: const [],
    ),
    fileName: r'^downloaded_booking_611122_\d+\.pdf$',
    dialog: true,
  ),
  _Action(
    'service record',
    TemplateDocType.service,
    (context) => downloadServiceRecordPdf(
      context: context,
      theme: ThemeProvider(),
      record: _serviceRecord,
      money: _serviceMoney,
      orders: const [],
      payments: [_servicePayment],
    ),
    fileName: r'^downloaded_service_A1B2C3_\d+\.pdf$',
    dialog: true,
  ),
  _Action(
    'storage record',
    TemplateDocType.receipt,
    (context) => downloadStorageRecordPdf(
      context: context,
      theme: ThemeProvider(),
      record: _storageRecord,
    ),
    fileName: r'^storage_record_ABCDEF_\d+\.pdf$',
    dialog: true,
  ),
];

// What the pages call on web, given the whole file name.
const _webName = 'downloaded_1730000000000.pdf';
final _webDownloads = [
  _Action(
    'booking payment receipt',
    TemplateDocType.booking,
    (context) => downloadPdfWeb(
      receipt: _bookingPayment,
      records: const [],
      staffName: 'Ada',
      shop: ShopProvider().userShop()!,
      context: context,
      filename: _webName,
    ),
  ),
  _Action(
    'invoice',
    TemplateDocType.invoice,
    (context) => downloadPdfWebInvoice(
      invoice: _invoice,
      records: [sodaCrates()],
      receipts: const [],
      staffName: 'Ada',
      context: context,
      filename: _webName,
    ),
  ),
  _Action(
    'purchase',
    TemplateDocType.purchase,
    (context) => downloadPdfWebPurchase(
      purchase: _purchase,
      records: _purchaseItems,
      context: context,
      filename: _webName,
    ),
  ),
  _Action(
    'purchase payment',
    TemplateDocType.purchase,
    (context) => downloadPdfWebPurchasePayment(
      purchase: _purchase,
      payment: _payment,
      context: context,
      filename: _webName,
    ),
  ),
  _Action(
    'customer balance',
    TemplateDocType.report,
    (context) => downloadPdfWebCustomerAccountBalance(
      customer: customerFixture(),
      context: context,
      filename: _webName,
    ),
  ),
];

// The prints that read Printer Settings themselves. The others are
// chosen by their page (the 'Print buttons' group).
final _prints = [
  _Action(
    'booking summary',
    TemplateDocType.booking,
    (context) => printBookingDetails(
      context: context,
      theme: ThemeProvider(),
      booking: _booking,
      money: _bookingMoney,
      payments: [_bookingPayment],
      orders: const [],
      services: const [],
    ),
    dialog: true,
  ),
  _Action(
    'service record',
    TemplateDocType.service,
    (context) => printServiceRecord(
      context: context,
      theme: ThemeProvider(),
      record: _serviceRecord,
      money: _serviceMoney,
      orders: const [],
      payments: [_servicePayment],
    ),
    dialog: true,
  ),
  _Action(
    'storage record',
    TemplateDocType.receipt,
    (context) => printStorageRecord(
      context: context,
      theme: ThemeProvider(),
      record: _storageRecord,
    ),
    dialog: true,
  ),
  _Action(
    'purchase payment',
    TemplateDocType.purchase,
    (context) => printPurchasePayment(
      purchase: _purchase,
      payment: _payment,
      context: context,
    ),
  ),
];

Future<void> _docketPrintOnWeb(BuildContext context) => downloadDocket(
  context: context,
  fileName: 'docket_1.pdf',
  cart: _cart,
  waiter: 'Ngozi',
  items: const [],
  setTotal: true,
);

// Keeps what is shared, printed and turned into dots for a roll printer.
class _FakePrinting extends PrintingPlatform {
  final shared = <(String, Uint8List)>[];
  final printed = <Uint8List>[];
  final rolled = <Uint8List>[];

  @override
  Future<bool> sharePdf(
    Uint8List bytes,
    String filename,
    Rect bounds,
    String? subject,
    String? body,
    List<String>? emails,
  ) async {
    shared.add((filename, bytes));
    return true;
  }

  // False: as if cancelled, so a docket's cart isn't marked as printed.
  @override
  Future<bool> layoutPdf(
    Printer? printer,
    LayoutCallback onLayout,
    String name,
    PdfPageFormat format,
    bool dynamicLayout,
    bool usePrinterSettings,
    OutputType outputType,
    bool forceCustomPrintPaper,
    bool windowsModernDialog,
  ) async {
    printed.add(await onLayout(format));
    return false;
  }

  @override
  Stream<PdfRaster> raster(Uint8List document, List<int>? pages, double dpi) {
    rolled.add(document);
    return Stream.value(PdfRaster(8, 8, Uint8List(8 * 8 * 4)));
  }

  @override
  Future<List<Printer>> listPrinters() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Sends every PDF file written to [folder], whichever Downloads folder
// it was meant for.
final class _PdfsTo extends IOOverrides {
  final Directory folder;
  _PdfsTo(this.folder);

  @override
  File createFile(String path) => super.createFile(
    path.endsWith('.pdf')
        ? '${folder.path}/${path.split(RegExp(r'[/\\]')).last}'
        : path,
  );
}

// The size of every page, in points.
List<(double, double)> _pageSizes(Uint8List pdf) => [
  for (final m in RegExp(
    r'/MediaBox\s*\[\s*0 0 ([\d.]+) ([\d.]+)',
  ).allMatches(latin1.decode(pdf)))
    (double.parse(m.group(1)!), double.parse(m.group(2)!)),
];

void _expectA4(Uint8List pdf, String reason) {
  final sizes = _pageSizes(pdf);
  expect(sizes, isNotEmpty, reason: reason);
  for (final (width, height) in sizes) {
    expect(width, closeTo(PdfPageFormat.a4.width, 0.5), reason: reason);
    expect(height, closeTo(PdfPageFormat.a4.height, 0.5), reason: reason);
  }
}

void _expectRoll(Uint8List pdf, PdfPageFormat roll, String reason) {
  final sizes = _pageSizes(pdf);
  expect(sizes, isNotEmpty, reason: reason);
  for (final (width, _) in sizes) {
    expect(width, closeTo(roll.width, 0.5), reason: reason);
  }
}

Future<void> _until(bool Function() done, String reason) async {
  final clock = Stopwatch()..start();
  while (!done()) {
    if (clock.elapsed > const Duration(seconds: 15)) fail('Timed out: $reason');
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Future<void> _setPrinter(
  AppPrintDocumentType documentType, {
  PosPaper paper = PosPaper.mm80,
}) => AppPrinterService.saveSettings(
  AppPrinterSettings(
    documentType: documentType,
    paper: paper,
    cutPaper: false,
  ),
);

// A blank page whose context has the app's providers.
Future<BuildContext> _page(WidgetTester tester) async {
  await pumpHotel(tester, const Scaffold(), size: const Size(1280, 900));
  return tester.element(find.byType(Scaffold));
}

// Presses the button and confirms its dialog, on the real clock.
// [until]: what the button leads to.
Future<void> _press(
  WidgetTester tester,
  _Action action,
  BuildContext context,
  bool Function() until,
) async {
  if (!action.dialog) {
    await tester.runAsync(() async {
      action.run(context);
      await _until(until, action.name);
    });
    return;
  }
  await tester.runAsync(() async {
    action.run(context);
    // Print reads Printer Settings before it asks.
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
  await tester.pump();
  final alert = tester.widget<ConfirmationAlert>(
    find.byType(ConfirmationAlert),
  );
  await tester.runAsync(() async {
    alert.action!();
    await _until(until, action.name);
  });
  await settle(tester);
}

// The code of a file without its comments.
String _code(String path) => File(path)
    .readAsLinesSync()
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

// The body of a top-level function.
String _function(String path, String name) {
  final code = '${_code(path)}\n';
  final start = code.indexOf(RegExp('^\\S.* $name\\(', multiLine: true));
  expect(start, isNonNegative, reason: '$name in $path');
  return code.substring(start, code.indexOf('\n}\n', start));
}

void main() {
  late _FakePrinting printing;
  late Directory folder;

  setUpAll(() async {
    await setUpHotelHarness();
    // With a print type, Print doesn't ask for a printer first.
    ShopProvider().userShop()!.printType = 2;
    folder = Directory.systemTemp.createTempSync('stockall_downloads');
  });
  tearDownAll(() {
    folder.deleteSync(recursive: true);
    tearDownHotelHarness();
  });

  setUp(() async {
    await DocumentTemplatesFunc().clearAllTemplates();
    printing = _FakePrinting();
    PrintingPlatform.instance = printing;
    for (final file in folder.listSync()) {
      file.deleteSync();
    }
  });

  group('Download is A4', () {
    for (final action in _downloads) {
      testWidgets('on desktop with Printer Settings on roll: ${action.name}', (
        tester,
      ) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        try {
          final context = await _page(tester);
          await tester.runAsync(() => _setPrinter(AppPrintDocumentType.roll));
          final loaded = await tester.runAsync(AppPrinterService.loadSettings);
          expect(loaded!.documentType, AppPrintDocumentType.roll);

          List<File> saved() => folder.listSync().whereType<File>().toList();
          await IOOverrides.runWithIOOverrides(
            () => _press(
              tester,
              action,
              context,
              () =>
                  saved().isNotEmpty &&
                  latin1
                      .decode(saved().single.readAsBytesSync())
                      .trimRight()
                      .endsWith('%%EOF'),
            ),
            _PdfsTo(folder),
          );
          final file = saved().single;
          expect(file.path.split('/').last, matches(action.fileName));
          _expectA4(file.readAsBytesSync(), action.name);
          expect(printing.printed, isEmpty);
          expect(printing.shared, isEmpty);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

      // Printer Settings is always roll there.
      testWidgets('on Android: ${action.name}', (tester) async {
        final context = await _page(tester);
        final loaded = await tester.runAsync(AppPrinterService.loadSettings);
        expect(loaded!.documentType, AppPrintDocumentType.roll);

        await _press(tester, action, context, () => printing.shared.isNotEmpty);
        final (name, bytes) = printing.shared.single;
        expect(name, matches(action.fileName));
        _expectA4(bytes, action.name);
        expect(printing.printed, isEmpty);
      });

      testWidgets('from its own A4 template: ${action.name}', (tester) async {
        final context = await _page(tester);
        Future<int> sizeWith(TemplateFormat format) async {
          await tester.runAsync(() async {
            await DocumentTemplatesFunc().clearAllTemplates();
            await DocumentTemplatesFunc().upsertTemplate(
              legacyDocumentTemplate(
                shopId: 1,
                shop: ShopProvider().userShop(),
                type: action.type,
                format: format,
              ).copyWith(
                closingRemark: [
                  for (var i = 0; i < 120; i++) 'remark${i * 7919}',
                ].join(' '),
              ),
            );
          });
          printing.shared.clear();
          await _press(
            tester,
            action,
            context,
            () => printing.shared.isNotEmpty,
          );
          _expectA4(printing.shared.single.$2, action.name);
          return printing.shared.single.$2.length;
        }

        // The long remark is on the page only when the A4 template has it.
        final roll = await sizeWith(TemplateFormat.roll);
        final a4 = await sizeWith(TemplateFormat.a4);
        expect(a4, greaterThan(roll + 500));
      });
    }

    for (final action in _webDownloads) {
      testWidgets('the web button\'s function: ${action.name}', (tester) async {
        final context = await _page(tester);
        await _press(tester, action, context, () => printing.shared.isNotEmpty);
        final (name, bytes) = printing.shared.single;
        expect(name, _webName);
        _expectA4(bytes, action.name);
      });
    }

    testWidgets('a report\'s Download PDF', (tester) async {
      final context = await _page(tester);
      await tester.runAsync(() async {
        await _setPrinter(AppPrintDocumentType.roll);
        await const DefaultReportExportBackend().downloadPdf(
          context,
          report.itemsSpec(report.sampleItems),
          report.testContext,
          beforeUi: () {},
        );
      });
      _expectA4(printing.shared.single.$2, 'report');
    });
  });

  group('Print follows Printer Settings', () {
    for (final action in _prints) {
      testWidgets('A4: ${action.name}', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        try {
          final context = await _page(tester);
          await tester.runAsync(() => _setPrinter(AppPrintDocumentType.a4));
          await _press(
            tester,
            action,
            context,
            () => printing.printed.isNotEmpty,
          );
          _expectA4(printing.printed.single, action.name);
          expect(printing.rolled, isEmpty);
          expect(printing.shared, isEmpty);
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });

      testWidgets('roll: ${action.name}', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        try {
          final context = await _page(tester);
          final received = <int>[];
          late ServerSocket printer;
          await tester.runAsync(() async {
            printer = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
            printer.listen((socket) => socket.listen(received.addAll));
            await _setPrinter(AppPrintDocumentType.roll, paper: PosPaper.mm58);
            await PosPrinterStore.save(
              PosPrinterConfig(
                transport: PosTransport.network,
                address: printer.address.address,
                port: printer.port,
                name: 'Test printer',
                paper: PosPaper.mm58,
              ),
            );
          });
          await _press(tester, action, context, () => received.isNotEmpty);
          // Straight to the roll printer; no A4 page printed.
          expect(printing.printed, isEmpty);
          // The summaries print as text; the purchase payment as its PDF.
          expect(
            printing.rolled,
            hasLength(action.name == 'purchase payment' ? 1 : 0),
          );
          for (final pdf in printing.rolled) {
            _expectRoll(pdf, PdfPageFormat.roll57, action.name);
          }
          await tester.runAsync(() async {
            await printer.close();
            await PosPrinterStore.clear();
          });
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }

    // On web the docket's Print also saves a file.
    for (final (documentType, paper) in [
      (AppPrintDocumentType.a4, PosPaper.mm80),
      (AppPrintDocumentType.roll, PosPaper.mm58),
      (AppPrintDocumentType.roll, PosPaper.mm80),
    ]) {
      testWidgets(
        'docket on web, ${documentType.name} ${paper.name}: '
        'the file is A4, the print follows the setting',
        (tester) async {
          debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
          try {
            final context = await _page(tester);
            await tester.runAsync(() async {
              await _setPrinter(documentType, paper: paper);
              await IOOverrides.runWithIOOverrides(
                () => _docketPrintOnWeb(context),
                _PdfsTo(folder),
              );
            });
            final file = folder.listSync().whereType<File>().single;
            expect(file.path.split('/').last, 'docket_1.pdf');
            _expectA4(file.readAsBytesSync(), 'docket file');
            final printed = printing.printed.single;
            if (documentType == AppPrintDocumentType.a4) {
              _expectA4(printed, 'docket print');
            } else {
              _expectRoll(
                printed,
                paper == PosPaper.mm58
                    ? PdfPageFormat.roll57
                    : PdfPageFormat.roll80,
                'docket print',
              );
            }
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }
        },
      );
    }
  });

  // These pages read Printer Settings and call the A4 or the roll print.
  group('Print buttons choose A4 or roll from Printer Settings', () {
    const receiptPage =
        'lib/pages/sales/make_sales/receipt_page/platforms/receipt_page';
    const purchasePage =
        'lib/pages/purchases/purchase_page/platforms/purchase_page';
    const expensePage =
        'lib/pages/expenses/single_expense/platform/expense_details';
    for (final (path, a4, roll) in [
      for (final platform in ['mobile', 'desktop']) ...[
        (
          '${receiptPage}_$platform.dart',
          'printReceiptA4Pdf',
          'generateAndPreviewPdfRoll',
        ),
        (
          'lib/pages/invoices/invoice_page/invoice_page_$platform.dart',
          'printInvoiceA4Pdf',
          'generateAndPreviewPdfRollInvoice',
        ),
        (
          'lib/pages/orders/order_page/order_page_$platform.dart',
          'printOrderA4Pdf',
          'generateAndPreviewPdfRollOrder',
        ),
        (
          '${purchasePage}_$platform.dart',
          'printPurchaseA4Pdf',
          'generateAndPreviewPdfRollPurchase',
        ),
        (
          '${expensePage}_$platform.dart',
          'printExpenseA4Pdf',
          'generateAndPreviewPdfRollExpense',
        ),
      ],
      (
        'lib/pages/customers/customer_details_page/components/customer_account_details_section_widget.dart',
        'printCustomerAccountBalanceA4Pdf',
        'generateAndPreviewPdfRollCustomerAccountBalance',
      ),
    ]) {
      test(path.split('/').last, () {
        final code = _code(path);
        expect(code, matches(RegExp(r'AppPrinterService\s*\.loadSettings\(\)')));
        final choice = code.indexOf(
          RegExp(r'documentType\s*==\s*AppPrintDocumentType\s*\.a4'),
        );
        expect(choice, isNonNegative);
        final a4At = code.indexOf('$a4(', choice);
        final elseAt = code.indexOf('else', a4At);
        final rollAt = code.indexOf('$roll(', choice);
        expect(a4At, greaterThan(choice));
        expect(elseAt, greaterThan(a4At));
        expect(rollAt, greaterThan(elseAt));
      });
    }
  });

  // So a download can't start following Printer Settings again.
  group('every download goes through saveA4Download', () {
    const folderPath = 'lib/constants';
    const functions = {
      'functions.dart': ['generateAndPreviewPdf', 'downloadPdfWeb'],
      'invoice_print_and_download.dart': [
        'generateAndPreviewPdfInvoice',
        'downloadPdfWebInvoice',
      ],
      'order_print_and_download.dart': [
        'generateAndPreviewPdfOrder',
        'downloadPdfWebOrder',
      ],
      'purchase_print_and_download.dart': [
        'generateAndPreviewPdfPurchase',
        'downloadPdfWebPurchase',
      ],
      'purchase_payment_print_and_download.dart': [
        'generateAndPreviewPdfPurchasePayment',
        'downloadPdfWebPurchasePayment',
      ],
      'expense_print_and_download.dart': [
        'generateAndPreviewPdfExpense',
        'downloadPdfWebExpense',
      ],
      'customer_account_balance_print_and_download.dart': [
        'generateAndPreviewPdfCustomerAccountBalance',
        'downloadPdfWebCustomerAccountBalance',
      ],
      'booking_print_and_download.dart': ['downloadBookingDetailsPdf'],
      'service_record_print_and_download.dart': ['downloadServiceRecordPdf'],
      'storage_record_print_and_download.dart': ['downloadStorageRecordPdf'],
    };

    // Printer Settings, a roll template or a roll builder.
    final followsPrinter = RegExp(
      r'loadSettings|AppPrinterService|AppPrintDocumentType|[Rr]oll',
    );

    functions.forEach((file, names) {
      for (final name in names) {
        test(name, () {
          final body = _function('$folderPath/$file', name);
          expect(body, contains('saveA4Download('));
          expect(body, isNot(matches(followsPrinter)));
        });
      }
    });

    test('saveA4Download never reads Printer Settings', () {
      const path = 'lib/services/documents/document_downloads.dart';
      final body = _function(path, 'saveA4Download');
      expect(body, isNot(matches(followsPrinter)));
      expect(_code(path), isNot(contains('app_printer_service.dart')));
    });

    test('no record file saves or shares a PDF by itself', () {
      for (final file in functions.keys.where((f) => f != 'functions.dart')) {
        final code = _code('$folderPath/$file');
        expect(code, isNot(contains('FileSaver')), reason: file);
        expect(code, isNot(contains('sharePdf')), reason: file);
        expect(code, isNot(contains('PdfForSettings')), reason: file);
      }
    });
  });
}
