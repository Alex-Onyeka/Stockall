import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/add_service/add_service_page.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/services_provider.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Add Service and Edit Service ask "Discard changes?" (Discard / Keep
// editing) before leaving with changes, through every in-app way out:
// the app bar's back button, the system back (Android back, which
// the iOS swipe also goes through as a pop) and any maybePop. With
// nothing changed, or after a save, they leave without asking. At a
// phone width (400) and a desktop width (1400).
//
// The save runs on the real clock and comes first: a log on the fake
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
    currentUser().access.addAll([
      Authorizations().addServices,
      Authorizations().updateServices,
    ]);
  });
  tearDownAll(tearDownHotelHarness);

  const sizes = {'mobile': narrow, 'desktop': desktop};
  final page = find.byType(AddServicePage);
  final prompt = find.byType(ConfirmationAlert);
  Finder inPrompt(String text) =>
      find.descendant(of: prompt, matching: find.text(text));
  final nameField = find.byWidgetPredicate(
    (w) => w is GeneralTextField && w.hint == 'Enter Service Name',
  );
  final priceField = find.byWidgetPredicate(
    (w) => w is MoneyTextfield && w.title == 'Fixed Price',
  );
  String nameText(WidgetTester tester) =>
      tester
          .widget<EditableText>(
            find.descendant(of: nameField, matching: find.byType(EditableText)),
          )
          .controller
          .text;

  // A page with an "open" button that pushes Add (or Edit) Service.
  Future<void> openPage(
    WidgetTester tester,
    Size size, {
    bool edit = false,
  }) async {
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
    expect(page, findsOneWidget);
  }

  // The ways out.
  final exits = <String, Future<void> Function(WidgetTester)>{
    'the app bar back': (tester) async {
      await tester.tap(find.byType(BackButton));
      await settle(tester);
    },
    'the system back': (tester) async {
      await tester.binding.handlePopRoute();
      await settle(tester);
    },
    'maybePop': (tester) async {
      await Navigator.of(tester.element(nameField)).maybePop();
      await settle(tester);
    },
  };

  group('saves (real clock)', () {
    for (final MapEntry(key: where, value: size) in sizes.entries) {
      testWidgets('after a save: leaves without asking ($where)', (
        tester,
      ) async {
        await openPage(tester, size);
        await tester.enterText(nameField, 'Ironing $where');
        await tester.enterText(priceField, '1500');
        await tester.pump();
        final save = find.text('Create Service');
        await tester.ensureVisible(save);
        await tester.runAsync(() async {
          await tester.tap(save);
          await Future<void>.delayed(const Duration(milliseconds: 500));
        });
        await settle(tester);
        expect(prompt, findsNothing);
        expect(page, findsNothing);
        expect(
          ServicesProvider().services.where((s) => s.name == 'Ironing $where'),
          hasLength(1),
        );
      });
    }
  });

  for (final MapEntry(key: where, value: size) in sizes.entries) {
    for (final edit in [false, true]) {
      final mode = edit ? 'Edit' : 'Add';
      for (final MapEntry(key: how, value: exit) in exits.entries) {
        testWidgets('$mode, unchanged: $how leaves without asking '
            '($where)', (tester) async {
          await openPage(tester, size, edit: edit);
          await exit(tester);
          expect(prompt, findsNothing);
          expect(page, findsNothing);
          expect(find.text('open'), findsOneWidget);
        });

        testWidgets('$mode, changed: $how asks; Keep editing stays, '
            'Discard leaves ($where)', (tester) async {
          await openPage(tester, size, edit: edit);
          await tester.enterText(nameField, 'Changed Name');
          await tester.pump();

          await exit(tester);
          expect(inPrompt('Discard changes?'), findsOneWidget);
          expect(inPrompt('Your changes will not be saved.'), findsOneWidget);
          expect(inPrompt('Discard'), findsOneWidget);
          expect(inPrompt('Keep editing'), findsOneWidget);

          await tester.tap(inPrompt('Keep editing'));
          await settle(tester);
          expect(prompt, findsNothing);
          expect(page, findsOneWidget);
          expect(nameText(tester), 'Changed Name');

          await exit(tester);
          await tester.tap(inPrompt('Discard'));
          await settle(tester);
          expect(prompt, findsNothing);
          expect(page, findsNothing);
          expect(find.text('open'), findsOneWidget);
        });
      }
    }

    testWidgets('Edit: a change undone is no change ($where)', (
      tester,
    ) async {
      await openPage(tester, size, edit: true);
      await tester.enterText(nameField, 'Something Else');
      await tester.pump();
      await tester.enterText(nameField, 'Consultation');
      await tester.pump();
      await exits['the system back']!(tester);
      expect(prompt, findsNothing);
      expect(page, findsNothing);
    });

    testWidgets('Add: a non-text change (pricing method) asks ($where)', (
      tester,
    ) async {
      await openPage(tester, size);
      final unitBased = find.widgetWithText(ChoiceChip, 'Unit / Quantity-Based');
      await tester.ensureVisible(unitBased);
      await tester.tap(unitBased);
      await settle(tester);
      await exits['the system back']!(tester);
      expect(inPrompt('Discard changes?'), findsOneWidget);
      await tester.tap(inPrompt('Discard'));
      await settle(tester);
      expect(page, findsNothing);
    });
  }
}
