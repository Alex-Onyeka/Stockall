import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/app_version/app_version.dart';
import 'package:stockall/constants/app_version_compare.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/services/sell_service/service_sale_dialog.dart';

import '../hotel_screen_harness.dart';
import 'service_sale_fixtures.dart';

// Phase 3: an outdated device can't add services (an older version
// would save service lines as custom items). The comparison helper
// is the same code as feat/group-sales' group_product_logic.dart.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('appVersionNumbers', () {
    test('the numbers in order', () {
      expect(appVersionNumbers('1.1.11+107'), [1, 1, 11, 107]);
      expect(appVersionNumbers('v2.0'), [2, 0]);
      expect(appVersionNumbers(''), isEmpty);
      expect(appVersionNumbers(null), isEmpty);
      expect(appVersionNumbers('beta'), isEmpty);
    });
  });

  group('appVersionIsOlder', () {
    bool older(String? running, String? published) =>
        appVersionIsOlder(running: running, published: published);

    test('number by number, not as text', () {
      expect(older('1.9.3', '1.10.0'), isTrue);
      expect(older('1.10.0', '1.9.3'), isFalse);
      expect(older('1.1.11+107', '1.1.11+108'), isTrue);
    });

    test('a missing number counts as 0', () {
      expect(older('1.2', '1.2.0'), isFalse);
      expect(older('1.2', '1.2.1'), isTrue);
      expect(older('1.2.0.0', '1.2'), isFalse);
    });

    test('equal or ahead is not older', () {
      expect(older('2.0.0', '2.0.0'), isFalse);
      expect(older('2.0.1', '2.0.0'), isFalse);
    });

    test('unknown versions are allowed', () {
      expect(older(null, '2.0.0'), isFalse);
      expect(older('2.0.0', null), isFalse);
      expect(older('', 'beta'), isFalse);
    });
  });

  test('serviceAddBlockedReason: unavailable first, then outdated', () {
    expect(
      serviceAddBlockedReason(service: consultation(), appIsOlder: false),
      isNull,
    );
    expect(
      serviceAddBlockedReason(service: consultation(), appIsOlder: true),
      serviceUpdateMessage,
    );
    expect(
      serviceAddBlockedReason(service: closedService(), appIsOlder: true),
      serviceUnavailableMessage,
    );
  });

  group('appIsOlderThanPublished', () {
    setUpAll(setUpServiceSales);
    tearDownAll(tearDownHotelHarness);
    tearDown(() => appVersionProvider.appVersion = null);

    Future<bool> olderAt(WidgetTester tester, Size size) async {
      late bool result;
      await pumpSales(
        tester,
        Builder(
          builder: (context) {
            result = appIsOlderThanPublished(context);
            return const SizedBox();
          },
        ),
        size: size,
      );
      return result;
    }

    for (final MapEntry(key: where, value: size)
        in {'mobile': narrow, 'desktop': desktop}.entries) {
      testWidgets('compares this build with the published one ($where)', (
        tester,
      ) async {
        // Not fetched yet: allowed.
        expect(await olderAt(tester, size), isFalse);

        appVersionProvider.appVersion = AppVersion(
          id: 1,
          mobileVersion: '999.0.0',
          desktopVersion: '999.0.0',
        );
        expect(await olderAt(tester, size), isTrue);

        // The same version as this build: not older.
        appVersionProvider.appVersion = AppVersion(
          id: 1,
          mobileVersion: appVersionMobile,
          desktopVersion: appVersionDesktop,
        );
        expect(await olderAt(tester, size), isFalse);
      });
    }

    testWidgets('mobile reads the mobile version, desktop the desktop one', (
      tester,
    ) async {
      appVersionProvider.appVersion = AppVersion(
        id: 1,
        mobileVersion: '999.0.0',
        desktopVersion: appVersionDesktop,
      );
      expect(await olderAt(tester, narrow), isTrue);
      expect(await olderAt(tester, desktop), isFalse);
    });
  });
}
