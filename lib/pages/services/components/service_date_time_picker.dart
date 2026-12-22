import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/month_jump_list.dart';
import 'package:stockall/pages/rooms/room_details/components/room_calendar_dialog.dart';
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
  State<_ServiceDateTimeDialog> createState() =>
      _ServiceDateTimeDialogState();
}

class _ServiceDateTimeDialogState
    extends State<_ServiceDateTimeDialog> {
  late DateTime? picked = widget.initial;
  late DateTime focusedDay =
      widget.initial ?? widget.notBefore ?? DateTime.now();
  String? error;

  DateTime _local(DateTime day) =>
      DateTime(day.year, day.month, day.day);

  List<ServiceRecord> _records() =>
      (widget.records ??
              returnServiceRecordsProvider()
                  .recordsForService(widget.service.uuid))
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
    if (widget.notBefore != null &&
        !candidate.isAfter(widget.notBefore!)) {
      candidate = widget.notBefore!.add(
        const Duration(hours: 1),
      );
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
    if (widget.notBefore != null &&
        !moment.isAfter(widget.notBefore!)) {
      setState(
        () =>
            error = 'Must be after the start date & time.',
      );
      return;
    }
    Navigator.of(context).pop(moment);
  }

  RoomStatus _statusOf(ServiceDayInfo info) {
    if (info.isUnavailable) return RoomStatus.unavailable;
    if (info.hasRecords) return RoomStatus.booked;
    return RoomStatus.available;
  }

  String _statusLabel(ServiceDayInfo info) {
    if (info.isUnavailable) return 'Unavailable';
    if (info.hasRecords) {
      return _hasAttendants ? 'Has Bookings' : 'Booked';
    }
    return 'Available';
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    // Rebuild when service records change.
    returnServiceRecordsProvider(context: context);
    final current = picked;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 25,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            15,
            10,
            15,
            20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.title}  |  ${widget.service.name}',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    mouseCursor: SystemMouseCursors.click,
                    onPressed:
                        () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.clear, size: 20),
                  ),
                ],
              ),
              _calendar(theme),
              const SizedBox(height: 10),
              if (current != null) ...[
                _dayStatus(theme, _info(current)),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final nowLabel =
                        constraints.maxWidth >= 380
                            ? 'Current Time'
                            : constraints.maxWidth >= 320
                            ? 'Set to Now'
                            : 'Now';
                    return Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            formatDateWithDay(current),
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b2
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _setToNow,
                          icon: const Icon(
                            Icons.schedule_rounded,
                            size: 16,
                          ),
                          label: Text(
                            nowLabel,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _pickTime(theme),
                          icon: const Icon(
                            Icons.access_time_rounded,
                            size: 18,
                          ),
                          label: Text(
                            formatTime(current),
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ] else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final nowLabel =
                        constraints.maxWidth >= 380
                            ? 'Current Time'
                            : constraints.maxWidth >= 320
                            ? 'Set to Now'
                            : 'Now';
                    return Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            'Pick a day and time for this service.',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _setToNow,
                          icon: const Icon(
                            Icons.schedule_rounded,
                            size: 16,
                          ),
                          label: Text(
                            nowLabel,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    color: Colors.red.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 15),
              MainButtonP(
                themeProvider: theme,
                text: 'Done',
                action: _done,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _calendar(ThemeProvider theme) {
    return TableCalendar(
      firstDay: DateTime.utc(2000, 1, 1),
      lastDay: DateTime.utc(2100, 12, 31),
      focusedDay: focusedDay,
      currentDay: DateTime.now(),
      calendarFormat: CalendarFormat.month,
      availableCalendarFormats: const {
        CalendarFormat.month: 'Month',
      },
      availableGestures: AvailableGestures.horizontalSwipe,
      startingDayOfWeek: StartingDayOfWeek.monday,
      rowHeight: 44,
      headerStyle: HeaderStyle(
        formatButtonVisible: false,
        titleCentered: true,
        titleTextStyle: TextStyle(
          fontSize: theme.mobileTexts.b1.fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
      daysOfWeekStyle: DaysOfWeekStyle(
        weekdayStyle: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade700,
        ),
        weekendStyle: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          fontWeight: FontWeight.bold,
          color: Colors.grey.shade700,
        ),
      ),
      enabledDayPredicate: _enabled,
      selectedDayPredicate:
          (day) =>
              picked != null &&
              isSameDay(_local(day), picked),
      onDaySelected: (selected, focused) {
        focusedDay = focused;
        _pickDay(selected);
      },
      onPageChanged: (focused) => focusedDay = focused,
      calendarBuilders: CalendarBuilders(
        headerTitleBuilder:
            (context, month) => MonthJumpTitle(
              theme: theme,
              month: month,
              onPicked:
                  (picked) =>
                      setState(() => focusedDay = picked),
            ),
        prioritizedBuilder: (context, day, focused) {
          final info = _info(day);
          final colors = RoomDayColors.of(_statusOf(info));
          final isSelected =
              picked != null &&
              isSameDay(_local(day), picked);
          final isToday = isSameDay(
            _local(day),
            DateTime.now(),
          );
          final enabled = _enabled(day);
          return Opacity(
            opacity:
                day.month != focused.month || !enabled
                    ? 0.35
                    : 1,
            child: Container(
              margin: const EdgeInsets.all(3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.fill,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color:
                      isSelected
                          ? theme.lightModeColor.prColor300
                          : isToday
                          ? Colors.orange
                          : colors.border,
                  width: isSelected || isToday ? 2 : 1,
                ),
              ),
              child: Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                  color: colors.text,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _dayStatus(
    ThemeProvider theme,
    ServiceDayInfo info,
  ) {
    final colors = RoomDayColors.of(_statusOf(info));
    final timeFmt = DateFormat('h:mm a');
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              Container(
                height: 12,
                width: 12,
                decoration: BoxDecoration(
                  color: colors.fill,
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(color: colors.border),
                ),
              ),
              Text(
                'This day: ${_statusLabel(info)}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (info.records.isNotEmpty)
            for (final r in info.records.take(4))
              Text(
                '• ${timeFmt.format(r.start)} – ${r.effectiveEnd != null ? timeFmt.format(r.effectiveEnd!) : 'Open-ended'} (${r.customerName?.isNotEmpty == true ? r.customerName : 'Walk-in'}${r.hasAttendant && r.attendantLabel != null ? ', ${r.attendantLabel}' : ''})',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade800,
                ),
              ),
        ],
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
  }) : borderWidth = 1;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: borderColor,
          width: borderWidth,
        ),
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

// ignore: unused_element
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

class _ServiceCalendarOverviewDialog
    extends StatefulWidget {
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
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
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
                          fontSize:
                              theme.mobileTexts.h4.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed:
                          () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                TableCalendar(
                  firstDay: DateTime(2020, 1, 1),
                  lastDay: DateTime(2035, 12, 31),
                  focusedDay: focusedDay,
                  selectedDayPredicate:
                      (d) => isSameDay(d, selectedDay),
                  onDaySelected:
                      (sel, foc) => setState(() {
                        selectedDay = sel;
                        focusedDay = foc;
                      }),
                  onPageChanged:
                      (foc) =>
                          setState(() => focusedDay = foc),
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
                              (pickedMonth) => setState(
                                () =>
                                    focusedDay =
                                        pickedMonth,
                              ),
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
                          fill:
                              theme
                                  .lightModeColor
                                  .prColor300,
                          textColor: Colors.white,
                          borderColor:
                              theme
                                  .lightModeColor
                                  .prColor300,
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
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      color: Colors.grey.shade600,
                    ),
                  )
                else
                  ...dayInfo.records.map((r) {
                    final endTxt =
                        r.effectiveEnd != null
                            ? timeFmt.format(
                              r.effectiveEnd!,
                            )
                            : 'Open-ended';
                    return Card(
                      elevation: 0,
                      color: Colors.grey.shade50,
                      margin: const EdgeInsets.only(
                        bottom: 6,
                      ),
                      child: ListTile(
                        dense: true,
                        title: Text(
                          r.customerName?.isNotEmpty == true
                              ? r.customerName!
                              : 'Walk-in Customer',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Text(
                          '${timeFmt.format(r.start)} – $endTxt${r.attendantLabel == null ? '' : ' · ${r.attendantLabel}'}',
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          size: 18,
                        ),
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
