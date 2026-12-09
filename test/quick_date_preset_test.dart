import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/constants/date_picker_function.dart';

void main() {
  group('resolveQuickDatePreset', () {
    // Tuesday, 2026-12-01 17:20:00
    final refTuesday = DateTime(2026, 12, 1, 17, 20);

    test('yesterday resolves to previous day at 00:00:00', () {
      final res = resolveQuickDatePreset(
        QuickDatePreset.yesterday,
        refTuesday,
      );
      expect(res.singleDate, DateTime(2026, 11, 30));
      expect(res.firstDate, isNull);
      expect(res.lastDate, isNull);
    });

    test('yesterday rolls over year boundary on Jan 1', () {
      final jan1 = DateTime(2026, 1, 1, 9, 0);
      final res = resolveQuickDatePreset(
        QuickDatePreset.yesterday,
        jan1,
      );
      expect(res.singleDate, DateTime(2025, 12, 31));
    });

    test('thisWeek resolves from Monday 00:00:00 to today 23:59:59', () {
      final res = resolveQuickDatePreset(
        QuickDatePreset.thisWeek,
        refTuesday,
      );
      expect(res.singleDate, isNull);
      expect(res.firstDate, DateTime(2026, 11, 30));
      expect(res.lastDate, DateTime(2026, 12, 1, 23, 59, 59));
    });

    test('lastWeek resolves from previous Monday to previous Sunday', () {
      final res = resolveQuickDatePreset(
        QuickDatePreset.lastWeek,
        refTuesday,
      );
      expect(res.singleDate, isNull);
      expect(res.firstDate, DateTime(2026, 11, 23));
      expect(res.lastDate, DateTime(2026, 11, 29, 23, 59, 59));
    });

    test('thisMonth resolves from 1st of month to today 23:59:59', () {
      final res = resolveQuickDatePreset(
        QuickDatePreset.thisMonth,
        refTuesday,
      );
      expect(res.singleDate, isNull);
      expect(res.firstDate, DateTime(2026, 12, 1));
      expect(res.lastDate, DateTime(2026, 12, 1, 23, 59, 59));
    });

    test('lastMonth resolves full previous month including leap Feb and Jan->Dec', () {
      final resDec = resolveQuickDatePreset(
        QuickDatePreset.lastMonth,
        refTuesday,
      );
      expect(resDec.firstDate, DateTime(2026, 11, 1));
      expect(resDec.lastDate, DateTime(2026, 11, 30, 23, 59, 59));

      final marchLeap = DateTime(2024, 3, 15, 10, 0);
      final resLeapFeb = resolveQuickDatePreset(
        QuickDatePreset.lastMonth,
        marchLeap,
      );
      expect(resLeapFeb.firstDate, DateTime(2024, 2, 1));
      expect(resLeapFeb.lastDate, DateTime(2024, 2, 29, 23, 59, 59));

      final jan = DateTime(2026, 1, 10, 10, 0);
      final resJan = resolveQuickDatePreset(
        QuickDatePreset.lastMonth,
        jan,
      );
      expect(resJan.firstDate, DateTime(2025, 12, 1));
      expect(resJan.lastDate, DateTime(2025, 12, 31, 23, 59, 59));
    });

    test('thisYear resolves from Jan 1 to today 23:59:59', () {
      final res = resolveQuickDatePreset(
        QuickDatePreset.thisYear,
        refTuesday,
      );
      expect(res.singleDate, isNull);
      expect(res.firstDate, DateTime(2026, 1, 1));
      expect(res.lastDate, DateTime(2026, 12, 1, 23, 59, 59));
    });

    test('lastYear resolves from Jan 1 to Dec 31 of previous year', () {
      final res = resolveQuickDatePreset(
        QuickDatePreset.lastYear,
        refTuesday,
      );
      expect(res.singleDate, isNull);
      expect(res.firstDate, DateTime(2025, 1, 1));
      expect(res.lastDate, DateTime(2025, 12, 31, 23, 59, 59));
    });
  });
}
