import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_availability.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/month_jump_list.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:table_calendar/table_calendar.dart';

// Month calendar for one room, starting at the current month. Booked days
// are green with white dates, available days white, unavailable days
// grey. Tapping a day shows its details below the calendar; hovering
// (desktop) or long-pressing (mobile) shows them in a tooltip.
Future<void> showRoomCalendarDialog({
  required BuildContext context,
  required String roomUuid,
}) {
  return showDialog(
    context: context,
    builder: (_) => RoomCalendarDialog(roomUuid: roomUuid),
  );
}

class RoomCalendarDialog extends StatefulWidget {
  final String roomUuid;

  const RoomCalendarDialog({super.key, required this.roomUuid});

  @override
  State<RoomCalendarDialog> createState() => _RoomCalendarDialogState();
}

class _RoomCalendarDialogState extends State<RoomCalendarDialog> {
  late DateTime focusedDay = DateTime.now();
  late DateTime selectedDay = roomDayStart(DateTime.now());

  // table_calendar hands out UTC dates; rooms use local time.
  DateTime _local(DateTime day) => DateTime(day.year, day.month, day.day);

  RoomDayInfo _info(RoomClass room, DateTime day) {
    return roomDayInfo(
      room: room,
      bookings: returnBookingRecordsProvider().bookingsForRoom(room.uuid),
      day: _local(day),
      now: DateTime.now(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    // Rebuild when the room or its bookings change.
    final room = returnRoomsProvider(context: context).roomByUuid(
      widget.roomUuid,
    );
    returnBookingRecordsProvider(context: context);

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
                      room == null ? 'Calendar' : '${room.name} Calendar',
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
              if (room == null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  child: Center(
                    child: Text(
                      'This room no longer exists.',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                )
              else ...[
                _calendar(theme, room),
                const SizedBox(height: 10),
                _legend(theme),
                const SizedBox(height: 15),
                _dayDetails(theme, _info(room, selectedDay)),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _calendar(ThemeProvider theme, RoomClass room) {
    return TableCalendar(
      firstDay: DateTime.utc(2000, 1, 1),
      lastDay: DateTime.utc(2100, 12, 31),
      focusedDay: focusedDay,
      currentDay: DateTime.now(),
      calendarFormat: CalendarFormat.month,
      availableCalendarFormats: const {CalendarFormat.month: 'Month'},
      availableGestures: AvailableGestures.horizontalSwipe,
      startingDayOfWeek: StartingDayOfWeek.monday,
      rowHeight: 46,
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
      selectedDayPredicate: (day) => isSameDay(_local(day), selectedDay),
      onDaySelected: (selected, focused) {
        setState(() {
          selectedDay = _local(selected);
          focusedDay = focused;
        });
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
        prioritizedBuilder:
            (context, day, focused) => _dayCell(
              theme,
              _info(room, day),
              isOutside: day.month != focused.month,
              isSelected: isSameDay(_local(day), selectedDay),
              isToday: isSameDay(_local(day), DateTime.now()),
            ),
      ),
    );
  }

  bool _isPastBooked(RoomDayInfo info) {
    if (info.status != RoomStatus.booked) return false;
    final now = DateTime.now();
    if (info.day.isBefore(roomDayStart(now))) return true;
    return !info.manualBooked &&
        info.bookings.isNotEmpty &&
        info.bookings.every((b) => !b.holdsRoom || !b.end.isAfter(now));
  }

  Widget _dayCell(
    ThemeProvider theme,
    RoomDayInfo info, {
    required bool isOutside,
    required bool isSelected,
    required bool isToday,
  }) {
    final isPast = _isPastBooked(info);
    final colors = RoomDayColors.of(info.status, isPast: isPast);
    final details = roomDayDetailLines(info, context);
    final tooltip = [
      '${formatDateWithDay(info.day)}: ${roomStatusLabel(info.status)}',
      ...details,
    ].join('\n');
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 300),
      child: Opacity(
        opacity: isOutside ? 0.45 : 1,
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
      ),
    );
  }

  Widget _legend(ThemeProvider theme) {
    Widget item(RoomStatus status, {bool isPast = false, String? label}) {
      final colors = RoomDayColors.of(status, isPast: isPast);
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          Container(
            height: 14,
            width: 14,
            decoration: BoxDecoration(
              color: colors.fill,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: colors.border),
            ),
          ),
          Text(
            label ?? roomStatusLabel(status),
            style: TextStyle(fontSize: theme.mobileTexts.b4.fontSize),
          ),
        ],
      );
    }

    return Center(
      child: Wrap(
        spacing: 15,
        runSpacing: 5,
        children: [
          item(RoomStatus.booked),
          item(RoomStatus.booked, isPast: true, label: 'Past Booked'),
          item(RoomStatus.available),
          item(RoomStatus.unavailable),
        ],
      ),
    );
  }

  Widget _dayDetails(ThemeProvider theme, RoomDayInfo info) {
    final lines = roomDayDetailLines(info, context);
    final colors = RoomDayColors.of(info.status, isPast: _isPastBooked(info));
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatDateWithDay(info.day),
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b2.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: colors.fill,
                  border: Border.all(color: colors.border),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  roomStatusLabel(info.status),
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                    color: colors.text,
                  ),
                ),
              ),
            ],
          ),
          for (final line in lines)
            Text(
              line,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.grey.shade800,
              ),
            ),
        ],
      ),
    );
  }
}

// Same colours as the room status chip.
class RoomDayColors {
  final Color fill;
  final Color border;
  final Color text;

  const RoomDayColors(this.fill, this.border, this.text);

  static RoomDayColors of(RoomStatus status, {bool isPast = false}) {
    switch (status) {
      case RoomStatus.booked:
        if (isPast) {
          return RoomDayColors(
            Colors.green.shade600.withValues(alpha: 0.2),
            Colors.green.shade300,
            Colors.green.shade900,
          );
        }
        return RoomDayColors(
          Colors.green.shade600,
          Colors.green.shade600,
          Colors.white,
        );
      case RoomStatus.available:
        return RoomDayColors(
          Colors.white,
          Colors.grey.shade400,
          Colors.grey.shade900,
        );
      case RoomStatus.unavailable:
        return RoomDayColors(
          Colors.grey.shade300,
          Colors.grey.shade500,
          Colors.grey.shade800,
        );
    }
  }
}
