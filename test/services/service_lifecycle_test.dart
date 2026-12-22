import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';

// The rules of a service booking's life, with fixed times: what it holds,
// and how starting, ending, missing and reopening it change that.

// [hour]:[minute] on 10 March 2026, or [day] days after it.
DateTime _at(int hour, [int minute = 0, int day = 0]) =>
    DateTime(2026, 3, 10 + day, hour, minute);

ServiceRecord _booking(
  DateTime start, {
  DateTime? end,
  String uuid = 'a',
  String service = 'svc-hair',
  String? attendant,
  String? myself,
  int? buffer,
  DateTime? endedAt,
  DateTime? startedAt,
  DateTime? noShowAt,
  DateTime? cancelledAt,
  String? status,
  double paid = 0,
}) => ServiceRecord(
  uuid: uuid,
  shopId: 1,
  serviceUuid: service,
  serviceName: 'Haircut',
  start: start,
  end: end,
  subtotal: 5000,
  amount: 5000,
  amountPaid: paid,
  createdAt: start,
  attendantUuid: attendant,
  attendantUserId: myself,
  bufferMinutes: buffer,
  endedAt: endedAt,
  startedAt: startedAt,
  noShowAt: noShowAt,
  cancelledAt: cancelledAt,
  serviceStatus: status,
);

bool _clash(ServiceRecord a, ServiceRecord b, {DateTime? now}) =>
    serviceRecordClashes(a, [b], now: now ?? _at(6)).isNotEmpty;

