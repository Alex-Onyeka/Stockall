import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/constants/calculations.dart';

void main() {
  group('Exact-time date filtering', () {
    test('single day with custom start and end time filters accurately', () {
      final monday = DateTime(2026, 12, 7);
      final start = withExactFilterTime(
        monday,
        const TimeOfDay(hour: 14, minute: 0),
      );
      final end = withExactFilterTime(
        monday,
        const TimeOfDay(hour: 18, minute: 0),
      );

      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 7, 13, 59),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isFalse,
      );
      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 7, 14, 0),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isTrue,
      );
      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 7, 18, 0, 45),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isTrue,
      );
      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 7, 18, 1),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isFalse,
      );
    });

    test('multi-day range with custom times (Monday 2pm to Wednesday 10am)', () {
      final monday = DateTime(2026, 12, 7);
      final wednesday = DateTime(2026, 12, 9);
      final start = withExactFilterTime(
        monday,
        const TimeOfDay(hour: 14, minute: 0),
      );
      final end = withExactFilterTime(
        wednesday,
        const TimeOfDay(hour: 10, minute: 0),
      );

      // Before Monday 2pm -> excluded
      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 7, 13, 59),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isFalse,
      );
      // Monday 2:00pm -> included
      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 7, 14, 0),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isTrue,
      );
      // Tuesday 3:00am -> included
      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 8, 3, 0),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isTrue,
      );
      // Wednesday 10:00am -> included
      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 9, 10, 0, 30),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isTrue,
      );
      // Wednesday 10:01am -> excluded
      expect(
        isDateTimeInBusinessWindow(
          dateTime: DateTime(2026, 12, 9, 10, 1),
          rangeStartDate: start,
          rangeEndDate: end,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        isFalse,
      );
    });

    test('whole-day dates without exact time still use closing time', () {
      final monday = DateTime(2026, 12, 7);
      expect(
        fourAm(monday, customClosingTime: const TimeOfDay(hour: 4, minute: 0)),
        DateTime(2026, 12, 7, 4, 0),
      );
      expect(
        fourAmNextDay(
          monday,
          customClosingTime: const TimeOfDay(hour: 4, minute: 0),
        ),
        DateTime(2026, 12, 8, 4, 0),
      );
    });
  });
}
