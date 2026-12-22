import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_availability.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';

// Who is free for a service, and when. Pure: no boxes, no providers.

final _day = DateTime(2026, 12, 15);

DateTime _at(int hour, [int minute = 0]) =>
    DateTime(_day.year, _day.month, _day.day, hour, minute);

final _now = _at(8);

ServiceAttendant _person(String name, {bool isActive = true}) =>
    ServiceAttendant(
      uuid: 'att-${name.toLowerCase()}',
      shopId: 1,
      name: name,
      isActive: isActive,
    );

final _ada = _person('Ada');
final _bola = _person('Bola');

var _n = 0;

ServiceRecord _booked(
  DateTime start,
  DateTime? end, {
  String service = 'hair',
  String? attendant,
  String? userId,
  int? buffer,
  DateTime? cancelledAt,
}) => ServiceRecord(
  uuid: 'rec-${_n++}',
  shopId: 1,
  serviceUuid: service,
  serviceName: service,
  start: start,
  end: end,
  subtotal: 0,
  amount: 0,
  createdAt: start,
  cancelledAt: cancelledAt,
  attendantUuid: attendant,
  attendantUserId: userId,
  bufferMinutes: buffer,
);

ServiceSlot _slot(int hour, {int minute = 0, int minutes = 60, int? buffer}) {
  final start = _at(hour, minute);
  return ServiceSlot(
    serviceUuid: 'hair',
    start: start,
    end: start.add(Duration(minutes: minutes)),
    bufferMinutes: buffer,
  );
}

List<AttendantOption> _options(
  ServiceSlot slot,
  List<ServiceRecord> records, {
  List<ServiceAttendant>? attendants,
  String? me,
  DateTime? now,
}) => attendantOptions(
  slot: slot,
  attendants: attendants ?? [_bola, _ada],
  records: records,
  myUserId: me,
  now: now ?? _now,
);

