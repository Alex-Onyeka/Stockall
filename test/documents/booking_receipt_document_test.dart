import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/generate_barcode.dart' show returnOnlyDigits;
import 'package:stockall/services/documents/a4_document_pdf.dart';
import 'package:stockall/services/documents/booking_roll_pdf.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/services/documents/document_sections.dart';
import 'package:stockall/services/documents/document_template_rules.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';

import 'document_fixtures.dart';

const String bookingUuid = '61112222-3333-4444-5555-666677778888';
const String paymentUuid = '71112222-3333-4444-5555-666677778888';
const String refundUuid = '81112222-3333-4444-5555-666677778888';

// Room 101, 3–5 Dec 2026, ₦100,000; ₦20,000 already paid.
BookingRecord _booking({double paid = 20000}) => BookingRecord(
  uuid: bookingUuid,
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
  departmentName: 'Front Desk',
  createdAt: DateTime(2026, 12, 1),
  amountPaid: paid,
);

// ₦30,000 cash + ₦10,000 GTBank: ₦40,000 still owed after it.
TempMainReceipt _payment() => buildBookingPaymentReceipt(
  booking: _booking(),
  entries: [
    PaymentEntry(method: PaymentMethods.cash, amount: 30000),
    PaymentEntry(method: 'GTBank', amount: 10000),
  ],
  uuid: paymentUuid,
  createdAt: soldAt,
  staffId: 'staff-1',
  staffName: 'Ada',
  comment: 'Deposit',
);

// ₦25,000 back to the customer's account.
TempMainReceipt _refund() => buildBookingRefundReceipt(
  booking: _booking(paid: 60000),
  amount: 25000,
  method: PaymentMethods.account,
  uuid: refundUuid,
  createdAt: soldAt,
  staffId: 'staff-1',
  staffName: 'Ada',
  comment: 'Guest left early',
);

SalesDocument _doc(TempMainReceipt receipt) => receiptDocument(
  receipt: receipt,
  records: const [],
  staffName: 'Ada Obi',
  shop: docShopFrom(shopOf()),
  fmt: naira,
  footerText: 'Thank you',
);

List<String> _totalRows(SalesDocument doc) => [
  for (final row in salesDocumentTotalRows(doc, naira))
    '${row.label}: ${row.value}',
];

List<String> _rollLines(SalesDocument doc, PosPaper paper) =>
    buildRollEscPos(doc, naira, paper: paper).preview.split('\n');

Matcher _row(String left, String right) => predicate<String>(
  (line) => line.startsWith(left) && line.trimRight().endsWith(right),
  '"$left ... $right"',
);

