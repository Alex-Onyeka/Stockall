import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/generate_barcode.dart' show returnOnlyDigits;
import 'package:stockall/services/documents/a4_document_pdf.dart';
import 'package:stockall/services/documents/booking_roll_pdf.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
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
}
