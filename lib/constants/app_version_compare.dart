import 'package:flutter/material.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

// Version comparison for features an older app version would
// handle wrongly.
//
// appVersionNumbers and appVersionIsOlder below are the same
// code and comments as in feat/group-sales'
// lib/classes/temp_product_class/group_product/group_product_logic.dart.
// When the two branches meet, group-sales can import this file
// and drop its own copy. Keep only one copy: a library that
// imports both would get an ambiguous import.

// The numbers in a version, in order: "1.1.11+107" is
// [1, 1, 11, 107]. Empty when there are none.
List<int> appVersionNumbers(String? version) {
  return RegExp(r'\d+')
      .allMatches(version ?? '')
      .map((match) => int.tryParse(match.group(0)!) ?? 0)
      .toList();
}

// True only when [running] is known to be older than
// [published], number by number ("1.9.3" is older than
// "1.10.0"; a missing number counts as 0). False when they are
// equal, when [running] is ahead, and when either is unknown
// (not fetched yet, or with no numbers in it).
bool appVersionIsOlder({
  required String? running,
  required String? published,
}) {
  final mine = appVersionNumbers(running);
  final theirs = appVersionNumbers(published);
  if (mine.isEmpty || theirs.isEmpty) {
    return false;
  }
  final length =
      mine.length > theirs.length ? mine.length : theirs.length;
  for (var i = 0; i < length; i++) {
    final a = i < mine.length ? mine[i] : 0;
    final b = i < theirs.length ? theirs[i] : 0;
    if (a != b) {
      return a < b;
    }
  }
  return false;
}

// True when this device's version is known to be older than the
// published one for its screen size (as the update prompt picks
// mobile or desktop). A build that is ahead, and a published
// version not fetched yet, are not older.
bool appIsOlderThanPublished(BuildContext context) {
  final published =
      returnAppVersionProvider(
        context,
        listen: false,
      ).appVersion;
  final isMobile = screenWidth(context) <= mobileScreen;
  return appVersionIsOlder(
    running: isMobile ? appVersionMobile : appVersionDesktop,
    published:
        isMobile
            ? published?.mobileVersion
            : published?.desktopVersion,
  );
}
