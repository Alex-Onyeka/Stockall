import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/pages/report/components/report_group_by.dart';
import 'package:stockall/pages/report/general_report/class/general_report_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_main/class/receipts_report_main_logic.dart';
import 'package:stockall/pages/report/sales_report_/receipts_report_summary/class/receipts_report_summary_logic.dart';

import 'customer_report_fixtures.dart';
import 'staff_report_fixtures.dart';

// How booking payments (type 4) and refunds (type 5) read in
// the receipt consumers: the receipts report and summary, the staff,
// customer and general reports, and the sale counts.

final DateTime day = DateTime(2026, 10, 17, 12);

BookingRecord booking({double paid = 0}) => BookingRecord(
  uuid: '61112222-3333-4444-5555-666677778888',
  shopId: 1,
  roomUuid: 'room-1',
  roomName: 'Room 101',
  customerName: 'Bola',
  customerUuid: 'cust-1',
  start: DateTime(2026, 10, 17, 12),
  end: DateTime(2026, 10, 19, 12),
  bookingType: BookingType.fullTime,
  billedHours: 48,
  subtotal: 100000,
  amount: 100000,
  createdAt: DateTime(2026, 10, 16),
  amountPaid: paid,
);

TempMainReceipt payment({
  String uuid = '71112222-3333-4444-5555-666677778888',
  List<PaymentEntry>? entries,
}) => buildBookingPaymentReceipt(
  booking: booking(),
  entries:
      entries ?? [PaymentEntry(method: PaymentMethods.cash, amount: 40000)],
  uuid: uuid,
  createdAt: day,
  staffId: 'staff-a',
  staffName: 'Ada',
);

TempMainReceipt refund({
  String uuid = '81112222-3333-4444-5555-666677778888',
  String method = PaymentMethods.cash,
  double amount = 15000,
}) => buildBookingRefundReceipt(
  booking: booking(paid: 40000),
  amount: amount,
  method: method,
  uuid: uuid,
  createdAt: day,
  staffId: 'staff-a',
  staffName: 'Ada',
);

TempMainReceipt sale() =>
    testReceipt(uuid: '91112222-3333-4444-5555-666677778888', cash: 5000);

ReceiptsReportRow rowOf(TempMainReceipt r) =>
    ReceiptsReportRowBuilder.build(receipt: r, legacyLines: const {});

List<ReceiptsReportRow> rowsOf(List<TempMainReceipt> receipts) =>
    ReceiptsReportRowBuilder.buildAll(receipts: receipts, legacySales: const []);

