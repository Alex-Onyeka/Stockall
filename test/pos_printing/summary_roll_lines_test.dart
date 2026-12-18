import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:image/image.dart' as img;
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/booking_print_and_download.dart';
import 'package:stockall/constants/service_record_print_and_download.dart';
import 'package:stockall/pages/report/components/export/report_roll_builder.dart'
    show RollLine, RollPaper, RollText;
import 'package:stockall/services/documents/booking_roll_pdf.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/document_template_rules.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/pos_printing/pos_print_dispatcher.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/pos_printer_store.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';

import '../documents/document_fixtures.dart';
import '../hotel_booking_orders_test.dart' as orders_test show line, receipt;

// The booking summary and the service record summary on the roll printer
// (ESC/POS lines), and the service name on service record payment and
// refund receipts.

const String _bookingUuid = '61112222-3333-4444-5555-666677778888';
const String _recordUuid = 'a1b2c3d4-3333-4444-5555-666677778888';

BookingRecord _booking({double paid = 40000}) => BookingRecord(
  uuid: _bookingUuid,
  shopId: 7,
  roomUuid: 'room-1',
  roomName: 'Room 101',
  customerName: 'Ada Bello',
  customerUuid: 'cust-1',
  start: DateTime(2026, 12, 3, 12),
  end: DateTime(2026, 12, 5, 12),
  bookingType: BookingType.fullTime,
  billedHours: 48,
  subtotal: 100000,
  amount: 100000,
  staffName: 'Chika',
  createdAt: DateTime(2026, 12, 1),
  amountPaid: paid,
  comment: 'Late arrival',
  roomServices: [
    BookingRoomService(
      uuid: 'service-1',
      time: DateTime(2026, 12, 4, 9),
      note: 'Fresh towels',
      subStaffName: 'Bola',
      createdAt: DateTime(2026, 12, 4, 9),
      staffName: 'Ada',
    ),
    BookingRoomService(
      uuid: 'extra-1',
      time: DateTime(2026, 12, 3, 20),
      note: 'Ironing',
      subStaffName: 'Bola',
      createdAt: DateTime(2026, 12, 3, 20),
      staffName: 'Ada',
      amount: 1500,
      isExtra: true,
    ),
  ],
);

ServiceRecord _record({double paid = 2000}) => ServiceRecord(
  uuid: _recordUuid,
  shopId: 7,
  serviceUuid: 'svc-1',
  serviceName: 'Hair Braiding',
  customerName: 'Ada Bello',
  subStaffName: 'Bola',
  start: DateTime(2026, 12, 3, 12),
  endedAt: DateTime(2026, 12, 3, 14),
  subtotal: 5000,
  amount: 5000,
  amountPaid: paid,
  comment: 'Bring own extensions',
  createdAt: DateTime(2026, 12, 3),
);

TempMainReceipt _servicePayment({double amount = 2000}) =>
    buildServiceRecordPaymentReceipt(
      uuid: '71112222-3333-4444-5555-666677778888',
      record: _record(),
      payments: [PaymentEntry(method: PaymentMethods.cash, amount: amount)],
      createdAt: soldAt,
    );

TempMainReceipt _serviceRefund({double amount = 500}) =>
    buildServiceRecordRefundReceipt(
      uuid: '81112222-3333-4444-5555-666677778888',
      record: _record(),
      payments: [PaymentEntry(method: PaymentMethods.cash, amount: amount)],
      createdAt: soldAt,
    );

SalesDocument _receiptDoc(TempMainReceipt receipt) => receiptDocument(
  receipt: receipt,
  records: const [],
  staffName: 'Ada Obi',
  shop: docShopFrom(shopOf()),
  fmt: naira,
);

