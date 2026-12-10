import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_availability.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/month_jump_list.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/pages/rooms/room_details/components/room_calendar_dialog.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:table_calendar/table_calendar.dart';

// Picks a booking's start or end on a month calendar of the room, coloured
// like the room calendar (booked green, available white, unavailable
// grey). Picking a day sets 12:00 PM (or the next hour after [notBefore]
// on its day); the time can then be changed. Days before [notBefore]'s
// day can't be picked, and the result must be after [notBefore].
// [ignoreBookingUuid]: the booking being edited, left out of the colours.
// Returns null when closed without choosing.
Future<DateTime?> showRoomDateTimePicker({
  required BuildContext context,
  required RoomClass room,
  required String title,
  DateTime? initial,
  DateTime? notBefore,
  DateTime? minDay,
  String? ignoreBookingUuid,
  TimeOfDay? defaultTime,
}) {
  return showDialog<DateTime>(
    context: context,
    builder:
        (_) => _RoomDateTimeDialog(
          room: room,
          title: title,
          initial: initial,
          notBefore: notBefore,
          minDay: minDay,
          ignoreBookingUuid: ignoreBookingUuid,
          defaultTime: defaultTime,
        ),
  );
}

class _RoomDateTimeDialog extends StatefulWidget {
  final RoomClass room;
  final String title;
  final DateTime? initial;
  final DateTime? notBefore;
  final DateTime? minDay;
  final String? ignoreBookingUuid;
  final TimeOfDay? defaultTime;

  const _RoomDateTimeDialog({
    required this.room,
    required this.title,
    this.initial,
    this.notBefore,
    this.minDay,
    this.ignoreBookingUuid,
    this.defaultTime,
  });

  @override
  State<_RoomDateTimeDialog> createState() => _RoomDateTimeDialogState();
}

class _RoomDateTimeDialogState extends State<_RoomDateTimeDialog> {
  // The picked moment (day + time), null until a day is picked.
  late DateTime? picked = widget.initial;
  late DateTime focusedDay = widget.initial ?? widget.notBefore ?? DateTime.now();
  String? error;

  DateTime _local(DateTime day) => DateTime(day.year, day.month, day.day);

  List<BookingRecord> _bookings() =>
      returnBookingRecordsProvider()
          .bookingsForRoom(widget.room.uuid)
          .where((b) => b.uuid != widget.ignoreBookingUuid)
          .toList();

  RoomDayInfo _info(DateTime day) => roomDayInfo(
    room: widget.room,
    bookings: _bookings(),
    day: _local(day),
    now: DateTime.now(),
  );

  bool _enabled(DateTime day) {
    final d = _local(day);
    final minD = widget.minDay;
    if (minD != null && d.isBefore(_local(minD))) return false;
    final limit = widget.notBefore;
    if (limit == null) return true;
    return !d.isBefore(roomDayStart(limit));
  }

  void _pickDay(DateTime day) {
    // Picking a day sets the default time; it can be changed after.
    final dt = widget.defaultTime;
    setState(() {
      picked = defaultBookingMoment(
        day: _local(day),
        notBefore: widget.notBefore,
        defaultHour: dt?.hour ?? 12,
        defaultMinute: dt?.minute ?? 0,
      );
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
    final current = picked;
    if (current == null) return;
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
    final minD = widget.minDay;
    if (minD != null && _local(moment).isBefore(_local(minD))) {
      setState(() => error = 'Choose today or a future date.');
      return;
    }
    final limit = widget.notBefore;
    if (limit != null) {
      final message = validateBookingDates(start: limit, end: moment);
      if (message != null) {
        setState(
          () =>
              error =
                  'Choose a time after ${formatDateWithTime(limit)} (the start).',
        );
        return;
      }
    }
    Navigator.of(context).pop(moment);
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    // Rebuild when bookings change.
    returnBookingRecordsProvider(context: context);
    final current = picked;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 25),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(15, 10, 15, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.title}  |  ${widget.room.name}',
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
                              fontSize: theme.mobileTexts.b2.fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _setToNow,
                          icon: const Icon(Icons.schedule_rounded, size: 16),
                          label: Text(
                            nowLabel,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _pickTime(theme),
                          icon: const Icon(Icons.access_time_rounded, size: 18),
                          label: Text(
                            formatTime(current),
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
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
                            'Pick a day. The time starts at 12:00 PM and can be changed.',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _setToNow,
                          icon: const Icon(Icons.schedule_rounded, size: 16),
                          label: Text(
                            nowLabel,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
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
              MainButtonP(themeProvider: theme, text: 'Done', action: _done),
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
      availableCalendarFormats: const {CalendarFormat.month: 'Month'},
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
      // As on the room calendar.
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
          (day) => picked != null && isSameDay(_local(day), picked),
      onDaySelected: (selected, focused) {
        focusedDay = focused;
        _pickDay(selected);
      },
      onPageChanged: (focused) => focusedDay = focused,
      calendarBuilders: CalendarBuilders(
        // Tap the month to jump to another (the month list).
        headerTitleBuilder:
            (context, month) => MonthJumpTitle(
              theme: theme,
              month: month,
              onPicked: (picked) => setState(() => focusedDay = picked),
            ),
        prioritizedBuilder: (context, day, focused) {
          final info = _info(day);
          final colors = RoomDayColors.of(info.status);
          final isSelected =
              picked != null && isSameDay(_local(day), picked);
          final isToday = isSameDay(_local(day), DateTime.now());
          final enabled = _enabled(day);
          return Opacity(
            opacity: day.month != focused.month || !enabled ? 0.35 : 1,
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
                '${info.day.day}',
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

  // What is on the picked day, so clashes are visible before saving.
  Widget _dayStatus(ThemeProvider theme, RoomDayInfo info) {
    final lines = roomDayDetailLines(info, context);
    final colors = RoomDayColors.of(info.status);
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
                'This day: ${roomStatusLabel(info.status)}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          for (final line in lines)
            Text(
              line,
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
