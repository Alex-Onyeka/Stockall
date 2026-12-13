import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/providers/theme_provider.dart';

// The two ways to pick a day on the Appointments page, each day with
// its number of appointments: a week of days (phones) and a month
// calendar (desktop). Days before [firstDay] can't be opened.

DateTime dayOf(DateTime time) => DateTime(time.year, time.month, time.day);

// Monday of [day]'s week.
DateTime weekStart(DateTime day) =>
    DateTime(day.year, day.month, day.day - (day.weekday - 1));

// The first day shown on [month]'s calendar page.
DateTime calendarStart(DateTime month) =>
    weekStart(DateTime(month.year, month.month));

// The last one: whole weeks, as many as the month needs.
DateTime calendarEnd(DateTime month) {
  final last = weekStart(DateTime(month.year, month.month + 1, 0));
  return DateTime(last.year, last.month, last.day + 6);
}

class AppointmentWeekStrip extends StatelessWidget {
  final ThemeProvider theme;
  // Any day of the week shown.
  final DateTime week;
  final DateTime? selected;
  final DateTime? firstDay;
  final Map<DateTime, int> counts;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onWeekChanged;

  const AppointmentWeekStrip({
    super.key,
    required this.theme,
    required this.week,
    required this.selected,
    required this.counts,
    required this.onSelect,
    required this.onWeekChanged,
    this.firstDay,
  });

  @override
  Widget build(BuildContext context) {
    final start = weekStart(week);
    DateTime day(int i) => DateTime(start.year, start.month, start.day + i);
    final canGoBack = firstDay == null || start.isAfter(firstDay!);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _DaysHeader(
          theme: theme,
          title: DateFormat('MMMM yyyy').format(day(3)),
          name: 'week',
          onBack: canGoBack ? () => onWeekChanged(day(-7)) : null,
          onNext: () => onWeekChanged(day(7)),
        ),
        Row(
          spacing: 4,
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _DayCell(
                  theme: theme,
                  day: day(i),
                  weekday: DateFormat('EEE').format(day(i)),
                  count: counts[day(i)] ?? 0,
                  selected: day(i) == selected,
                  enabled: firstDay == null || !day(i).isBefore(firstDay!),
                  onSelect: onSelect,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class AppointmentMonthCalendar extends StatelessWidget {
  final ThemeProvider theme;
  // Any day of the month shown.
  final DateTime month;
  final DateTime? selected;
  final DateTime? firstDay;
  final Map<DateTime, int> counts;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime> onMonthChanged;

  const AppointmentMonthCalendar({
    super.key,
    required this.theme,
    required this.month,
    required this.selected,
    required this.counts,
    required this.onSelect,
    required this.onMonthChanged,
    this.firstDay,
  });

  @override
  Widget build(BuildContext context) {
    final start = calendarStart(month);
    final end = calendarEnd(month);
    DateTime day(int i) => DateTime(start.year, start.month, start.day + i);
    final weeks = <List<DateTime>>[
      for (var i = 0; !day(i).isAfter(end); i += 7)
        [for (var d = 0; d < 7; d++) day(i + d)],
    ];
    final first = DateTime(month.year, month.month);
    final canGoBack = firstDay == null || first.isAfter(firstDay!);
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        _DaysHeader(
          theme: theme,
          title: DateFormat('MMMM yyyy').format(month),
          name: 'month',
          onBack:
              canGoBack
                  ? () => onMonthChanged(DateTime(month.year, month.month - 1))
                  : null,
          onNext: () => onMonthChanged(DateTime(month.year, month.month + 1)),
        ),
        Row(
          children: [
            for (final date in weeks.first)
              Expanded(
                child: Text(
                  DateFormat('EEE').format(date),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
          ],
        ),
        for (final week in weeks)
          Row(
            spacing: 4,
            children: [
              for (final date in week)
                Expanded(
                  child: _DayCell(
                    theme: theme,
                    day: date,
                    count: counts[date] ?? 0,
                    selected: date == selected,
                    enabled: firstDay == null || !date.isBefore(firstDay!),
                    faded: date.month != month.month,
                    onSelect: onSelect,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

class _DaysHeader extends StatelessWidget {
  final ThemeProvider theme;
  final String title;
  final String name;
  final VoidCallback? onBack;
  final VoidCallback onNext;

  const _DaysHeader({
    required this.theme,
    required this.title,
    required this.name,
    required this.onBack,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          key: ValueKey('appointments-$name-back'),
          tooltip: 'Previous $name',
          mouseCursor: SystemMouseCursors.click,
          visualDensity: VisualDensity.compact,
          onPressed: onBack,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        IconButton(
          key: ValueKey('appointments-$name-next'),
          tooltip: 'Next $name',
          mouseCursor: SystemMouseCursors.click,
          visualDensity: VisualDensity.compact,
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  final ThemeProvider theme;
  final DateTime day;
  final String? weekday;
  final int count;
  final bool selected;
  final bool enabled;
  final bool faded;
  final ValueChanged<DateTime> onSelect;

  const _DayCell({
    required this.theme,
    required this.day,
    required this.count,
    required this.selected,
    required this.enabled,
    required this.onSelect,
    this.weekday,
    this.faded = false,
  });

  @override
  Widget build(BuildContext context) {
    final main = theme.lightModeColor.prColor250;
    final isToday = day == dayOf(DateTime.now());
    final color =
        selected
            ? Colors.white
            : !enabled || faded
            ? Colors.grey.shade400
            : Colors.black87;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey(
          'appointmentDay-${DateFormat('yyyy-MM-dd').format(day)}',
        ),
        mouseCursor:
            enabled ? SystemMouseCursors.click : MouseCursor.defer,
        borderRadius: BorderRadius.circular(8),
        onTap: enabled ? () => onSelect(day) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: selected ? main : null,
            border: Border.all(
              color: selected || isToday ? main : Colors.grey.shade200,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (weekday != null)
                Text(
                  weekday!,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: color,
                  ),
                ),
              Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
              // The count's line is kept when there is none, so every
              // cell is as tall.
              Text(
                count == 0 || !enabled ? '' : '$count',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.bold,
                  color:
                      selected
                          ? Colors.white
                          : theme.lightModeColor.secColor100,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