void main() {
  group('the time a booking holds', () {
    test('goes past midnight', () {
      final late = _booking(_at(23), end: _at(1, 0, 1));
      final next = _booking(_at(0, 30, 1), end: _at(2, 0, 1), uuid: 'b');
      final after = _booking(_at(1, 0, 1), end: _at(2, 0, 1), uuid: 'b');
      expect(_clash(next, late), isTrue);
      expect(_clash(after, late), isFalse);
    });

    test('includes the gap after it', () {
      final first = _booking(_at(10), end: _at(11), buffer: 10);
      expect(
        _clash(_booking(_at(11), end: _at(12), uuid: 'b'), first),
        isTrue,
      );
      expect(
        _clash(_booking(_at(11, 10), end: _at(12), uuid: 'b'), first),
        isFalse,
      );
      // The gap of the booking being made counts too.
      expect(
        _clash(
          _booking(_at(9), end: _at(10), uuid: 'b', buffer: 15),
          _booking(_at(10), end: _at(11)),
        ),
        isTrue,
      );
    });

    test('ends when it was ended early', () {
      final early = _booking(_at(10), end: _at(12), endedAt: _at(11));
      expect(
        _clash(_booking(_at(11), end: _at(12), uuid: 'b'), early),
        isFalse,
      );
    });

    test('stops at its planned end when it was ended late', () {
      final late = _booking(_at(10), end: _at(11), endedAt: _at(11, 30));
      final next = _booking(_at(11), end: _at(12), uuid: 'b');
      expect(_clash(next, late), isFalse);
      expect(_clash(late, next), isFalse);
    });

    test('is nothing for a cancelled booking or a no-show', () {
      final wanted = _booking(_at(10), end: _at(11), uuid: 'b');
      expect(
        _clash(
          wanted,
          _booking(_at(10), end: _at(11), cancelledAt: _at(9)),
        ),
        isFalse,
      );
      expect(
        _clash(
          wanted,
          _booking(_at(10), end: _at(11), noShowAt: _at(10, 20)),
        ),
        isFalse,
      );
    });

    test('an open-ended booking occupies staff until manually ended', () {
      final running = _booking(_at(8));
      final laterToday = _booking(_at(12), uuid: 'b');
      final tomorrow = _booking(_at(10, 0, 1), end: _at(11, 0, 1), uuid: 'c');
      // Still clashes hours later and the next day while not manually ended.
      expect(_clash(laterToday, running, now: _at(12)), isTrue);
      expect(_clash(tomorrow, running, now: _at(9)), isTrue);
      // Once manually ended, subsequent slots are free.
      final ended = running.copyWith(endedAt: _at(10));
      expect(_clash(laterToday, ended, now: _at(12)), isFalse);
      expect(_clash(tomorrow, ended, now: _at(12)), isFalse);
    });
  });

  group('who a booking takes', () {
    final ten = _at(10);
    final eleven = _at(11);

    test('an attendant, in every service', () {
      final hair = _booking(ten, end: eleven, attendant: 'ada');
      final nails = _booking(
        ten,
        end: eleven,
        uuid: 'b',
        service: 'svc-nails',
        attendant: 'ada',
      );
      expect(_clash(nails, hair), isTrue);
    });

    test('not the other attendants of the service', () {
      final ada = _booking(ten, end: eleven, attendant: 'ada');
      final bola = _booking(ten, end: eleven, uuid: 'b', attendant: 'bola');
      final myself = _booking(ten, end: eleven, uuid: 'c', myself: 'user-1');
      expect(_clash(bola, ada), isFalse);
      expect(_clash(myself, ada), isFalse);
    });

    test('"Myself", wherever the same person picked it', () {
      final hair = _booking(ten, end: eleven, myself: 'user-1');
      ServiceRecord nailsBy(String user) => _booking(
        ten,
        end: eleven,
        uuid: 'b',
        service: 'svc-nails',
        myself: user,
      );
      expect(_clash(nailsBy('user-1'), hair), isTrue);
      expect(_clash(nailsBy('user-2'), hair), isFalse);
    });

    test('multiple attendants on one booking block each of them', () {
      final pair = _booking(ten, end: eleven, attendant: 'ada,bola');
      final ada = _booking(ten, end: eleven, uuid: 'b', attendant: 'ada');
      final bola = _booking(ten, end: eleven, uuid: 'c', attendant: 'bola');
      final chi = _booking(ten, end: eleven, uuid: 'd', attendant: 'chi');
      expect(_clash(ada, pair), isTrue);
      expect(_clash(bola, pair), isTrue);
      expect(_clash(chi, pair), isFalse);

      final withMe = _booking(
        ten,
        end: eleven,
        attendant: 'ada',
        myself: 'user-1',
      );
      expect(_clash(ada, withMe), isTrue);
      expect(
        _clash(_booking(ten, end: eleven, uuid: 'e', myself: 'user-1'), withMe),
        isTrue,
      );
      expect(_clash(bola, withMe), isFalse);
    });

    test('an unassigned booking only competes with other unassigned bookings on the same service', () {
      final none = _booking(ten, end: eleven);
      final none2 = _booking(ten, end: eleven, uuid: 'b2');
      final ada = _booking(ten, end: eleven, uuid: 'b', attendant: 'ada');
      final myself = _booking(ten, end: eleven, uuid: 'm', myself: 'user-1');
      final nails = _booking(
        ten,
        end: eleven,
        uuid: 'c',
        service: 'svc-nails',
      );
      expect(_clash(none2, none), isTrue);
      expect(_clash(ada, none), isFalse);
      expect(_clash(none, ada), isFalse);
      expect(_clash(myself, none), isFalse);
      expect(_clash(nails, none), isFalse);
    });
  });

  group('running over', () {
    final record = _booking(_at(10), end: _at(11));

    test('shows until it is ended, and its time is free', () {
      final now = _at(11, 5);
      expect(isServiceRecordRunningOver(record, now: now), isTrue);
      expect(serviceRecordStateLabel(record, now: now), 'Running Over');
      expect(
        serviceRecordStateOf(record, now: now),
        ServiceRecordState.active,
      );
      expect(
        _clash(
          _booking(_at(11, 5), end: _at(12), uuid: 'b'),
          record,
          now: now,
        ),
        isFalse,
      );
    });

    test('stops when ended, and 12 hours after its end', () {
      expect(
        isServiceRecordRunningOver(
          record.copyWith(endedAt: _at(11, 10)),
          now: _at(11, 20),
        ),
        isFalse,
      );
      expect(
        serviceRecordStateLabel(record, now: _at(23, 0)),
        'Ended',
      );
    });
  });

  group('starting', () {
    test('early moves the booking to now and keeps its length', () {
      final started = startedServiceRecord(
        _booking(_at(16), end: _at(17)),
        _at(10),
      );
      expect(started.start, _at(10));
      expect(started.end, _at(11));
      expect(started.startedAt, _at(10));
      expect(
        serviceRecordStateOf(started, now: _at(10)),
        ServiceRecordState.active,
      );
    });

    test('late keeps the booked time', () {
      final started = startedServiceRecord(
        _booking(_at(10), end: _at(11)),
        _at(10, 15),
      );
      expect(started.start, _at(10));
      expect(started.end, _at(11));
      expect(started.startedAt, _at(10, 15));
    });

    test('by status starts it, and Booked undoes that', () {
      final started = withServiceStatus(
        _booking(_at(10), end: _at(11), status: 'booked'),
        'in_progress',
        _at(10, 5),
      );
      expect(started.startedAt, _at(10, 5));
      final undone = withServiceStatus(started, 'booked', _at(10, 6));
      expect(undone.startedAt, isNull);
    });
  });

  group('ending', () {
    test('is refused before the booking starts', () {
      final ahead = _booking(_at(10), end: _at(11));
      expect(serviceRecordEndError(ahead, now: _at(9)), isNotNull);
      expect(serviceRecordEndError(ahead, now: _at(10)), isNull);
    });

    test('leaving Completed opens it again', () {
      final done = withServiceStatus(
        _booking(_at(10), end: _at(11), status: 'booked'),
        'completed',
        _at(10, 40),
      );
      expect(done.endedAt, _at(10, 40));
      final open = withServiceStatus(done, 'booked', _at(10, 45));
      expect(open.endedAt, isNull);
      expect(
        serviceRecordStateOf(open, now: _at(10, 45)),
        ServiceRecordState.active,
      );
    });
  });

  group('a no-show', () {
    final record = _booking(_at(10), end: _at(11));

    test('needs its start to have passed', () {
      expect(serviceRecordNoShowError(record, now: _at(9, 59)), isNotNull);
      expect(serviceRecordNoShowError(record, now: _at(10)), isNull);
    });

    test('is refused once started, ended or cancelled', () {
      final now = _at(10, 30);
      for (final other in [
        record.copyWith(startedAt: _at(10)),
        record.copyWith(endedAt: _at(10, 20)),
        record.copyWith(cancelledAt: _at(10, 20)),
        record.copyWith(noShowAt: _at(10, 20)),
      ]) {
        expect(serviceRecordNoShowError(other, now: now), isNotNull);
      }
    });

    test('is worth only what was kept', () {
      final money = serviceRecordMoneyOf(
        record: _booking(
          _at(10),
          end: _at(11),
          noShowAt: _at(10, 30),
          paid: 2000,
        ),
        receipts: const [],
        invoices: const [],
      );
      expect(money.total, 2000);
      expect(money.owed, 0);
    });
  });

  test('reopening clears how it was closed', () {
    final reopened = reopenedServiceRecord(
      _booking(
        _at(10),
        end: _at(11),
        status: 'cancelled',
        cancelledAt: _at(9),
      ),
      openStatus: 'booked',
      now: _at(9, 30),
    );
    expect(reopened.isCancelled, isFalse);
    expect(reopened.serviceStatus, 'booked');
    expect(
      serviceRecordStateOf(reopened, now: _at(9, 30)),
      ServiceRecordState.upcoming,
    );
  });

  group('how long a booking takes', () {
    ServiceModel service({String? unit, int? minutes}) {
      final model = ServiceModel(
        uuid: 'svc-hair',
        shopId: 1,
        name: 'Haircut',
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        durationMinutes: minutes,
      );
      model.applyPricingConfig(
        unit == null
            ? const ServicePricingConfig.fixed(price: 100)
            : ServicePricingConfig.unitBased(unitName: unit, unitPrice: 100),
      );
      return model;
    }

    test('comes from the service', () {
      expect(
        plannedServiceDuration(service(minutes: 45)),
        const Duration(minutes: 45),
      );
      expect(plannedServiceDuration(service()), isNull);
    });

    test('comes from the quantity when priced by time', () {
      expect(
        plannedServiceDuration(service(unit: 'Hour', minutes: 45), quantity: 2),
        const Duration(hours: 2),
      );
      // A kilometre isn't a time: the service's own duration is used.
      expect(
        plannedServiceDuration(service(unit: 'KM', minutes: 45), quantity: 2),
        const Duration(minutes: 45),
      );
    });

    test('is shown in hours and minutes', () {
      expect(serviceDurationLabel(45), '45 min');
      expect(serviceDurationLabel(60), '1 hr');
      expect(serviceDurationLabel(90), '1 hr 30 min');
    });
  });

  test('only a change of time, attendant or state needs a new check', () {
    final record = _booking(_at(10), end: _at(11), attendant: 'ada');
    expect(
      serviceRecordTimeChanged(record, record.copyWith(comment: 'Fade')),
      isFalse,
    );
    expect(
      serviceRecordTimeChanged(record, record.copyWith(end: _at(12))),
      isTrue,
    );
    expect(
      serviceRecordTimeChanged(record, record.copyWith(attendantUuid: 'bola')),
      isTrue,
    );
  });
}
