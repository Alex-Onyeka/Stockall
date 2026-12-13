import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/components/buttons/small_button_main.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// The date, time and length being chosen for an appointment. No date
// and no time is a walk-in; one without the other is unfinished.
class AppointmentTime {
  DateTime? date;
  TimeOfDay? time;
  Duration? length;

  AppointmentTime({this.date, this.time, this.length});

  factory AppointmentTime.of(DateTime? start, DateTime? end) {
    if (start == null) return AppointmentTime();
    final local = start.toLocal();
    return AppointmentTime(
      date: DateTime(local.year, local.month, local.day),
      time: TimeOfDay(hour: local.hour, minute: local.minute),
      length: end != null && end.isAfter(start) ? end.difference(start) : null,
    );
  }

  bool get isEmpty => date == null && time == null;
  bool get isUnfinished => (date == null) != (time == null);

  DateTime? get start =>
      date == null || time == null
          ? null
          : DateTime(
            date!.year,
            date!.month,
            date!.day,
            time!.hour,
            time!.minute,
          );

  DateTime? get end =>
      start == null || length == null ? null : start!.add(length!);

  void clear() {
    date = null;
    time = null;
    length = null;
  }
}

// Date, Time, Duration and Clear, for the service sale dialog and for
// rescheduling. Changes [value] and calls [onChanged].
class AppointmentTimeFields extends StatelessWidget {
  final AppointmentTime value;
  final VoidCallback onChanged;
  final bool canClear;
  final ThemeProvider theme;

  const AppointmentTimeFields({
    super.key,
    required this.value,
    required this.onChanged,
    required this.theme,
    this.canClear = true,
  });

  static const List<Duration> lengths = [
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(hours: 1, minutes: 30),
    Duration(hours: 2),
  ];

  Future<void> pickDate(BuildContext context) async {
    final picked = await myDatePickerAction(
      theme,
      context,
      // Opens on a day, so Select always picks one.
      initialDate: value.date ?? DateTime.now(),
    );
    if (picked == null) return;
    value.date = picked;
    onChanged();
  }

  Future<void> pickTime(BuildContext context) async {
    final picked = await myTimePickerAction(
      theme,
      context,
      initialTime: value.time,
    );
    if (picked == null) return;
    value.time = picked;
    onChanged();
  }

  Future<void> pickLength(BuildContext context) async {
    final picked = await showDialog<Duration>(
      context: context,
      builder: (_) => _CustomLengthDialog(current: value.length),
    );
    if (picked == null) return;
    value.length = picked;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final start = value.start;
    final isCustom = value.length != null && !lengths.contains(value.length);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: ServiceChoiceBox(
                key: const ValueKey('appointmentDate'),
                theme: theme,
                icon: Icons.calendar_month_outlined,
                text:
                    value.date == null
                        ? 'Date'
                        : formatDateWithDay(value.date!),
                isEmpty: value.date == null,
                onTap: () => pickDate(context),
              ),
            ),
            Expanded(
              child: ServiceChoiceBox(
                key: const ValueKey('appointmentTime'),
                theme: theme,
                icon: Icons.access_time_rounded,
                text:
                    value.time == null
                        ? 'Time'
                        : formatTimeOfDay(value.time!),
                isEmpty: value.time == null,
                onTap: () => pickTime(context),
              ),
            ),
          ],
        ),
        if (!value.isEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final length in lengths)
                _LengthChip(
                  key: ValueKey('appointmentLength-${length.inMinutes}'),
                  theme: theme,
                  text: appointmentLengthText(length),
                  selected: value.length == length,
                  // Tapping the chosen one again takes it off.
                  onTap: () {
                    value.length = value.length == length ? null : length;
                    onChanged();
                  },
                ),
              _LengthChip(
                key: const ValueKey('appointmentLength-custom'),
                theme: theme,
                text:
                    isCustom ? appointmentLengthText(value.length!) : 'Custom',
                selected: isCustom,
                onTap: () => pickLength(context),
              ),
              if (canClear)
                _LengthChip(
                  key: const ValueKey('appointmentClear'),
                  theme: theme,
                  text: 'Clear',
                  icon: Icons.clear,
                  selected: false,
                  onTap: () {
                    value.clear();
                    onChanged();
                  },
                ),
            ],
          ),
          if (start != null && start.isBefore(DateTime.now()))
            ServiceNote(
              key: const ValueKey('appointmentPastNote'),
              theme: theme,
              icon: Icons.history_rounded,
              text: 'This time has already passed.',
            ),
        ],
      ],
    );
  }
}

