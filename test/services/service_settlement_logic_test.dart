import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_settlement.dart';
import 'package:stockall/classes/services/sold_service_lines.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/classes/temp_product_slaes_record/temp_product_sale_record.dart';
import 'package:stockall/providers/invoices_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';
import 'settlement_fixtures.dart';

// The amounts behind settling a cancelled service: how much of what was
// paid is on it, what an invoice charges afterwards, and the refund
// receipt. The cases are the ones in the plan: Braiding 10,000 and Nails
// 10,000, 5,000 paid.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await setUpServiceSales();
    await loadServices([...allServices(), braiding(), nails()]);
  });
  tearDownAll(tearDownHotelHarness);

  double total(TempInvoice invoice) => invoice.bank + invoice.cashAlt;
  TempProductSaleRecord braids(TempInvoice invoice) =>
      lineOf(invoice.getItems(), 'Braiding');

  ServiceSettlement settlement(
    TempInvoice invoice,
    TempProductSaleRecord line, {
    required double paid,
    double returned = 0,
    SettlementChoice choice = SettlementChoice.kept,
  }) {
    final quote = invoiceSettlementQuote(invoice, line, paid: paid);
    return ServiceSettlement(
      attempt: line.nextSettlementAttempt,
      choice: choice,
      onInvoice: true,
      full: quote.full,
      paid: quote.paid,
      returned: returned,
      kept: quote.paid - returned,
      bankShare: invoiceBankShare(invoice),
    );
  }

  group('the deposit on a service', () {
    test('is its share of what was paid on the invoice', () {
      final invoice = salonInvoice('q1');
      final quote = invoiceSettlementQuote(invoice, braids(invoice), paid: 5000);
      expect(quote.full, 10000);
      expect(quote.paid, 2500);
      expect(quote.hasMoney, isTrue);
      expect(
        invoiceSettlementQuote(invoice, braids(invoice), paid: 0).hasMoney,
        isFalse,
      );
    });

    test('is never more than the service, when the invoice was overpaid', () {
      final invoice = salonInvoice('q2');
      expect(
        invoiceSettlementQuote(invoice, braids(invoice), paid: 30000).paid,
        10000,
      );
    });

    test('on a receipt it is all of it, VAT and the discount included', () {
      final receipt = salonReceipt('q3', vat: 7.5, discount: 2000);
      final quote = receiptSettlementQuote(
        receipt,
        lineOf(receipt.getItems(), 'Braiding'),
      );
      expect(quote.full, closeTo(9675, 0.001)); // (20,000 - 2,000) x 1.075 / 2
      expect(quote.paid, closeTo(9675, 0.001));
    });
  });

  group('the invoice afterwards (20,000, 5,000 paid)', () {
    test('given back: total 10,000, paid 2,500, owed 7,500', () {
      final invoice = salonInvoice('i1');
      final line = braids(invoice);
      settleInvoiceLine(
        invoice,
        line,
        settlement(
          invoice,
          line,
          paid: 5000,
          returned: 2500,
          choice: SettlementChoice.refund,
        ),
      );
      expect(total(invoice), closeTo(10000, 0.001));
      expect(invoice.originalCost, closeTo(10000, 0.001));
      expect(total(invoice) - (5000 - 2500), closeTo(7500, 0.001));
      expect(line.invoiceChargedShare, 0);
    });

    test('kept: total 12,500, paid 5,000, owed 7,500', () {
      final invoice = salonInvoice('i2');
      final line = braids(invoice);
      settleInvoiceLine(invoice, line, settlement(invoice, line, paid: 5000));
      expect(total(invoice), closeTo(12500, 0.001));
      expect(total(invoice) - 5000, closeTo(7500, 0.001));
      expect(line.invoiceChargedShare, closeTo(0.25, 0.0001));
      expect(invoiceKept(invoice.getItems()), 2500);
    });

    test('1,000 back and 1,500 kept: total 11,500, owed 7,500', () {
      final invoice = salonInvoice('i3');
      final line = braids(invoice);
      settleInvoiceLine(
        invoice,
        line,
        settlement(
          invoice,
          line,
          paid: 5000,
          returned: 1000,
          choice: SettlementChoice.account,
        ),
      );
      expect(total(invoice), closeTo(11500, 0.001));
      expect(total(invoice) - 4000, closeTo(7500, 0.001));
    });

    test('a later payment is for the other service only', () {
      final invoice = salonInvoice('i4');
      final line = braids(invoice);
      settleInvoiceLine(invoice, line, settlement(invoice, line, paid: 5000));
      final nails = lineOf(invoice.getItems(), 'Nails');
      // 5,000 paid, 2,500 of it kept for Braiding.
      expect(invoiceSettlementQuote(invoice, nails, paid: 5000).paid, 2500);
      expect(invoiceSettlementQuote(invoice, nails, paid: 12500).paid, 10000);
      expect(invoiceSettlementQuote(invoice, nails, paid: 12500).full, 10000);
    });

    test('both cancelled and given back: nothing is charged', () {
      final invoice = salonInvoice('i5');
      var paid = 5000.0;
      for (final name in ['Braiding', 'Nails']) {
        final line = lineOf(invoice.getItems(), name);
        settleInvoiceLine(
          invoice,
          line,
          settlement(
            invoice,
            line,
            paid: paid,
            returned: 2500,
            choice: SettlementChoice.refund,
          ),
        );
        paid -= 2500;
      }
      expect(total(invoice), closeTo(0, 0.001));
      expect(isInvoiceCancelled(invoice), isTrue);
      // And booked again, the amounts come back.
      for (final line in invoice.getItems()) {
        reopenInvoiceLine(invoice, line);
      }
      expect(invoice.cashAlt, closeTo(20000, 0.001));
      expect(invoice.bank, closeTo(0, 0.001));
      expect(invoice.originalCost, closeTo(20000, 0.001));
      expect(isInvoiceCancelled(invoice), isFalse);
    });

    test('with VAT and a fixed discount the printed rows add up', () {
      final invoice = salonInvoice('i6', vat: 7.5, discount: 2000);
      final line = braids(invoice);
      settleInvoiceLine(invoice, line, settlement(invoice, line, paid: 5000));
      // Braiding: 9,675, 2,500 kept. Nails: 9,675.
      expect(total(invoice), closeTo(12175, 0.001));
      final subtotal = invoice.originalCost!;
      final discount = chargedInvoiceDiscount(invoice)!;
      expect((subtotal - discount) * 1.075, closeTo(12175, 0.001));
    });

    test('undoing puts everything back, and the next refund of the line '
        'gets an id of its own', () {
      final invoice = salonInvoice('i7', vat: 7.5, discount: 2000);
      final before = (total(invoice), invoice.originalCost);
      final line = braids(invoice);
      settleInvoiceLine(invoice, line, settlement(invoice, line, paid: 5000));
      reopenInvoiceLine(invoice, line);
      expect(total(invoice), closeTo(before.$1, 0.001));
      expect(invoice.originalCost, closeTo(before.$2!, 0.001));
      expect(line.isSettled, isFalse);
      expect(line.nextSettlementAttempt, 2);
      String id(int attempt) => settlementReceiptUuid(
        documentUuid: 'i7',
        lineUuid: line.uuid!,
        attempt: attempt,
      );
      expect(id(1), id(1));
      expect(id(2), isNot(id(1)));
    });
  });

  group('what staff type', () {
    const quote = SettlementQuote(full: 10000, paid: 2500);
    test('part of it or all of it', () {
      expect(settlementAmountError(1000, quote), isNull);
      expect(settlementAmountError(2500, quote), isNull);
    });
    test('not nothing, and not more than was paid', () {
      expect(settlementAmountError(0, quote), contains('above zero'));
      expect(settlementAmountError(2501, quote), contains('more than'));
    });
  });

  group('the refund receipt', () {
    TempMainReceipt refund({TempMainReceipt? receipt, TempInvoice? invoice}) {
      final lines = invoice?.getItems() ?? receipt!.getItems();
      return buildServiceRefundReceipt(
        line: lineOf(lines, 'Braiding'),
        receipt: receipt,
        invoice: invoice,
        number: '123',
        choice: SettlementChoice.refund,
        quote: const SettlementQuote(full: 10000, paid: 10000),
        amount: 4000,
        method: PaymentMethods.cash,
        uuid: 'refund-1',
        createdAt: DateTime.now(),
        staffId: 'staff-a',
        staffName: 'Ada',
      );
    }

    test('is negative, type 5, and never carries the room booking', () {
      final made = refund(
        receipt: salonReceipt('r1', bookingUuid: 'booking-1'),
      );
      expect(made.salesTypeIndex, 5);
      expect(made.bookingUuid, isNull);
      expect(made.orderUuid, isNull);
      expect(made.isServiceRefund, isTrue);
      expect(made.getTotalRevenue(), -4000);
      expect(made.getItems().single.revenue, closeTo(-4000, 0.001));
      expect(made.getItems().single.quantity, 0);
      expect(countsAsSale(made), isFalse);
    });

    test('an invoice\'s carries the invoice, so its paid amount nets down', () {
      final invoice = salonInvoice('r2');
      final made = refund(invoice: invoice);
      expect(made.invoiceUuid, 'r2');
      expect(invoicePaid(invoice, [paymentOn(invoice, 5000), made]), 1000);
    });

    test('names what it was for, also after a save', () {
      final made = refund(invoice: salonInvoice('r3'));
      final back = TempMainReceipt.fromJson(
        jsonDecode(jsonEncode(made.toJson())),
      );
      final source = ServiceRefundSource.of(back)!;
      expect(source.invoiceUuid, 'r3');
      expect(source.lineUuid, 'r3-braiding');
      expect(source.number, '123');
      expect(source.choice, SettlementChoice.refund);
    });

    test('is not listed as a sold service', () {
      final made = refund(receipt: salonReceipt('r4'));
      expect(receiptListsServices(made), isFalse);
      expect(soldServiceLines(receipts: [made], invoices: []), isEmpty);
    });
  });

  test('a settlement survives saving', () {
    final saved = ServiceSettlement(
      attempt: 2,
      choice: SettlementChoice.account,
      onInvoice: true,
      full: 10000,
      paid: 2500,
      returned: 1000,
      kept: 1500,
      method: PaymentMethods.account,
      receiptUuid: 'refund-1',
      previousStatus: 'booked',
      bankShare: 0.5,
      at: DateTime.utc(2026, 12, 13, 9),
      byUuid: 'staff-a',
      byName: 'Ada',
    );
    final line = salonInvoice('s1').getItems().first
      ..serviceSettlement = saved.toJson();
    final back =
        TempProductSaleRecord.fromJson(
          jsonDecode(jsonEncode(line.toJson())),
        ).settlement!;
    expect(back.toJson(), saved.toJson());
    expect(back.chargedShare, closeTo(0.15, 0.0001));
  });

  test('sale, cart and draft lines keep it on the device', () async {
    const saved = {
      'attempt': 1,
      'on': 'receipt',
      'choice': 'refund',
      'returned': 1000.0,
      'refund_of': {'line_uuid': 'l1', 'number': '123'},
    };
    final record = salonInvoice('h1').getItems().first
      ..serviceSettlement = saved;
    final cartLine = InvoicesProvider().saleRecordToCartItem(
      record: record,
      product: serviceSaleRecordProduct(record),
    );
    expect(cartLine.serviceSettlement, saved);
    final records = await Hive.openBox<TempProductSaleRecord>('settle_rec');
    final carts = await Hive.openBox<TempCartItem>('settle_cart');
    await records.put('line', record);
    await carts.put('line', cartLine);
    await records.close();
    await carts.close();
    final recordBack = (await Hive.openBox<TempProductSaleRecord>(
      'settle_rec',
    )).get('line')!;
    final cartBack = (await Hive.openBox<TempCartItem>(
      'settle_cart',
    )).get('line')!;
    expect(recordBack.serviceSettlement, saved);
    expect(recordBack.settlement!.returned, 1000);
    expect(cartBack.serviceSettlement, saved);
    final draft = TempCartItem.fromJson(
      jsonDecode(jsonEncode(cartLine.toJson())),
    );
    expect(draft.serviceSettlement, saved);
  });

  test('deleting a payment that a settlement used is refused', () {
    final invoice = salonInvoice('d1');
    final line = braids(invoice);
    settleInvoiceLine(invoice, line, settlement(invoice, line, paid: 5000));
    final first = paymentOn(invoice, 5000, uuid: 'p1');
    final second = paymentOn(invoice, 7500, uuid: 'p2');
    String? error(TempMainReceipt payment, List<TempMainReceipt> all) =>
        invoicePaymentDeleteError(
          payment: payment,
          invoice: invoice,
          receipts: all,
        );
    expect(error(first, [first]), contains('Undo that settlement first'));
    // 7,500 still covers the 2,500 kept.
    expect(error(first, [first, second]), isNull);
  });

  test('what a called-off line says', () {
    final invoice = salonInvoice('t1');
    final line = braids(invoice)..serviceStatus = 'cancelled';
    String money(double amount) => 'N${amount.round()}';
    expect(saleLineSettlementNotes(line, money), ['Cancelled']);
    line.serviceSettlement =
        settlement(
          invoice,
          line,
          paid: 5000,
          returned: 1000,
          choice: SettlementChoice.refund,
        ).toJson();
    expect(saleLineSettlementNotes(line, money), [
      'Cancelled - N1000 refunded, N1500 kept',
    ]);
    line.serviceStatus = 'booked';
    expect(saleLineSettlementNotes(line, money), isEmpty);
  });
}
