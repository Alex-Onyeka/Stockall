import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/services/service_availability.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/providers/theme_provider.dart';

// "11:30 AM", with the day when it isn't [from]'s.
String serviceTimeLabel(DateTime time, {required DateTime from}) =>
    serviceDayStart(time) == serviceDayStart(from)
        ? DateFormat('h:mm a').format(time)
        : DateFormat('d MMM, h:mm a').format(time);

// "Free", "Occupied (until ended)", "Busy until 11:30 AM" or, when they are
// free then but not for long enough, "Next free 12:15 PM".
String attendantOptionStatus(AttendantOption option, {required DateTime at}) {
  final busy = option.busyWith;
  if (busy == null) return 'Free';
  final nextFree = option.nextFree;
  if (nextFree == null) return 'Occupied (until ended)';
  final until = serviceRecordHold(busy)?.end;
  final next = serviceTimeLabel(nextFree, from: at);
  final endsThen =
      until != null && nextFree.difference(until).inMinutes.abs() < 1;
  return endsThen && !busy.start.isAfter(at)
      ? 'Busy until $next'
      : 'Next free $next';
}

// Who does a booking: one or more of the service's attendants and/or "Myself",
// each with whether they are free at [at]. [others] are names already on the
// booking when they can no longer be picked (inactive, removed or deleted).
class ServiceAttendantPicker extends StatelessWidget {
  final ThemeProvider theme;
  final DateTime at;
  final List<AttendantOption> options;
  final List<AttendantOption> selected;
  final ValueChanged<AttendantOption> onToggled;
  final List<String> others;

  const ServiceAttendantPicker({
    super.key,
    required this.theme,
    required this.at,
    required this.options,
    required this.selected,
    required this.onToggled,
    this.others = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 6,
      children: [
        for (final other in others)
          _row(
            name: other,
            status: 'On this booking',
            statusColor: Colors.grey.shade600,
            isSelected: true,
            onTap: null,
          ),
        for (final option in options)
          _row(
            name: option.name,
            status: attendantOptionStatus(option, at: at),
            statusColor:
                option.isFree ? Colors.green.shade700 : Colors.orange.shade800,
            isSelected: selected.any((s) => s.isSame(option)),
            onTap: () => onToggled(option),
          ),
      ],
    );
  }

  Widget _row({
    required String name,
    required String status,
    required Color statusColor,
    required bool isSelected,
    required VoidCallback? onTap,
  }) {
    final primary = theme.lightModeColor.prColor300;
    final radius = BorderRadius.circular(8);
    return Material(
      color: isSelected ? primary.withValues(alpha: 0.06) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: isSelected ? primary : Colors.grey.shade300),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            spacing: 10,
            children: [
              Icon(
                isSelected
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 18,
                color: isSelected ? primary : Colors.grey.shade500,
              ),
              Expanded(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
              ),
              Text(
                status,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.w600,
                  color: statusColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
