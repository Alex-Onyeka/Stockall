import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/booking_records/booking_records_func.dart';
import 'package:stockall/local_database/room_attendants/room_attendants_func.dart';
import 'package:stockall/local_database/room_service_records/room_service_records_func.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/room_attendants/room_attendant_details/room_attendant_details_page.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/room_attendants_provider.dart';
import 'package:stockall/providers/room_service_records_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';

import '../hotel_screen_harness.dart';

// Room Services on Room Details and Room Attendant Details, at both
// widths. Nothing here saves (see hotel_pages_narrow_test.dart); the
// saves are tested in room_services_test.dart.

const emptyRoom = 'room-empty';
const guestRoom = 'room-guest';
const guestName = 'Ngozi Overstay';
const attendant = 'att-chi';

void grant(List<String> permissions) {
  final added = [
    for (final p in permissions)
      if (!currentUser().access.contains(p)) p,
  ];
  currentUser().access.addAll(added);
  addTearDown(() => added.forEach(currentUser().access.remove));
}

RoomClass roomOf(String uuid) => RoomsProvider().roomByUuid(uuid)!;

RoomClass _room(String uuid) => RoomClass(
  uuid: uuid,
  shopId: 1,
  name: uuid == emptyRoom ? longRoomName : 'Guest Room 9',
  createdAt: DateTime.utc(2026),
);

