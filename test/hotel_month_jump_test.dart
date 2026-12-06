import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:stockall/pages/bookings/components/month_jump_list.dart';
import 'package:stockall/providers/theme_provider.dart';

// The calendars' month list: two years each way from this month.
void main() {
  group('month list', () {
    test('two years before and after this month, oldest first', () {
      final months = monthJumpMonths(DateTime(2026, 12, 15));
      expect(months.length, 49);
      expect(months.first, DateTime(2024, 12));
      expect(months[24], DateTime(2026, 12));
      expect(months.last, DateTime(2028, 12));
    });

    test('crosses year boundaries', () {
      final months = monthJumpMonths(DateTime(2026, 1, 31));
      expect(months.first, DateTime(2024, 1));
      expect(months[23], DateTime(2025, 12));
      expect(months[25], DateTime(2026, 2));
      expect(months.last, DateTime(2028, 1));
    });

    test('the focused month, or the nearest end outside the list', () {
      final months = monthJumpMonths(DateTime(2026, 12, 15));
      expect(monthJumpIndex(months, DateTime(2027, 3, 20)), 27);
      expect(monthJumpIndex(months, DateTime(2026, 12, 1)), 24);
      expect(monthJumpIndex(months, DateTime(2020, 5)), 0);
      expect(monthJumpIndex(months, DateTime(2031, 5)), 48);
    });

    test('scrolls the focused month to the middle, within the list', () {
      double offset(int index) => monthJumpOffset(
        index: index,
        count: 49,
        itemExtent: 44,
        viewport: 400,
      );
      expect(offset(0), 0);
      expect(offset(24), 24 * 44 - (400 - 44) / 2);
      expect(offset(48), 49 * 44 - 400);
      // A list shorter than the viewport doesn't scroll.
      expect(
        monthJumpOffset(index: 3, count: 5, itemExtent: 44, viewport: 400),
        0,
      );
    });
  });

  testWidgets('opens on the focused month and returns the picked one', (
    tester,
  ) async {
    final now = DateTime.now();
    final focused = DateTime(now.year, now.month + 10);
    final next = DateTime(focused.year, focused.month + 1);
    String label(DateTime m) => DateFormat('MMMM yyyy').format(m);
    DateTime? picked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => TextButton(
                onPressed: () async {
                  picked = await showMonthJumpList(
                    context: context,
                    theme: ThemeProvider(),
                    focused: focused,
                  );
                },
                child: const Text('open'),
              ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Choose Month'), findsOneWidget);
    // Scrolled so the focused month is on screen (it's far from the top).
    expect(find.text(label(focused)), findsOneWidget);
    await tester.tap(find.text(label(next)));
    await tester.pumpAndSettle();
    expect(picked, next);
    expect(find.text('Choose Month'), findsNothing);
  });
}