void main() {
  final shop = shopOf(showPhone: true, showAddress: true);
  final logo = Uint8List.fromList(
    img.encodePng(img.Image(width: 60, height: 40)),
  );

  DocumentTemplate template(
    TemplateDocType type, {
    String layout = 'centred',
    bool showLogo = false,
    String? remark = 'Thank you',
  }) => legacyDocumentTemplate(
    shopId: 7,
    shop: shop,
    type: type,
    format: TemplateFormat.roll,
  ).copyWith(
    layout: layout,
    showLogo: showLogo,
    showName: true,
    showPhone: true,
    closingRemark: remark,
    clearClosingRemark: remark == null,
  );

  final booking = _booking();
  final bookingPayments = [
    buildBookingPaymentReceipt(
      booking: booking,
      entries: [PaymentEntry(method: PaymentMethods.cash, amount: 40000)],
      uuid: '71112222-3333-4444-5555-666677778888',
      createdAt: soldAt,
      staffId: 'staff-1',
      staffName: 'Ada',
    ),
    buildBookingRefundReceipt(
      booking: booking,
      amount: 2500,
      method: PaymentMethods.cash,
      uuid: '81112222-3333-4444-5555-666677778888',
      createdAt: soldAt,
      staffId: 'staff-1',
      staffName: 'Ada',
    ),
  ];
  final orders = bookingOrderEntries(
    bookingUuid: _bookingUuid,
    receipts: [
      orders_test.receipt(
        '91112222-0000-0000-0000-000000000001',
        cash: 1000,
        bookingUuid: _bookingUuid,
        items: [orders_test.line()],
        at: DateTime(2026, 12, 4, 11),
      ),
    ],
    invoices: const [],
    orders: const [],
  );
  final bookingMoney = bookingMoneyOf(booking, orders);

  List<RollLine> bookingLines(
    RollPaper paper, {
    DocumentTemplate? t,
    DocShopAssets? assets,
  }) => bookingDetailsRollLines(
    booking: booking,
    money: bookingMoney,
    payments: bookingPayments,
    orders: orders,
    services: roomServicesNewestFirst(booking),
    shop: shop,
    assets: assets ?? const DocShopAssets(reference: '00007'),
    template: t ?? template(TemplateDocType.booking),
    paper: paper,
  );

  const serviceMoney = ServiceRecordMoney(
    serviceAmount: 5000,
    servicePaid: 2000,
    itemsTotal: 1200,
    itemsPaid: 1200,
    invoicesOwed: 0,
  );
  final serviceOrders = [
    ServiceRecordOrderEntry(
      kind: ServiceRecordOrderKind.values.first,
      uuid: 'order-1',
      createdAt: soldAt,
      total: 1200,
      paid: 1200,
      itemCount: 1,
      summary: 'Hair cream x1',
    ),
  ];

  List<RollLine> serviceLines(RollPaper paper) => serviceRecordRollLines(
    record: _record(),
    money: serviceMoney,
    orders: serviceOrders,
    payments: [_servicePayment(), _serviceRefund()],
    shop: shop,
    assets: const DocShopAssets(reference: '00007'),
    template: template(TemplateDocType.receipt),
    paper: paper,
  );

  List<String> printed(
    List<RollLine> Function(RollPaper paper) lines,
    PosPaper paper, {
    bool cut = false,
  }) => rollLinesEscPos(lines, paper: paper, cut: cut).preview.split('\n');

  // The line starting with [left] ends with [right].
  Matcher row(String left, String right) => contains(
    predicate<String>(
      (l) => l.startsWith(left) && l.endsWith(right),
      '"$left ... $right"',
    ),
  );

  // [parts] appear in this order.
  void expectOrder(List<String> lines, List<String> parts) {
    var at = -1;
    for (final part in parts) {
      final next = lines.indexWhere((l) => l.contains(part), at + 1);
      expect(next, greaterThan(at), reason: '"$part" after line $at');
      at = next;
    }
  }

  for (final (paper, width) in [(PosPaper.mm58, 32), (PosPaper.mm80, 48)]) {
    group('${paper.name}: booking summary', () {
      final lines = printed(bookingLines, paper);

      test('every line fits the paper and prints no "?"', () {
        for (final line in lines) {
          expect(line.length, lessThanOrEqualTo(width), reason: line);
          expect(line, isNot(contains('?')));
        }
      });

      test('the PDF\'s sections, in its order', () {
        expectOrder(lines, [
          'Shop ID: 00007',
          'BOOKING DETAILS',
          'Room 101 - ',
          'Booking #:',
          'Customer:',
          'Type:',
          'Start:',
          'End:',
          'Duration:',
          'Staff:',
          'Room Total:',
          'Extra Services:',
          'Orders Total:',
          'Grand Total:',
          'Paid:',
          'Balance Due:',
          'PAYMENTS & REFUNDS',
          'ORDERS',
          'EXTRA SERVICES',
          'Ironing',
          'ROOM SERVICES',
          'Fresh towels',
          'Note: Late arrival',
          'Booking #611122',
          'THANK YOU',
        ]);
      });

      test('amounts', () {
        expect(lines, row('Room Total:', 'N100,000.00'));
        expect(lines, row('Extra Services:', 'N1,500.00'));
        expect(lines, row('Grand Total:', naira.money(bookingMoney.total).replaceAll('₦', 'N')));
        expect(lines, row('Payment (Cash)', ' N40,000.00'));
        expect(lines, row('Refund (Cash)', ' -N2,500.00'));
      });
    });

    group('${paper.name}: service record summary', () {
      final lines = printed(serviceLines, paper);

      test('every line fits the paper and prints no "?"', () {
        for (final line in lines) {
          expect(line.length, lessThanOrEqualTo(width), reason: line);
          expect(line, isNot(contains('?')));
        }
      });

      test('the PDF\'s sections, in its order', () {
        expectOrder(lines, [
          'SERVICE RECORD',
          'Hair Braiding - Ended',
          'Record #:',
          'Customer:',
          'Start:',
          'Ended:',
          'Attendant:',
          'Service Charge:',
          'Added Items:',
          'Total:',
          'Paid:',
          'Balance Due:',
          'ADDED ITEMS',
          'Hair cream x1',
          'PAYMENTS',
          'Note: Bring own extensions',
          'Ref: A1B2C3',
          'THANK YOU',
        ]);
      });

      test('amounts', () {
        expect(lines, row('Service Charge:', 'N5,000.00'));
        expect(lines, row('Total:', 'N6,200.00'));
        expect(lines, row('Balance Due:', 'N3,000.00'));
        expect(lines, row('Payment (Cash)', ' N2,000.00'));
        expect(lines, row('Refund (Cash)', ' -N500.00'));
      });
    });

    test('${paper.name}: cut only when the printer\'s cut is on', () {
      expect(printed(bookingLines, paper), isNot(contains('[cut]')));
      expect(printed(bookingLines, paper, cut: true), contains('[cut]'));
    });

    test('${paper.name}: service record receipts name the service', () {
      final payment = buildRollEscPos(
        _receiptDoc(_servicePayment()),
        naira,
        paper: paper,
      ).preview;
      expect(payment, isNot(contains('No items')));
      expect(payment, contains('Hair Braiding'));
      expect(payment, contains('1 Service x N2,000.00'));

      final refund = buildRollEscPos(
        _receiptDoc(_serviceRefund()),
        naira,
        paper: paper,
      ).preview;
      expect(refund, contains('Hair Braiding'));
      expect(refund, contains('1 Refund x N500.00'));
    });
  }

  test('the Booking roll template sets the header and remark', () {
    final left = bookingLines(
      RollPaper.mm80,
      t: template(
        TemplateDocType.booking,
        layout: 'left',
        showLogo: true,
        remark: null,
      ),
      assets: DocShopAssets(logo: logo, reference: '00007'),
    );
    final preview = rollLinesEscPos((_) => left, paper: PosPaper.mm80).preview;
    expect(preview, startsWith('[logo]'));
    expect(preview, isNot(contains('THANK YOU')));
    final id = left.whereType<RollText>().firstWhere(
      (l) => l.text.startsWith('Shop ID'),
    );
    expect(id.align.name, 'left');
  });

  test('a paid-up and an overpaid booking', () {
    List<String> with_(BookingMoney money) => printed(
      (paper) => bookingDetailsRollLines(
        booking: booking,
        money: money,
        payments: const [],
        orders: const [],
        services: const [],
        shop: shop,
        assets: const DocShopAssets(),
        template: template(TemplateDocType.booking),
        paper: paper,
      ),
      PosPaper.mm58,
    );
    BookingMoney paid(double amount) => BookingMoney(
      room: 100000,
      roomPaid: amount,
      items: 0,
      itemsPaid: 0,
      invoicesOwed: 0,
      isCancelled: false,
    );
    expect(with_(paid(100000)), row('Balance:', 'Settled'));
    expect(with_(paid(120000)), row('Overpaid:', 'N20,000.00'));
  });

  group('service record receipt document', () {
    test('payment: the service line adds up to the total', () {
      final doc = _receiptDoc(_servicePayment());
      expect(doc.lines.single.name, 'Hair Braiding');
      expect(doc.totals.subtotal, 2000);
      expect(doc.totals.total, 2000);
    });

    test('the A4 page lists the service', () {
      final table =
          salesDocumentLayout(
            _receiptDoc(_servicePayment()),
            naira,
          ).sections.whereType<DocTableSection>().first;
      expect(table.rows.single.cells[1], 'Hair Braiding');
    });

    test('the roll PDF (web and system print) builds', () async {
      final bytes = await buildBookingRollPdf(
        _receiptDoc(_servicePayment()),
        naira,
        printerType: 1,
        fonts: appFonts(),
      );
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('it uses the Receipt template', () {
      expect(receiptTemplateType(_servicePayment()), TemplateDocType.receipt);
      expect(receiptTemplateType(_serviceRefund()), TemplateDocType.receipt);
    });

    test('a plain sale is unchanged', () {
      final doc = receiptDocument(
        receipt: receiptOf(),
        records: const [],
        staffName: 'Ada Obi',
        shop: docShopFrom(shopOf()),
        fmt: naira,
      );
      expect(doc.lines, isEmpty);
    });
  });

  group('sending to the saved printer', () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('summary_roll_lines');
      Hive.init(dir.path);
    });

    tearDown(() async {
      await Hive.close();
      dir.deleteSync(recursive: true);
    });

    testWidgets('ESC/POS text goes to the printer; no PDF is built', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      final context = tester.element(find.byType(SizedBox));
      var pdfs = 0;
      final received = await tester.runAsync(() async {
        final server = await ServerSocket.bind(
          InternetAddress.loopbackIPv4,
          0,
        );
        final data = server.first.then(
          (socket) => socket.fold<List<int>>([], (all, d) => all..addAll(d)),
        );
        await PosPrinterStore.save(
          PosPrinterConfig(
            transport: PosTransport.network,
            address: '127.0.0.1',
            port: server.port,
            name: 'Test',
            paper: PosPaper.mm80,
            cut: true,
          ),
        );
        // ignore: use_build_context_synchronously
        await printRollLines(
          context: context,
          lines: bookingLines,
          rollPdf: (_) async {
            pdfs++;
            return Uint8List(0);
          },
        );
        final bytes = await data;
        await server.close();
        // Inside the real clock, so the box's lock is released.
        await Hive.close();
        return bytes;
      });
      expect(pdfs, 0);
      final text = String.fromCharCodes(received!);
      expect(text, contains('BOOKING DETAILS'));
      expect(text, contains('N100,000.00'));
      // GS V: the cut, at the end.
      expect(received.sublist(received.length - 4), [0x1D, 0x56, 0x42, 0x00]);
    });
  });

  test('both summaries print their roll through printRollLines', () {
    for (final (file, pdf) in [
      ('booking_print_and_download', 'buildBookingDetailsRollPdf'),
      ('service_record_print_and_download', 'buildServiceRecordRollPdf'),
    ]) {
      final code = File('lib/constants/$file.dart').readAsStringSync();
      // The roll PDF is only the web and system print fallback.
      expect(
        RegExp('await printRollLines\\([\\s\\S]+?rollPdf:\\s+\\(type\\) => $pdf\\(')
            .hasMatch(code),
        isTrue,
        reason: file,
      );
      // A4 only.
      expect('AppPrinterService.printPdf('.allMatches(code), hasLength(1));
    }
  });
}
