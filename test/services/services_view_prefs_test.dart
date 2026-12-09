import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:stockall/local_database/services_view_prefs/services_view_prefs.dart';

// The remembered Items/Services and Receipts/Services choices
// (ServicesViewPrefs), against a real Hive box in a temp directory.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  final prefs = ServicesViewPrefs();

  setUpAll(() async {
    dir = Directory.systemTemp.createTempSync('stockall_services_prefs');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (MethodCall methodCall) async => dir.path,
        );
    Hive.init(dir.path);
    await prefs.init();
  });

  tearDownAll(() async {
    await Hive.close();
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  setUp(() async {
    await Hive.box<int>(ServicesViewPrefs.boxName).clear();
  });

  test('An unset choice shows Items and Receipts', () {
    expect(prefs.itemsShowsServices(shopId: 1, servicesOn: true), isFalse);
    expect(prefs.salesShowsServices(shopId: 1, servicesOn: true), isFalse);
  });

  test('The last choice is remembered per shop', () async {
    await prefs.setItemsShowsServices(1, true);
    expect(prefs.itemsShowsServices(shopId: 1, servicesOn: true), isTrue);
    expect(prefs.itemsShowsServices(shopId: 2, servicesOn: true), isFalse);

    await prefs.setItemsShowsServices(2, true);
    await prefs.setItemsShowsServices(1, false);
    expect(prefs.itemsShowsServices(shopId: 1, servicesOn: true), isFalse);
    expect(prefs.itemsShowsServices(shopId: 2, servicesOn: true), isTrue);
  });

  test('The items and sales choices are separate', () async {
    await prefs.setSalesShowsServices(1, true);
    expect(prefs.salesShowsServices(shopId: 1, servicesOn: true), isTrue);
    expect(prefs.itemsShowsServices(shopId: 1, servicesOn: true), isFalse);

    await prefs.setItemsShowsServices(1, true);
    await prefs.setSalesShowsServices(1, false);
    expect(prefs.itemsShowsServices(shopId: 1, servicesOn: true), isTrue);
    expect(prefs.salesShowsServices(shopId: 1, servicesOn: true), isFalse);
  });

  test('With Services off nothing shows Services, but the choice is kept',
      () async {
    await prefs.setItemsShowsServices(1, true);
    await prefs.setSalesShowsServices(1, true);
    expect(prefs.itemsShowsServices(shopId: 1, servicesOn: false), isFalse);
    expect(prefs.salesShowsServices(shopId: 1, servicesOn: false), isFalse);

    // Turned back on: the stored choice is still there.
    expect(prefs.itemsShowsServices(shopId: 1, servicesOn: true), isTrue);
    expect(prefs.salesShowsServices(shopId: 1, servicesOn: true), isTrue);
  });

  test('The choice survives closing and reopening the box', () async {
    await prefs.setItemsShowsServices(7, true);
    await prefs.setSalesShowsServices(7, true);
    await Hive.box<int>(ServicesViewPrefs.boxName).close();
    await prefs.init();
    expect(prefs.itemsShowsServices(shopId: 7, servicesOn: true), isTrue);
    expect(prefs.salesShowsServices(shopId: 7, servicesOn: true), isTrue);
    expect(
      Hive.box<int>(ServicesViewPrefs.boxName).get(ServicesViewPrefs.itemsKey(7)),
      ServicesViewPrefs.services,
    );
  });
}
