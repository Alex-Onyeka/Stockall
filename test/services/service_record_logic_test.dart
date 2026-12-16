import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';

ServiceRecord _makeRecord({
  String uuid = 'rec-1',
  String serviceUuid = 'svc-1',
  required DateTime start,
  DateTime? end,
  DateTime? endedAt,
  double amount = 5000,
  double amountPaid = 0,
  String? serviceStatus,
  DateTime? cancelledAt,
}) {
  return ServiceRecord(
    uuid: uuid,
    shopId: 1,
    serviceUuid: serviceUuid,
    serviceName: 'Haircut',
    start: start,
    end: end,
    endedAt: endedAt,
    subtotal: amount,
    amount: amount,
    amountPaid: amountPaid,
    serviceStatus: serviceStatus,
    cancelledAt: cancelledAt,
    createdAt: start,
  );
}

ServiceModel _makeService({
  String uuid = 'svc-1',
  String status = 'available',
}) {
  final now = DateTime(2026, 12, 14, 9, 0);
  return ServiceModel(
    uuid: uuid,
    shopId: 1,
    name: 'Haircut',
    price: 5000,
    status: status,
    isActive: status == 'available',
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('ServiceRecord scheduling & no-overlap rules', () {
    final t10 = DateTime(2026, 12, 14, 10, 0);
    final t11 = DateTime(2026, 12, 14, 11, 0);
    final t12 = DateTime(2026, 12, 14, 12, 0);
    final t13 = DateTime(2026, 12, 14, 13, 0);

    test('blocks overlapping bounded intervals', () {
      final existing = _makeRecord(uuid: 'a', start: t10, end: t12);
      final conflicts = serviceRecordConflicts(
        serviceUuid: 'svc-1',
        start: t11,
        end: t13,
        records: [existing],
      );
      expect(conflicts.length, 1);
    });

    test('allows adjacent back-to-back intervals (end == next start)', () {
      final existing = _makeRecord(uuid: 'a', start: t10, end: t12);
      final conflicts = serviceRecordConflicts(
        serviceUuid: 'svc-1',
        start: t12,
        end: t13,
        records: [existing],
      );
      expect(conflicts, isEmpty);
    });

    test('open-ended record blocks 1 hour, or up to now while it runs', () {
      final openEnded = _makeRecord(uuid: 'a', start: t10, end: null);
      List<ServiceRecord> conflictsAt(DateTime now, {DateTime? from}) =>
          serviceRecordConflicts(
            serviceUuid: 'svc-1',
            start: from ?? t11,
            end: t13,
            records: [openEnded],
            now: now,
          );

      // Just begun: only 10:00-11:00 is taken.
      expect(conflictsAt(t10), isEmpty);
      expect(
        conflictsAt(t10, from: t10.add(const Duration(minutes: 30))),
        hasLength(1),
      );

      // Still running at 12:00: 10:00-12:00 is taken, later is free.
      expect(conflictsAt(t12), hasLength(1));
      expect(conflictsAt(t12, from: t12), isEmpty);
    });

    test('manually ending before scheduled end frees up the remaining slot', () {
      final earlyEnded = _makeRecord(
        uuid: 'a',
        start: t10,
        end: t13,
        endedAt: t11,
      );
      final conflicts = serviceRecordConflicts(
        serviceUuid: 'svc-1',
        start: t11,
        end: t12,
        records: [earlyEnded],
      );
      expect(conflicts, isEmpty);
    });

    test('cancelled record never blocks a slot', () {
      final cancelled = _makeRecord(
        uuid: 'a',
        start: t10,
        end: t12,
        cancelledAt: t10,
        serviceStatus: 'cancelled',
      );
      final conflicts = serviceRecordConflicts(
        serviceUuid: 'svc-1',
        start: t10,
        end: t12,
        records: [cancelled],
      );
      expect(conflicts, isEmpty);
    });

    test('live status reflects available, inUse, and unavailable', () {
      final svc = _makeService();
      final activeRec = _makeRecord(uuid: 'a', start: t10, end: t12);

      expect(
        serviceLiveStatusAt(service: svc, records: [activeRec], at: t11),
        ServiceLiveStatus.inUse,
      );
      expect(
        serviceLiveStatusAt(service: svc, records: [activeRec], at: t12),
        ServiceLiveStatus.available,
      );

      final unavail = _makeService(status: ServiceStatus.unavailable.value);
      expect(
        serviceLiveStatusAt(service: unavail, records: [activeRec], at: t11),
        ServiceLiveStatus.unavailable,
      );
    });
  });

  group('ServiceRecord pricing & combined billing', () {
    test('calculates percentage and fixed discounts accurately', () {
      final pct = priceServiceRecord(
        unitPrice: 2000,
        quantity: 3,
        discount: 10,
        discountType: ServiceRecordDiscountType.percentage,
      );
      expect(pct.subtotal, 6000);
      expect(pct.discountAmount, 600);
      expect(pct.amount, 5400);

      final fixed = priceServiceRecord(
        unitPrice: 2000,
        quantity: 2,
        discount: 500,
        discountType: ServiceRecordDiscountType.fixed,
      );
      expect(fixed.subtotal, 4000);
      expect(fixed.discountAmount, 500);
      expect(fixed.amount, 3500);
    });

    test('combines service charge, Pay Now receipts, and Add to Record invoices', () {
      final now = DateTime(2026, 12, 14, 10, 0);
      final rec = _makeRecord(
        uuid: 'rec-1',
        start: now,
        amount: 5000,
        amountPaid: 2000,
      );

      final paidItemReceipt = TempMainReceipt(
        uuid: 'r-item-1',
        createdAt: now,
        shopId: 1,
        staffId: 'u1',
        staffName: 'Staff',
        paymentMethod: 'Cash',
        bank: 0,
        cashAlt: 1500,
        departmentName: null,
        departmentUuidNew: null,
        cartName: null,
        subStaffName: null,
        comment: null,
        customerAccount: 0,
        isInvoice: false,
        salesTypeIndex: 1,
        serviceRecordUuid: 'rec-1',
      );

      final unpaidItemInvoice = TempInvoice(
        uuid: 'inv-item-1',
        createdAt: now,
        shopId: 1,
        staffId: 'u1',
        staffName: 'Staff',
        paymentMethod: 'Cash',
        bank: 0,
        cashAlt: 3000,
        departmentName: null,
        departmentUuidNew: null,
        cartName: null,
        subStaffName: null,
        comment: null,
        serviceRecordUuid: 'rec-1',
      );

      final money = serviceRecordMoneyOf(
        record: rec,
        receipts: [paidItemReceipt],
        invoices: [unpaidItemInvoice],
      );

      expect(money.serviceAmount, 5000);
      expect(money.servicePaid, 2000);
      expect(money.itemsTotal, 4500);
      expect(money.itemsPaid, 1500);
      expect(money.invoicesOwed, 3000);
      expect(money.total, 9500);
      expect(money.paid, 3500);
      expect(money.owed, 6000);

      // Allocation pays the unpaid invoice first (3000), then 1000 to service
      final entries = serviceRecordOrderEntries(
        serviceRecordUuid: 'rec-1',
        receipts: [paidItemReceipt],
        invoices: [unpaidItemInvoice],
        orders: const [],
      );
      final alloc = allocateServiceRecordPayment(
        paymentAmount: 4000,
        entries: entries,
      );
      expect(alloc.invoicePayments['inv-item-1'], 3000);
      expect(alloc.servicePayment, 1000);
    });
  });
}