BookingRecord _stay(
  String uuid, {
  required DateTime start,
  required int status,
  required String customer,
  required String note,
}) => BookingRecord(
  uuid: uuid,
  shopId: 1,
  roomUuid: guestRoom,
  roomName: 'Guest Room 9',
  customerName: customer,
  start: start,
  end: start.add(const Duration(days: 1)),
  bookingType: BookingType.fullTime,
  billedHours: 24,
  rateValue: 50000,
  subtotal: 50000,
  amount: 50000,
  status: status,
  createdAt: start,
  roomServices: [
    BookingRoomService(
      uuid: 'svc-$uuid',
      time: start.add(const Duration(hours: 2)),
      note: note,
      subStaffUuid: attendant,
      subStaffName: 'Chi',
      createdAt: start,
    ),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    final rooms = [
      ...RoomsProvider().roomsMain,
      _room(emptyRoom),
      _room(guestRoom),
    ];
    await RoomsFunc().insertAll(rooms);
    RoomsProvider().roomsMain = rooms;
    final now = DateTime.now();
    for (final b in [
      // A day and 3 hours ago: past check-out, not checked out.
      _stay(
        'bk-now-0000-0000-0000-000000000011',
        start: now.subtract(const Duration(days: 1, hours: 3)),
        status: BookingStatus.active,
        customer: guestName,
        note: 'Fresh towels',
      ),
      _stay(
        'bk-old-0000-0000-0000-000000000012',
        start: now.subtract(const Duration(days: 20)),
        status: BookingStatus.checkedOut,
        customer: 'Past Guest',
        note: 'Old cleaning',
      ),
    ]) {
      await BookingRecordsFunc().put(b);
    }
    await BookingRecordsProvider().getBookingsOffline();
    for (var i = 1; i <= 7; i++) {
      await RoomServiceRecordsFunc().put(
        RoomServiceRecord(
          uuid: 'rec-$i',
          shopId: 1,
          roomUuid: emptyRoom,
          roomName: longRoomName,
          serviceTime: now.subtract(Duration(days: i)),
          note: 'Turnover clean $i',
          subStaffUuid: i.isOdd ? attendant : null,
          subStaffName: i.isOdd ? 'Chi' : null,
          createdAt: now.subtract(Duration(days: i)),
        ),
      );
    }
    await RoomServiceRecordsProvider().getRecordsOffline();
    await RoomAttendantsFunc().put(
      RoomAttendantClass(uuid: attendant, shopId: 1, name: 'Chi'),
    );
    await RoomAttendantsProvider().getAttendantsOffline();
  });
  tearDownAll(tearDownHotelHarness);

  for (final (label, size) in [
    ('360px', phone),
    ('desktop', const Size(1280, 900)),
  ]) {
    Future<void> show(WidgetTester tester, Widget page) async {
      await tester.pumpWidget(const SizedBox());
      await pumpHotel(
        tester,
        ChangeNotifierProvider<RoomAttendantsProvider>.value(
          value: RoomAttendantsProvider(),
          child: page,
        ),
        size: size,
      );
    }

    Future<void> showRoom(WidgetTester tester, String uuid) async {
      await show(tester, RoomDetailsPage(roomUuid: uuid));
      await tester.ensureVisible(find.text('Room Services'));
      await settle(tester);
    }

    group('Room Details at $label', () {
      testWidgets('nobody in the room: its own services, the latest five '
          'until Show All', (tester) async {
        grant([Authorizations().manageBookingRoomServices]);
        await showRoom(tester, emptyRoom);
        expect(find.text('Add Service'), findsOneWidget);
        expect(
          find.textContaining('a new one is kept on the room'),
          findsOneWidget,
        );
        expect(find.textContaining('Turnover clean'), findsNWidgets(5));
        expect(find.textContaining('|  No booking'), findsNWidgets(5));
        expect(find.byTooltip('Remove Room Service'), findsNWidgets(5));

        await tester.ensureVisible(find.text('Show All (7)'));
        await settle(tester);
        await tester.tap(find.text('Show All (7)'));
        await settle(tester);
        expect(find.textContaining('Turnover clean'), findsNWidgets(7));
        expect(find.text('Show Less'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a guest past check-out: a new one goes on their booking; '
          'a past guest\'s can\'t be changed', (tester) async {
        grant([Authorizations().manageBookingRoomServices]);
        await showRoom(tester, guestRoom);
        expect(
          find.textContaining('current guest\'s booking ($guestName), with no'),
          findsOneWidget,
        );
        expect(find.text('Fresh towels'), findsOneWidget);
        expect(find.textContaining('|  Chi  |  $guestName'), findsOneWidget);
        expect(find.textContaining('|  Chi  |  Past Guest'), findsOneWidget);
        // Only the current guest's.
        expect(find.byTooltip('Remove Room Service'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Add Service: the dialog names where it goes', (
        tester,
      ) async {
        grant([Authorizations().manageBookingRoomServices]);
        for (final (room, where) in [
          (emptyRoom, 'to the room?'),
          (guestRoom, 'to the booking?'),
        ]) {
          await showRoom(tester, room);
          await tester.tap(find.text('Add Service'));
          await settle(tester);
          expect(
            find.text(
              'Record a service on ${roomOf(room).name}, e.g. cleaning.',
            ),
            findsOneWidget,
          );
          await tester.enterText(
            find.descendant(
              of: find.byType(Dialog),
              matching: find.byType(TextField),
            ),
            'Cleaning',
          );
          await tester.ensureVisible(find.text('Save'));
          await tester.tap(find.text('Save'));
          await settle(tester);
          expect(find.textContaining(where), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });

      testWidgets('without the permission: read only', (tester) async {
        await showRoom(tester, emptyRoom);
        expect(find.text('Add Service'), findsNothing);
        expect(find.byTooltip('Remove Room Service'), findsNothing);
        expect(find.textContaining('Turnover clean'), findsNWidgets(5));
      });

      testWidgets('a restricted room: says so, read only', (tester) async {
        grant([Authorizations().manageBookingRoomServices]);
        roomOf(emptyRoom)
          ..ordersRestricted = true
          ..restrictedReason = 'Unpaid';
        addTearDown(
          () =>
              roomOf(emptyRoom)
                ..ordersRestricted = false
                ..restrictedReason = null,
        );
        await showRoom(tester, emptyRoom);
        expect(
          find.textContaining('no service can be entered (Unpaid)'),
          findsOneWidget,
        );
        expect(find.text('Add Service'), findsNothing);
        expect(find.byTooltip('Remove Room Service'), findsNothing);
      });
    });

    testWidgets('Booking Details at $label: Add stays until the guest is '
        'checked out', (tester) async {
      grant([
        Authorizations().manageBookingRoomServices,
        Authorizations().viewBookings,
      ]);
      for (final (uuid, adds) in [
        ('bk-now-0000-0000-0000-000000000011', findsOneWidget),
        ('bk-old-0000-0000-0000-000000000012', findsNothing),
      ]) {
        await show(tester, BookingDetailsPage(bookingUuid: uuid));
        await tester.ensureVisible(find.text('Room Service'));
        await settle(tester);
        expect(find.byTooltip('Remove Room Service'), adds);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Room Attendant Details at $label: counts both kinds', (
      tester,
    ) async {
      // The page's older tappable rows sit in coloured boxes, which
      // Flutter warns about; anything else is an error.
      final errors = <String>[];
      final before = FlutterError.onError;
      FlutterError.onError = (details) {
        // With the tile itself, which the message leaves out.
        final text = details.toString();
        final older =
            text.contains('ListTile background color or ink splashes') &&
            text.contains('onTap');
        if (!older) errors.add(text);
      };
      addTearDown(() => FlutterError.onError = before);
      await show(
        tester,
        const RoomAttendantDetailsPage(attendantUuid: attendant),
      );
      // Four on the empty room, two on bookings.
      await tester.ensureVisible(find.text('ROOM SERVICES (6)'));
      await settle(tester);
      expect(find.text('ROOM SERVICES (6)'), findsOneWidget);
      expect(find.textContaining('|  $guestName'), findsOneWidget);
      // The latest five are listed: four of them with no booking.
      expect(find.textContaining('|  No booking'), findsNWidgets(4));
      FlutterError.onError = before;
      expect(errors, isEmpty);
    });
  }
}
