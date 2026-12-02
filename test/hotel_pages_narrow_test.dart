import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/book_room_page.dart';
import 'package:stockall/pages/bookings/booking_details/booking_details_page.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_cancel_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_overpayment_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_payment_dialog.dart';
import 'package:stockall/pages/bookings/bookings_list/bookings_page.dart';
import 'package:stockall/pages/bookings/bookings_list/platforms/bookings_mobile.dart';
import 'package:stockall/pages/bookings/components/booking_customer_picker.dart';
import 'package:stockall/pages/bookings/components/room_date_time_picker.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_bookings_section.dart';
import 'package:stockall/pages/customers/customer_details_page/customer_details.dart';
import 'package:stockall/pages/rooms/add_room/add_room_page.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/components/room_price_dialog.dart';
import 'package:stockall/pages/rooms/room_categories/room_categories_page.dart';
import 'package:stockall/pages/rooms/room_details/components/room_calendar_dialog.dart';
import 'package:stockall/pages/rooms/room_details/components/room_pill_switch.dart';
import 'package:stockall/pages/rooms/room_details/components/unavailable_period_dialog.dart';
import 'package:stockall/pages/rooms/room_details/room_details_page.dart';
import 'package:stockall/pages/rooms/rooms_page.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import 'hotel_screen_harness.dart';

// Every hotel page and dialog at phone width (360 x 740). A RenderFlex
// overflow (or any other layout error) is reported to the test and fails
// it: each test ends with takeException() == null, and pages are
// scrolled to the end so lazily built rows are laid out too.

