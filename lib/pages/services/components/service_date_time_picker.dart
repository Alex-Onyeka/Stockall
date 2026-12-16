import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/month_jump_list.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:table_calendar/table_calendar.dart';

/// Picks a service record's start or end date & time on a month calendar,
/// color-coded like the hotel room calendar (booked green, available white,
/// unavailable grey). Shows existing records on the picked day so staff
/// can avoid overlaps.
Future<DateTime?> showServiceDateTimePicker({
  required BuildContext context,
  required ServiceModel service,
  required String title,
  DateTime? initial,
  DateTime? notBefore,
  String? ignoreRecordUuid,
  // The bookings to show instead of the service's (an attendant's, in every
  // service).
  List<ServiceRecord>? records,
}) {
  return showDialog<DateTime>(
    context: context,
    builder:
        (_) => _ServiceDateTimeDialog(
          service: service,
          title: title,
          initial: initial,
          notBefore: notBefore,
          ignoreRecordUuid: ignoreRecordUuid,
          records: records,
        ),
  );
}

class _ServiceDateTimeDialog extends StatefulWidget {
  final ServiceModel service;
  final String title;
  final DateTime? initial;
  final DateTime? notBefore;
  final String? ignoreRecordUuid;
  final List<ServiceRecord>? records;

  const _ServiceDateTimeDialog({
    required this.service,
    required this.title,
    this.initial,
    this.notBefore,
    this.ignoreRecordUuid,
    this.records,
  });

  @override
  State<_ServiceDateTimeDialog> createState() => _ServiceDateTimeDialogState();
}

class _ServiceDateTimeDialogState extends State<_ServiceDateTimeDialog> {
  late DateTime? picked = widget.initial;
  late DateTime focusedDay = widget.initial ?? widget.notBefore ?? DateTime.now();
  String? error;

  DateTime _local(DateTime day) => DateTime(day.year, day.month, day.day);

  List<ServiceRecord> _records() =>
      (widget.records ??
              returnServiceRecordsProvider().recordsForService(
                widget.service.uuid,
              ))
          .where((r) => r.uuid != widget.ignoreRecordUuid)
          .toList();

  ServiceDayInfo _info(DateTime day) => serviceDayInfo(
    service: widget.service,
    records: _records(),
    day: _local(day),
    anyService: widget.records != null,
  );

  // With attendants, a day with bookings can still have someone free.
  bool get _hasAttendants =>
      returnServiceAttendantsProvider()
          .attendantsOf(widget.service)
          .isNotEmpty;

  bool _enabled(DateTime day) {
    final limit = widget.notBefore;
    if (limit == null) return true;
    return !_local(day).isBefore(serviceDayStart(limit));
  }

  void _pickDay(DateTime day) {
    final base = picked ?? DateTime.now();
    var candidate = DateTime(
      day.year,
      day.month,
      day.day,
      base.hour,
      base.minute,
    );
    if (widget.notBefore != null && !candidate.isAfter(widget.notBefore!)) {
      candidate = widget.notBefore!.add(const Duration(hours: 1));
    }
    setState(() {
      picked = candidate;
      focusedDay = candidate;
      error = null;
    });
  }

  void _setToNow() {
    final now = DateTime.now();
    final moment = DateTime(
      now.year,
      now.month,
      now.day,
      now.hour,
      now.minute,
    );
    setState(() {
      picked = moment;
      focusedDay = moment;
      error = null;
    });
  }

