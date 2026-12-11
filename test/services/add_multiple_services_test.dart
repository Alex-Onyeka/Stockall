import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/add_service/add_service_page.dart';
import 'package:stockall/pages/services/add_service/components/service_draft.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/services_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Add Service's "Add Multiple", as Add Room's: a switch shown only
// when adding, a card per service (name, Fixed / Unit-Based, unit,
// price, cost, Allow Custom Price), "Add Another Service" and "Create
// Services". Each filled card is created as a single add would be
// (Hive, then the sync queue: offline here), after the Add Services
// check, the batch checks and "Create Services?". Blank cards are
// skipped. At a phone width (400) and a desktop width (1400).
//
// Creates run on the real clock and come first: a log on the fake
// clock would hang every later save.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpServiceSales();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (call) async => throw PlatformException(code: 'offline'),
        );
    ConnectivityProvider().isConnected = false;
    currentUser().access.add(Authorizations().addServices);
  });
  tearDownAll(tearDownHotelHarness);

  const sizes = {'mobile': narrow, 'desktop': desktop};
  final page = find.byType(AddServicePage);
  final confirm = find.byType(ConfirmationAlert);
  Finder inConfirm(String text) =>
      find.descendant(of: confirm, matching: find.text(text));
  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> openPage(WidgetTester tester, Size size, {bool edit = false}) async {
    await pumpSales(
      tester,
      Scaffold(
        body: Center(
          child: Builder(
            builder:
                (context) => TextButton(
                  onPressed:
                      () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder:
                              (_) => AddServicePage(
                                service:
                                    edit
                                        ? ServicesProvider().services
                                            .firstWhere(
                                              (s) => s.uuid == consultUuid,
                                            )
                                        : null,
                              ),
                        ),
                      ),
                  child: const Text('open'),
                ),
          ),
        ),
      ),
      size: size,
    );
    await tester.tap(find.text('open'));
    await settle(tester);
  }

  Future<void> tapIn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  // On the real clock, for taps that lead to a save (the create runs
  // in the zone of the tap that opened "Create Services?").
  Future<void> tapReal(WidgetTester tester, Finder finder, {int ms = 50}) async {
    await tester.ensureVisible(finder);
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(Duration(milliseconds: ms));
    });
    await settle(tester);
  }

  Future<void> turnOn(WidgetTester tester) async {
    await tapIn(tester, key('addMultipleServicesSwitch'));
    expect(find.text('New Services'), findsOneWidget);
    expect(key('serviceDraftName-1'), findsOneWidget);
  }

  Future<void> addCard(WidgetTester tester) async {
    await tapIn(tester, key('addAnotherService'));
  }

  Future<void> type(WidgetTester tester, String k, String text) async {
    await tester.ensureVisible(key(k));
    await tester.enterText(key(k), text);
    await tester.pump();
  }

  Future<void> pickUnit(WidgetTester tester, int card, String unit) async {
    await tapIn(tester, key('serviceDraftUnit-$card'));
    await tester.enterText(find.byType(TextField).last, unit.substring(0, 4));
    await settle(tester);
    await tester.tap(find.text(unit).last);
    await settle(tester);
    await tester.tap(find.byIcon(Icons.check).last);
    await settle(tester);
  }

  // The "Check the Services" alert's message, then closes it.
  Future<void> expectCheck(WidgetTester tester, String message) async {
    final alert = find.byType(InfoAlert);
    expect(find.descendant(of: alert, matching: find.text('Check the Services')),
        findsOneWidget);
    expect(find.descendant(of: alert, matching: find.text(message)),
        findsOneWidget);
    await tester.tap(find.descendant(of: alert, matching: find.text('Close')));
    await settle(tester);
  }

  group('creates (real clock)', () {
    // One service fails: Unit-Based with no unit is refused by
    // createService (an invalid pricing configuration). Only its uuid
    // comes back; the others are created, each in Hive and queued.
    test('createServices returns only the failed uuid', () async {
      final provider = ServicesProvider();
      final before = provider.services.length;
      final queued = ServicesFunc().pendingCount();
      ServiceModel service(String uuid, {bool noUnit = false}) => ServiceModel(
        uuid: uuid,
        shopId: 1,
        name: 'Batch $uuid',
        price: 1000,
        pricingMethod:
            noUnit
                ? ServicePricingMethod.unitBased.value
                : ServicePricingMethod.fixed.value,
        createdAt: created,
        updatedAt: created,
      );
      final failed = await provider.createServices([
        service('batch-ok-1'),
        service('batch-bad', noUnit: true),
        service('batch-ok-2'),
      ]);
      expect(failed, ['batch-bad']);
      expect(provider.services.length, before + 2);
      for (final uuid in ['batch-ok-1', 'batch-ok-2']) {
        expect(provider.services.where((s) => s.uuid == uuid), hasLength(1));
        expect(ServicesFunc().getService(uuid), isNotNull);
      }
      expect(provider.services.where((s) => s.uuid == 'batch-bad'), isEmpty);
      expect(ServicesFunc().getService('batch-bad'), isNull);
      expect(ServicesFunc().pendingCount(), queued + 2);
    });

    // The page's step after that result: cards built as the page
    // builds them (the middle one Unit-Based with no unit, which the
    // page's checks would stop; here it reaches createService and
    // fails), created by the provider, then split as the page does.
    test('the page keeps only the failed card (with createServices\' '
        'result)', () async {
      final provider = ServicesProvider();
      final before = provider.services.length;
      ServiceDraft draft(String name, {bool unitBased = false}) =>
          ServiceDraft()
            ..nameController.text = name
            ..priceController.text = '1,000'
            ..method =
                unitBased
                    ? ServicePricingMethod.unitBased
                    : ServicePricingMethod.fixed;
      final blank = ServiceDraft();
      final drafts = [
        draft('Split One'),
        draft('Split Bad', unitBased: true),
        blank,
        draft('Split Two'),
      ];
      final failed = await provider.createServices([
        for (final d in drafts.where((d) => d.hasContent))
          d.toService(shopId: 1, departments: const [], now: created),
      ]);
      expect(failed, [drafts[1].uuid]);
      expect(provider.services.length, before + 2);

      final split = splitFailedDrafts(drafts, failed);
      expect(split.keep, [drafts[1]]);
      expect(split.keep.single.nameController.text, 'Split Bad');
      // The created two and the blank card go.
      expect(split.drop, [drafts[0], blank, drafts[3]]);
      for (final d in drafts) {
        d.dispose();
      }
    });

    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('three services at once, each as a single add; a blank '
          'card is skipped ($where)', (tester) async {
        final before = ServicesProvider().services.length;
        final queued = ServicesFunc().pendingCount();
        await openPage(tester, size);
        await turnOn(tester);

        // 1: fixed.
        await type(tester, 'serviceDraftName-1', 'Wash $where');
        await type(tester, 'serviceDraftPrice-1', '1500');
        await type(tester, 'serviceDraftCost-1', '500');
        // 2: unit-based, per Kilometer.
        await addCard(tester);
        await type(tester, 'serviceDraftName-2', 'Delivery $where');
        await tapIn(
          tester,
          key('serviceDraftMethod-2-${ServicePricingMethod.unitBased.value}'),
        );
        await pickUnit(tester, 2, 'Kilometer(s)');
        await type(tester, 'serviceDraftPrice-2', '200');
        // 3: a custom price allowed.
        await addCard(tester);
        await type(tester, 'serviceDraftName-3', 'Tailoring $where');
        await type(tester, 'serviceDraftPrice-3', '3000');
        await tapIn(tester, key('serviceDraftCustomPrice-3'));
        // 4: left blank.
        await addCard(tester);

        await tapReal(tester, key('createServices'));
        expect(inConfirm('Create Services?'), findsOneWidget);
        expect(
          inConfirm('Are you sure you want to create 3 services?'),
          findsOneWidget,
        );
        await tapReal(tester, inConfirm('Proceed'), ms: 1500);

        expect(page, findsNothing);
        final services = ServicesProvider().services;
        expect(services.length, before + 3);
        final wash = services.singleWhere((s) => s.name == 'Wash $where');
        final delivery = services.singleWhere(
          (s) => s.name == 'Delivery $where',
        );
        final tailoring = services.singleWhere(
          (s) => s.name == 'Tailoring $where',
        );
        expect(wash.pricingMethodEnum, ServicePricingMethod.fixed);
        expect(wash.effectivePrice, 1500);
        expect(wash.cost, 500);
        expect(wash.setCustomPrice, isFalse);
        expect(delivery.pricingMethodEnum, ServicePricingMethod.unitBased);
        expect(delivery.pricingConfig.unitName, 'Kilometer(s)');
        expect(delivery.effectivePrice, 200);
        expect(tailoring.setCustomPrice, isTrue);
        for (final service in [wash, delivery, tailoring]) {
          // As a single add: available, single price, default statuses.
          expect(service.serviceStatusEnum, ServiceStatus.available);
          expect(service.useMultiplePrices, isFalse);
          expect(
            service.saleStatuses.map((s) => s.key),
            isNotEmpty,
          );
          // In Hive and queued for sync.
          expect(ServicesFunc().getService(service.uuid), isNotNull);
        }
        expect(ServicesFunc().pendingCount(), queued + 3);
      });
    }
  });

  group('no creates', () {
    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('the switch only when adding, not editing ($where)', (
        tester,
      ) async {
        await openPage(tester, size);
        expect(key('addMultipleServicesSwitch'), findsOneWidget);
        expect(find.text('New Service'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        currentUser().access.add(Authorizations().updateServices);
        addTearDown(
          () => currentUser().access.remove(Authorizations().updateServices),
        );
        await openPage(tester, size, edit: true);
        expect(find.text('Edit Service'), findsOneWidget);
        expect(key('addMultipleServicesSwitch'), findsNothing);
      });

      testWidgets('the checks: nothing filled, no name, no unit, the same '
          'name twice, an existing name ($where)', (tester) async {
        final before = ServicesProvider().services.length;
        await openPage(tester, size);
        await turnOn(tester);

        await tapIn(tester, key('createServices'));
        await expectCheck(
          tester,
          'Add at least one service. Enter a name for each service you '
          'want to create.',
        );

        await type(tester, 'serviceDraftPrice-1', '1000');
        await tapIn(tester, key('createServices'));
        await expectCheck(
          tester,
          'Service 1 has no name. Enter a name, or remove the service.',
        );

        await type(tester, 'serviceDraftName-1', 'Pressing');
        await addCard(tester);
        await type(tester, 'serviceDraftName-2', 'pressing ');
        await tapIn(tester, key('createServices'));
        await expectCheck(
          tester,
          'Services 1 and 2 are both named "Pressing". Each service '
          'needs its own name.',
        );

        await type(tester, 'serviceDraftName-2', 'Mileage');
        await tapIn(
          tester,
          key('serviceDraftMethod-2-${ServicePricingMethod.unitBased.value}'),
        );
        await tapIn(tester, key('createServices'));
        await expectCheck(
          tester,
          'Service 2 is Unit-Based and needs a unit (e.g. Hour, KM, Day).',
        );

        await tapIn(
          tester,
          key('serviceDraftMethod-2-${ServicePricingMethod.fixed.value}'),
        );
        await type(tester, 'serviceDraftName-2', 'consultation');
        await tapIn(tester, key('createServices'));
        await expectCheck(
          tester,
          'A service named "consultation" already exists (Service 2). '
          'Choose another name.',
        );
        expect(ServicesProvider().services.length, before);
      });

      testWidgets('without Add Services nothing is created ($where)', (
        tester,
      ) async {
        currentUser().access.remove(Authorizations().addServices);
        addTearDown(
          () => currentUser().access.add(Authorizations().addServices),
        );
        final before = ServicesProvider().services.length;
        await openPage(tester, size);
        await turnOn(tester);
        await type(tester, 'serviceDraftName-1', 'Not Allowed $where');
        await tapIn(tester, key('createServices'));
        expect(find.text('Not Allowed'), findsOneWidget);
        expect(
          find.text('You need the Add Services permission to add a service.'),
          findsOneWidget,
        );
        expect(confirm, findsNothing);
        expect(ServicesProvider().services.length, before);
      });

      testWidgets('Cancel on "Create Services?" creates nothing; removing a '
          'filled card and switching back ask first ($where)', (tester) async {
        final before = ServicesProvider().services.length;
        await openPage(tester, size);
        await turnOn(tester);
        await type(tester, 'serviceDraftName-1', 'Kept $where');
        await tapIn(tester, key('createServices'));
        expect(inConfirm('Create Services?'), findsOneWidget);
        expect(
          inConfirm('Are you sure you want to create 1 service?'),
          findsOneWidget,
        );
        await tapIn(tester, inConfirm('Cancel'));
        expect(page, findsOneWidget);
        expect(ServicesProvider().services.length, before);

        await addCard(tester);
        await type(tester, 'serviceDraftName-2', 'Second');
        await tapIn(tester, key('removeServiceDraft-2'));
        expect(inConfirm('Remove Entry 2?'), findsOneWidget);
        await tapIn(tester, inConfirm('Proceed'));
        expect(key('serviceDraftName-2'), findsNothing);

        await tapIn(tester, key('addMultipleServicesSwitch'));
        expect(inConfirm('Add a Single Service?'), findsOneWidget);
        await tapIn(tester, inConfirm('Cancel'));
        expect(find.text('New Services'), findsOneWidget);
        await tapIn(tester, key('addMultipleServicesSwitch'));
        await tapIn(tester, inConfirm('Proceed'));
        expect(find.text('New Service'), findsOneWidget);
        expect(key('serviceDraftName-1'), findsNothing);
      });
    }
  });

  group('the batch checks', () {
    ServiceBatchEntry entry(
      String name, {
      bool price = true,
      bool unitBased = false,
      String unit = '',
    }) => ServiceBatchEntry(
      name: name,
      hasPrice: price,
      hasCost: false,
      isUnitBased: unitBased,
      unitName: unit,
    );

    test('blank cards are skipped; a unit-based card with a unit passes', () {
      expect(
        validateServiceBatch(
          entries: [
            entry('Wash'),
            entry('', price: false),
            entry('Delivery', unitBased: true, unit: 'Km'),
          ],
          existingNames: const ['Consultation'],
        ),
        isNull,
      );
    });

    test('names are compared trimmed and without case', () {
      expect(
        validateServiceBatch(
          entries: [entry(' Wash'), entry('WASH ')],
          existingNames: const [],
        ),
        contains('both named'),
      );
      expect(
        validateServiceBatch(
          entries: [entry(' consultation ')],
          existingNames: const ['Consultation'],
        ),
        contains('already exists'),
      );
    });
  });
}
