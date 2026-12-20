import 'package:flutter/material.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/service_day/service_day_page.dart';

/// Moves between days: back, the date (tap to pick one), forward, Today.
class ServiceDayHeader extends StatelessWidget {
  final ServiceDayView view;

  const ServiceDayHeader({super.key, required this.view});

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: view.day,
      firstDate: DateTime(2020),
      lastDate: DateTime(view.now.year + 5, 12, 31),
    );
    if (picked != null) view.onDay(picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final day = view.day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous Day',
              onPressed:
                  () => view.onDay(DateTime(day.year, day.month, day.day - 1)),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Flexible(
              child: TextButton.icon(
                onPressed: () => _pick(context),
                icon: const Icon(Icons.calendar_today_outlined, size: 16),
                label: Text(
                  formatDateWithDay(day),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b2.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Next Day',
              onPressed:
                  () => view.onDay(DateTime(day.year, day.month, day.day + 1)),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
            if (!view.isToday)
              TextButton(
                onPressed: () => view.onDay(view.now),
                child: Text(
                  'Today',
                  style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
                ),
              ),
          ],
        ),
        if (view.onlyOwn)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            child: Text(
              'Only bookings you made are shown.',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          ),
      ],
    );
  }
}

/// "3 bookings", or "Inactive" beside it for one who takes no new ones.
String serviceDayCountLabel(int bookings, {required bool isActive}) => [
  switch (bookings) {
    0 => 'No bookings',
    1 => '1 booking',
    _ => '$bookings bookings',
  },
  if (!isActive) 'Inactive',
].join(' · ');