void main() {
  group('who is free', () {
    test('one booked attendant leaves the others free', () {
      final options = _options(_slot(10), [
        _booked(_at(10), _at(11), attendant: 'att-ada'),
      ]);
      expect(options.map((o) => o.name), ['Ada', 'Bola']);
      expect(options.map((o) => o.isFree), [false, true]);
      expect(options.first.nextFree, _at(11));
    });

    test('back-to-back bookings fit', () {
      final records = [_booked(_at(10), _at(11), attendant: 'att-ada')];
      expect(_options(_slot(11), records).first.isFree, isTrue);
      expect(_options(_slot(9), records).first.isFree, isTrue);
      expect(_options(_slot(10, minute: 59), records).first.isFree, isFalse);
    });

    test('an attendant is busy in every service they do', () {
      final options = _options(_slot(10), [
        _booked(_at(10), _at(11), service: 'nails', attendant: 'att-ada'),
      ]);
      expect(options.first.isFree, isFalse);
      expect(options.last.isFree, isTrue);
    });

    test('the gap after a booking counts, on either side', () {
      final withGap = [
        _booked(_at(10), _at(11), attendant: 'att-ada', buffer: 15),
      ];
      expect(_options(_slot(11), withGap).first.nextFree, _at(11, 15));
      expect(_options(_slot(11, minute: 15), withGap).first.isFree, isTrue);

      final noGap = [_booked(_at(11), _at(12), attendant: 'att-ada')];
      expect(_options(_slot(10, buffer: 15), noGap).first.isFree, isFalse);
      expect(
        _options(_slot(9, minute: 45, buffer: 15), noGap).first.isFree,
        isTrue,
      );
    });

    test('a booking past midnight blocks the next morning', () {
      final records = [
        _booked(
          _at(23),
          _at(23).add(const Duration(hours: 3)),
          attendant: 'att-ada',
        ),
      ];
      final early = _at(0).add(const Duration(days: 1, hours: 1));
      final slot = ServiceSlot(
        serviceUuid: 'hair',
        start: early,
        end: early.add(const Duration(hours: 1)),
      );
      final ada = _options(slot, records).first;
      expect(ada.isFree, isFalse);
      expect(ada.nextFree, early.add(const Duration(hours: 1)));
    });

    test('a cancelled booking blocks nobody', () {
      final options = _options(_slot(10), [
        _booked(
          _at(10),
          _at(11),
          attendant: 'att-ada',
          cancelledAt: _at(8),
        ),
      ]);
      expect(options.every((o) => o.isFree), isTrue);
    });

    test('inactive attendants are not offered', () {
      final options = _options(
        _slot(10),
        const [],
        attendants: [_ada, _person('Chi', isActive: false)],
      );
      expect(options.map((o) => o.name), ['Ada']);
    });

    test('"Myself" is last, and busy only where "Myself" was picked', () {
      final others = [
        _booked(_at(10), _at(11), attendant: 'att-ada'),
        _booked(_at(10), _at(11), userId: 'someone-else', service: 'nails'),
      ];
      final free = _options(_slot(10), others, me: 'me');
      expect(free.last.name, 'Myself');
      expect(free.last.isFree, isTrue);

      final busy = _options(_slot(10), [
        _booked(_at(10), _at(11), userId: 'me', service: 'nails'),
      ], me: 'me');
      expect(busy.last.isFree, isFalse);
      expect(busy.first.isFree, isTrue);
    });

    test('a booking without attendants does not mark specific attendants busy', () {
      final old = _booked(_at(10), _at(11));
      expect(_options(_slot(10), [old], me: 'me').every((o) => o.isFree), isTrue);
      // Another service's doesn't either.
      final nails = _booked(_at(10), _at(11), service: 'nails');
      expect(_options(_slot(10), [nails]).every((o) => o.isFree), isTrue);
    });

    test('without attendants, only the service is blocked', () {
      final records = [
        _booked(_at(10), _at(11)),
        _booked(_at(12), _at(13), service: 'nails'),
      ];
      expect(
        serviceOnlyOption(slot: _slot(10), records: records, now: _now).isFree,
        isFalse,
      );
      expect(
        serviceOnlyOption(slot: _slot(12), records: records, now: _now).isFree,
        isTrue,
      );
    });
  });

  group('next free', () {
    test('skips gaps that are too short', () {
      final records = [
        _booked(_at(10), _at(11), attendant: 'att-ada'),
        _booked(_at(11, 30), _at(12, 30), attendant: 'att-ada'),
      ];
      expect(_options(_slot(10), records).first.nextFree, _at(12, 30));
      expect(
        _options(_slot(10, minutes: 30), records).first.nextFree,
        _at(11),
      );
    });

    test('is a whole minute', () {
      final records = [
        _booked(
          _at(10),
          _at(11).add(const Duration(seconds: 20)),
          attendant: 'att-ada',
        ),
      ];
      expect(_options(_slot(10), records).first.nextFree, _at(11, 1));
    });

    test('the soonest attendant is found when nobody is free', () {
      final options = _options(_slot(10), [
        _booked(_at(10), _at(12), attendant: 'att-ada'),
        _booked(_at(10), _at(11), attendant: 'att-bola'),
        _booked(_at(10), _at(13), userId: 'me'),
      ], me: 'me');
      expect(autoPickAttendant(options), isNull);
      expect(soonestAttendant(options)!.name, 'Bola');
    });

    test('an open-ended booking has no nextFree and is skipped by soonest', () {
      final options = _options(_slot(10), [
        _booked(_at(9), null, attendant: 'att-ada'),
        _booked(_at(10), _at(11), attendant: 'att-bola'),
      ]);
      expect(options.first.isFree, isFalse);
      expect(options.first.nextFree, isNull);
      expect(soonestAttendant(options)!.name, 'Bola');

      // When everyone is in an open-ended service, soonest is null.
      final allOpen = _options(_slot(10), [
        _booked(_at(9), null, attendant: 'att-ada'),
        _booked(_at(9), null, attendant: 'att-bola'),
      ]);
      expect(soonestAttendant(allOpen), isNull);
    });
  });

  group('picked for you', () {
    test('the fewest bookings that day, then by name', () {
      expect(autoPickAttendant(_options(_slot(10), const []))!.name, 'Ada');
      final records = [_booked(_at(14), _at(15), attendant: 'att-ada')];
      expect(autoPickAttendant(_options(_slot(10), records))!.name, 'Bola');
      // Another day's bookings don't count.
      final tomorrow = _at(14).add(const Duration(days: 1));
      final later = [
        _booked(
          tomorrow,
          tomorrow.add(const Duration(hours: 1)),
          attendant: 'att-ada',
        ),
      ];
      expect(autoPickAttendant(_options(_slot(10), later))!.name, 'Ada');
    });

    test('falls back to "Myself" when all staff are busy and Myself is free', () {
      final options = _options(_slot(10), [
        _booked(_at(9), null, attendant: 'att-ada'),
        _booked(_at(10), _at(11), attendant: 'att-bola'),
      ], me: 'me');
      expect(autoPickAttendant(options)?.name, 'Myself');
    });
  });

  test('one past its end is free, with a reminder to end it', () {
    final records = [_booked(_at(8), _at(9), attendant: 'att-ada')];
    final now = _at(9, 30);
    final ada = _options(_slot(9, minute: 30), records, now: now).first;
    expect(ada.isFree, isTrue);
    expect(ada.stillRunning, same(records.single));

    // Not for a booking on another day.
    final tomorrow = _at(10).add(const Duration(days: 1));
    final later = ServiceSlot(
      serviceUuid: 'hair',
      start: tomorrow,
      end: tomorrow.add(const Duration(hours: 1)),
    );
    expect(_options(later, records, now: now).first.stillRunning, isNull);
  });

  group('the badge', () {
    ServiceModel service({String? status}) => ServiceModel(
      uuid: 'hair',
      shopId: 1,
      name: 'Haircut',
      price: 1000,
      status: status,
      createdAt: _day,
      updatedAt: _day,
    );

    ServiceAvailability badge(
      List<ServiceRecord> records, {
      List<ServiceAttendant>? attendants,
      ServiceModel? of,
      String? myUserId,
      DateTime? at,
    }) => serviceAvailabilityAt(
      service: of ?? service(),
      attendants: attendants ?? [_ada, _bola],
      records: records,
      myUserId: myUserId,
      at: at ?? _at(10, 30),
    );

    test('stays Available with ongoingCount for active bookings on this service', () {
      final ada = _booked(_at(10), _at(11), attendant: 'att-ada');
      final bola = _booked(
        _at(10),
        _at(11),
        attendant: 'att-bola',
        service: 'nails',
      );
      final open = _booked(_at(9), null, userId: 'me');

      final empty = badge(const []);
      expect(empty.label, 'Available');
      expect(empty.ongoingCount, 0);

      final one = badge([ada, bola]);
      expect(one.label, 'Available');
      expect(one.ongoingCount, 1);

      final two = badge([ada, open, bola]);
      expect(two.label, 'Available');
      expect(two.ongoingCount, 2);
    });

    test('stays Available even when no attendants are configured', () {
      final res = badge([_booked(_at(10), _at(11))], attendants: const []);
      expect(res.label, 'Available');
      expect(res.ongoingCount, 1);
    });

    test('a service switched off stays unavailable', () {
      final res = badge(
        [_booked(_at(10), _at(11))],
        of: service(status: 'unavailable'),
      );
      expect(res.label, 'Unavailable');
      expect(res.ongoingCount, 0);
    });
  });

  group('clashes after a sync', () {
    test('are found on both bookings while open', () {
      final a = _booked(_at(10), _at(11), attendant: 'att-ada');
      final b = _booked(_at(10, 30), _at(11, 30), attendant: 'att-ada');
      final c = _booked(_at(10), _at(11), attendant: 'att-bola');
      final all = [a, b, c];
      expect(openServiceClashes(a, all, now: _now), [b]);
      expect(openServiceClashes(b, all, now: _now), [a]);
      expect(openServiceClashes(c, all, now: _now), isEmpty);
    });

    test('are gone once one of them is over', () {
      final a = _booked(_at(10), _at(11), attendant: 'att-ada');
      final b = _booked(
        _at(10),
        _at(11),
        attendant: 'att-ada',
        cancelledAt: _at(9),
      );
      expect(openServiceClashes(a, [a, b], now: _now), isEmpty);
      expect(openServiceClashes(b, [a, b], now: _now), isEmpty);
    });
  });

  test('the message names who is taken', () {
    final a = _booked(_at(10), _at(11), attendant: 'att-ada');
    final wanted = _slot(10).bookingFor(attendantUuid: 'att-ada');
    expect(
      serviceClashMessage(wanted.copyWith(attendantName: 'Ada'), [a]),
      'Ada already has a booking at that time.',
    );
  });
}