void main() {
  group('receipts report row', () {
    test('type 4 is Booking Payment, type 5 Booking Refund', () {
      expect(rowOf(payment()).type, ReceiptType.bookingPayment);
      expect(rowOf(refund()).type, ReceiptType.bookingRefund);
      expect(ReceiptType.bookingPayment.label, 'Booking Payment');
      expect(ReceiptType.bookingRefund.label, 'Booking Refund');
    });

    test('revenue: the payment, and the refund negative', () {
      expect(rowOf(payment()).revenue, 40000);
      expect(rowOf(refund()).revenue, -15000);
    });

    test('subtotal, discount and VAT hidden; balance only on a payment', () {
      final p = rowOf(payment());
      expect(p.hidesDocumentTotals, isTrue);
      expect([p.subtotal, p.discount, p.vat], [null, null, null]);
      expect(p.balance, 60000);
      final r = rowOf(refund());
      expect(r.hidesDocumentTotals, isTrue);
      expect(r.balance, isNull);
    });

    test('no items; a room has no item cost, so profit is the amount', () {
      final p = rowOf(payment());
      expect(p.items, isNull);
      expect(p.lineSource, ReceiptLineSource.none);
      expect(p.profit, 40000);
      expect(p.margin, 100);
      expect(p.costMissing, isFalse);
      final r = rowOf(refund());
      expect(r.profit, -15000);
      expect(r.margin, isNull);
    });

    test('a refund is listed but not counted as a receipt', () {
      expect(rowOf(payment()).countsAsReceipt, isTrue);
      expect(rowOf(refund()).countsAsReceipt, isFalse);
      expect(rowOf(sale()).countsAsReceipt, isTrue);
    });
  });

  group('channel', () {
    ReceiptChannel channelOf(TempMainReceipt r) =>
        ReceiptsReportClassifier.channel(r);

    test('payments by cash, bank, custom bank, account and split', () {
      expect(channelOf(payment()), ReceiptChannel.cash);
      expect(
        channelOf(
          payment(entries: [PaymentEntry(method: 'Bank', amount: 40000)]),
        ),
        ReceiptChannel.bank,
      );
      expect(
        channelOf(
          payment(entries: [PaymentEntry(method: 'GTBank', amount: 40000)]),
        ),
        ReceiptChannel.bank,
      );
      expect(
        channelOf(
          payment(
            entries: [
              PaymentEntry(method: PaymentMethods.account, amount: 40000),
            ],
          ),
        ),
        ReceiptChannel.customerAccount,
      );
      expect(
        channelOf(
          payment(
            entries: [
              PaymentEntry(method: PaymentMethods.cash, amount: 20000),
              PaymentEntry(method: 'GTBank', amount: 20000),
            ],
          ),
        ),
        ReceiptChannel.split,
      );
    });

    test('refunds (negative amounts) use the refund method', () {
      expect(channelOf(refund()), ReceiptChannel.cash);
      expect(channelOf(refund(method: 'GTBank')), ReceiptChannel.bank);
      expect(
        channelOf(refund(method: PaymentMethods.account)),
        ReceiptChannel.customerAccount,
      );
    });

    test('the channel label keeps the custom bank name', () {
      expect(rowOf(refund(method: 'GTBank')).channelLabel, 'GTBank');
    });

    test('the type and channel filters match booking rows', () {
      final rows = rowsOf([sale(), payment(), refund(method: 'GTBank')]);
      List<String> ids(ReceiptsReportFilters f) => [
        for (final r in ReceiptsReportQuery.filterAndSort(
          rows: rows,
          period: const ReceiptsReportPeriod.allTime(),
          filters: f,
          sortField: ReceiptsSortField.createdAt,
          ascending: false,
          departmentsEnabled: false,
          subStaffEnabled: false,
          profitVisible: true,
        ))
          r.type.label,
      ];
      expect(ids(ReceiptsReportFilters(type: ReceiptType.bookingRefund)), [
        'Booking Refund',
      ]);
      expect(ids(ReceiptsReportFilters(channel: ReceiptChannel.bank)), [
        'Booking Refund',
      ]);
    });
  });

  group('table totals and grouping', () {
    final rows = rowsOf([sale(), payment(), refund()]);

    test('revenue nets the refund; every receipt is a row', () {
      final page = ReceiptsReportQuery.paginate(rows, 1);
      expect(page.totalCount, 3);
      expect(page.totalRevenue, 5000 + 40000 - 15000);
    });

    test('group counts leave the refund out, revenue nets it', () {
      final groups = ReceiptsGrouping.build(rows, ReportGroupBy.channel);
      final cash = groups.singleWhere((g) => g.key == 'cash');
      expect(cash.count, 2);
      expect(cash.revenue, 30000);
    });
  });

  group('receipts summary', () {
    test('booking types listed only when there is one', () {
      final types =
          ReceiptsSummaryBuilder.types(
            rowsOf([sale()]),
          ).map((t) => t.type).toList();
      expect(types, [
        ReceiptType.sales,
        ReceiptType.invoicePayment,
        ReceiptType.orderDelivery,
      ]);

      final withBookings = ReceiptsSummaryBuilder.types(
        rowsOf([sale(), payment(), refund()]),
      );
      final refunds = withBookings.singleWhere(
        (t) => t.type == ReceiptType.bookingRefund,
      );
      expect(refunds.receiptCount, 1);
      expect(refunds.value, -15000);
      expect(
        withBookings.map((t) => t.type),
        contains(ReceiptType.bookingPayment),
      );
    });

    test('stats: counted by type, revenue and collected cash net', () {
      final s = ReceiptsSummaryBuilder.stats(
        rowsOf([sale(), payment(), refund()]),
      );
      expect(s.totalReceipts, 3);
      expect(s.typeCount(ReceiptType.bookingPayment), 1);
      expect(s.typeCount(ReceiptType.bookingRefund), 1);
      expect(s.totalRevenue, 30000);
      expect(s.collectedCash, 30000);
      // Average Receipt Value is per Sales receipt.
      expect(s.salesCount, 1);
    });

    test('staff groups count the payment, not the refund', () {
      final staff = ReceiptsSummaryBuilder.staff(
        rowsOf([payment(), refund()]),
      );
      expect(staff.single.receiptCount, 1);
      expect(staff.single.revenue, 25000);
    });

    test('activity chart buckets', () {
      final points = ReceiptsTrendBuilder.build(
        rows: rowsOf([sale(), payment(), refund()]),
        period: ReceiptsReportPeriod.day(DateTime(2026, 10, 17)),
      );
      final p = points.singleWhere((p) => p.receiptCount > 0);
      expect(p.sales, 1);
      expect(p.bookingPayments, 1);
      expect(p.bookingRefunds, 1);
      expect(p.receiptCount, 3);
    });
  });

  group('staff, customer and general reports', () {
    test('customer report: the refund nets revenue, not the count', () {
      final row = rowFor(
        buildBase(receipts: [sale(), payment(), refund()]),
        'cust-1',
      );
      expect(row.receiptCount, 2);
      expect(row.revenue, 30000);
      // Booking payments are not item purchases.
      expect(row.salesReceiptCount, 1);
    });

    test('staff report: the refund nets sales, not the count', () {
      final row = staffRowFor(
        buildStaffBase(receipts: [sale(), payment(), refund()]),
        'staff-a',
      );
      expect(row.receiptCount, 2);
      expect(row.receiptSales, 30000);
    });

    test('general report: revenue and profit include room income', () {
      final f = GeneralReportFigures.build(
        receiptRows: rowsOf([payment(), refund()]),
        purchaseRows: const [],
        expenses: const [],
        period: const ReceiptsReportPeriod.allTime(),
        profitVisible: true,
      );
      expect(f.receiptCount, 1);
      expect(f.totalRevenue, 25000);
      expect(f.grossProfit, 25000);
      expect(f.noItemDataCount, 0);
    });
  });

  group('sale counts (dashboards and sales pages)', () {
    test('countsAsSale skips booking refunds only', () {
      final receipts = [sale(), payment(), refund()];
      expect(receipts.where(countsAsSale).length, 2);
      expect(refund().isBookingRefund, isTrue);
      expect(payment().isBookingRefund, isFalse);
    });
  });
}
