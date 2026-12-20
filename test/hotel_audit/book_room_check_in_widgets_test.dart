import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/book_room_page.dart';
import 'package:stockall/pages/bookings/book_room/components/book_room_form_state.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';

import '../hotel_screen_harness.dart';

// Book Room saves every new booking not checked in, then asks "Is the
// guest checking in now?" for one starting now. These tests save
// through the page: every step runs on the real clock (tester.runAsync),
// so the saves' logs finish. Nothing else in this file logs on the fake
// clock.

RoomClass freeRoom(String uuid, String name) => RoomClass(
  uuid: uuid,
  shopId: 1,
  name: name,
  pricesList: [
    RoomPriceClass(
      uuid: '$uuid-daily',
      roomUuid: uuid,
      unit: RoomPriceUnit.daily,
      priceValue: 40000,
      createdAt: DateTime.utc(2026),
    ),
  ],
  createdAt: DateTime.utc(2026),
);

void grant(List<String> permissions) {
  final added = [
    for (final p in permissions)
      if (!currentUser().access.contains(p)) p,
  ];
  currentUser().access.addAll(added);
  addTearDown(() => added.forEach(currentUser().access.remove));
}

void revoke(String permission) {
  if (currentUser().access.remove(permission)) {
    addTearDown(() => currentUser().access.add(permission));
  }
}

Future<void> real(WidgetTester tester, Future<void> Function() step) async {
  await tester.runAsync(() async {
    await step();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await tester.pump();
  });
}

Future<void> tapText(WidgetTester tester, String text) async {
  await real(tester, () async {
    await tester.ensureVisible(find.text(text).first);
    await tester.pump();
    await tester.tap(find.text(text).first);
  });
}

// Opens Book Room for [roomUuid], fills it in starting [startIn] from
// now, unpaid, and taps Create Booking then Proceed.
Future<void> createBooking(
  WidgetTester tester,
  String roomUuid, {
  Duration startIn = Duration.zero,
}) async {
  await real(
    tester,
    () => pumpHotel(tester, BookRoomPage(roomUuid: roomUuid)),
  );
  final form =
      tester
          .stateList(find.byWidgetPredicate((w) => w is StatefulWidget))
          .whereType<BookRoomFormState>()
          .single;
  final start = DateTime.now().add(startIn);
  form
    ..start = start
    ..end = start.add(const Duration(days: 1))
    ..payNow = BookingPayNow.unpaid;
  await real(tester, () async => (form.context as Element).markNeedsBuild());
  await tapText(tester, 'Create Booking');
  expect(find.text('Create Booking?'), findsOneWidget);
  await tapText(tester, 'Proceed');
}

BookingRecord savedIn(String roomUuid) =>
    BookingRecordsProvider().bookingsForRoom(roomUuid).single;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    // One screen, no customer display: the window calls do nothing.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('screen_retriever'),
          (call) async => {'displays': <Object>[]},
        );
    final rooms = [
      ...RoomsProvider().roomsMain,
      freeRoom('room-ci-yes', 'Room CI Yes'),
      freeRoom('room-ci-no', 'Room CI No'),
      freeRoom('room-ci-later', 'Room CI Later'),
      freeRoom('room-ci-perm', 'Room CI Perm'),
    ];
    await RoomsFunc().insertAll(rooms);
    RoomsProvider().roomsMain = rooms;
  });
  tearDownAll(tearDownHotelHarness);
  tearDown(() {
    // Opening Book Room starts the rooms' status timer.
    RoomsProvider().clearRooms();
    RoomsProvider().roomsMain = RoomsFunc().getAll();
  });

  testWidgets('starting now, Check In: saved checked in, with the time',
      (tester) async {
    grant([
      Authorizations().createBookings,
      Authorizations().checkInBookings,
    ]);
    final before = DateTime.now();
    await createBooking(tester, 'room-ci-yes');
    expect(find.text('Is the Guest Checking In Now?'), findsOneWidget);
    await tapText(tester, 'Check In');
    final b = savedIn('room-ci-yes');
    expect(b.status, BookingStatus.active);
    expect(b.checkedInAt, isNotNull);
    expect(b.checkedInAt!.isBefore(before), isFalse);
    expect(find.text('Is the Guest Checking In Now?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starting now, Not Now: saved not checked in (reserved)',
      (tester) async {
    grant([
      Authorizations().createBookings,
      Authorizations().checkInBookings,
    ]);
    await createBooking(tester, 'room-ci-no');
    expect(find.text('Is the Guest Checking In Now?'), findsOneWidget);
    await tapText(tester, 'Not Now');
    final b = savedIn('room-ci-no');
    expect(b.status, BookingStatus.reserved);
    expect(b.checkedInAt, isNull);
    expect(bookingStateOf(b, DateTime.now()), BookingState.awaitingCheckIn);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starting later: no question, saved reserved', (tester) async {
    grant([
      Authorizations().createBookings,
      Authorizations().checkInBookings,
    ]);
    await createBooking(
      tester,
      'room-ci-later',
      startIn: const Duration(days: 3),
    );
    expect(find.text('Is the Guest Checking In Now?'), findsNothing);
    final b = savedIn('room-ci-later');
    expect(b.status, BookingStatus.reserved);
    expect(b.checkedInAt, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('without Check In Bookings: no question, saved not checked in',
      (tester) async {
    grant([Authorizations().createBookings]);
    revoke(Authorizations().checkInBookings);
    await createBooking(tester, 'room-ci-perm');
    expect(find.text('Is the Guest Checking In Now?'), findsNothing);
    final b = savedIn('room-ci-perm');
    expect(b.status, BookingStatus.reserved);
    expect(b.checkedInAt, isNull);
    expect(tester.takeException(), isNull);
  });
}
