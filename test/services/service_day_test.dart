import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_day.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/service_attendants/service_attendants_func.dart';
import 'package:stockall/local_database/service_records/service_records_func.dart';
import 'package:stockall/pages/service_attendants/service_attendants_page.dart';
import 'package:stockall/pages/services/service_day/service_day_page.dart';
import 'package:stockall/providers/service_attendants_provider.dart';
import 'package:stockall/providers/service_records_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// The day view: each attendant's bookings for a day, as rules and as the
// page on mobile and desktop.

ServiceRecord _booking(
  String uuid,
  DateTime start, {
  int minutes = 60,
  bool openEnded = false,
  String? attendant,
  String? name,
  String? user,
  int? gap,
  String staff = 'staff-a',
}) => ServiceRecord(
  uuid: uuid,
  shopId: 1,
  serviceUuid: 'svc-$uuid',
  serviceName: 'Haircut',
  customerName: 'Customer $uuid',
  start: start,
  end: openEnded ? null : start.add(Duration(minutes: minutes)),
  subtotal: 5000,
  amount: 5000,
  staffId: staff,
  createdAt: start,
  attendantUuid: attendant,
  attendantUserId: user,
  attendantName: name,
  bufferMinutes: gap,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final day = DateTime(2026, 12, 15);
  DateTime at(int hour, [int minute = 0]) =>
      DateTime(2026, 12, 15, hour, minute);
  final noon = at(12);

  final ada = ServiceAttendant(uuid: 'a1', shopId: 1, name: 'Ada');
  final bola = ServiceAttendant(uuid: 'a2', shopId: 1, name: 'bola');
  final away = ServiceAttendant(
    uuid: 'a3',
    shopId: 1,
    name: 'Away',
    isActive: false,
  );

  group('rules', () {
    test('the day\'s bookings, without those called off', () {
      final records = [
        _booking('late', at(23), minutes: 120),
        _booking('early', at(9)),
        _booking('overnight', at(-1), minutes: 120),
        _booking('before', at(-3), minutes: 60),
        _booking('ends at midnight', at(-1), minutes: 60),
        _booking('tomorrow', at(24)),
        _booking('cancelled', at(10))..cancelledAt = at(9),
        _booking('no-show', at(10))..noShowAt = at(11),
        // Ended as it began: it takes no time, but it happened.
        _booking('instant', at(11))..endedAt = at(11),
      ];
      expect(
        serviceDayBookings(records, day, now: noon).map((r) => r.uuid),
        ['overnight', 'early', 'instant', 'late'],
      );
    });

    test('a column for everyone active, then whoever has bookings', () {
      List<String> names(List<ServiceRecord> records) =>
          serviceDayColumns(
            day: day,
            attendants: [bola, away, ada],
            records: records,
            now: noon,
          ).map((c) => '${c.name}:${c.bookings.length}').toList();

      expect(names([]), ['Ada:0', 'bola:0']);
      expect(
        names([
          _booking('1', at(9), attendant: 'a1', name: 'Ada'),
          _booking('2', at(8), attendant: 'a1', name: 'Ada'),
          _booking('3', at(9), attendant: 'a3', name: 'Away'),
          _booking('4', at(9), attendant: 'gone', name: 'Deleted'),
          _booking('5', at(9), user: 'u1', name: 'Cashier'),
          _booking('6', at(9)),
        ]),
        [
          'Ada:2',
          'bola:0',
          'Away:1',
          'Cashier:1',
          'Deleted:1',
          'No Attendant:1',
        ],
      );
    });

    test('bookings at the same time share the width', () {
      List<(String, int, int, int, int)> drawn(List<ServiceRecord> records) =>
          [
            for (final b in serviceDayBlocks(records, day, now: noon))
              (b.record.uuid, b.startMinute, b.endMinute, b.lane, b.lanes),
          ];

      // Back to back, with the gap kept after the first.
      expect(
        drawn([
          _booking('a', at(9), gap: 15),
          _booking('b', at(10, 15)),
        ]),
        [('a', 540, 615, 0, 1), ('b', 615, 675, 0, 1)],
      );
      // "c" takes the lane that "a" left.
      expect(
        drawn([
          _booking('a', at(9)),
          _booking('b', at(9, 30), minutes: 90),
          _booking('c', at(10)),
          _booking('d', at(11)),
        ]),
        [
          ('a', 540, 600, 0, 2),
          ('b', 570, 660, 1, 2),
          ('c', 600, 660, 0, 2),
          ('d', 660, 720, 0, 1),
        ],
      );
      // Kept inside the day, and never too short to tap.
      expect(
        drawn([
          _booking('over', at(-1), minutes: 120),
          _booking('short', at(9), minutes: 5),
          _booking('last', at(23, 55), minutes: 60),
        ]),
        [
          ('over', 0, 60, 0, 1),
          ('short', 540, 560, 0, 1),
          ('last', 1420, 1440, 0, 1),
        ],
      );
    });

    test('the hours grow to fit', () {
      ServiceDayBlock block(DateTime start) =>
          serviceDayBlocks([_booking('x', start)], day, now: noon).single;
      expect(serviceDayHours([]), (from: 8, to: 18));
      expect(serviceDayHours([block(at(6, 30)), block(at(20, 30))]), (
        from: 6,
        to: 22,
      ));
      expect(serviceDayHours([], nowMinute: 23 * 60 + 59), (from: 8, to: 24));
    });
  });

  group('page', () {
    setUpAll(setUpServiceSales);
    tearDownAll(tearDownHotelHarness);

    final today = DateTime.now();
    DateTime todayAt(int hour) =>
        DateTime(today.year, today.month, today.day, hour);

    setUp(() async {
      UserProvider().currentUserMain!.access = [
        Authorizations().viewAllServices,
        Authorizations().viewServiceAttendants,
      ];
      // On the device: the page reloads them from there.
      await ServiceAttendantsFunc().insertAll([ada, bola, away]);
      await ServiceAttendantsProvider().getAttendantsOffline();
      final records = [
        _booking('one', todayAt(10), attendant: 'a1', name: 'Ada'),
        _booking('two', todayAt(10), attendant: 'a1', name: 'Ada'),
        _booking('nobody', todayAt(14), staff: 'someone-else'),
        _booking(
          'next',
          DateTime(today.year, today.month, today.day + 1, 9),
          attendant: 'a2',
          name: 'bola',
        ),
      ];
      await ServiceRecordsFunc().insertAll(records);
      ServiceRecordsProvider().recordsMain = records;
    });

    Finder booking(String uuid) =>
        find.byKey(ValueKey('serviceDayBooking-$uuid'));

    Future<void> open(WidgetTester tester, Size size) async {
      await tester.runAsync(() async {
        await pumpSales(tester, const ServiceDayPage(), size: size);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await settle(tester);
    }

    for (final (name, size) in [('mobile', narrow), ('desktop', desktop)]) {
      testWidgets('$name: a day, and the next', (tester) async {
        await open(tester, size);
        expect(tester.takeException(), isNull);
        expect(find.text('Ada'), findsOneWidget);
        expect(find.text('2 bookings'), findsOneWidget);
        expect(find.text('bola'), findsOneWidget);
        expect(find.text('No bookings'), findsOneWidget);
        expect(find.text('No Attendant'), findsOneWidget);
        expect(find.text('Away'), findsNothing);
        expect(booking('one'), findsOneWidget);
        expect(booking('nobody'), findsOneWidget);
        expect(booking('next'), findsNothing);
        if (size == desktop) {
          // Side by side in the same column, with the time now.
          expect(
            tester.getTopLeft(booking('one')).dy,
            tester.getTopLeft(booking('two')).dy,
          );
          expect(
            tester.getRect(booking('one')).overlaps(
              tester.getRect(booking('two')),
            ),
            isFalse,
          );
          expect(find.byKey(const ValueKey('serviceDayNow')), findsOneWidget);
        }
        expect(find.text('Today'), findsNothing);

        await tester.tap(find.byTooltip('Next Day'));
        await tester.pump();
        expect(booking('next'), findsOneWidget);
        expect(booking('one'), findsNothing);
        expect(find.byKey(const ValueKey('serviceDayNow')), findsNothing);

        await tester.tap(find.text('Today'));
        await tester.pump();
        expect(booking('one'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: without View All Services, only your own', (
        tester,
      ) async {
        UserProvider().currentUserMain!.access = [];
        await open(tester, size);
        expect(find.text('Only bookings you made are shown.'), findsOneWidget);
        expect(booking('nobody'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('$name: opens from the attendants page', (tester) async {
        await tester.runAsync(() async {
          await pumpSales(tester, const ServiceAttendantsPage(), size: size);
          await Future<void>.delayed(const Duration(milliseconds: 200));
        });
        await settle(tester);
        await tester.runAsync(() async {
          await tester.tap(find.byTooltip('Day View'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          await Future<void>.delayed(const Duration(milliseconds: 400));
        });
        await settle(tester);
        expect(find.byType(ServiceDayPage), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('desktop: many attendants scroll with their names', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await ServiceAttendantsFunc().insertAll([
          ada,
          for (var i = 10; i < 25; i++)
            ServiceAttendant(uuid: 'p$i', shopId: 1, name: 'Person $i'),
        ]);
        await ServiceAttendantsProvider().getAttendantsOffline();
      });
      await open(tester, desktop);
      final name = find.byKey(const ValueKey('serviceDay-a1'));
      double apart() =>
          tester.getTopLeft(booking('one')).dx - tester.getTopLeft(name).dx;
      final before = apart();
      final start = tester.getTopLeft(name).dx;
      await tester.drag(find.text('Person 12'), const Offset(-100, 0));
      await settle(tester);
      expect(tester.getTopLeft(name).dx, lessThan(start));
      expect(apart(), before);
      expect(tester.takeException(), isNull);
    });
  });
}