Future<void> expectClean(WidgetTester tester) async {
  await scrollToEnd(tester);
  expect(tester.takeException(), isNull);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpHotelHarness);
  tearDownAll(tearDownHotelHarness);

  group('pages at 360px', () {
    testWidgets('Rooms', (tester) async {
      await pumpHotel(tester, const RoomsPage(isMainTab: true));
      expect(find.text(longRoomName), findsWidgets);
      await expectClean(tester);
    });

    testWidgets('Rooms in select mode', (tester) async {
      RoomsProvider().toggleIsSelectRooms(true);
      addTearDown(() => RoomsProvider().toggleIsSelectRooms(false));
      await pumpHotel(tester, const RoomsPage(isMainTab: true));
      await expectClean(tester);
    });

    testWidgets('Room Details with the Active Booking card', (tester) async {
      await pumpHotel(tester, RoomDetailsPage(roomUuid: hotel.suiteUuid));
      expect(find.text('Active Booking'), findsOneWidget);
      await expectClean(tester);
    });

    testWidgets('Room Details of an unavailable room', (tester) async {
      await pumpHotel(tester, RoomDetailsPage(roomUuid: hotel.chaletUuid));
      await expectClean(tester);
    });

    testWidgets('Room Categories', (tester) async {
      await pumpHotel(tester, const RoomCategoriesPage());
      await expectClean(tester);
    });

    testWidgets('Add Room', (tester) async {
      await pumpHotel(tester, const AddRoomPage());
      await expectClean(tester);
    });

    testWidgets('Edit Room', (tester) async {
      await pumpHotel(tester, AddRoomPage(room: hotel.suite));
      await expectClean(tester);
    });

    testWidgets('Book Room, with Split open', (tester) async {
      await pumpHotel(tester, BookRoomPage(roomUuid: hotel.suiteUuid));
      await expectClean(tester);
      final split = find.text('Split');
      if (split.evaluate().isNotEmpty) {
        await tester.ensureVisible(split.first);
        await tester.tap(split.first);
        await settle(tester);
        await tester.ensureVisible(find.text('+ Add Payment Method'));
        await settle(tester);
        await tester.tap(find.text('+ Add Payment Method'));
        await settle(tester);
        await tester.tap(find.text('Cash').last);
        await settle(tester);
        await tester.ensureVisible(find.text('+ Add Payment Method'));
        await settle(tester);
        await tester.tap(find.text('+ Add Payment Method'));
        await settle(tester);
        await tester.tap(find.text(gtbBank.displayName).last);
        await settle(tester);
      }
      await expectClean(tester);
    });

    testWidgets('Book Room, fixed discount and part payment', (tester) async {
      await pumpHotel(tester, BookRoomPage(roomUuid: hotel.suiteUuid));
      await tester.ensureVisible(find.text('Fixed Amount'));
      await tester.tap(find.text('Fixed Amount'));
      await settle(tester);
      expect(find.text('Discount Amount'), findsOneWidget);
      final part = find.text('Part Payment');
      await tester.ensureVisible(part);
      await tester.tap(part);
      await settle(tester);
      await expectClean(tester);
    });

    testWidgets('Book Room, editing', (tester) async {
      await pumpHotel(
        tester,
        BookRoomPage(booking: hotel.booking(hotel.activeBookingUuid)),
      );
      await expectClean(tester);
    });

    for (final tab in BookingListTab.values) {
      testWidgets('Bookings, ${tab.label} tab', (tester) async {
        await pumpHotel(tester, const BookingsPage(isMainTab: true));
        await tester.tap(find.text(tab.label).first);
        await settle(tester);
        await expectClean(tester);
      });
    }

    testWidgets('Bookings with a date range set', (tester) async {
      await pumpHotel(tester, const BookingsPage(isMainTab: true));
      final state = tester.state(find.byType(BookingsMobile)) as dynamic;
      final now = DateTime.now();
      state.setState(() {
        state.pickedDays = BookingDays.range(
          now.subtract(const Duration(days: 40)),
          now.add(const Duration(days: 40)),
        );
      });
      await settle(tester);
      expect(find.textContaining('Past bookings:'), findsOneWidget);
      expect(find.text('Clear Date'), findsOneWidget);
      await expectClean(tester);
    });

    testWidgets('Bookings of one room (long title)', (tester) async {
      await pumpHotel(tester, BookingsPage(roomUuid: hotel.suiteUuid));
      await expectClean(tester);
    });

    for (final which in [
      'active',
      'upcoming',
      'overpaid',
      'checked out',
      'cancelled',
    ]) {
      testWidgets('Booking Details, $which', (tester) async {
        final uuid = switch (which) {
          'active' => hotel.activeBookingUuid,
          'upcoming' => hotel.upcomingBookingUuid,
          'overpaid' => hotel.overpaidBookingUuid,
          'checked out' => hotel.checkedOutBookingUuid,
          _ => hotel.cancelledBookingUuid,
        };
        await pumpHotel(tester, BookingDetailsPage(bookingUuid: uuid));
        await expectClean(tester);
      });
    }
  });

  group('dialogs at 360px', () {
    testWidgets('room calendar, then the month list', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => showRoomCalendarDialog(
            context: context,
            roomUuid: hotel.suiteUuid,
          ),
        ),
      );
      await openDialog(tester);
      await expectClean(tester);
      await tester.tap(find.byIcon(Icons.arrow_drop_down_rounded));
      await settle(tester);
      expect(find.text('Choose Month'), findsOneWidget);
      await expectClean(tester);
    });

    testWidgets('Make Room Unavailable (Room Details switch)', (tester) async {
      await pumpHotel(tester, RoomDetailsPage(roomUuid: hotel.suiteUuid));
      final toggle = find.byType(RoomPillSwitch).first;
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await settle(tester);
      expect(find.text('Make Unavailable'), findsOneWidget);
      await expectClean(tester);
    });

    testWidgets('Add Room Category', (tester) async {
      await pumpHotel(tester, const RoomCategoriesPage());
      await tester.tap(find.text('Add Category'));
      await settle(tester);
      await expectClean(tester);
    });

    testWidgets('Rename Category', (tester) async {
      await pumpHotel(tester, const RoomCategoriesPage());
      await tester.tap(find.byTooltip('Rename').last);
      await settle(tester);
      await expectClean(tester);
    });

    testWidgets('booking date and time picker', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => showRoomDateTimePicker(
            context: context,
            room: hotel.suite,
            title: 'Check-in',
            initial: DateTime.now().add(const Duration(days: 3)),
          ),
        ),
      );
      await openDialog(tester);
      await expectClean(tester);
    });

    testWidgets('unavailable period', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) =>
              showUnavailablePeriodDialog(context: context, room: hotel.suite),
        ),
      );
      await openDialog(tester);
      await expectClean(tester);
    });

    testWidgets('room price, new and custom', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => showRoomPriceDialog(
            context: context,
            roomUuid: hotel.suiteUuid,
            currentPrices: hotel.suite.getPrices(),
          ),
        ),
      );
      await openDialog(tester);
      await expectClean(tester);
    });

    testWidgets('room price, editing a custom price', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => showRoomPriceDialog(
            context: context,
            roomUuid: hotel.suiteUuid,
            currentPrices: hotel.suite.getPrices(),
            price: hotel.suite.getPrices().last,
          ),
        ),
      );
      await openDialog(tester);
      await expectClean(tester);
    });

    testWidgets('Add Payment, with Split', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => showAddBookingPaymentDialog(
            context: context,
            booking: hotel.booking(hotel.activeBookingUuid),
          ),
        ),
      );
      await openDialog(tester);
      await expectClean(tester);
      await tester.tap(find.text('Split'));
      await settle(tester);
      await tester.tap(find.text('+ Add Payment Method'));
      await settle(tester);
      await tester.tap(find.text(opayPos.displayName).last);
      await settle(tester);
      await expectClean(tester);
      await tester.tap(find.text('Bank').first);
      await settle(tester);
      await expectClean(tester);
    });

    testWidgets('Cancel, partial refund by bank', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => showCancelBookingDialog(
            context: context,
            booking: hotel.booking(hotel.activeBookingUuid),
          ),
        ),
      );
      await openDialog(tester);
      await expectClean(tester);
      await tester.tap(find.text('Partial Refund'));
      await settle(tester);
      await tester.ensureVisible(find.text('Bank'));
      await tester.tap(find.text('Bank'));
      await settle(tester);
      await expectClean(tester);
    });

    testWidgets('Refund Overpayment by bank', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => showRefundOverpaymentDialog(
            context: context,
            booking: hotel.booking(hotel.overpaidBookingUuid),
          ),
        ),
      );
      await openDialog(tester);
      await tester.tap(find.text('Bank'));
      await settle(tester);
      await expectClean(tester);
    });

    testWidgets('customer picker', (tester) async {
      await pumpHotel(
        tester,
        dialogHost((context) => showBookingCustomerPicker(context: context)),
      );
      await openDialog(tester);
      await expectClean(tester);
    });

    testWidgets('a confirmation', (tester) async {
      await pumpHotel(
        tester,
        dialogHost(
          (context) => confirmHotelAction(
            context: context,
            theme: returnTheme(context, listen: false),
            title: 'Create Booking?',
            message:
                '$longRoomName, Dec 3, 2026 | 12:00 PM to Dec 5, 2026 | 12:00 PM\nAmount: ₦90,000.00\nNot paid now\n\nAre you sure you want to proceed to create this booking?',
          ),
        ),
      );
      await openDialog(tester);
      await expectClean(tester);
    });
  });

  group('Customer Details bookings at 360px', () {
    Widget section(String uuid) => Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(15),
        child: CustomerBookingsSection(customer: customerFixture(uuid: uuid)),
      ),
    );

    testWidgets('the customer\'s bookings, Active first', (tester) async {
      await pumpHotel(tester, section(adaUuid));
      // Active, upcoming, overpaid (upcoming) and cancelled; the
      // checked-out walk-in isn't theirs.
      final rows = find.byType(CustomerBookingRow);
      expect(rows, findsNWidgets(4));
      final first = tester.widget<CustomerBookingRow>(rows.first);
      expect(first.booking.uuid, hotel.activeBookingUuid);
      final last = tester.widget<CustomerBookingRow>(rows.last);
      expect(last.booking.uuid, hotel.cancelledBookingUuid);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Cancelled'), findsOneWidget);
      await expectClean(tester);
    });

    testWidgets('a row opens Booking Details', (tester) async {
      await pumpHotel(tester, section(adaUuid));
      await tester.tap(find.byType(CustomerBookingRow).first);
      await settle(tester);
      final page = tester.widget<BookingDetailsPage>(
        find.byType(BookingDetailsPage),
      );
      expect(page.bookingUuid, hotel.activeBookingUuid);
      await expectClean(tester);
    });

    testWidgets('View All opens their bookings', (tester) async {
      await pumpHotel(tester, section(adaUuid));
      await tester.tap(find.text('View All'));
      await settle(tester);
      expect(find.text('Bookings · $longCustomerName'), findsOneWidget);
      // The All tab: their four bookings, not the walk-in's.
      expect(find.textContaining('Walk-in Guest'), findsNothing);
      await expectClean(tester);
    });

    testWidgets('no bookings: the empty state', (tester) async {
      await pumpHotel(tester, section('cust-none'));
      expect(find.text('No Bookings Yet'), findsOneWidget);
      expect(find.byType(CustomerBookingRow), findsNothing);
      await expectClean(tester);
    });

    testWidgets('Customer Details shows the section with Manage Hotel on', (
      tester,
    ) async {
      await pumpHotel(tester, const CustomerDetails(customerUuid: adaUuid));
      await scrollToEnd(tester);
      expect(find.byType(CustomerBookingsSection), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Customer Details hides it with Manage Hotel off', (
      tester,
    ) async {
      final shop = ShopProvider().userShops.first;
      shop.manageHotel = false;
      addTearDown(() => shop.manageHotel = true);
      await pumpHotel(tester, const CustomerDetails(customerUuid: adaUuid));
      await scrollToEnd(tester);
      expect(find.byType(CustomerBookingsSection), findsNothing);
      expect(find.text('ALL BOOKINGS'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
