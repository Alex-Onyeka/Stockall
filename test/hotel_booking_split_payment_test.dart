import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_current_shop/temp_current_shop.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/local_database/shop_current/current_shop_func.dart';
import 'package:stockall/pages/bookings/components/booking_payment_selector.dart';
import 'package:stockall/pages/bookings/components/booking_split_payment.dart';
import 'package:stockall/providers/shop_provider.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Booking payments: plain Bank unless a custom bank is picked, and the
// add-as-you-go split (BookingSplitPayment, like Make Sales).

class _MemoryAsyncStorage extends GotrueAsyncStorage {
  final _items = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _items[key];

  @override
  Future<void> setItem({required String key, required String value}) async =>
      _items[key] = value;

  @override
  Future<void> removeItem({required String key}) async => _items.remove(key);
}

final gtb = PaymentMethod(uuid: 'bank-gtb', bankName: 'GTBank');
final opay = PaymentMethod(uuid: 'bank-opay', bankName: 'Opay', type: 2);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('stockall_booking_split');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async => dir.path,
        );
    try {
      await Supabase.initialize(
        url: 'http://localhost',
        anonKey: 'test-anon-key',
        authOptions: FlutterAuthClientOptions(
          localStorage: const EmptyLocalStorage(),
          pkceAsyncStorage: _MemoryAsyncStorage(),
          detectSessionInUri: false,
          autoRefreshToken: false,
        ),
      );
    } catch (_) {}
    Hive.init(dir.path);
    await CurrentShopFunc().init();
    await CurrentShopFunc().currentShopBox.add(
      TempCurrentShop(currentShopId: 1),
    );
    ShopProvider().userShops = [
      TempShopClass(
        shopId: 1,
        createdAt: DateTime.utc(2026),
        userId: 'owner-1',
        name: 'Shop',
        currency: 'NGN',
        isVerified: true,
        applyVAT: false,
        manageInventoryStorage: false,
        wholeSale: false,
        manageDepartments: false,
        printSalesDocket: false,
        closeSaleTimeString: null,
        trackCart: false,
        accessPin: null,
        manageProductions: false,
        manageProductionsStorage: false,
        manageProductionItems: false,
        customerPercentageReward: 0,
        manageCustomerReward: false,
        manageCustomerAccount: true,
        manageHotel: true,
        customPaymentMethods: [gtb, opay],
      ),
    ];
  });

  group('split rows', () {
    final banks = [gtb, opay];

    test('entries use bank names, in order, without zeros', () {
      final entries = bookingSplitEntries(const [
        BookingSplitRow(PaymentMethods.cash, 10000),
        BookingSplitRow('bank-gtb', 15000),
        BookingSplitRow(PaymentMethods.bank, 0),
        BookingSplitRow(PaymentMethods.account, 5000),
      ], banks);
      expect(entries.map((e) => e.method), [
        PaymentMethods.cash,
        'GTBank',
        PaymentMethods.account,
      ]);
      expect(entries.map((e) => e.amount), [10000, 15000, 5000]);
      expect(PaymentBreakdown(entries).bank, 15000);
    });

    test('plain Bank is its own entry next to a custom bank', () {
      final entries = bookingSplitEntries(const [
        BookingSplitRow(PaymentMethods.bank, 2000),
        BookingSplitRow('bank-opay', 3000),
      ], banks);
      expect(entries.map((e) => e.method), [PaymentMethods.bank, 'Opay']);
    });

    test('the selected bank is the only custom bank with an amount', () {
      expect(
        bookingSplitSelectedBank(const [
          BookingSplitRow(PaymentMethods.cash, 100),
          BookingSplitRow('bank-gtb', 200),
          BookingSplitRow('bank-opay', 0),
        ], banks),
        gtb,
      );
      expect(
        bookingSplitSelectedBank(const [
          BookingSplitRow('bank-gtb', 200),
          BookingSplitRow('bank-opay', 50),
        ], banks),
        isNull,
      );
      expect(
        bookingSplitSelectedBank(const [
          BookingSplitRow(PaymentMethods.bank, 200),
        ], banks),
        isNull,
      );
    });

    test('a new method starts with what is left; Account up to its balance', () {
      expect(
        bookingSplitStartAmount(
          key: PaymentMethods.cash,
          total: 30000,
          alreadySplit: 0,
        ),
        30000,
      );
      expect(
        bookingSplitStartAmount(
          key: 'bank-gtb',
          total: 30000,
          alreadySplit: 35000,
        ),
        0,
      );
      expect(
        bookingSplitStartAmount(
          key: PaymentMethods.account,
          total: 30000,
          alreadySplit: 10000,
          accountBalance: 5000,
        ),
        5000,
      );
      expect(
        bookingSplitStartAmount(
          key: PaymentMethods.account,
          total: 30000,
          alreadySplit: 10000,
          accountBalance: -100,
        ),
        0,
      );
    });

    test('available: Cash, Bank, each custom bank, then Account if allowed', () {
      expect(
        bookingSplitAvailableKeys(
          active: const [],
          banks: banks,
          accountAllowed: true,
        ),
        [
          PaymentMethods.cash,
          PaymentMethods.bank,
          'bank-gtb',
          'bank-opay',
          PaymentMethods.account,
        ],
      );
      expect(
        bookingSplitAvailableKeys(
          active: const [PaymentMethods.cash, 'bank-gtb'],
          banks: banks,
          accountAllowed: false,
        ),
        [PaymentMethods.bank, 'bank-opay'],
      );
    });

    test('an empty split asks for a method; a short one must add up', () {
      expect(
        validateBookingPayment(amount: 500, balance: 500, entries: const []),
        'Add a payment method to the split.',
      );
      expect(
        validateBookingPayment(
          amount: 500,
          balance: 500,
          entries: [PaymentEntry(method: PaymentMethods.cash, amount: 300)],
        ),
        isNotNull,
      );
    });

    test('the choice: Split saves its entries, Bank its name or plain Bank', () {
      final split = BookingPaymentChoice(
        option: BookingPaymentOption.split,
        splitEntries: [PaymentEntry(method: 'GTBank', amount: 500)],
      );
      expect(split.entriesFor(500).single.method, 'GTBank');
      const plain = BookingPaymentChoice(option: BookingPaymentOption.bank);
      expect(plain.entriesFor(500).single.method, PaymentMethods.bank);
      final custom = BookingPaymentChoice(
        option: BookingPaymentOption.bank,
        bank: opay,
      );
      expect(custom.entriesFor(500).single.method, 'Opay');
    });
  });

  Widget host(Widget child) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ChangeNotifierProvider<ShopProvider>.value(value: ShopProvider()),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    );
  }

  Future<void> addMethod(WidgetTester tester, String label) async {
    await tester.tap(find.text('+ Add Payment Method'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('split: add, type and remove methods like Make Sales', (
    tester,
  ) async {
    List<BookingSplitRow> rows = const [];
    await tester.pumpWidget(
      host(
        BookingSplitPayment(
          amount: 30000,
          accountBalance: 5000,
          onChanged: (r) => rows = r,
        ),
      ),
    );
    expect(find.text('No payment methods selected yet.'), findsOneWidget);

    // The first method takes the whole amount.
    await addMethod(tester, 'Cash');
    expect(find.text('No payment methods selected yet.'), findsNothing);
    expect(rows.single.key, PaymentMethods.cash);
    expect(rows.single.amount, 30000);

    // Nothing is left, so the next starts empty; type into it.
    await addMethod(tester, 'GTBank');
    expect(rows.map((r) => r.key), [PaymentMethods.cash, 'bank-gtb']);
    expect(rows.last.amount, 0);
    await tester.enterText(
      find.byKey(const ValueKey('booking-split-bank-gtb')),
      '10000',
    );
    await tester.pumpAndSettle();
    expect(rows.last.amount, 10000);

    // Remove Cash; Account then starts at its balance (5,000 of 20,000).
    await tester.tap(find.byTooltip('Remove Cash'));
    await tester.pumpAndSettle();
    expect(rows.map((r) => r.key), ['bank-gtb']);
    await addMethod(tester, 'Customer Account');
    expect(rows.last.key, PaymentMethods.account);
    expect(rows.last.amount, 5000);

    final entries = bookingSplitEntries(rows, [gtb, opay]);
    expect(entries.map((e) => e.method), ['GTBank', PaymentMethods.account]);
    expect(bookingSplitSelectedBank(rows, [gtb, opay]), gtb);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bank: no custom bank picked by default; tap again to clear', (
    tester,
  ) async {
    BookingPaymentChoice? choice;
    await tester.pumpWidget(
      host(
        BookingPaymentSelector(
          amount: 20000,
          initial: const BookingPaymentChoice(
            option: BookingPaymentOption.bank,
          ),
          onChanged: (c) => choice = c,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Select Bank Account (Optional):'), findsOneWidget);
    // Nothing reported yet: the parent's initial choice (plain Bank) holds.
    expect(choice, isNull);

    await tester.tap(find.text('Opay'));
    await tester.pumpAndSettle();
    expect(choice!.bank, opay);
    expect(choice!.entriesFor(20000).single.method, 'Opay');

    await tester.tap(find.text('Opay'));
    await tester.pumpAndSettle();
    expect(choice!.bank, isNull);
    expect(choice!.entriesFor(20000).single.method, PaymentMethods.bank);
    expect(tester.takeException(), isNull);
  });
}
