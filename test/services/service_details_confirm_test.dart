import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/services/services_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/service_details/service_details_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/services_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Service Details asks "Are you sure…?" (the app's ConfirmationAlert)
// before turning a service Available or Unavailable, adding sale
// statuses and removing one. Cancel changes nothing; Proceed saves
// (Hive first, then the sync queue: the device is offline here). At a
// phone width (400) and a desktop width (1400).
//
// Saves run on the real clock (tester.runAsync): a log on the fake
// clock would hang every later save.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await setUpServiceSales();
    // Offline, without a reachability lookup: saves queue for sync.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/connectivity'),
          (call) async => throw PlatformException(code: 'offline'),
        );
    ConnectivityProvider().isConnected = false;
    currentUser().access.add(Authorizations().updateServices);
  });
  tearDownAll(tearDownHotelHarness);

  const sizes = {'mobile': narrow, 'desktop': desktop};

  ServiceModel consult() =>
      ServicesProvider().services.firstWhere((s) => s.uuid == consultUuid);
  List<String> saleKeys() => consult().saleStatuses.map((s) => s.key).toList();
  final confirm = find.byType(ConfirmationAlert);
  Finder inConfirm(String text) =>
      find.descendant(of: confirm, matching: find.text(text));

  Future<void> showPage(WidgetTester tester, Size size) async {
    await pumpSales(
      tester,
      const ServiceDetailsPage(serviceUuid: consultUuid),
      size: size,
    );
  }

  Future<void> tapIn(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await settle(tester);
  }

  // Taps what opens a confirmation, on the real clock: the page saves
  // after `await`ing the answer, so the save runs in the zone of this
  // tap. On the fake clock its log would never finish.
  Future<void> tapOpening(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await settle(tester);
  }

  // Taps a button that saves, on the real clock, and waits for the
  // save to reach the sync queue.
  Future<void> tapSaving(WidgetTester tester, Finder finder) async {
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 800));
    });
    await settle(tester);
  }

  // The update waiting in the sync queue for Consultation (one entry
  // per service: a later update replaces it).
  Map<String, dynamic>? queuedUpdate() {
    final op = ServicesFunc()
        .getPendingSyncOperations()
        .where((op) => op['uuid'] == consultUuid)
        .firstOrNull;
    return op == null ? null : Map<String, dynamic>.from(op['payload'] as Map);
  }

  // Back to the fixture's Consultation (Available; Pending, Completed).
  Future<void> reset(WidgetTester tester) =>
      real(tester, () => loadServices(allServices()));

  for (final MapEntry(key: where, value: size) in sizes.entries) {
    testWidgets('Available toggle: Cancel keeps it, Proceed saves, both '
        'ways ($where)', (tester) async {
      await reset(tester);
      await showPage(tester, size);
      final toggle = find.byKey(const ValueKey('serviceAvailableToggle'));
      expect(consult().serviceStatusEnum, ServiceStatus.available);
      final queuedBefore = queuedUpdate();

      // Cancel: still available, nothing saved.
      await tapOpening(tester, toggle);
      expect(inConfirm('Make Service Unavailable?'), findsOneWidget);
      expect(
        inConfirm(
          'Are you sure you want to make "Consultation" unavailable? '
          'It can\'t be added to a cart while it is unavailable.',
        ),
        findsOneWidget,
      );
      await tapIn(tester, inConfirm('Cancel'));
      expect(confirm, findsNothing);
      expect(consult().serviceStatusEnum, ServiceStatus.available);
      expect(queuedUpdate(), queuedBefore);

      // Proceed: unavailable, saved and queued.
      await tapOpening(tester, toggle);
      await tapSaving(tester, inConfirm('Proceed'));
      expect(consult().serviceStatusEnum, ServiceStatus.unavailable);
      expect(
        ServicesFunc().getService(consultUuid)?.serviceStatusEnum,
        ServiceStatus.unavailable,
      );
      expect(queuedUpdate()?['status'], ServiceStatus.unavailable.value);

      // And back: asks again, the other way.
      await tapOpening(tester, toggle);
      expect(inConfirm('Make Service Available?'), findsOneWidget);
      expect(
        inConfirm('Are you sure you want to make "Consultation" available?'),
        findsOneWidget,
      );
      await tapIn(tester, inConfirm('Cancel'));
      expect(consult().serviceStatusEnum, ServiceStatus.unavailable);
      await tapOpening(tester, toggle);
      await tapSaving(tester, inConfirm('Proceed'));
      expect(consult().serviceStatusEnum, ServiceStatus.available);
      expect(queuedUpdate()?['status'], ServiceStatus.available.value);
      expect(tester.takeException(), isNull);
    });

    testWidgets('adding statuses: Cancel adds nothing, Add saves '
        '($where)', (tester) async {
      await reset(tester);
      await showPage(tester, size);
      expect(saleKeys(), ['pending', 'completed']);

      Future<void> pick() async {
        await tapIn(tester, find.byKey(const ValueKey('addSaleStatus')));
        await tapIn(tester, find.widgetWithText(FilterChip, 'Booked'));
        await tapIn(tester, find.widgetWithText(FilterChip, 'In Progress'));
        // The picker's button, under its title of the same text.
        await tapOpening(tester, find.text('Add Statuses').last);
      }

      await pick();
      expect(inConfirm('Add Statuses?'), findsOneWidget);
      expect(
        inConfirm(
          'Are you sure you want to add Booked and In Progress to this '
          'service\'s sale statuses?',
        ),
        findsOneWidget,
      );
      await tapIn(tester, inConfirm('Cancel'));
      expect(confirm, findsNothing);
      expect(saleKeys(), ['pending', 'completed']);

      await pick();
      await tapSaving(tester, inConfirm('Add'));
      expect(saleKeys(), containsAll(['booked', 'in_progress']));
      expect(saleKeys(), hasLength(4));
      expect(
        ServicesFunc().getService(consultUuid)!.saleStatuses.length,
        4,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('removing a status: Cancel keeps it, Remove saves '
        '($where)', (tester) async {
      await reset(tester);
      await showPage(tester, size);
      final remove = find.byKey(const ValueKey('removeSaleStatus-completed'));

      await tapOpening(tester, remove);
      expect(inConfirm('Remove Status?'), findsOneWidget);
      expect(
        inConfirm(
          'Are you sure you want to remove "Completed" from this '
          'service\'s sale statuses?',
        ),
        findsOneWidget,
      );
      await tapIn(tester, inConfirm('Cancel'));
      expect(confirm, findsNothing);
      expect(saleKeys(), ['pending', 'completed']);

      await tapOpening(tester, remove);
      await tapSaving(tester, inConfirm('Remove'));
      expect(saleKeys(), ['pending']);
      expect(ServicesFunc().getService(consultUuid)!.saleStatuses.length, 1);
      expect(tester.takeException(), isNull);
    });
  }
}
