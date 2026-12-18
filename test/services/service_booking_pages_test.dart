import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/pages/services/add_service/add_service_page.dart';
import 'package:stockall/pages/services/record_service/record_service_page.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/providers/service_attendants_provider.dart';
import 'package:stockall/providers/service_records_provider.dart';
import 'package:stockall/providers/sub_staff_provider.dart';
import 'package:stockall/providers/user_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// The booking form and the booking's details page, at phone and desktop
// widths. They stop short of saving: that is covered by the provider
// tests.
final _records = ServiceRecordsProvider();

ServiceModel _haircut({double price = 5000}) => ServiceModel(
  uuid: 'svc-hair',
  shopId: 1,
  name: 'Haircut',
  price: price,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);

ServiceRecord _booking({
  double paid = 0,
  DateTime? start,
  DateTime? cancelledAt,
}) {
  final from = start ?? DateTime.now().add(const Duration(hours: 3));
  return ServiceRecord(
    uuid: 'page-rec-0000-0000-0000-000000000000',
    shopId: 1,
    serviceUuid: 'svc-hair',
    serviceName: 'Haircut',
    start: from,
    end: from.add(const Duration(hours: 1)),
    unitPrice: 5000,
    subtotal: 5000,
    amount: 5000,
    amountPaid: paid,
    cancelledAt: cancelledAt,
    staffId: 'staff-a',
    staffName: 'Ada',
    createdAt: DateTime.now(),
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  required Size size,
}) async {
  await pumpSales(
    tester,
    ChangeNotifierProvider<SubStaffProvider>.value(
      value: SubStaffProvider(),
      child: page,
    ),
    size: size,
  );
}

const _details = ServiceRecordDetailsPage(
  recordUuid: 'page-rec-0000-0000-0000-000000000000',
);

