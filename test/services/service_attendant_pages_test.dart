import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/service_attendants/service_attendants_func.dart';
import 'package:stockall/pages/service_attendants/service_attendant_details/service_attendant_details_page.dart';
import 'package:stockall/pages/service_attendants/service_attendants_page.dart';
import 'package:stockall/providers/service_attendants_provider.dart';
import 'package:stockall/providers/service_records_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// The attendants list, form and details page at phone and desktop widths.
// They stop short of saving: the provider tests cover that.

ServiceRecord _booking(String uuid, DateTime start) => ServiceRecord(
  uuid: uuid,
  shopId: 1,
  serviceUuid: 'svc-hair',
  serviceName: 'Haircut',
  customerName: 'Customer $uuid',
  start: start,
  end: start.add(const Duration(minutes: 30)),
  subtotal: 5000,
  amount: 5000,
  staffId: 'staff-a',
  createdAt: start,
  attendantUuid: 'a1',
  attendantName: 'Bola',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  setUp(() async {
    final a = Authorizations();
    UserProvider().currentUserMain!.access = [
      a.viewAllServices,
      a.viewServiceAttendants,
      a.createServiceAttendants,
      a.updateServiceAttendants,
      a.deleteServiceAttendants,
    ];
    // On the device: the list page reloads them from there.
    await ServiceAttendantsFunc().insertAll([
      ServiceAttendant(uuid: 'a2', shopId: 1, name: 'Away', isActive: false),
      ServiceAttendant(uuid: 'a1', shopId: 1, name: 'Bola', phone: '0800'),
    ]);
    await ServiceAttendantsProvider().getAttendantsOffline();
    ServiceRecordsProvider().recordsMain = [];
  });

  for (final (name, size) in [('mobile', narrow), ('desktop', desktop)]) {
    group(name, () {
      testWidgets('lists attendants, active first', (tester) async {
        await pumpSales(tester, const ServiceAttendantsPage(), size: size);
        expect(tester.takeException(), isNull);
        expect(find.text('2 Attendants'), findsOneWidget);
        expect(find.text('Inactive'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Bola')).dy,
          lessThan(tester.getTopLeft(find.text('Away')).dy),
        );

        await tester.tap(find.text('Add Attendant'));
        await tester.pumpAndSettle();
        expect(find.text('Attendant Name *'), findsOneWidget);
        expect(find.text('Active'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('without Create, there is no Add button', (tester) async {
        UserProvider().currentUserMain!.access = [
          Authorizations().viewServiceAttendants,
        ];
        await pumpSales(tester, const ServiceAttendantsPage(), size: size);
        expect(find.text('Add Attendant'), findsNothing);
      });

      testWidgets('details split bookings and refuse a delete', (tester) async {
        final now = DateTime.now();
        ServiceRecordsProvider().recordsMain = [
          _booking('ahead', now.add(const Duration(days: 2))),
          _booking('past', now.subtract(const Duration(days: 3))),
          _booking('today', now.subtract(const Duration(minutes: 5))),
        ];
        await pumpSales(
          tester,
          const ServiceAttendantDetailsPage(attendantUuid: 'a1'),
          size: size,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('TODAY (1)'), findsOneWidget);
        expect(find.text('UPCOMING (1)'), findsOneWidget);
        expect(find.text('PAST (1)'), findsOneWidget);
        expect(find.textContaining('Customer ahead'), findsOneWidget);

        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(find.text('Can\'t Delete Yet'), findsOneWidget);
        expect(find.textContaining('2 bookings to do'), findsOneWidget);
        expect(find.text('Make Inactive'), findsOneWidget);
      });

      testWidgets('a delete offers to give the bookings away', (tester) async {
        ServiceAttendantsProvider().attendantsMain = [
          ServiceAttendant(uuid: 'a1', shopId: 1, name: 'Bola'),
          ServiceAttendant(uuid: 'a2', shopId: 1, name: 'Away', isActive: false),
          ServiceAttendant(uuid: 'a3', shopId: 1, name: 'Chi'),
        ];
        UserProvider().currentUserMain!.access.add(
          Authorizations().updateServiceRecord,
        );
        ServiceRecordsProvider().recordsMain = [
          _booking('ahead', DateTime.now().add(const Duration(days: 2))),
        ];
        await pumpSales(
          tester,
          const ServiceAttendantDetailsPage(attendantUuid: 'a1'),
          size: size,
        );
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();
        expect(find.text('Give Bookings To'), findsOneWidget);
        expect(find.text('Chi'), findsOneWidget);
        expect(find.text('Reassign'), findsOneWidget);
        expect(find.text('Make Inactive Instead'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
