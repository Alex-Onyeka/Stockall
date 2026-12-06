import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_main_receipt/receipt_queue_rules.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/local_database/main_receipt/main_receipt_func.dart';
import 'package:stockall/providers/receipts_provider.dart';

import 'hotel_screen_harness.dart';

TempMainReceipt receipt(
  String uuid, {
  double cash = 0,
  int day = 1,
  int type = 1,
  int shop = 1,
}) {
  return TempMainReceipt(
    uuid: uuid,
    createdAt: DateTime(2026, 12, day),
    shopId: shop,
    staffId: 's',
    staffName: 'Staff',
    paymentMethod: PaymentMethods.cash,
    bank: 0,
    cashAlt: cash,
    customerAccount: 0,
    isInvoice: false,
    salesTypeIndex: type,
    departmentName: null,
    departmentUuidNew: null,
    cartName: null,
    subStaffName: null,
    comment: null,
  );
}

void main() {
  // The harness group below reads assets and plugins.
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pulling receipts while some are queued', () {
    bool canPull({
      List<String> created = const [],
      int updated = 0,
      int deleted = 0,
      bool syncing = false,
      Set<String> rejected = const {},
    }) => canPullReceipts(
      queuedCreatedUuids: created,
      queuedUpdatedCount: updated,
      queuedDeletedCount: deleted,
      isSyncing: syncing,
      rejectedUuids: rejected,
    );

    test('nothing queued: pull', () {
      expect(canPull(), isTrue);
    });

    test('only server-rejected (23514) receipts queued: still pull', () {
      expect(
        canPull(created: ['r1', 'r2'], rejected: {'r1', 'r2', 'old'}),
        isTrue,
      );
    });

    test('any other queued receipt blocks the pull, as before', () {
      expect(canPull(created: ['r1', 'new'], rejected: {'r1'}), isFalse);
      expect(canPull(created: ['r1'], rejected: {'r1'}, updated: 1), isFalse);
      expect(canPull(created: ['r1'], rejected: {'r1'}, deleted: 1), isFalse);
    });

    test('never while a sync is running', () {
      expect(canPull(syncing: true), isFalse);
      expect(canPull(created: ['r1'], rejected: {'r1'}, syncing: true), isFalse);
    });
  });

  group('what the pull saves', () {
    test('queued receipts are kept, even if not on the server', () {
      final refund = receipt('refund', cash: -5000, day: 3, type: 5);
      final saved = keepQueuedReceipts(
        pulled: [receipt('s1', cash: 100, day: 2)],
        local: [refund, receipt('s1', cash: 100, day: 2)],
        queued: [refund],
        shopId: 1,
      );
      expect(saved.map((r) => r.uuid), ['refund', 's1']);
      // This device's copy is the one kept.
      expect(identical(saved.first, refund), isTrue);
    });

    test('a server row never replaces a queued receipt', () {
      final local = receipt('r1', cash: -5000, type: 5);
      final saved = keepQueuedReceipts(
        pulled: [receipt('r1', cash: 999), receipt('s2', cash: 10)],
        local: [local],
        queued: [receipt('r1', cash: -5000, type: 5)],
        shopId: 1,
      );
      expect(saved.length, 2);
      final kept = saved.firstWhere((r) => r.uuid == 'r1');
      expect(identical(kept, local), isTrue);
      expect(kept.cashAlt, -5000);
    });

    test('a queued receipt missing from the device box uses the queued copy', () {
      final queued = receipt('q1', cash: 300, day: 5);
      final saved = keepQueuedReceipts(
        pulled: [receipt('s1', day: 1)],
        local: [],
        queued: [queued],
        shopId: 1,
      );
      expect(saved.map((r) => r.uuid), ['q1', 's1']);
      expect(identical(saved.first, queued), isTrue);
    });

    test('nothing queued: the pull is saved as it is', () {
      final pulled = [receipt('s1'), receipt('s2')];
      expect(
        identical(
          keepQueuedReceipts(
            pulled: pulled,
            local: [],
            queued: [],
            shopId: 1,
          ),
          pulled,
        ),
        isTrue,
      );
    });
  });

  group('two shops on one device', () {
    // A receipt rejected in shop 1 stays queued after switching to shop
    // 2: it's kept for shop 1's pulls and never shows in shop 2.
    test('a pull keeps only this shop\'s queued receipts', () {
      final shop1 = receipt('rej-1', cash: -5000, day: 3, type: 5);
      final shop2 = receipt('rej-2', cash: -2000, day: 4, type: 5, shop: 2);
      final pulled2 = [receipt('s2', cash: 100, day: 2, shop: 2)];
      final forShop2 = keepQueuedReceipts(
        pulled: pulled2,
        local: [],
        queued: [shop1, shop2],
        shopId: 2,
      );
      expect(forShop2.map((r) => r.uuid), ['rej-2', 's2']);
      final forShop1 = keepQueuedReceipts(
        pulled: [receipt('s1', cash: 100, day: 1)],
        local: [],
        queued: [shop1, shop2],
        shopId: 1,
      );
      expect(forShop1.map((r) => r.uuid), ['rej-1', 's1']);
      // Only another shop's receipts queued: the pull is saved as it is.
      expect(
        identical(
          keepQueuedReceipts(
            pulled: pulled2,
            local: [],
            queued: [shop1],
            shopId: 2,
          ),
          pulled2,
        ),
        isTrue,
      );
    });
  });

  group('switching stores with rejected receipts queued', () {
    test('only rejected receipts queued: the switch may go ahead', () {
      expect(
        onlyRejectedReceiptsQueued(
          queuedCreatedUuids: ['r1', 'r2'],
          rejectedUuids: {'r1', 'r2', 'old'},
        ),
        isTrue,
      );
    });

    test('anything else queued, or nothing queued, is not this case', () {
      expect(
        onlyRejectedReceiptsQueued(
          queuedCreatedUuids: ['r1', 'r2'],
          rejectedUuids: {'r1'},
        ),
        isFalse,
      );
      expect(
        onlyRejectedReceiptsQueued(
          queuedCreatedUuids: [null],
          rejectedUuids: {'r1'},
        ),
        isFalse,
      );
      expect(
        onlyRejectedReceiptsQueued(
          queuedCreatedUuids: const [],
          rejectedUuids: {'r1'},
        ),
        isFalse,
      );
    });
  });

  // Saved for real (Hive), so it starts the screen harness (shop 1).
  group('receipts on this device', () {
    setUpAll(setUpHotelHarness);
    tearDownAll(tearDownHotelHarness);

    test('loading offline shows only this shop\'s receipts', () async {
      final other = receipt('other-shop-receipt', cash: 700, shop: 2);
      await MainReceiptFunc().createReceipt(other);
      addTearDown(() => MainReceiptFunc().deleteReceipt(other.uuid!));
      expect(
        MainReceiptFunc().getReceipts().map((r) => r.shopId).toSet(),
        {1, 2},
      );
      final loaded = await ReceiptsProvider().loadReceiptsOffline(1);
      expect(loaded, isNotEmpty);
      expect(loaded.map((r) => r.shopId).toSet(), {1});
      expect(
        ReceiptsProvider().receipts.map((r) => r.uuid),
        isNot(contains(other.uuid)),
      );
    });
  });
}
