import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';

import '../hotel_screen_harness.dart';

// Check Out on Booking Details for a guest past their booked end, at both
// widths: the overstay charge comes first, then the usual confirmation.
// Nothing here saves.

const roomUuid = 'room-late';
const lateUuid = 'bk-late-0000-0000-0000-000000000008';

BookingRecord get booking => BookingRecordsProvider().bookingByUuid(lateUuid)!;

void grant(List<String> permissions) {
  final added = [
    for (final p in permissions)
      if (!currentUser().access.contains(p)) p,
  ];
  currentUser().access.addAll(added);
  addTearDown(() => added.forEach(currentUser().access.remove));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    final rooms = [
      ...RoomsProvider().roomsMain,
      RoomClass(
        uuid: roomUuid,
        shopId: 1,
        name: longRoomName,
        pricesList: [
          RoomPriceClass(
            uuid: 'late-daily',
            roomUuid: roomUuid,
            unit: RoomPriceUnit.daily,
            priceValue: 24000,
            createdAt: DateTime.utc(2026),
          ),
        ],
        createdAt: DateTime.utc(2026),
      ),
    ];
    await RoomsFunc().insertAll(rooms);
    RoomsProvider().roomsMain = rooms;
    final end = DateTime.now().subtract(const Duration(hours: 1, minutes: 50));
    final res = await BookingRecordsProvider().createBookingWithPayment(
      booking: BookingRecord(
        uuid: lateUuid,
        shopId: 1,
        roomUuid: roomUuid,
        roomName: longRoomName,
        customerName: longCustomerName,
        start: end.subtract(const Duration(days: 2)),
        end: end,
        bookingType: BookingType.fullTime,
        billedHours: 48,
        rateUnit: RoomPriceUnit.daily,
        ratePriceUuid: 'late-daily',
        rateValue: 24000,
        subtotal: 48000,
        amount: 48000,
        status: BookingStatus.active,
        createdAt: DateTime.now(),
      ),
      entries: const [],
    );
    if (!res.isOk) throw StateError('${res.error}');
  });
  tearDownAll(tearDownHotelHarness);

  for (final (label, size) in [
    ('360px', phone),
    ('desktop', const Size(1280, 900)),
  ]) {
    group('Check Out at $label', () {
      Future<void> tapCheckOut(WidgetTester tester) async {
        grant([
          Authorizations().viewBookings,
          Authorizations().checkOutBookings,
        ]);
        await pumpHotel(
          tester,
          const BookingDetailsPage(bookingUuid: lateUuid),
          size: size,
        );
        await tester.ensureVisible(find.text('Check Out').first);
        await settle(tester);
        await tester.tap(find.text('Check Out').first);
        await settle(tester);
      }

      testWidgets('shows the time over, how the price is worked out and the '
          'amount', (tester) async {
        await tapCheckOut(tester);
        expect(find.text('Overstay Charge'), findsOneWidget);
        expect(
          find.textContaining('Stayed 1h 50m past check-out'),
          findsOneWidget,
        );
        expect(find.textContaining('2 hours ×'), findsOneWidget);
        final field = tester.widget<EditableText>(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(EditableText),
          ),
        );
        expect(field.controller.text.replaceAll(',', ''), startsWith('2000'));
        expect(find.text('Add to Bill'), findsOneWidget);
        expect(find.text('Skip Charge'), findsOneWidget);
        expect(find.text('Check Out?'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Add to Bill, changed: the confirmation names the '
          'charge', (tester) async {
        await tapCheckOut(tester);
        await tester.enterText(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(EditableText),
          ),
          '3500',
        );
        await tester.tap(find.text('Add to Bill'));
        await settle(tester);
        expect(find.text('Check Out?'), findsOneWidget);
        expect(find.textContaining('An overstay charge of'), findsOneWidget);
        expect(find.textContaining('3,500'), findsOneWidget);
        expect(booking.isCheckedIn, isTrue);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Add to Bill with no amount is refused', (tester) async {
        await tapCheckOut(tester);
        await tester.enterText(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(EditableText),
          ),
          '',
        );
        await tester.tap(find.text('Add to Bill'));
        await settle(tester);
        expect(find.text('Amount Required'), findsOneWidget);
        expect(find.text('Check Out?'), findsNothing);
      });

      testWidgets('Skip Charge: the confirmation says none is added', (
        tester,
      ) async {
        await tapCheckOut(tester);
        await tester.ensureVisible(find.text('Skip Charge'));
        await tester.tap(find.text('Skip Charge'));
        await settle(tester);
        expect(find.text('Check Out?'), findsOneWidget);
        expect(
          find.textContaining('No overstay charge is added'),
          findsOneWidget,
        );
      });

      testWidgets('Cancel: no check out', (tester) async {
        await tapCheckOut(tester);
        await tester.tap(find.text('Cancel').last);
        await settle(tester);
        expect(find.text('Overstay Charge'), findsNothing);
        expect(find.text('Check Out?'), findsNothing);
        expect(booking.isCheckedIn, isTrue);
      });

      testWidgets('within the grace period: straight to the '
          'confirmation', (tester) async {
        final end = booking.end;
        booking.end = DateTime.now().subtract(const Duration(minutes: 10));
        addTearDown(() => booking.end = end);
        await tapCheckOut(tester);
        expect(find.text('Check Out?'), findsOneWidget);
        expect(find.textContaining('overstay charge'), findsNothing);
      });

      testWidgets('a charged booking shows it on its own line', (tester) async {
        booking
          ..overstayMinutes = 130
          ..overstayAmount = 3000;
        addTearDown(
          () =>
              booking
                ..overstayMinutes = null
                ..overstayAmount = null,
        );
        await pumpHotel(
          tester,
          const BookingDetailsPage(bookingUuid: lateUuid),
          size: size,
        );
        expect(
          find.text('Overstay Charge (2h 10m)', skipOffstage: false),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    });
  }
}
