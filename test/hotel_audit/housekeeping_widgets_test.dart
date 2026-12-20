import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/book_room_page.dart';
import 'package:stockall/pages/bookings/book_room/components/book_room_form_state.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/room_attendants_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

import '../hotel_screen_harness.dart';

// Room cleaning on screen, at both widths: the Housekeeping section of
// Room Details, and the warning before checking a guest in to a room that
// isn't Ready (Booking Details and Book Room). Nothing here saves.

const roomUuid = 'room-clean';
const reservedUuid = 'bk-reserved-0000-0000-0000-000000000009';

void grant(List<String> permissions) {
  final added = [
    for (final p in permissions)
      if (!currentUser().access.contains(p)) p,
  ];
  currentUser().access.addAll(added);
  addTearDown(() => added.forEach(currentUser().access.remove));
}

RoomClass get room => RoomsProvider().roomByUuid(roomUuid)!;

void housekeeping(int status, {DateTime? readyAt}) {
  room
    ..housekeepingStatus = status
    ..housekeepingReadyAt = readyAt;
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
            uuid: 'clean-daily',
            roomUuid: roomUuid,
            unit: RoomPriceUnit.daily,
            priceValue: 50000,
            createdAt: DateTime.utc(2026),
          ),
        ],
        createdAt: DateTime.utc(2026),
      ),
    ];
    await RoomsFunc().insertAll(rooms);
    RoomsProvider().roomsMain = rooms;
    final start = DateTime.now().subtract(const Duration(hours: 1));
    final res = await BookingRecordsProvider().createBookingWithPayment(
      booking: BookingRecord(
        uuid: reservedUuid,
        shopId: 1,
        roomUuid: roomUuid,
        roomName: longRoomName,
        customerName: longCustomerName,
        start: start,
        end: start.add(const Duration(days: 2)),
        bookingType: BookingType.fullTime,
        billedHours: 48,
        rateUnit: RoomPriceUnit.daily,
        ratePriceUuid: 'clean-daily',
        rateValue: 50000,
        subtotal: 100000,
        amount: 100000,
        status: BookingStatus.reserved,
        createdAt: DateTime.now(),
      ),
      entries: const [],
    );
    if (!res.isOk) throw StateError('${res.error}');
  });
  tearDownAll(tearDownHotelHarness);
  setUp(() => housekeeping(RoomHousekeepingStatus.clean));

  for (final (label, size) in [
    ('360px', phone),
    ('desktop', const Size(1280, 900)),
  ]) {
    group('Room Details at $label', () {
      Future<void> showRoom(WidgetTester tester) async {
        // Opened fresh each time.
        await tester.pumpWidget(const SizedBox());
        await pumpHotel(
          tester,
          ChangeNotifierProvider<RoomAttendantsProvider>.value(
            value: RoomAttendantsProvider(),
            child: const RoomDetailsPage(roomUuid: roomUuid),
          ),
          size: size,
        );
        await tester.ensureVisible(find.text('Housekeeping').first);
        await settle(tester);
      }

      testWidgets('each status offers only its next step', (tester) async {
        grant([Authorizations().updateRoomHousekeeping]);
        const buttons = ['Start Cleaning', 'Mark Ready', 'Mark Needs Cleaning'];
        for (final (status, text, button) in [
          (RoomHousekeepingStatus.dirty, 'Needs Cleaning', 'Start Cleaning'),
          (RoomHousekeepingStatus.cleaning, 'Cleaning', 'Mark Ready'),
          (RoomHousekeepingStatus.clean, 'Ready', 'Mark Needs Cleaning'),
        ]) {
          housekeeping(status);
          await showRoom(tester);
          expect(find.text(text), findsWidgets);
          for (final b in buttons) {
            expect(find.text(b), b == button ? findsOneWidget : findsNothing);
          }
          expect(find.textContaining('Ready automatically'), findsNothing);
          expect(tester.takeException(), isNull);
        }
      });

      testWidgets('the time it is ready by itself', (tester) async {
        housekeeping(
          RoomHousekeepingStatus.dirty,
          readyAt: DateTime.now().add(const Duration(minutes: 10)),
        );
        await showRoom(tester);
        expect(find.textContaining('Ready automatically at'), findsOneWidget);
        expect(tester.takeException(), isNull);

        housekeeping(
          RoomHousekeepingStatus.dirty,
          readyAt: DateTime.now().subtract(const Duration(minutes: 1)),
        );
        await showRoom(tester);
        expect(find.textContaining('Ready automatically at'), findsNothing);
        expect(find.text('Needs Cleaning'), findsNothing);
      });

      testWidgets('without Update Room Housekeeping: the status, no '
          'button', (tester) async {
        housekeeping(RoomHousekeepingStatus.dirty);
        await showRoom(tester);
        expect(find.text('Needs Cleaning'), findsWidgets);
        expect(find.text('Start Cleaning'), findsNothing);
      });
    });

    group('checking in at $label', () {
      Future<void> tapCheckIn(WidgetTester tester) async {
        grant([
          Authorizations().viewBookings,
          Authorizations().checkInBookings,
        ]);
        await pumpHotel(
          tester,
          const BookingDetailsPage(bookingUuid: reservedUuid),
          size: size,
        );
        await tester.ensureVisible(find.text('Check In').first);
        await settle(tester);
        await tester.tap(find.text('Check In').first);
        await settle(tester);
      }

      testWidgets('Booking Details warns when the room is not Ready', (
        tester,
      ) async {
        housekeeping(RoomHousekeepingStatus.cleaning);
        await tapCheckIn(tester);
        expect(find.text('Room Cleaning'), findsOneWidget);
        expect(
          find.textContaining('is currently marked "Cleaning"'),
          findsOneWidget,
        );
        expect(find.text('Check In Anyway'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Booking Details: no warning when it is Ready', (
        tester,
      ) async {
        await tapCheckIn(tester);
        expect(find.text('Check In Guest?'), findsOneWidget);
        expect(find.textContaining('currently marked'), findsNothing);
        expect(find.text('Check In Anyway'), findsNothing);
      });

      // Creating a booking doesn't check the guest in any more: the
      // warning comes with "Is the guest checking in now?" after saving
      // (below), never before.
      for (final (stay, startIn) in [
        ('from now', const Duration()),
        ('for later', const Duration(days: 20)),
      ]) {
        testWidgets('Book Room $stay: no warning before saving when the '
            'room is not Ready', (tester) async {
          housekeeping(RoomHousekeepingStatus.dirty);
          await pumpHotel(
            tester,
            const BookRoomPage(roomUuid: roomUuid),
            size: size,
          );
          final form =
              tester
                  .stateList(find.byWidgetPredicate((w) => w is StatefulWidget))
                  .whereType<BookRoomFormState>()
                  .single;
          final start = DateTime.now().add(startIn);
          form
            ..start = start
            ..end = start.add(const Duration(days: 2))
            // Stops at the next check, so nothing is saved.
            ..payNow = BookingPayNow.part;
          (form.context as Element).markNeedsBuild();
          await settle(tester);
          final save = find.text('Create Booking');
          await tester.ensureVisible(save);
          await settle(tester);
          await tester.tap(save);
          await settle(tester);
          expect(find.text('Room Needs Cleaning'), findsNothing);
          expect(find.textContaining('currently marked'), findsNothing);
          expect(find.text('Is the Guest Checking In Now?'), findsNothing);
          expect(tester.takeException(), isNull);
          // Opening the page starts the rooms' status timer: stop it, and
          // put the rooms back.
          RoomsProvider().clearRooms();
          RoomsProvider().roomsMain = RoomsFunc().getAll();
        });
      }

      for (final (status, warns) in [
        (RoomHousekeepingStatus.dirty, true),
        (RoomHousekeepingStatus.clean, false),
      ]) {
        testWidgets('Book Room\'s "checking in now?" question: '
            '${warns ? 'warns' : 'no warning'} when the room is '
            '${warns ? 'not ' : ''}Ready', (tester) async {
          housekeeping(status);
          bool? answer;
          await pumpHotel(
            tester,
            dialogHost(
              (context) async =>
                  answer = await askGuestCheckingInNow(
                    context: context,
                    theme: ThemeProvider(),
                    room: room,
                    booking: BookingRecordsProvider().bookingByUuid(
                      reservedUuid,
                    )!,
                  ),
            ),
            size: size,
          );
          await openDialog(tester);
          expect(find.text('Is the Guest Checking In Now?'), findsOneWidget);
          expect(find.text('Not Now'), findsOneWidget);
          expect(
            find.textContaining('is currently marked "Needs Cleaning"'),
            warns ? findsOneWidget : findsNothing,
          );
          expect(
            find.text(warns ? 'Check In Anyway' : 'Check In'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          await tester.tap(find.text('Not Now'));
          await settle(tester);
          expect(answer, isFalse);
          await openDialog(tester);
          await tester.tap(find.text(warns ? 'Check In Anyway' : 'Check In'));
          await settle(tester);
          expect(answer, isTrue);
        });
      }
    });
  }
}
