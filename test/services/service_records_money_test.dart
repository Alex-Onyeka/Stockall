import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/pages/report/services_report_/services_report_logic.dart';

import 'service_records_env.dart';

// The money on a booking agrees with its receipts: refunds, cancelling,
// deleting a payment, two devices taking payments, and the reports.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpServiceRecords);
  setUp(resetServiceRecords);

  Future<String> booked({double paid = 0}) async {
    final record = newRecord();
    final result = await records.createServiceRecordWithPayment(
      record: record,
      payments: paid > 0 ? cash(paid) : const [],
    );
    expect(result.isOk, isTrue, reason: result.error);
    return record.uuid;
  }

  double net(Iterable<TempMainReceipt> receipts) =>
      receipts.fold(0, (sum, r) => sum + r.getTotalRevenue());

  group('a refund', () {
    test('nets to zero in sales', () async {
      final uuid = await booked(paid: 5000);
      final result = await records.cancelServiceRecord(
        record: stored(uuid),
        reason: 'Ill',
        refundPayments: cash(5000),
      );
      expect(result.isOk, isTrue);
      final refund = result.receipt!;
      expect(refund.cashAlt, -5000);
      expect(refund.paymentEntries!.single.amount, -5000);
      expect(refund.paymentMethod, 'Cash');
      expect(refund.isServiceRecordRefund, isTrue);
      expect(net(receiptsOf(uuid)), 0);
      expect(stored(uuid).paid, 0);
    });

    test('in part leaves what was kept', () async {
      final uuid = await booked(paid: 5000);
      await records.cancelServiceRecord(
        record: stored(uuid),
        refundPayments: cash(3000),
      );
      expect(net(receiptsOf(uuid)), 2000);
      expect(stored(uuid).paid, 2000);
    });

    test('is never counted as a sale', () async {
      final uuid = await booked(paid: 5000);
      await records.cancelServiceRecord(
        record: stored(uuid),
        refundPayments: cash(5000),
      );
      expect(receiptsOf(uuid).where(countsAsSale), hasLength(1));
    });
  });

  test('money held on a cancelled booking can be refunded later', () async {
    final uuid = await booked(paid: 5000);
    await records.cancelServiceRecord(record: stored(uuid));
    expect(stored(uuid).paid, 5000);
    final tooMuch = await records.refundServiceRecord(
      record: stored(uuid),
      payments: cash(6000),
    );
    expect(tooMuch.isOk, isFalse);
    await records.refundServiceRecord(
      record: stored(uuid),
      payments: cash(5000),
    );
    expect(stored(uuid).paid, 0);
    expect(net(receiptsOf(uuid)), 0);
  });

  group('deleting a receipt', () {
    test('of a payment takes it off the amount paid', () async {
      final uuid = await booked(paid: 2000);
      await records.addPaymentWithOrders(
        record: stored(uuid),
        entries: cash(3000),
      );
      expect(stored(uuid).paid, 5000);
      final second = receiptsOf(
        uuid,
      ).firstWhere((r) => r.getTotalRevenue() == 3000);
      expect(await records.deleteServiceReceipt(second), 1);
      expect(stored(uuid).paid, 2000);
      expect(receiptsOf(uuid), hasLength(1));
    });

    test('of a payment is blocked while it was refunded', () async {
      final uuid = await booked(paid: 5000);
      await records.cancelServiceRecord(
        record: stored(uuid),
        refundPayments: cash(5000),
      );
      final payment = receiptsOf(uuid).firstWhere(countsAsSale);
      expect(records.deleteBlockedReason(payment), contains('Delete the refund'));
      expect(await records.deleteServiceReceipt(payment), 0);
    });

    test('of a refund puts the money back', () async {
      final uuid = await booked(paid: 5000);
      await records.cancelServiceRecord(
        record: stored(uuid),
        refundPayments: cash(5000),
      );
      final refund = receiptsOf(
        uuid,
      ).firstWhere((r) => r.isServiceRecordRefund);
      expect(await records.deleteServiceReceipt(refund), 1);
      expect(stored(uuid).paid, 5000);
    });
  });

  test('two devices taking payments end with both', () async {
    final uuid = await booked(paid: 2000);
    // Another device took 1,500 meanwhile.
    final other = buildServiceRecordPaymentReceipt(
      uuid: 'other-device',
      record: stored(uuid),
      payments: cash(1500),
      createdAt: DateTime.now(),
    );
    server.table('receipts')['other-device'] = other.toJson();
    expect(records.recordsWithQueuedReceipts(), contains(uuid));
    goOnline();
    expect(await records.repairAmountPaid([uuid]), 1);
    expect(stored(uuid).paid, 3500);
    // Its receipt shows on the booking here too.
    expect(records.paymentReceiptsForRecord(uuid), hasLength(2));
    expect(await records.repairAmountPaid([uuid]), 0);
  });

  test('refunds saved positive by an older version still count as refunds', () {
    final refund = buildServiceRecordRefundReceipt(
      uuid: 'old-refund',
      record: newRecord(),
      payments: cash(1000),
      createdAt: DateTime.now(),
    );
    refund.cashAlt = 1000;
    expect(serviceReceiptNet(refund), -1000);
  });

  group('setting the Cancelled status', () {
    test('is refused while money is held', () async {
      final uuid = await booked(paid: 5000);
      final result = await records.updateServiceStatus(
        stored(uuid),
        'cancelled',
      );
      expect(result.isOk, isFalse);
      expect(stored(uuid).isCancelled, isFalse);
    });

    test('cancels an unpaid booking', () async {
      final uuid = await booked();
      final result = await records.updateServiceStatus(
        stored(uuid),
        'cancelled',
      );
      expect(result.isOk, isTrue);
      expect(stored(uuid).cancelledAt, isNotNull);
    });
  });

  group('service reports', () {
    ServiceReportTotals totals() => ServicesReportBuilder.computeTotals(
      ServicesReportBuilder.buildRows(
        records: records.recordsMain,
        servicesByUuid: const {},
        moneyOf:
            (r) => serviceRecordMoneyOf(
              record: r,
              receipts: MainReceiptFunc().getReceipts(),
              invoices: const [],
            ),
        itemsCountOf: (_) => 0,
        categoryNames: const {},
        departmentNames: const {},
      ),
    );

    test('count the money kept on a cancelled booking', () async {
      final uuid = await booked(paid: 5000);
      await records.cancelServiceRecord(
        record: stored(uuid),
        refundPayments: cash(3000),
      );
      expect(totals().totalRevenue, 2000);
      expect(totals().totalPaid, 2000);
      expect(totals().unpaidBalance, 0);
    });

    test('count nothing for one refunded in full', () async {
      final uuid = await booked(paid: 5000);
      await records.cancelServiceRecord(
        record: stored(uuid),
        refundPayments: cash(5000),
      );
      expect(totals().totalRevenue, 0);
      expect(totals().totalPaid, 0);
      expect(totals().unpaidBalance, 0);
    });
  });
}
