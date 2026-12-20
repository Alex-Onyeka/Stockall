import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/constants/generate_barcode.dart' show returnOnlyDigits;
import 'package:stockall/services/documents/a4_document_pdf.dart';
import 'package:stockall/services/documents/booking_roll_pdf.dart';
import 'package:stockall/services/documents/document_downloads.dart';
import 'package:stockall/services/documents/document_mappers.dart';
import 'package:stockall/services/documents/document_model.dart';
import 'package:stockall/classes/document_templates/document_template.dart';
import 'package:stockall/services/documents/sales_document_layout.dart';
import 'package:stockall/services/pos_printing/pos_print_rules.dart';
import 'package:stockall/services/pos_printing/roll_document_escpos.dart';

import 'document_fixtures.dart';

// What a service booking's payment and refund receipts print: the service,
// its time and who did it.

const _recordUuid = '61112222-3333-4444-5555-666677778888';

final _booking = ServiceRecord(
  uuid: _recordUuid,
  shopId: 7,
  serviceUuid: 'svc-hair',
  serviceName: 'Haircut',
  customerName: 'Ada Bello',
  start: DateTime(2026, 12, 3, 12),
  end: DateTime(2026, 12, 3, 13),
  subtotal: 5000,
  amount: 5000,
  attendantUuid: 'att-bola',
  attendantName: 'Bola',
  createdAt: DateTime(2026, 12, 1),
);

TempMainReceipt _payment() => buildServiceRecordPaymentReceipt(
  uuid: '71112222-3333-4444-5555-666677778888',
  record: _booking,
  payments: [PaymentEntry(method: PaymentMethods.cash, amount: 2000)],
  createdAt: soldAt,
);

TempMainReceipt _refund() => buildServiceRecordRefundReceipt(
  uuid: '81112222-3333-4444-5555-666677778888',
  record: _booking,
  payments: [PaymentEntry(method: PaymentMethods.cash, amount: 1500)],
  createdAt: soldAt,
);

SalesDocument _doc(TempMainReceipt receipt) => receiptDocument(
  receipt: receipt,
  records: const [],
  staffName: 'Ada Obi',
  shop: docShopFrom(shopOf()),
  fmt: naira,
);

List<String> _totals(SalesDocument doc) => [
  for (final row in salesDocumentTotalRows(doc, naira))
    '${row.label}: ${row.value}',
];

void main() {
  test('a payment shows the service, its time and attendant', () {
    final doc = _doc(_payment());
    expect(doc.receiptKind, DocReceiptKind.servicePayment);
    expect(
      doc.titleLine,
      'Payment for Booking #${returnOnlyDigits(_recordUuid)}',
    );
    expect(doc.lines.single.name, 'Haircut');
    expect(doc.infoValue('Start'), '3 Dec 2026, 12:00 PM');
    expect(doc.infoValue('End'), '3 Dec 2026, 01:00 PM');
    expect(doc.infoValue('Attendant'), 'Bola');
    expect(doc.infoValue('Customer'), 'Ada Bello');
    expect(_totals(doc), ['Amount paid: ₦2,000.00']);
  });

  test('a refund shows only what was given back', () {
    final doc = _doc(_refund());
    expect(doc.receiptKind, DocReceiptKind.serviceRefund);
    expect(doc.titleLine, startsWith('Refund for Booking'));
    expect(_totals(doc), ['Amount refunded: ₦1,500.00']);
  });

  test('it prints with the Receipt template', () {
    expect(receiptTemplateType(_payment()), TemplateDocType.receipt);
  });

  for (final paper in PosPaper.values) {
    test('the thermal roll names the service, ${paper.label}', () {
      final text = buildRollEscPos(_doc(_payment()), naira, paper: paper).preview;
      expect(text, contains('Haircut'));
      expect(text, contains('Bola'));
    });
  }

  test('the PDFs build', () async {
    for (final receipt in [_payment(), _refund()]) {
      final pdfs = [
        await buildA4DocumentPdf(_doc(receipt), naira, fonts: appFonts()),
        for (final type in [1, 2])
          await buildBookingRollPdf(
            _doc(receipt),
            naira,
            printerType: type,
            fonts: appFonts(),
          ),
      ];
      for (final bytes in pdfs) {
        expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      }
    }
  });
}
