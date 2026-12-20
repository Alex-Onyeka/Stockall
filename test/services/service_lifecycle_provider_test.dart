import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/pages/services/add_service/components/service_draft.dart';
import 'package:stockall/providers/services_provider.dart';

import 'service_records_env.dart';

// Starting, ending, missing, reopening and moving a saved booking.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpServiceRecords);

  setUp(() async {
    await resetServiceRecords();
    final service = newService()
      ..allowedStatuses = defaultNewServiceStatuses();
    await ServicesFunc().insertAllServices(1, [service]);
    await ServicesProvider().loadServicesOffline(1);
  });

  final now = DateTime.now();
  DateTime inMinutes(int minutes) => now.add(Duration(minutes: minutes));

  Future<ServiceRecord> saved(ServiceRecord record, {double paid = 0}) async {
    final result = await records.createServiceRecordWithPayment(
      record: record,
      payments: paid > 0 ? cash(paid) : const [],
    );
    expect(result.error, isNull);
    return result.record!;
  }

  test('a walk-in with no end saves when the service is booked later', () async {
    await saved(newRecord(start: inMinutes(60 * 24)));
    final walkIn = newRecord(start: DateTime.now()).copyWith(clearEnd: true);
    await saved(walkIn);
    expect(records.recordsMain, hasLength(2));
  });

  test('starting early moves it to now, unless the time is taken', () async {
    final booked = await saved(newRecord(start: inMinutes(300)));
    final result = await records.startServiceRecord(booked);
    expect(result.isOk, isTrue);
    final started = stored(booked.uuid);
    expect(started.startedAt, isNotNull);
    expect(started.start, started.startedAt);
    expect(
      started.end!.difference(started.start),
      const Duration(hours: 1),
    );
    expect(started.serviceStatus, 'in_progress');

    final later = await saved(newRecord(start: inMinutes(500)));
    final clash = await records.startServiceRecord(later);
    expect(clash.conflicts.single.uuid, booked.uuid);
    expect(stored(later.uuid).startedAt, isNull);

    final forced = await records.startServiceRecord(later, force: true);
    expect(forced.isOk, isTrue);
  });

  test('a booking ahead can be neither ended nor completed', () async {
    final booked = await saved(newRecord(start: inMinutes(120)));
    expect((await records.endServiceRecord(booked)).isOk, isFalse);
    expect(
      (await records.updateServiceStatus(booked, 'completed')).isOk,
      isFalse,
    );
    expect(stored(booked.uuid).endedAt, isNull);
  });

  test('ending late leaves the next booking free to edit', () async {
    final first = await saved(
      newRecord(start: inMinutes(-90), end: inMinutes(-30)),
    );
    final next = await saved(
      newRecord(start: inMinutes(-30), end: inMinutes(30)),
    );
    expect((await records.endServiceRecord(first)).isOk, isTrue);
    final edited = await records.editServiceRecord(
      next.copyWith(end: inMinutes(40)),
    );
    expect(edited.error, isNull);
  });

  test('a completed booking can be opened again', () async {
    final booked = await saved(
      newRecord(start: inMinutes(-10), end: inMinutes(50)),
    );
    await records.updateServiceStatus(booked, 'completed');
    final done = stored(booked.uuid);
    expect(done.endedAt, isNotNull);

    final reopened = await records.reopenServiceRecord(done);
    expect(reopened.isOk, isTrue);
    expect(stored(booked.uuid).endedAt, isNull);
    expect(stored(booked.uuid).serviceStatus, 'booked');
  });

  test('undoing a cancellation asks when the time was given away', () async {
    final first = await saved(newRecord(start: inMinutes(100)));
    await records.cancelServiceRecord(record: first);
    final cancelled = stored(first.uuid);
    await saved(newRecord(start: inMinutes(100)));

    final clash = await records.reopenServiceRecord(cancelled);
    expect(clash.conflicts, hasLength(1));
    expect(stored(first.uuid).isCancelled, isTrue);

    final forced = await records.reopenServiceRecord(cancelled, force: true);
    expect(forced.isOk, isTrue);
    expect(stored(first.uuid).isCancelled, isFalse);
  });

  group('a no-show', () {
    test('is refused before its start', () async {
      final booked = await saved(newRecord(start: inMinutes(30)));
      expect((await records.markNoShow(record: booked)).isOk, isFalse);
    });

    test('keeps the deposit, which counts as what it is worth', () async {
      final booked = await saved(
        newRecord(start: inMinutes(-20), end: inMinutes(40)),
        paid: 2000,
      );
      expect((await records.markNoShow(record: booked)).isOk, isTrue);
      final missed = stored(booked.uuid);
      expect(serviceRecordStateOf(missed), ServiceRecordState.noShow);
      expect(records.moneyOf(missed).total, 2000);
      expect(records.moneyOf(missed).owed, 0);
      expect(receiptsOf(booked.uuid), hasLength(1));

      final payment = await records.addPaymentWithOrders(
        record: missed,
        entries: cash(1000),
      );
      expect(payment.isOk, isFalse);
    });

    test('can refund the deposit, now or later', () async {
      final booked = await saved(
        newRecord(start: inMinutes(-20), end: inMinutes(40)),
        paid: 2000,
      );
      await records.markNoShow(record: booked, refundPayments: cash(1500));
      expect(stored(booked.uuid).paid, 500);
      final rest = await records.refundServiceRecord(
        record: stored(booked.uuid),
        payments: cash(500),
      );
      expect(rest.isOk, isTrue);
      expect(stored(booked.uuid).paid, 0);
    });
  });

  group('editing', () {
    test('a note never fails on a clash already there', () async {
      final first = await saved(newRecord(start: inMinutes(60)));
      final second = await saved(newRecord(start: inMinutes(200)));
      // Both at the same time, as two devices can leave them.
      await records.editServiceRecord(first);
      second.start = first.start;
      second.end = first.end;
      final result = await records.editServiceRecord(
        second.copyWith(comment: 'Fade'),
      );
      expect(result.error, isNull);
    });

    test('moving to a taken time is refused', () async {
      final first = await saved(newRecord(start: inMinutes(60)));
      final second = await saved(newRecord(start: inMinutes(200)));
      final result = await records.editServiceRecord(
        second.copyWith(start: first.start, end: first.end),
      );
      expect(result.conflicts.single.uuid, first.uuid);
    });

    test('moving a started booking ahead undoes its start', () async {
      final booked = await saved(
        newRecord(start: inMinutes(-5), end: inMinutes(55)),
      );
      await records.startServiceRecord(booked);
      final started = stored(booked.uuid);
      final moved = await records.editServiceRecord(
        started.copyWith(start: inMinutes(300), end: inMinutes(360)),
      );
      expect(moved.isOk, isTrue);
      expect(stored(booked.uuid).startedAt, isNull);
      expect(stored(booked.uuid).serviceStatus, 'booked');
    });

    test('a finished booking has to be reopened before it moves', () async {
      final booked = await saved(
        newRecord(start: inMinutes(-30), end: inMinutes(30)),
      );
      await records.endServiceRecord(booked);
      final result = await records.editServiceRecord(
        stored(
          booked.uuid,
        ).copyWith(start: inMinutes(300), end: inMinutes(360)),
      );
      expect(result.isOk, isFalse);
      expect(result.error, contains('Reopen'));
    });

    test('completing in the form ends it', () async {
      final booked = await saved(
        newRecord(start: inMinutes(-30), end: inMinutes(30)),
      );
      await records.editServiceRecord(
        booked.copyWith(serviceStatus: 'completed'),
      );
      expect(stored(booked.uuid).endedAt, isNotNull);
    });
  });

  test('recording one already done ends it at its planned end', () async {
    final past = newRecord(
      start: inMinutes(-120),
      end: inMinutes(-60),
    ).copyWith(serviceStatus: 'completed');
    final record = await saved(past);
    expect(record.endedAt, record.end);

    final ahead = await records.createServiceRecordWithPayment(
      record: newRecord(
        start: inMinutes(120),
      ).copyWith(serviceStatus: 'completed'),
    );
    expect(ahead.isOk, isFalse);
  });
}
