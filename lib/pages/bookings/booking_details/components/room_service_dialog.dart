import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/sub_staffs/components/sub_staff_picker.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';

// Adds a room service record to the room, or edits [editing]: when, a
// short note and the sub-staff. [booking]: whose booking it goes on; null
// when it is kept on the room. A new record is assigned to the room's
// first attendant; the attendant can be removed (X) or changed for this
// record only. Returns the record once confirmed, or null when closed.
// The caller saves it.
Future<BookingRoomService?> showRoomServiceDialog({
  required BuildContext context,
  required String roomUuid,
  required String roomName,
  BookingRecord? booking,
  BookingRoomService? editing,
}) {
  final theme = returnTheme(context, listen: false);
  final noteController = TextEditingController(text: editing?.note ?? '');
  final initial = editing?.time ?? DateTime.now();
  var date = DateTime(initial.year, initial.month, initial.day);
  var time = TimeOfDay(hour: initial.hour, minute: initial.minute);
  String? subStaffUuid;
  String? subStaffName;
  if (editing != null) {
    subStaffUuid = editing.subStaffUuid;
    subStaffName = editing.subStaffName;
  } else {
    final attendants = returnSubStaffProvider().subStaffsMain;
    final room = returnRoomsProvider().roomByUuid(roomUuid);
    subStaffUuid = defaultRoomServiceAttendant(
      room?.getAttendantUuids() ?? const [],
      attendants.map((a) => a.uuid).whereType<String>(),
    );
    subStaffName =
        attendants.where((a) => a.uuid == subStaffUuid).firstOrNull?.staffName;
  }

  return showDialog<BookingRoomService>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          Future<void> changeAttendant() async {
            final picked = await showSubStaffPicker(
              context: context,
              title: 'Choose Room Attendant',
              excludeUuids: {if (subStaffUuid != null) subStaffUuid!},
              roomAttendantsOnly: true,
            );
            if (picked.isEmpty) return;
            setState(() {
              subStaffUuid = picked.first.uuid;
              subStaffName = picked.first.staffName;
            });
          }

          return DialogTemplate(
            theme: theme,
            // Short: DialogTemplate's title row doesn't wrap (fits 360px).
            title: editing == null ? 'Room Service' : 'Edit Room Service',
            message: 'Record a service on $roomName, e.g. cleaning.',
            actionButtonText: 'Save',
            topRightWidget: IconButton(
              tooltip: 'Close',
              mouseCursor: SystemMouseCursors.click,
              onPressed: () => Navigator.of(dialogContext).pop(),
              icon: const Icon(Icons.clear, size: 20),
            ),
            action: () async {
              final note = noteController.text.trim();
              if (note.isEmpty) {
                showDialog(
                  context: context,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Add a Note',
                        message:
                            'Say what was done, e.g. Cleaning or Fresh towels.',
                      ),
                );
                return;
              }
              final ok = await confirmHotelAction(
                context: context,
                theme: theme,
                title: editing == null ? 'Add Room Service?' : 'Save Changes?',
                message:
                    editing == null
                        ? 'Are you sure you want to add this room service to ${booking == null ? 'the room' : 'the booking'}?'
                        : 'Are you sure you want to save the changes to this room service?',
              );
              if (!ok || !dialogContext.mounted) return;
              final staff = currentUser();
              final when = DateTime(
                date.year,
                date.month,
                date.day,
                time.hour,
                time.minute,
              );
              Navigator.of(dialogContext).pop(
                BookingRoomService(
                  uuid: editing?.uuid ?? uuidGen(),
                  time: when,
                  note: note,
                  subStaffUuid: subStaffUuid,
                  subStaffName: subStaffUuid == null ? null : subStaffName,
                  createdAt: editing?.createdAt ?? DateTime.now(),
                  staffId:
                      editing?.staffId ??
                      AuthService().currentUser ??
                      staff.userId,
                  staffName:
                      editing?.staffName ??
                      '${staff.name} ${staff.lastName ?? ''}'.trim(),
                ),
              );
            },
            widget: Padding(
              padding: const EdgeInsets.only(top: 15.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 15,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 5,
                    children: [
                      Text('Time', style: theme.mobileTexts.b3.textStyleBold),
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: _PickerBox(
                              theme: theme,
                              icon: Icons.calendar_month_outlined,
                              text: formatDateTime(date),
                              onTap: () async {
                                final picked = await myDatePickerAction(
                                  theme,
                                  context,
                                );
                                if (picked != null) {
                                  setState(() => date = picked);
                                }
                              },
                            ),
                          ),
                          _PickerBox(
                            theme: theme,
                            icon: Icons.access_time_rounded,
                            text: formatTimeOfDay(time),
                            onTap: () async {
                              final picked = await myTimePickerAction(
                                theme,
                                context,
                                initialTime: time,
                              );
                              if (picked != null) {
                                setState(() => time = picked);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  GeneralTextField(
                    title: 'Note',
                    hint: 'e.g. Cleaning',
                    controller: noteController,
                    lines: 1,
                    theme: theme,
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 5,
                    children: [
                      Text(
                        'Attendant',
                        style: theme.mobileTexts.b3.textStyleBold,
                      ),
                      _AttendantRow(
                        theme: theme,
                        name: subStaffUuid == null ? null : subStaffName,
                        onChange: changeAttendant,
                        onRemove:
                            () => setState(() {
                              subStaffUuid = null;
                              subStaffName = null;
                            }),
                      ),
                    ],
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

// The record's sub-staff: name with X and Change, or "No attendant" with
// Choose.
class _AttendantRow extends StatelessWidget {
  final ThemeProvider theme;
  final String? name;
  final VoidCallback onChange;
  final VoidCallback onRemove;

  const _AttendantRow({
    required this.theme,
    required this.name,
    required this.onChange,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasName = name != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
      decoration: BoxDecoration(
        border: Border.all(
          color: hasName ? theme.lightModeColor.prColor300 : Colors.grey,
        ),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        spacing: 4,
        children: [
          Icon(
            Icons.person_outline_rounded,
            size: 18,
            color: Colors.grey.shade700,
          ),
          Expanded(
            child: Text(
              name ?? 'No attendant',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: theme.mobileTexts.b2.fontSize,
                fontWeight: hasName ? FontWeight.bold : null,
                color: hasName ? null : Colors.grey.shade500,
              ),
            ),
          ),
          if (hasName)
            IconButton(
              tooltip: 'Remove Attendant',
              mouseCursor: SystemMouseCursors.click,
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
              icon: Icon(Icons.clear, size: 18, color: Colors.red.shade600),
            ),
          TextButton(
            onPressed: onChange,
            child: Text(
              hasName ? 'Change' : 'Choose',
              style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerBox extends StatelessWidget {
  final ThemeProvider theme;
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  const _PickerBox({
    required this.theme,
    required this.icon,
    required this.text,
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
          border: Border.all(color: theme.lightModeColor.prColor300),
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
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
