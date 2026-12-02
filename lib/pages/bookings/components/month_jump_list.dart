import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/providers/theme_provider.dart';

// Jump to a month on the hotel calendars (room calendar and the booking
// date picker): tapping the month title opens a scrollable list of
// months, two years before and after this month.

const int monthJumpYearsEachWay = 2;
const double _monthRowHeight = 44;

// The months in the list, oldest first: the first day of each month from
// [before] months before [today]'s month to [after] months after it.
List<DateTime> monthJumpMonths(
  DateTime today, {
  int before = monthJumpYearsEachWay * 12,
  int after = monthJumpYearsEachWay * 12,
}) {
  return [
    for (var i = -before; i <= after; i++)
      DateTime(today.year, today.month + i),
  ];
}

// The row to scroll to and highlight for [focused]. A month outside the
// list gives the nearest end.
int monthJumpIndex(List<DateTime> months, DateTime focused) {
  final target = DateTime(focused.year, focused.month);
  if (target.isBefore(months.first)) return 0;
  if (target.isAfter(months.last)) return months.length - 1;
  return months.indexWhere(
    (m) => m.year == target.year && m.month == target.month,
  );
}

// The scroll offset that puts row [index] in the middle of a list
// [viewport] high, kept within the list.
double monthJumpOffset({
  required int index,
  required int count,
  required double itemExtent,
  required double viewport,
}) {
  final maxOffset = math.max(0.0, count * itemExtent - viewport);
  final centred = index * itemExtent - (viewport - itemExtent) / 2;
  return centred.clamp(0.0, maxOffset);
}

// Returns the first day of the picked month, or null when closed.
Future<DateTime?> showMonthJumpList({
  required BuildContext context,
  required ThemeProvider theme,
  required DateTime focused,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (_) => _MonthJumpDialog(theme: theme, focused: focused),
  );
}

// The calendar's title: month and year with a dropdown arrow. Use as
// CalendarBuilders.headerTitleBuilder.
class MonthJumpTitle extends StatelessWidget {
  final ThemeProvider theme;
  final DateTime month;
  final ValueChanged<DateTime> onPicked;

  const MonthJumpTitle({
    super.key,
    required this.theme,
    required this.month,
    required this.onPicked,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: () async {
            final picked = await showMonthJumpList(
              context: context,
              theme: theme,
              focused: month,
            );
            if (picked != null) onPicked(picked);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    DateFormat('MMMM yyyy').format(month),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b1.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_drop_down_rounded,
                  size: 22,
                  color: Colors.grey.shade700,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthJumpDialog extends StatefulWidget {
  final ThemeProvider theme;
  final DateTime focused;

  const _MonthJumpDialog({required this.theme, required this.focused});

  @override
  State<_MonthJumpDialog> createState() => _MonthJumpDialogState();
}

class _MonthJumpDialogState extends State<_MonthJumpDialog> {
  final DateTime today = DateTime.now();
  late final List<DateTime> months = monthJumpMonths(today);
  late final int focusedIndex = monthJumpIndex(months, widget.focused);
  ScrollController? controller;

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  bool _isMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final listHeight = math.min(
      400.0,
      MediaQuery.sizeOf(context).height * 0.6,
    );
    controller ??= ScrollController(
      initialScrollOffset: monthJumpOffset(
        index: focusedIndex,
        count: months.length,
        itemExtent: _monthRowHeight,
        viewport: listHeight,
      ),
    );
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 10, 15, 15),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Choose Month',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    mouseCursor: SystemMouseCursors.click,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.clear, size: 20),
                  ),
                ],
              ),
              SizedBox(
                height: listHeight,
                child: ListView.builder(
                  controller: controller,
                  itemExtent: _monthRowHeight,
                  itemCount: months.length,
                  itemBuilder: (context, index) {
                    final month = months[index];
                    final selected = index == focusedIndex &&
                        _isMonth(month, widget.focused);
                    final isThisMonth = _isMonth(month, today);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Material(
                        color:
                            selected
                                ? theme.lightModeColor.prColor250
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(5),
                        child: InkWell(
                          mouseCursor: SystemMouseCursors.click,
                          borderRadius: BorderRadius.circular(5),
                          onTap: () => Navigator.of(context).pop(month),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                            ),
                            child: Row(
                              spacing: 8,
                              children: [
                                Expanded(
                                  child: Text(
                                    DateFormat('MMMM yyyy').format(month),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b2.fontSize,
                                      fontWeight:
                                          selected || isThisMonth
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                      color:
                                          selected
                                              ? Colors.white
                                              : Colors.black87,
                                    ),
                                  ),
                                ),
                                if (isThisMonth)
                                  Text(
                                    'This month',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.w600,
                                      color:
                                          selected
                                              ? Colors.white
                                              : Colors.grey.shade600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
