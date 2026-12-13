import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/helpers/business_session_helper.dart';

TempShopClass _makeShop({
  bool? enableBusinessSessions,
  List<String>? sessionControlledRecords,
}) {
  return TempShopClass(
    shopId: 1,
    createdAt: DateTime(2026, 1, 1),
    userId: 'u1',
    name: 'Test Shop',
    currency: 'NGN',
    isVerified: true,
    manageInventoryStorage: false,
    wholeSale: false,
    manageDepartments: false,
    printSalesDocket: false,
    closeSaleTimeString: null,
    trackCart: false,
    accessPin: '1234',
    manageProductions: false,
    manageProductionsStorage: false,
    manageProductionItems: false,
    customerPercentageReward: 0,
    manageCustomerReward: false,
    manageCustomerAccount: false,
    enableBusinessSessions: enableBusinessSessions,
    sessionControlledRecords: sessionControlledRecords,
  );
}

void main() {
  group('BusinessSession', () {
    test('toJson and fromJson round-trip preserves fields', () {
      final opened = DateTime(2026, 12, 8, 8, 0);
      final closed = DateTime(2026, 12, 8, 11, 0);
      final session = BusinessSession(
        uuid: 'sess-1',
        shopId: 42,
        departmentUuid: 'dept-1',
        departmentName: 'Bar',
        openedAt: opened,
        openedByUserId: 'u-open',
        openedByName: 'Alice',
        closedAt: closed,
        closedByUserId: 'u-close',
        closedByName: 'Bob',
        status: BusinessSessionStatus.closed,
        openMode: BusinessOpenRule.manual,
        closeMode: BusinessCloseRule.manual,
      );

      final decoded = BusinessSession.fromJson(session.toJson());
      expect(decoded.uuid, 'sess-1');
      expect(decoded.shopId, 42);
      expect(decoded.departmentUuid, 'dept-1');
      expect(decoded.departmentName, 'Bar');
      expect(decoded.openedByName, 'Alice');
      expect(decoded.closedByName, 'Bob');
      expect(decoded.isClosed, isTrue);
      expect(decoded.isOpen, isFalse);
      expect(decoded.openedAt.hour, 8);
      expect(decoded.closedAt?.hour, 11);
    });
  });

  group('TempShopClass.isRecordTypeControlled', () {
    test('returns false when feature is disabled', () {
      final shop = _makeShop(enableBusinessSessions: false);
      expect(
        shop.isRecordTypeControlled(BusinessSessionRecordTypes.receipts),
        isFalse,
      );
    });

    // Service Appointments is off until a shop ticks it; every other type
    // is on in the three default cases below.
    void expectDefaults(TempShopClass shop) {
      for (final type in BusinessSessionRecordTypes.all) {
        expect(
          shop.isRecordTypeControlled(type),
          type != BusinessSessionRecordTypes.serviceAppointments,
          reason: type,
        );
      }
    }

    test('every type but Service Appointments when enabled and list is '
        'null', () {
      expectDefaults(
        _makeShop(
          enableBusinessSessions: true,
          sessionControlledRecords: null,
        ),
      );
    });

    test('Service Appointments is controlled once ticked', () {
      final shop = _makeShop(
        enableBusinessSessions: true,
        sessionControlledRecords: BusinessSessionRecordTypes.all.toList(),
      );
      for (final type in BusinessSessionRecordTypes.all) {
        expect(shop.isRecordTypeControlled(type), isTrue, reason: type);
      }
    });

    test('respects unchecked record types', () {
      final shop = _makeShop(
        enableBusinessSessions: true,
        sessionControlledRecords: [
          BusinessSessionRecordTypes.receipts,
          BusinessSessionRecordTypes.expenses,
        ],
      );
      expect(
        shop.isRecordTypeControlled(BusinessSessionRecordTypes.receipts),
        isTrue,
      );
      expect(
        shop.isRecordTypeControlled(BusinessSessionRecordTypes.purchases),
        isFalse,
      );
    });

    test('treats legacy 6-item all-selected list as the defaults', () {
      final shop = _makeShop(
        enableBusinessSessions: true,
        sessionControlledRecords: const [
          BusinessSessionRecordTypes.receipts,
          BusinessSessionRecordTypes.expenses,
          BusinessSessionRecordTypes.purchases,
          BusinessSessionRecordTypes.customerAccountReceipts,
          BusinessSessionRecordTypes.bookings,
          BusinessSessionRecordTypes.inventoryUpdates,
        ],
      );
      expectDefaults(shop);
    });

    // The 14 keys saved before Extra Service Orders was added.
    const before = [
      BusinessSessionRecordTypes.receipts,
      BusinessSessionRecordTypes.invoices,
      BusinessSessionRecordTypes.orders,
      BusinessSessionRecordTypes.bookingOrders,
      BusinessSessionRecordTypes.drafts,
      BusinessSessionRecordTypes.expenses,
      BusinessSessionRecordTypes.purchases,
      BusinessSessionRecordTypes.customerAccountReceipts,
      BusinessSessionRecordTypes.bookings,
      BusinessSessionRecordTypes.inventoryUpdates,
      BusinessSessionRecordTypes.productions,
      BusinessSessionRecordTypes.materialUsages,
      BusinessSessionRecordTypes.materialQuantityUpdates,
      BusinessSessionRecordTypes.productionItemQuantityUpdates,
    ];

    test('a shop that ticked every earlier box controls Extra Service '
        'Orders too', () {
      final shop = _makeShop(
        enableBusinessSessions: true,
        sessionControlledRecords: before,
      );
      expectDefaults(shop);
    });

    test('a shop that left any earlier box off keeps Extra Service Orders '
        'off until ticked', () {
      final partial = [
        for (final k in before)
          if (k != BusinessSessionRecordTypes.drafts) k,
      ];
      final off = _makeShop(
        enableBusinessSessions: true,
        sessionControlledRecords: partial,
      );
      expect(
        off.isRecordTypeControlled(
          BusinessSessionRecordTypes.extraServiceOrders,
        ),
        isFalse,
      );
      expect(
        off.isRecordTypeControlled(BusinessSessionRecordTypes.bookingOrders),
        isTrue,
      );
      final ticked = _makeShop(
        enableBusinessSessions: true,
        sessionControlledRecords: [
          ...partial,
          BusinessSessionRecordTypes.extraServiceOrders,
        ],
      );
      expect(
        ticked.isRecordTypeControlled(
          BusinessSessionRecordTypes.extraServiceOrders,
        ),
        isTrue,
      );
      // Ticked on its own, it controls only itself.
      final only = _makeShop(
        enableBusinessSessions: true,
        sessionControlledRecords: const [
          BusinessSessionRecordTypes.extraServiceOrders,
        ],
      );
      expect(
        only.isRecordTypeControlled(
          BusinessSessionRecordTypes.extraServiceOrders,
        ),
        isTrue,
      );
      expect(
        only.isRecordTypeControlled(BusinessSessionRecordTypes.receipts),
        isFalse,
      );
    });

    test('controlledKeys: null is the default set, the saved list is not '
        'changed', () {
      expect(
        BusinessSessionRecordTypes.controlledKeys(null),
        BusinessSessionRecordTypes.controlledByDefault,
      );
      final saved = [...before];
      final keys = BusinessSessionRecordTypes.controlledKeys(saved);
      expect(keys, contains(BusinessSessionRecordTypes.extraServiceOrders));
      expect(
        saved,
        isNot(contains(BusinessSessionRecordTypes.extraServiceOrders)),
      );
    });
  });

  group('sessionMatchesRecord', () {
    final session = BusinessSession(
      uuid: 'sess-a',
      shopId: 1,
      openedAt: DateTime(2026, 12, 8, 8, 0),
      closedAt: DateTime(2026, 12, 8, 11, 0),
      status: BusinessSessionStatus.closed,
    );

    test('matches explicit sessionUuid regardless of timestamp', () {
      expect(
        sessionMatchesRecord(
          session: session,
          recordSessionUuid: 'sess-a',
          recordCreatedAt: DateTime(2026, 12, 8, 11, 5),
        ),
        isTrue,
      );
      expect(
        sessionMatchesRecord(
          session: session,
          recordSessionUuid: 'sess-b',
          recordCreatedAt: DateTime(2026, 12, 8, 9, 0),
        ),
        isFalse,
      );
    });

    test('falls back to timestamp window when sessionUuid is null', () {
      expect(
        sessionMatchesRecord(
          session: session,
          recordSessionUuid: null,
          recordCreatedAt: DateTime(2026, 12, 8, 9, 30),
        ),
        isTrue,
      );
      expect(
        sessionMatchesRecord(
          session: session,
          recordSessionUuid: null,
          recordCreatedAt: DateTime(2026, 12, 8, 11, 0),
        ),
        isFalse,
      );
    });
  });

  group('BusinessSessionRecordTypes', () {
    test('exposes all 16 distinct record types with readable labels', () {
      expect(BusinessSessionRecordTypes.all.length, 16);
      expect(
        BusinessSessionRecordTypes.all.toSet().length,
        BusinessSessionRecordTypes.all.length,
      );
      expect(
        BusinessSessionRecordTypes.all,
        containsAll([
          BusinessSessionRecordTypes.receipts,
          BusinessSessionRecordTypes.invoices,
          BusinessSessionRecordTypes.orders,
          BusinessSessionRecordTypes.bookingOrders,
          BusinessSessionRecordTypes.extraServiceOrders,
          BusinessSessionRecordTypes.serviceAppointments,
          BusinessSessionRecordTypes.drafts,
          BusinessSessionRecordTypes.expenses,
          BusinessSessionRecordTypes.purchases,
          BusinessSessionRecordTypes.customerAccountReceipts,
          BusinessSessionRecordTypes.bookings,
          BusinessSessionRecordTypes.inventoryUpdates,
          BusinessSessionRecordTypes.productions,
          BusinessSessionRecordTypes.materialUsages,
          BusinessSessionRecordTypes.materialQuantityUpdates,
          BusinessSessionRecordTypes.productionItemQuantityUpdates,
        ]),
      );
      expect(
        BusinessSessionRecordTypes.labelFor(
          BusinessSessionRecordTypes.extraServiceOrders,
        ),
        'Extra Service Orders',
      );
      for (final key in BusinessSessionRecordTypes.all) {
        final label = BusinessSessionRecordTypes.labelFor(key);
        expect(label, isNotEmpty);
        expect(label, isNot(equals(key)));
      }
    });
  });

  group('Per-department session schedule overrides', () {
    test('falls back to shop-wide rules and resolves custom overrides', () {
      final shop = TempShopClass(
        shopId: 1,
        createdAt: DateTime(2026, 1, 1),
        userId: 'u1',
        name: 'Test Shop',
        currency: 'NGN',
        isVerified: true,
        manageInventoryStorage: false,
        wholeSale: false,
        manageDepartments: true,
        printSalesDocket: false,
        closeSaleTimeString: null,
        trackCart: false,
        accessPin: '1234',
        manageProductions: false,
        manageProductionsStorage: false,
        manageProductionItems: false,
        customerPercentageReward: 0,
        manageCustomerReward: false,
        manageCustomerAccount: false,
        enableBusinessSessions: true,
        businessOpenRule: BusinessOpenRule.autoScheduled,
        businessCloseRule: BusinessCloseRule.autoScheduled,
        autoOpenTimeString: '08:00',
        autoCloseTimeString: '22:00',
        departmentSessionSchedules: {
          'dept-lounge': const DepartmentSessionSchedule(
            openRule: BusinessOpenRule.manual,
            closeRule: BusinessCloseRule.autoScheduled,
            autoCloseTimeString: '02:00',
          ).toJson(),
        },
      );

      // Main Shop & unconfigured department inherit shop-wide
      expect(shop.effectiveOpenRuleFor(null), BusinessOpenRule.autoScheduled);
      expect(shop.effectiveAutoOpenTimeFor(null), '08:00');
      expect(shop.effectiveCloseRuleFor('dept-kitchen'), BusinessCloseRule.autoScheduled);
      expect(shop.effectiveAutoCloseTimeFor('dept-kitchen'), '22:00');

      // Lounge uses its custom schedule
      expect(shop.effectiveOpenRuleFor('dept-lounge'), BusinessOpenRule.manual);
      expect(shop.effectiveCloseRuleFor('dept-lounge'), BusinessCloseRule.autoScheduled);
      expect(shop.effectiveAutoCloseTimeFor('dept-lounge'), '02:00');
    });
  });
}