void main() {
  final bookingNo = returnOnlyDigits(bookingUuid);

  group('kind', () {
    test('type 4 is a booking payment, type 5 a booking refund', () {
      expect(receiptKindOf(_payment()), DocReceiptKind.bookingPayment);
      expect(receiptKindOf(_refund()), DocReceiptKind.bookingRefund);
    });

    test('without its booking it is printed as a sale', () {
      final receipt = _payment()..bookingUuid = null;
      expect(receiptKindOf(receipt), DocReceiptKind.sale);
    });
  });

  group('booking payment receipt', () {
    late SalesDocument doc;
    setUp(() => doc = _doc(_payment()));

    test('title line and booking information', () {
      expect(doc.type, DocType.receipt);
      expect(doc.receiptKind, DocReceiptKind.bookingPayment);
      expect(doc.titleLine, 'Payment for Booking #$bookingNo');
      expect(doc.info.map((f) => f.label), [
        'Receipt No',
        'Date',
        'Staff',
        'Booking No',
        'Room',
        'Check-in',
        'Check-out',
        'Customer',
        'Department',
      ]);
      expect(doc.infoValue('Booking No'), bookingNo);
      expect(doc.infoValue('Room'), 'Room 101');
      expect(doc.infoValue('Check-in'), '3 Dec 2026, 12:00 PM');
      expect(doc.infoValue('Check-out'), '5 Dec 2026, 12:00 PM');
      expect(doc.infoValue('Customer'), 'Ada Bello');
      expect(doc.notes, 'Deposit');
    });

    test('one line for the room and dates, at this payment', () {
      expect(doc.lines, hasLength(1));
      final line = doc.lines.single;
      expect(line.name, 'Room 101');
      expect(line.quantity, 1);
      expect(line.amount, 40000);
      expect(line.notes, ['3 Dec 2026, 12:00 PM - 5 Dec 2026, 12:00 PM']);
    });

    test('"Amount paid" with "Booking balance", and the payments', () {
      expect(doc.totals.total, 40000);
      expect(_totalRows(doc), [
        'Amount paid: ₦40,000.00',
        'Booking balance: ₦40,000.00',
      ]);
      expect(doc.payments.map((p) => '${p.method} ${p.amount}'), [
        'Cash 30000.0',
        'GTBank 10000.0',
      ]);
    });
  });

  group('booking refund receipt', () {
    late SalesDocument doc;
    setUp(() => doc = _doc(_refund()));

    test('title line, information and a negative line', () {
      expect(doc.receiptKind, DocReceiptKind.bookingRefund);
      expect(doc.titleLine, 'Refund for Booking #$bookingNo');
      expect(doc.infoValue('Room'), 'Room 101');
      expect(doc.infoValue('Check-in'), '3 Dec 2026, 12:00 PM');
      expect(doc.lines.single.amount, -25000);
      expect(doc.notes, 'Guest left early');
    });

    test('only "Amount refunded", and the negative payment row', () {
      expect(doc.totals.total, -25000);
      expect(doc.totals.receiptBalance, isNull);
      expect(_totalRows(doc), ['Amount refunded: ₦25,000.00']);
      expect(doc.payments.map((p) => '${p.method} ${p.amount}'), [
        'Account -25000.0',
      ]);
    });
  });

  group('roll print (ESC/POS)', () {
    for (final paper in PosPaper.values) {
      test('payment, ${paper.label}', () {
        final lines = _rollLines(_doc(_payment()), paper);
        expect(lines.join(' '), contains('Payment for Booking'));
        expect(lines.join(''), contains(bookingNo));
        expect(lines, contains(_row('Room:', 'Room 101')));
        expect(lines, contains(_row('Amount paid', 'N40,000.00')));
        expect(lines, contains(_row('Booking balance', 'N40,000.00')));
        expect(lines, contains(_row('Cash', 'N30,000.00')));
        for (final label in ['Subtotal', 'VAT', 'Discount', 'Total']) {
          expect(
            lines.where((l) => l.startsWith(label)),
            isEmpty,
            reason: label,
          );
        }
      });

      test('refund, ${paper.label}', () {
        final lines = _rollLines(_doc(_refund()), paper);
        expect(lines.join(' '), contains('Refund for Booking'));
        expect(lines, contains(_row('Amount refunded', 'N25,000.00')));
        expect(lines, contains(_row('Account', '-N25,000.00')));
        expect(lines.where((l) => l.startsWith('Booking balance')), isEmpty);
      });
    }
  });

  group('PDFs', () {
    test('A4 PDF builds for a payment and a refund', () async {
      for (final receipt in [_payment(), _refund()]) {
        final bytes = await buildA4DocumentPdf(
          _doc(receipt),
          naira,
          fonts: appFonts(),
        );
        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      }
    });

    test('roll PDF (system print) builds at 58mm and 80mm', () async {
      for (final receipt in [_payment(), _refund()]) {
        for (final printerType in [1, 2]) {
          final bytes = await buildBookingRollPdf(
            _doc(receipt),
            naira,
            printerType: printerType,
            fonts: appFonts(),
          );
          expect(String.fromCharCodes(bytes.take(4)), '%PDF');
        }
      }
    });
  });

  // Booking payment and refund receipts print from the Booking template
  // (A4, the ESC/POS roll and the booking roll PDF), not the Receipt one.
  group('Booking template', () {
    final shop = shopOf(showPhone: true, showAddress: true);
    final logo = Uint8List.fromList(
      img.encodePng(img.Image(width: 60, height: 40)),
    );
    final assets = DocShopAssets(logo: logo, reference: '00007');

    DocumentTemplate template(TemplateFormat format) => legacyDocumentTemplate(
      shopId: 7,
      shop: shop,
      type: TemplateDocType.booking,
      format: format,
    );

    SalesDocument bookingDoc(
      TempMainReceipt receipt,
      DocumentTemplate template,
    ) => receiptDownloadDocument(
      receipt: receipt,
      records: const [],
      staffName: 'Ada Obi',
      shop: shop,
      assets: assets,
      template: template,
    );

    test('a booking payment or refund picks Booking, a sale Receipt', () {
      expect(receiptTemplateType(_payment()), TemplateDocType.booking);
      expect(receiptTemplateType(_refund()), TemplateDocType.booking);
      expect(
        receiptTemplateType(receiptOf(cash: 1000, originalCost: 1000)),
        TemplateDocType.receipt,
      );
      // Without its booking it prints as a sale, with the Receipt one.
      expect(
        receiptTemplateType(_payment()..bookingUuid = null),
        TemplateDocType.receipt,
      );
    });

    test('the header and remark are the template\'s', () {
      final t = template(TemplateFormat.a4).copyWith(
        showLogo: false,
        showAddress: false,
        showPhone: true,
        showEmail: false,
        layout: 'centred',
        logoSize: 'small',
        closingRemark: 'Enjoy your stay',
      );
      for (final receipt in [_payment(), _refund()]) {
        final doc = bookingDoc(receipt, t);
        expect(doc.receiptKind, receiptKindOf(receipt));
        expect(doc.shop.logo, isNull);
        expect(doc.shop.contactLines, ['0803 123 4567']);
        expect(doc.shop.layout, DocHeaderLayout.centred);
        expect(doc.shop.logoSize, DocLogoSize.small);
        expect(doc.shop.reference, 'Shop ID: 00007');
        expect(doc.footerText, 'Enjoy your stay');
      }
    });

    test('A4: the remark once, at the end', () async {
      final t = template(
        TemplateFormat.a4,
      ).copyWith(closingRemark: 'Enjoy your stay', layout: 'compact');
      final doc = bookingDoc(_payment(), t);
      final layout = salesDocumentLayout(doc, naira);
      expect(layout.sections.first, isA<DocHeaderSection>());
      expect(layout.sections.last, isA<DocRemarkSection>());
      expect(
        (layout.sections.last as DocRemarkSection).text,
        'Enjoy your stay',
      );
      expect(layout.footer.message, isNull);
      final bytes = await buildA4DocumentPdf(doc, naira, fonts: appFonts());
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });

    test('ESC/POS roll: logo, left header and the remark in capitals', () {
      final t = template(
        TemplateFormat.roll,
      ).copyWith(layout: 'left', closingRemark: 'Enjoy your stay');
      final doc = bookingDoc(_refund(), t);
      expect(doc.shop.layout, DocHeaderLayout.left);
      final bands = rollLogoBands(
        doc.shop.logo,
        PosPaper.mm80,
        size: doc.shop.logoSize,
        left: true,
      );
      final lines = buildRollEscPos(
        doc,
        naira,
        paper: PosPaper.mm80,
        logo: bands,
      ).preview.split('\n');
      expect(lines.first, '[logo]');
      expect(lines, contains('ENJOY YOUR STAY'));
      expect(lines, contains('Shop ID: 00007'));
    });

    test('booking roll PDF: every layout, logo size and no remark', () async {
      for (final layout in ['centred', 'left']) {
        for (final size in ['small', 'medium', 'large']) {
          for (final remark in ['Enjoy your stay', null]) {
            final t = template(TemplateFormat.roll).copyWith(
              layout: layout,
              logoSize: size,
              closingRemark: remark,
              clearClosingRemark: remark == null,
            );
            for (final printerType in [1, 2]) {
              final bytes = await buildBookingRollPdf(
                bookingDoc(_payment(), t),
                naira,
                printerType: printerType,
                fonts: appFonts(),
              );
              expect(String.fromCharCodes(bytes.take(4)), '%PDF');
            }
          }
        }
      }
    });

    test('the roll PDF draws the shared header and remark', () {
      final code = File(
        'lib/services/documents/booking_roll_pdf.dart',
      ).readAsLinesSync().where((l) => !l.trimLeft().startsWith('//')).join(
        '\n',
      );
      expect(code, contains('rollPdfHeader('));
      expect(code, contains('rollPdfRemark('));
      // No header of its own any more.
      expect(code, isNot(contains('shop.logoIsWide ? 25 : 60')));
    });

    test('the receipt builders pick the template by receipt', () {
      final code = File(
        'lib/constants/functions.dart',
      ).readAsLinesSync().where((l) => !l.trimLeft().startsWith('//')).join(
        '\n',
      );
      // A4, the ESC/POS roll, and the roll PDF of booking and service
      // record receipts.
      expect('receiptTemplateType(receipt)'.allMatches(code).length, 3);
      expect(receiptTemplateType(_payment()), TemplateDocType.booking);
      expect(receiptTemplateType(_refund()), TemplateDocType.booking);
      // The on-screen receipt, mobile and desktop.
      for (final page in ['mobile', 'desktop']) {
        final source = File(
          'lib/pages/sales/make_sales/receipt_page/platforms/receipt_page_$page.dart',
        ).readAsStringSync();
        expect(
          'type: receiptTemplateType(widget.mainReceipt)'
              .allMatches(source)
              .length,
          2,
          reason: page,
        );
      }
    });
  });
}
