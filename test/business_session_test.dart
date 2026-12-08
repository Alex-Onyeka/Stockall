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

    test('returns true for all record types when enabled and list is null', () {
      final shop = _makeShop(
        enableBusinessSessions: true,
        sessionControlledRecords: null,
      );
      for (final type in BusinessSessionRecordTypes.all) {
        expect(shop.isRecordTypeControlled(type), isTrue);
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
}