  Future<void> _pickTime(ThemeProvider theme) async {
    final current = picked ?? DateTime.now();
    final time = await myTimePickerAction(
      theme,
      context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (time == null || !mounted) return;
    setState(() {
      picked = DateTime(
        current.year,
        current.month,
        current.day,
        time.hour,
        time.minute,
      );
      error = null;
    });
  }

  void _done() {
    final moment = picked;
    if (moment == null) {
      setState(() => error = 'Pick a day first.');
      return;
    }
    if (widget.notBefore != null && !moment.isAfter(widget.notBefore!)) {
      setState(() => error = 'Must be after the start date & time.');
      return;
    }
    Navigator.of(context).pop(moment);
  }

  Color _dayFill(ServiceDayInfo info, bool enabled, bool selected) {
    if (!enabled) return Colors.grey.shade100;
    if (info.isUnavailable) return Colors.grey.shade300;
    if (info.hasRecords) return Colors.green.shade100;
    return Colors.white;
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final selectedDayInfo = picked != null ? _info(picked!) : null;
    final timeFmt = DateFormat('h:mm a');
    final dateFmt = DateFormat('EEE, d MMM yyyy');

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.h4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _setToNow,
                      icon: const Icon(Icons.schedule, size: 16),
                      label: const Text('Now'),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TableCalendar(
                  firstDay: DateTime(2020, 1, 1),
                  lastDay: DateTime(2035, 12, 31),
                  focusedDay: focusedDay,
                  selectedDayPredicate:
                      (d) => picked != null && isSameDay(d, picked),
                  enabledDayPredicate: _enabled,
                  onDaySelected: (sel, foc) => _pickDay(sel),
                  onPageChanged: (foc) => setState(() => focusedDay = foc),
                  headerStyle: const HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                  ),
                  calendarBuilders: CalendarBuilders(
                    headerTitleBuilder:
                        (ctx, day) => MonthJumpTitle(
                          month: day,
                          theme: theme,
                          onPicked:
                              (pickedMonth) =>
                                  setState(() => focusedDay = pickedMonth),
                        ),
                    defaultBuilder: (ctx, day, foc) {
                      final info = _info(day);
                      return _DayCell(
                        day: day,
                        fill: _dayFill(info, true, false),
                        borderColor:
                            info.hasRecords
                                ? Colors.green.shade400
                                : Colors.grey.shade200,
                      );
                    },
                    todayBuilder: (ctx, day, foc) {
                      final info = _info(day);
                      return _DayCell(
                        day: day,
                        fill: _dayFill(info, true, false),
                        borderColor: theme.lightModeColor.prColor300,
                        borderWidth: 1.5,
                      );
                    },
                    selectedBuilder: (ctx, day, foc) {
                      return _DayCell(
                        day: day,
                        fill: theme.lightModeColor.prColor300,
                        textColor: Colors.white,
                        borderColor: theme.lightModeColor.prColor300,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _LegendDot(color: Colors.white, border: Colors.grey.shade400, label: 'Available'),
                    _LegendDot(color: Colors.green.shade100, border: Colors.green.shade400, label: _hasAttendants ? 'Has Bookings' : 'Booked'),
                    _LegendDot(color: Colors.grey.shade300, border: Colors.grey.shade500, label: 'Unavailable'),
                  ],
                ),
                const SizedBox(height: 12),
                if (picked != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                dateFmt.format(picked!),
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Time: ${timeFmt.format(picked!)}',
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _pickTime(theme),
                          icon: const Icon(Icons.access_time, size: 16),
                          label: const Text('Change Time'),
                        ),
                      ],
                    ),
                  ),
                if (selectedDayInfo != null &&
                    selectedDayInfo.records.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Booked slots on this day:',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...selectedDayInfo.records.take(4).map((r) {
                    final endTxt =
                        r.effectiveEnd != null
                            ? timeFmt.format(r.effectiveEnd!)
                            : 'Open-ended';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '• ${timeFmt.format(r.start)} – $endTxt (${r.customerName?.isNotEmpty == true ? r.customerName : 'Walk-in'}${r.hasAttendant && r.attendantLabel != null ? ', ${r.attendantLabel}' : ''})',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.green.shade800,
                        ),
                      ),
                    );
                  }),
                ],
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                MainButtonP(
                  themeProvider: theme,
                  action: _done,
                  text: 'Confirm Date & Time',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final Color fill;
  final Color borderColor;
  final Color textColor;
  final double borderWidth;

  const _DayCell({
    required this.day,
    required this.fill,
    required this.borderColor,
    this.textColor = Colors.black87,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: Text(
        '${day.day}',
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final Color border;
  final String label;

  const _LegendDot({
    required this.color,
    required this.border,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: border),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

/// Overview calendar dialog for Service Details (mirrors RoomCalendarDialog).
Future<void> showServiceCalendarDialog({
  required BuildContext context,
  required ServiceModel service,
  void Function(ServiceRecord record)? onOpenRecord,
}) {
  return showDialog(
    context: context,
    builder:
        (_) => _ServiceCalendarOverviewDialog(
          service: service,
          onOpenRecord: onOpenRecord,
        ),
  );
}

class _ServiceCalendarOverviewDialog extends StatefulWidget {
  final ServiceModel service;
  final void Function(ServiceRecord record)? onOpenRecord;

  const _ServiceCalendarOverviewDialog({
    required this.service,
    this.onOpenRecord,
  });

  @override
  State<_ServiceCalendarOverviewDialog> createState() =>
      _ServiceCalendarOverviewDialogState();
}

class _ServiceCalendarOverviewDialogState
    extends State<_ServiceCalendarOverviewDialog> {
  DateTime focusedDay = DateTime.now();
  DateTime selectedDay = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final records = returnServiceRecordsProvider(
      context: context,
    ).recordsForService(widget.service.uuid);
    final dayInfo = serviceDayInfo(
      service: widget.service,
      records: records,
      day: selectedDay,
    );
    final timeFmt = DateFormat('h:mm a');
    final dateFmt = DateFormat('EEE, d MMM yyyy');

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${widget.service.name} Calendar',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.h4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                TableCalendar(
                  firstDay: DateTime(2020, 1, 1),
                  lastDay: DateTime(2035, 12, 31),
                  focusedDay: focusedDay,
                  selectedDayPredicate: (d) => isSameDay(d, selectedDay),
                  onDaySelected:
                      (sel, foc) => setState(() {
                        selectedDay = sel;
                        focusedDay = foc;
                      }),
                  onPageChanged: (foc) => setState(() => focusedDay = foc),
                  headerStyle: const HeaderStyle(
                    formatButtonVisible: false,
                    titleCentered: true,
                  ),
                  calendarBuilders: CalendarBuilders(
                    headerTitleBuilder:
                        (ctx, day) => MonthJumpTitle(
                          month: day,
                          theme: theme,
                          onPicked:
                              (pickedMonth) =>
                                  setState(() => focusedDay = pickedMonth),
                        ),
                    defaultBuilder: (ctx, day, foc) {
                      final info = serviceDayInfo(
                        service: widget.service,
                        records: records,
                        day: day,
                      );
                      return _DayCell(
                        day: day,
                        fill:
                            info.isUnavailable
                                ? Colors.grey.shade300
                                : info.hasRecords
                                ? Colors.green.shade100
                                : Colors.white,
                        borderColor:
                            info.hasRecords
                                ? Colors.green.shade400
                                : Colors.grey.shade200,
                      );
                    },
                    selectedBuilder:
                        (ctx, day, foc) => _DayCell(
                          day: day,
                          fill: theme.lightModeColor.prColor300,
                          textColor: Colors.white,
                          borderColor: theme.lightModeColor.prColor300,
                        ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  dateFmt.format(selectedDay),
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b2.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                if (dayInfo.records.isEmpty)
                  Text(
                    'No service records on this day.',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      color: Colors.grey.shade600,
                    ),
                  )
                else
                  ...dayInfo.records.map((r) {
                    final endTxt =
                        r.effectiveEnd != null
                            ? timeFmt.format(r.effectiveEnd!)
                            : 'Open-ended';
                    return Card(
                      elevation: 0,
                      color: Colors.grey.shade50,
                      margin: const EdgeInsets.only(bottom: 6),
                      child: ListTile(
                        dense: true,
                        title: Text(
                          r.customerName?.isNotEmpty == true
                              ? r.customerName!
                              : 'Walk-in Customer',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          '${timeFmt.format(r.start)} – $endTxt${r.attendantLabel == null ? '' : ' · ${r.attendantLabel}'}',
                        ),
                        trailing: const Icon(Icons.chevron_right, size: 18),
                        onTap: () {
                          Navigator.of(context).pop();
                          widget.onOpenRecord?.call(r);
                        },
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