// A tappable box showing a choice, or what to choose when empty.
class ServiceChoiceBox extends StatelessWidget {
  final ThemeProvider theme;
  final IconData icon;
  final String text;
  final bool isEmpty;
  // Null: read-only.
  final VoidCallback? onTap;

  const ServiceChoiceBox({
    super.key,
    required this.theme,
    required this.icon,
    required this.text,
    required this.isEmpty,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor:
            onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(5),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: Row(
            spacing: 6,
            children: [
              Icon(icon, size: 16, color: Colors.grey.shade700),
              Expanded(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    color: isEmpty ? Colors.grey.shade600 : Colors.black87,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// A short note under a field, e.g. a warning that blocks nothing.
class ServiceNote extends StatelessWidget {
  final ThemeProvider theme;
  final IconData icon;
  final String text;

  const ServiceNote({
    super.key,
    required this.theme,
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Icon(icon, size: 16, color: Colors.orange.shade800),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: Colors.orange.shade900,
            ),
          ),
        ),
      ],
    );
  }
}

class _LengthChip extends StatelessWidget {
  final ThemeProvider theme;
  final String text;
  final bool selected;
  final IconData? icon;
  final VoidCallback onTap;

  const _LengthChip({
    super.key,
    required this.theme,
    required this.text,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? theme.lightModeColor.prColor250 : Colors.grey.shade700;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: selected ? color.withValues(alpha: 0.1) : null,
            border: Border.all(
              color: selected ? color : Colors.grey.shade300,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              if (icon != null) Icon(icon, size: 14, color: color),
              Text(
                text,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomLengthDialog extends StatefulWidget {
  final Duration? current;

  const _CustomLengthDialog({required this.current});

  @override
  State<_CustomLengthDialog> createState() => _CustomLengthDialogState();
}

class _CustomLengthDialogState extends State<_CustomLengthDialog> {
  late final hours = TextEditingController(
    text: widget.current == null ? '' : '${widget.current!.inHours}',
  );
  late final minutes = TextEditingController(
    text: widget.current == null ? '' : '${widget.current!.inMinutes % 60}',
  );

  @override
  void dispose() {
    hours.dispose();
    minutes.dispose();
    super.dispose();
  }

  Duration get length => Duration(
    hours: int.tryParse(hours.text) ?? 0,
    minutes: int.tryParse(minutes.text) ?? 0,
  );

  Widget field(String key, String label, TextEditingController controller) {
    final theme = returnTheme(context, listen: false);
    return Expanded(
      child: TextField(
        key: ValueKey(key),
        controller: controller,
        onChanged: (_) => setState(() {}),
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        style: TextStyle(fontSize: theme.mobileTexts.b2.fontSize),
        decoration: InputDecoration(
          isDense: true,
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context, listen: false);
    return AlertDialog(
      backgroundColor: Colors.white,
      title: Text(
        'How Long Will It Take?',
        style: TextStyle(
          fontSize: theme.mobileTexts.b1.fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      content: Row(
        spacing: 10,
        children: [
          field('appointmentHours', 'Hours', hours),
          field('appointmentMinutes', 'Minutes', minutes),
        ],
      ),
      actions: [
        MaterialButton(
          mouseCursor: SystemMouseCursors.click,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        SmallButtonMain(
          key: const ValueKey('appointmentLengthSave'),
          theme: theme,
          action:
              length > Duration.zero
                  ? () => Navigator.of(context).pop(length)
                  : null,
          buttonText: 'Set Duration',
        ),
      ],
    );
  }
}
