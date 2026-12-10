import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_shop/temp_shop_class.dart';
import 'package:stockall/classes/temp_shop/unsynced/updated_shop.dart';
import 'package:stockall/local_database/shop/shop_func.dart';
import 'package:stockall/local_database/shop/updated_shop/updated_shop_func.dart';

// The two shop box files as origin/main (235b6bb9) saved them, through
// ShopFunc().insertShops and UpdatedShopFunc().createUpdatedShop: shop 77,
// "Saved On Main". That build's TempShopClass adapter wrote a field count 2
// higher than the fields it wrote, so reopening either box throws
// RangeError. Phones on that build hold boxes like these.
const _shopBoxSavedByMain =
    'AQEAAABNAAAAJ04AAQAAAAAAQFNAARIAABj86iJ6QgACBAcAAABvd25lci0xAwAE'
    'BA0AAABTYXZlZCBPbiBNYWluBQAGAAcACAAJAAoACwAMAA0ADgAPBAMAAABOR04Q'
    'ABEDARIAEwAUABcAGAAZAwEaAwAbAwAcAwAdAwAeAwEfAwEgAwEhAwAiAwAjACQD'
    'ASUAJgAnACgAKQAqACsALAAtAwAuADADADEDADIDATMANAA1AwA2ADcDADgDADkD'
    'ADsDATsCAAAAAAAABEA8AwA9AD4APwBAAEEAQgBDAQAAAAAAAC5ARABFAEYARwBI'
    'AEkASgBLAEwATQBOAF6mjBs=';
const _updatedShopBoxSavedByMain =
    'DQEAAABNAAAAOwEAJ04AAQAAAAAAQFNAARIAABj86iJ6QgACBAcAAABvd25lci0x'
    'AwAEBA0AAABTYXZlZCBPbiBNYWluBQAGAAcACAAJAAoACwAMAA0ADgAPBAMAAABO'
    'R04QABEDARIAEwAUEgBgd5cdJnpCARcAGAAZAwEaAwAbAwAcAwAdAwAeAwEfAwEg'
    'AwEhAwAiAwAjACQDASUAJgAnACgAKQAqACsALAAtAwAuADADADEDADIDATMANAA1'
    'AwA2ADcDADgDADkDADsDATsCAAAAAAAABEA8AwA9AD4APwBAAEEAQgBDAQAAAAAA'
    'AC5ARABFAEYARwBIAEkASgBLAEwATQBOAMq/HKM=';

TempShopClass _shop() => TempShopClass(
  shopId: 78,
  createdAt: DateTime(2026, 12, 10),
  userId: 'owner-1',
  name: 'Saved After Recovery',
  currency: 'NGN',
  isVerified: true,
  manageInventoryStorage: false,
  wholeSale: true,
  manageDepartments: false,
  printSalesDocket: true,
  closeSaleTimeString: '22:00',
  trackCart: false,
  accessPin: null,
  manageProductions: false,
  manageProductionsStorage: false,
  manageProductionItems: false,
  customerPercentageReward: 2.5,
  // Key 58: the old adapter never saved it, so it came back null.
  manageCustomerReward: true,
  manageCustomerAccount: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;

  setUpAll(() {
    dir = Directory.systemTemp.createTempSync('stockall_shop_recovery');
    File(
      '${dir.path}/shopboxstockall.hive',
    ).writeAsBytesSync(base64Decode(_shopBoxSavedByMain));
    File(
      '${dir.path}/updatedshopboxstockall.hive',
    ).writeAsBytesSync(base64Decode(_updatedShopBoxSavedByMain));
    Hive.init(dir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    dir.deleteSync(recursive: true);
  });

  test('Shop boxes saved by the old adapter open empty, without throwing',
      () async {
    // When openBox fails, Hive 2.2.3 also completes an internal future
    // nobody listens to (HiveImpl._openingBoxes) with the same error, so it
    // reaches the zone as an uncaught error even though openBoxSafely
    // caught it. Collect those here: they must be only that RangeError, one
    // per box, and nothing may reach the caller.
    final uncaught = <Object>[];
    await runZonedGuarded(() async {
      // ShopFunc.init also opens the Updated Shop box. Both catch and log
      // their own errors, so check the boxes themselves: a box that failed
      // to open would throw on access below.
      await expectLater(ShopFunc().init(), completes);
      await expectLater(UpdatedShopFunc().init(), completes);
    }, (error, _) => uncaught.add(error));

    expect(uncaught, hasLength(2));
    expect(
      uncaught,
      everyElement(
        isA<RangeError>().having(
          (e) => e.message,
          'message',
          'Not enough bytes available.',
        ),
      ),
    );

    expect(ShopFunc().shopBox.isOpen, isTrue);
    expect(ShopFunc().shopBox.isEmpty, isTrue);
    expect(UpdatedShopFunc().updatedShopBox.isOpen, isTrue);
    expect(UpdatedShopFunc().updatedShopBox.isEmpty, isTrue);
  });

  test('After recovery a shop is saved, reopened and read back', () async {
    expect(await ShopFunc().insertShops([_shop()]), 1);
    expect(
      await UpdatedShopFunc().createUpdatedShop(UpdatedShop(shop: _shop())),
      1,
    );

    await Hive.close();
    await ShopFunc().init();

    final shop = ShopFunc().shopBox.get(78);
    final updated = UpdatedShopFunc().updatedShopBox.get(78)?.shop;
    for (final back in [shop, updated]) {
      expect(back, isNotNull);
      expect(back!.shopId, 78);
      expect(back.name, 'Saved After Recovery');
      expect(back.wholeSale, isTrue);
      expect(back.closeSaleTimeString, '22:00');
      expect(back.customerPercentageReward, 2.5);
      expect(back.manageCustomerReward, isTrue);
      expect(back.manageCustomerAccount, isFalse);
    }
    expect(ShopFunc().shopBox.length, 1);
    expect(UpdatedShopFunc().updatedShopBox.length, 1);
  });
}
