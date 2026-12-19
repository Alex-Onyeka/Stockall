import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/pages/rooms/room_settings/room_settings_page.dart';
import 'package:stockall/providers/booking_records_provider.dart';
import 'package:stockall/providers/room_attendants_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import 'hotel_screen_harness.dart';

// Check-in on screen, at both widths: a walk-in saved but not checked in
// (Booking Details, Room Details), an older checked-in booking with no
// recorded check-in time (never shown as not checked in), and Room
// Settings' Manage Bookings Under Department. Nothing here saves.

const walkInRoomUuid = 'room-walk-in';
const walkInUuid = 'bk-walkin-0000-0000-0000-000000000001';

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
        uuid: walkInRoomUuid,
        shopId: 1,
        name: 'Walk-In Room 404',
        pricesList: [
          RoomPriceClass(
            uuid: 'walk-in-daily',
            roomUuid: walkInRoomUuid,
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
    // Booked twenty minutes ago, guest not checked in yet.
    final start = DateTime.now().subtract(const Duration(minutes: 20));
    final res = await BookingRecordsProvider().createBookingWithPayment(
      booking: BookingRecord(
        uuid: walkInUuid,
        shopId: 1,
        roomUuid: walkInRoomUuid,
        roomName: 'Walk-In Room 404',
        customerName: longCustomerName,
        start: start,
        end: start.add(const Duration(days: 1)),
        bookingType: BookingType.fullTime,
        billedHours: 24,
        rateUnit: RoomPriceUnit.daily,
        ratePriceUuid: 'walk-in-daily',
        rateValue: 50000,
        subtotal: 50000,
        amount: 50000,
        status: BookingStatus.reserved,
        createdAt: start,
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
    group('at $label', () {
      Future<void> showBooking(WidgetTester tester, String uuid) async {
        grant([
          Authorizations().viewBookings,
          Authorizations().checkInBookings,
          Authorizations().checkOutBookings,
        ]);
        await tester.pumpWidget(const SizedBox());
        await pumpHotel(
          tester,
          BookingDetailsPage(bookingUuid: uuid),
          size: size,
        );
        await scrollToEnd(tester);
        await settle(tester);
      }

      testWidgets('Booking Details: a walk-in not checked in', (tester) async {
        await showBooking(tester, walkInUuid);
        expect(find.text('Awaiting Check-In'), findsWidgets);
        expect(find.text('Not checked in yet'), findsWidgets);
        expect(find.text('Check In'), findsOneWidget);
        expect(find.text('Check Out'), findsNothing);
        expect(
          find.text('Check the guest in first to check out.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('Booking Details: a checked-in booking with no recorded '
          'time is never "not checked in"', (tester) async {
        expect(hotel.booking(hotel.activeBookingUuid).checkedInAt, isNull);
        await showBooking(tester, hotel.activeBookingUuid);
        expect(find.textContaining('Checked in '), findsWidgets);
        expect(find.text('Not checked in yet'), findsNothing);
        expect(find.text('Awaiting Check-In'), findsNothing);
        expect(find.text('Check In'), findsNothing);
        expect(find.text('Check Out'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Room Details: Booked · Awaiting Check-In, and the card',
          (tester) async {
        await tester.pumpWidget(const SizedBox());
        await pumpHotel(
          tester,
          ChangeNotifierProvider<RoomAttendantsProvider>.value(
            value: RoomAttendantsProvider(),
            child: const RoomDetailsPage(roomUuid: walkInRoomUuid),
          ),
          size: size,
        );
        expect(find.text('Booked · Awaiting Check-In'), findsWidgets);
        expect(find.text('Active Booking'), findsOneWidget);
        expect(find.text('Awaiting Check-In'), findsOneWidget);
        expect(find.text('Not checked in yet'), findsOneWidget);
        expect(tester.takeException(), isNull);
        RoomsProvider().clearRooms();
        RoomsProvider().roomsMain = RoomsFunc().getAll();
      });

      group('Room Settings: Manage Bookings Under Department', () {
        Future<void> showSettings(
          WidgetTester tester, {
          required bool departments,
          bool? setting,
        }) async {
          grant([Authorizations().manageRoomSettings]);
          final shop = ShopProvider().userShop()!;
          final (wasDepts, wasSetting) = (
            shop.manageDepartments,
            shop.manageBookingsUnderDepartment,
          );
          shop
            ..manageDepartments = departments
            ..manageBookingsUnderDepartment = setting;
          addTearDown(() {
            shop
              ..manageDepartments = wasDepts
              ..manageBookingsUnderDepartment = wasSetting;
          });
          await tester.pumpWidget(const SizedBox());
          await pumpHotel(tester, const RoomSettingsPage(), size: size);
          await tester.ensureVisible(
            find.text('Manage Bookings Under Department'),
          );
          await settle(tester);
        }

        testWidgets('needs Manage Departments', (tester) async {
          await showSettings(tester, departments: false);
          expect(
            find.text('Turn on Manage Departments to use this.'),
            findsOneWidget,
          );
          final toggle = find.byType(MyToggleButton).last;
          await tester.tap(toggle, warnIfMissed: false);
          await settle(tester);
          expect(
            find.text('Turn on Manage Departments to use this.'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });

        testWidgets('on by default; turning it off asks before saving',
            (tester) async {
          await showSettings(tester, departments: true);
          expect(
            find.textContaining('belongs to the department it was made in'),
            findsOneWidget,
          );
          await tester.tap(find.byType(MyToggleButton).last);
          await settle(tester);
          expect(
            find.textContaining('Every staff member sees all bookings'),
            findsOneWidget,
          );
          final save = find.text('Save Settings');
          await tester.ensureVisible(save);
          await settle(tester);
          await tester.tap(save);
          await settle(tester);
          expect(
            find.text('Stop Managing Bookings Under Department?'),
            findsOneWidget,
          );
          // Cancel: nothing is saved.
          await tester.tap(find.text('Cancel'));
          await settle(tester);
          expect(
            ShopProvider().userShop()!.manageBookingsUnderDepartment,
            isNull,
          );
          expect(tester.takeException(), isNull);
        });

        testWidgets('shows Off when saved off', (tester) async {
          await showSettings(tester, departments: true, setting: false);
          expect(
            find.textContaining('Every staff member sees all bookings'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });
      });
    });
  }
}
