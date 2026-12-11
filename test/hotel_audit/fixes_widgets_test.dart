import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/room_attendants_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import '../hotel_screen_harness.dart';

// The fixed buttons, on the screen-test harness (test/hotel_screen_
// harness.dart). Render and tap only: nothing here saves.
//   H17: Extra Services offers Order Service with Services on, and the
//        manual Add (and edit by tap) with it off.
//   H16: Room Details' Active Booking card opens Booking Details only
//        with View Bookings.

void grant(List<String> permissions) {
  final added = [
    for (final p in permissions)
      if (!currentUser().access.contains(p)) p,
  ];
  currentUser().access.addAll(added);
  addTearDown(() => added.forEach(currentUser().access.remove));
}

void servicesOn(bool on) {
  final shop = ShopProvider().userShops.first;
  final before = shop.manageServices;
  shop.manageServices = on;
  addTearDown(() => shop.manageServices = before);
}

// A manual extra service on the active booking, in memory for this test.
void seedManualExtra() {
  final booking = hotel.booking(hotel.activeBookingUuid);
  final before = booking.roomServices;
  booking.roomServices = [
    ...?before,
    BookingRoomService(
      uuid: 'extra-ironing',
      time: DateTime.now().subtract(const Duration(minutes: 90)),
      note: 'Ironing',
      createdAt: DateTime.now().subtract(const Duration(minutes: 90)),
      amount: 1500,
      isExtra: true,
    ),
  ];
  addTearDown(() => booking.roomServices = before);
}

Future<void> showExtraServices(WidgetTester tester, Size size) async {
  await pumpHotel(
    tester,
    BookingDetailsPage(bookingUuid: hotel.activeBookingUuid),
    size: size,
  );
  await tester.ensureVisible(find.text('Extra Services').first);
  await settle(tester);
}

ListTile tileOf(WidgetTester tester, String text) => tester.widget<ListTile>(
  find.ancestor(of: find.text(text), matching: find.byType(ListTile)).first,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpHotelHarness();
    // The harness keeps its rooms in memory only, and its own check-out
    // reloads them from the box (where only that room was saved), so the
    // suite holding the active booking is gone. Put it back, in the box
    // too (Room Details reloads from it).
    final rooms = [
      ...RoomsProvider().roomsMain.where((r) => r.uuid != hotel.suiteUuid),
      RoomClass(
        uuid: hotel.suiteUuid,
        shopId: 1,
        name: longRoomName,
        pricesList: const [],
        createdAt: DateTime.utc(2026),
      ),
    ];
    await RoomsFunc().insertAll(rooms);
    RoomsProvider().roomsMain = rooms;
  });
  tearDownAll(tearDownHotelHarness);

  for (final (label, size) in [
    ('360px', phone),
    ('desktop', const Size(1280, 900)),
  ]) {
    group('H17 Extra Services at $label', () {
      testWidgets('Services off: the manual Add, no Order Service; a manual '
          'extra service opens for editing', (tester) async {
        grant([Authorizations().manageBookingExtraServices]);
        servicesOn(false);
        seedManualExtra();
        expect(ShopProvider().isServicesOn(), isFalse);
        await showExtraServices(tester, size);
        expect(find.text('Order Service'), findsNothing);
        // The user hasn't got Manage Booking Room Services, so this Add is
        // Extra Services' own.
        expect(find.widgetWithText(TextButton, 'Add'), findsOneWidget);
        expect(find.text('Ironing'), findsOneWidget);
        expect(find.textContaining('Recorded before Services'), findsNothing);
        expect(tileOf(tester, 'Ironing').onTap, isNotNull);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Services on: Order Service, no manual Add; a manual extra '
          'service is still listed, read-only', (tester) async {
        grant([Authorizations().manageBookingExtraServices]);
        servicesOn(true);
        seedManualExtra();
        expect(ShopProvider().isServicesOn(), isTrue);
        await showExtraServices(tester, size);
        expect(find.text('Order Service'), findsOneWidget);
        expect(find.widgetWithText(TextButton, 'Add'), findsNothing);
        expect(find.text('Ironing'), findsOneWidget);
        expect(find.textContaining('Recorded before Services'), findsOneWidget);
        expect(tileOf(tester, 'Ironing').onTap, isNull);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Services off without Manage Booking Extra Services: no '
          'Add', (tester) async {
        servicesOn(false);
        await showExtraServices(tester, size);
        expect(find.widgetWithText(TextButton, 'Add'), findsNothing);
        expect(find.text('Order Service'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    });
  }

  group('H16 Room Details\' Active Booking card at 360px', () {
    Future<InkWell> showCard(WidgetTester tester) async {
      await pumpHotel(
        tester,
        ChangeNotifierProvider<RoomAttendantsProvider>.value(
          value: RoomAttendantsProvider(),
          child: RoomDetailsPage(roomUuid: hotel.suiteUuid),
        ),
      );
      final booking =
          BookingRecordsProvider().bookingByUuid(hotel.activeBookingUuid)!;
      final name = find.text(booking.customerName!).first;
      await tester.ensureVisible(name);
      await settle(tester);
      return tester.widget<InkWell>(
        find.ancestor(of: name, matching: find.byType(InkWell)).first,
      );
    }

    testWidgets('without View Bookings: not tappable, opens nothing', (
      tester,
    ) async {
      expect(authorization(authorized: Authorizations().viewBookings), isFalse);
      final card = await showCard(tester);
      expect(card.onTap, isNull);
      await tester.tap(
        find.text(
          BookingRecordsProvider()
              .bookingByUuid(hotel.activeBookingUuid)!
              .customerName!,
        ).first,
        warnIfMissed: false,
      );
      await settle(tester);
      expect(find.byType(BookingDetailsPage), findsNothing);
    });

    testWidgets('with View Bookings: opens Booking Details', (tester) async {
      grant([Authorizations().viewBookings]);
      final card = await showCard(tester);
      expect(card.onTap, isNotNull);
      await tester.tap(
        find.text(
          BookingRecordsProvider()
              .bookingByUuid(hotel.activeBookingUuid)!
              .customerName!,
        ).first,
      );
      await settle(tester);
      expect(find.byType(BookingDetailsPage), findsOneWidget);
    });
  });
}