void _signedInWith(List<String> access) =>
    UserProvider().currentUserMain!.access = access;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(setUpServiceSales);
  tearDownAll(tearDownHotelHarness);

  setUp(() {
    _records.recordsMain = [];
    ServiceAttendantsProvider().attendantsMain = [
      ServiceAttendant(uuid: 'att-ada', shopId: 1, name: 'Ada'),
      ServiceAttendant(
        uuid: 'att-bola',
        shopId: 1,
        name: 'Bola',
        isActive: false,
      ),
    ];
    _signedInWith([
      Authorizations().viewAllServices,
      Authorizations().updateServiceRecord,
    ]);
  });

  for (final (name, size) in [('mobile', narrow), ('desktop', desktop)]) {
    group(name, () {
      testWidgets('editing keeps the price it was booked at', (tester) async {
        await _pump(
          tester,
          RecordServicePage(
            service: _haircut(price: 6000),
            editingRecord: _booking(),
          ),
          size: size,
        );
        expect(tester.takeException(), isNull);
        expect(find.textContaining('5,000'), findsWidgets);
        expect(find.textContaining('The service is now'), findsOneWidget);

        await tester.ensureVisible(find.text('Use New Price'));
        await tester.tap(find.text('Use New Price'));
        await tester.pump();
        expect(find.textContaining('5,000'), findsNothing);
        expect(find.textContaining('6,000'), findsWidgets);
      });

      testWidgets('Add Payment needs Update Service Record', (tester) async {
        _records.recordsMain = [_booking()];
        Widget page() =>
            const ServiceRecordDetailsPage(
              recordUuid: 'page-rec-0000-0000-0000-000000000000',
            );
        await _pump(tester, page(), size: size);
        expect(find.text('Add Payment'), findsOneWidget);
        expect(find.textContaining('Pay Balance'), findsOneWidget);

        _signedInWith([Authorizations().viewAllServices]);
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, page(), size: size);
        expect(find.text('Add Payment'), findsNothing);
        expect(find.textContaining('Pay Balance'), findsNothing);
      });

      testWidgets('money kept on a cancelled booking can be refunded', (
        tester,
      ) async {
        _signedInWith([
          Authorizations().updateServiceRecord,
          Authorizations().refundServiceRecord,
        ]);
        _records.recordsMain = [
          _booking(paid: 2000, cancelledAt: DateTime.now()),
        ];
        await _pump(
          tester,
          const ServiceRecordDetailsPage(
            recordUuid: 'page-rec-0000-0000-0000-000000000000',
          ),
          size: size,
        );
        await tester.tap(find.byType(PopupMenuButton<String>));
        await tester.pumpAndSettle();
        expect(find.text('Cancel Record'), findsNothing);
        await tester.tap(find.text('Refund Payment'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Held on this cancelled'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a booking ahead can be started but not ended', (
        tester,
      ) async {
        _records.recordsMain = [_booking()];
        await _pump(tester, _details, size: size);
        expect(find.text('Start Service'), findsOneWidget);
        expect(find.text('End Service'), findsNothing);

        await tester.tap(find.text('Start Service'));
        await tester.pumpAndSettle();
        expect(find.text('Start Early?'), findsOneWidget);
      });

      testWidgets('one past its end shows as running over', (tester) async {
        _records.recordsMain = [
          _booking(start: DateTime.now().subtract(const Duration(hours: 2))),
        ];
        await _pump(tester, _details, size: size);
        expect(find.text('Running Over'), findsOneWidget);
        expect(find.text('End Service'), findsOneWidget);
      });

      testWidgets('a no-show asks about the deposit, Keep picked', (
        tester,
      ) async {
        _records.recordsMain = [
          _booking(
            paid: 2000,
            start: DateTime.now().subtract(const Duration(minutes: 10)),
          ),
        ];
        Future<void> openDialog() async {
          await _pump(tester, _details, size: size);
          await tester.tap(find.byType(PopupMenuButton<String>));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Mark as No-Show'));
          await tester.pumpAndSettle();
        }

        ChoiceChip chip(String label) =>
            tester.widget(find.widgetWithText(ChoiceChip, label));

        await openDialog();
        expect(chip('Keep').selected, isTrue);
        // Refunding needs its own permission.
        expect(chip('Refund').onSelected, isNull);
        expect(find.textContaining('Refund Service Record'), findsOneWidget);

        _signedInWith([
          Authorizations().updateServiceRecord,
          Authorizations().refundServiceRecord,
        ]);
        await tester.pumpWidget(const SizedBox());
        await openDialog();
        expect(chip('Keep').selected, isTrue);
        await tester.tap(find.widgetWithText(ChoiceChip, 'Refund'));
        await tester.pumpAndSettle();
        expect(find.text('Refund Method'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('deleting needs Delete Service Record', (tester) async {
        _records.recordsMain = [_booking()];
        await _pump(tester, _details, size: size);
        await tester.tap(find.byType(PopupMenuButton<String>));
        await tester.pumpAndSettle();
        expect(find.text('Cancel Record'), findsOneWidget);
        expect(find.text('Delete Record'), findsNothing);

        _signedInWith([Authorizations().deleteServiceRecord]);
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, _details, size: size);
        await tester.tap(find.byType(PopupMenuButton<String>));
        await tester.pumpAndSettle();
        expect(find.text('Cancel Record'), findsNothing);
        expect(find.text('Delete Record'), findsOneWidget);
      });

      testWidgets('booking fills in the end from the duration', (tester) async {
        await _pump(
          tester,
          RecordServicePage(service: _haircut()),
          size: size,
        );
        expect(find.text('Open-ended'), findsOneWidget);
        expect(find.textContaining('Add a duration'), findsOneWidget);

        await tester.pumpWidget(const SizedBox());
        await _pump(
          tester,
          RecordServicePage(service: _haircut()..durationMinutes = 45),
          size: size,
        );
        expect(find.text('Open-ended'), findsNothing);
        // Clearing it makes the booking open-ended.
        await tester.tap(find.byIcon(Icons.close).first);
        await tester.pump();
        expect(find.text('Open-ended'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('the free attendant is picked, others can be', (
        tester,
      ) async {
        ServiceAttendantsProvider().attendantsMain = [
          ServiceAttendant(uuid: 'att-ada', shopId: 1, name: 'Ada'),
          ServiceAttendant(uuid: 'att-bola', shopId: 1, name: 'Bola'),
        ];
        final service =
            _haircut()
              ..durationMinutes = 60
              ..attendantUuids = ['att-ada', 'att-bola'];
        final now = DateTime.now();
        ServiceRecord busy(String uuid, String attendant, int minutes) =>
            ServiceRecord(
              uuid: uuid,
              shopId: 1,
              serviceUuid: 'svc-nails',
              serviceName: 'Nails',
              start: now.subtract(const Duration(minutes: 10)),
              end: now.add(Duration(minutes: minutes)),
              subtotal: 1000,
              amount: 1000,
              createdAt: now,
              attendantUuid: attendant,
              attendantName: attendant,
            );
        bool picked(String name) => find
            .descendant(
              of: find.ancestor(
                of: find.text(name),
                matching: find.byType(Row),
              ),
              matching: find.byIcon(Icons.check_box_rounded),
            )
            .evaluate()
            .isNotEmpty;

        _records.recordsMain = [busy('b1', 'att-ada', 90)];
        await _pump(tester, RecordServicePage(service: service), size: size);
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Busy until'), findsOneWidget);
        expect(picked('Bola'), isTrue);
        expect(picked('Ada'), isFalse);
        expect(find.text('Myself'), findsOneWidget);

        // Multi-select: tapping Ada adds Ada alongside Bola, and flags Ada's clash.
        await tester.ensureVisible(find.text('Ada'));
        await tester.tap(find.text('Ada'));
        await tester.pump();
        expect(picked('Bola'), isTrue);
        expect(picked('Ada'), isTrue);
        expect(find.textContaining('Ada already has Nails'), findsOneWidget);
        await tester.ensureVisible(find.text('Use This Time'));
        await tester.tap(find.text('Use This Time'));
        await tester.pump();
        expect(find.textContaining('Ada already has Nails'), findsNothing);
        expect(picked('Ada'), isTrue);
        expect(picked('Bola'), isTrue);

        // Both staff busy, Myself free: Myself is auto-picked, NOT "Nobody is free".
        _records.recordsMain = [
          busy('b1', 'att-ada', 90),
          busy('b2', 'att-bola', 30),
        ];
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, RecordServicePage(service: service), size: size);
        expect(picked('Myself'), isTrue);
        expect(find.textContaining('Nobody is free'), findsNothing);

        // Everyone including Myself busy: shows "Nobody is free" and soonest free.
        final myId = UserProvider().currentUserMain!.userId!;
        _records.recordsMain = [
          busy('b1', 'att-ada', 90),
          busy('b2', 'att-bola', 30),
          ServiceRecord(
            uuid: 'b3',
            shopId: 1,
            serviceUuid: 'svc-nails',
            serviceName: 'Nails',
            start: now.subtract(const Duration(minutes: 10)),
            end: now.add(const Duration(minutes: 60)),
            subtotal: 1000,
            amount: 1000,
            createdAt: now,
            attendantUserId: myId,
            attendantName: 'Owner',
          ),
        ];
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, RecordServicePage(service: service), size: size);
        expect(
          find.textContaining('Nobody is free at this time. Bola is free'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('editing keeps an attendant who is no longer offered', (
        tester,
      ) async {
        await _pump(
          tester,
          RecordServicePage(
            service: _haircut()..attendantUuids = ['att-ada', 'att-bola'],
            editingRecord: _booking().copyWith(
              attendantUuid: 'att-bola',
              attendantName: 'Bola',
            ),
          ),
          size: size,
        );
        expect(find.text('On this booking'), findsOneWidget);
        expect(find.text('Bola'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('a service without attendants shows no picker', (
        tester,
      ) async {
        await _pump(tester, RecordServicePage(service: _haircut()), size: size);
        expect(find.text('Attendant'), findsNothing);
        expect(find.text('Myself'), findsNothing);
      });

      testWidgets('a double booking is flagged', (tester) async {
        final mine = _booking().copyWith(
          attendantUuid: 'att-ada',
          attendantName: 'Ada',
        );
        final other = ServiceRecord(
          uuid: 'other',
          shopId: 1,
          serviceUuid: 'svc-nails',
          serviceName: 'Nails',
          customerName: 'Chidi',
          start: mine.start,
          end: mine.end,
          subtotal: 1000,
          amount: 1000,
          createdAt: mine.createdAt,
          attendantUuid: 'att-ada',
          attendantName: 'Ada',
        );
        _records.recordsMain = [mine];
        await _pump(tester, _details, size: size);
        expect(find.textContaining('booked twice'), findsNothing);

        _records.recordsMain = [mine, other];
        await tester.pumpWidget(const SizedBox());
        await _pump(tester, _details, size: size);
        expect(
          find.textContaining('Ada is booked twice: Nails for Chidi'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('a service has a duration, a gap and attendants', (
        tester,
      ) async {
        await _pump(
          tester,
          AddServicePage(
            service:
                _haircut()
                  ..durationMinutes = 90
                  ..bufferMinutes = 10
                  ..attendantUuids = ['att-ada'],
          ),
          size: size,
        );
        await tester.pump();
        expect(find.text('Bookings will take 1 hr 30 min.'), findsOneWidget);
        expect(find.text('(1) Attendant Selected'), findsOneWidget);

        final picker = find.text('(1) Attendant Selected');
        await tester.ensureVisible(picker);
        await tester.tap(picker);
        await tester.pumpAndSettle();
        expect(find.text('Ada'), findsOneWidget);
        expect(find.text('Bola (Inactive)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }
}
