import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_availability.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';

// Warns that making the room unavailable covers existing active bookings
// and lists them. The bookings are not changed. True = go ahead.
Future<bool> confirmCoveredBookings({
  required BuildContext context,
  required ThemeProvider theme,
  required List<BookingRecord> bookings,
}) async {
  if (bookings.isEmpty) return true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (confirmContext) {
      return ConfirmationAlert(
        theme: theme,
        title: 'Room Has Bookings',
        message:
            'The room is booked during this time:\n\n${bookings.map(bookingLineText).join('\n')}\n\nThese bookings will not be cancelled. Make the room unavailable anyway?',
        action: () => Navigator.of(confirmContext).pop(true),
      );
    },
  );
  return ok == true;
}

// Makes the room unavailable from a start to an end, with an optional
// reason. Returns the period (once confirmed), or null when
// cancelled. The caller saves it.
Future<RoomUnavailablePeriod?> showUnavailablePeriodDialog({
  required BuildContext context,
  required RoomClass room,
}) {
  final theme = returnTheme(context, listen: false);
  final reasonController = TextEditingController();
  DateTime? startDate;
  DateTime? endDate;
  // Whole days by default; either time can be changed.
  var startTime = const TimeOfDay(hour: 0, minute: 0);
  var endTime = const TimeOfDay(hour: 23, minute: 59);

  DateTime? combine(DateTime? date, TimeOfDay time) =>
      date == null
          ? null
          : DateTime(date.year, date.month, date.day, time.hour, time.minute);

  return showDialog<RoomUnavailablePeriod>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          Widget pickerRow({
            required String title,
            required DateTime? date,
            required TimeOfDay time,
            required ValueChanged<DateTime> onDate,
            required ValueChanged<TimeOfDay> onTime,
          }) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 5,
              children: [
                Text(title, style: theme.mobileTexts.b3.textStyleBold),
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: _PickerBox(
                        theme: theme,
                        icon: Icons.calendar_month_outlined,
                        text:
                            date == null
                                ? 'Select Date'
                                : formatDateTime(date),
                        isSet: date != null,
                        onTap: () async {
                          final picked = await myDatePickerAction(
                            theme,
                            context,
                          );
                          if (picked != null) onDate(picked);
                        },
                      ),
                    ),
                    _PickerBox(
                      theme: theme,
                      icon: Icons.access_time_rounded,
                      text: formatTimeOfDay(time),
                      isSet: true,
                      onTap: () async {
                        final picked = await myTimePickerAction(
                          theme,
                          context,
                          initialTime: time,
                        );
                        if (picked != null) onTime(picked);
                      },
                    ),
                  ],
                ),
              ],
            );
          }

          return DialogTemplate(
            theme: theme,
            // Short: DialogTemplate's title row doesn't wrap (fits 360px).
            title: 'Unavailable Period',
            message:
                'The room shows as Unavailable and can\'t be booked during this time.',
            actionButtonText: 'Save',
            topRightWidget: IconButton(
              mouseCursor: SystemMouseCursors.click,
              onPressed: () => Navigator.of(dialogContext).pop(),
              icon: const Icon(Icons.clear, size: 20),
            ),
            action: () async {
              final start = combine(startDate, startTime);
              final end = combine(endDate, endTime);
              final error = validateUnavailablePeriod(
                start: start,
                end: end,
                now: DateTime.now(),
              );
              if (error != null) {
                showDialog(
                  context: context,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Check the Dates',
                        message: error,
                      ),
                );
                return;
              }
              final covered = activeBookingsInRange(
                room: room,
                bookings: returnBookingRecordsProvider().bookingsForRoom(
                  room.uuid,
                ),
                start: start!,
                end: end,
              );
              // One prompt: the bookings warning when bookings are
              // covered, otherwise the plain confirmation.
              final ok =
                  covered.isEmpty
                      ? await confirmHotelAction(
                        context: context,
                        theme: theme,
                        title: 'Make Room Unavailable?',
                        message:
                            'Are you sure you want to make this room unavailable for these dates?',
                      )
                      : await confirmCoveredBookings(
                        context: context,
                        theme: theme,
                        bookings: covered,
                      );
              if (!ok || !dialogContext.mounted) return;
              final staff = currentUser();
              final reason = reasonController.text.trim();
              Navigator.of(dialogContext).pop(
                RoomUnavailablePeriod(
                  uuid: uuidGen(),
                  start: start,
                  end: end,
                  reason: reason.isEmpty ? null : reason,
                  createdAt: DateTime.now(),
                  staffUuid: staff.userId,
                  staffName: staff.name,
                ),
              );
            },
            widget: Padding(
              padding: const EdgeInsets.only(top: 15.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 15,
                children: [
                  pickerRow(
                    title: 'From',
                    date: startDate,
                    time: startTime,
                    onDate: (d) => setState(() => startDate = d),
                    onTime: (t) => setState(() => startTime = t),
                  ),
                  pickerRow(
                    title: 'Until',
                    date: endDate,
                    time: endTime,
                    onDate: (d) => setState(() => endDate = d),
                    onTime: (t) => setState(() => endTime = t),
                  ),
                  GeneralTextField(
                    title: 'Reason (Optional)',
                    hint: 'e.g. Renovation',
                    controller: reasonController,
                    lines: 1,
                    theme: theme,
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _PickerBox extends StatelessWidget {
  final ThemeProvider theme;
  final IconData icon;
  final String text;
  final bool isSet;
  final VoidCallback onTap;

  const _PickerBox({
    required this.theme,
    required this.icon,
    required this.text,
    required this.isSet,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      borderRadius: BorderRadius.circular(5),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSet ? theme.lightModeColor.prColor300 : Colors.grey,
          ),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            Icon(icon, size: 16, color: Colors.grey.shade700),
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: isSet ? FontWeight.bold : null,
                  color: isSet ? null : Colors.grey.shade500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
