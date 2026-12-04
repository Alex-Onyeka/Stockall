import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// Delete confirmation shared by the Rooms page (Select mode) and Room
// Details. Rooms with an active or upcoming booking are not deleted; a
// dialog says which and why. [onDone] gets the result after the dialogs.
void confirmDeleteRooms({
  required BuildContext context,
  required ThemeProvider theme,
  required List<RoomClass> rooms,
  bool fromSelection = false,
  required void Function(bool busy) setBusy,
  void Function(RoomsDeleteResult result)? onDone,
}) {
  if (rooms.isEmpty) return;
  final single = rooms.length == 1;
  showDialog(
    context: context,
    builder: (confirmContext) {
      return ConfirmationAlert(
        theme: theme,
        title: single ? 'Delete Room' : 'Delete Selected Rooms',
        message:
            '${single ? 'You are about to delete ${rooms.first.name}.' : 'You are about to delete all the selected rooms.'} Rooms with a current or upcoming booking will not be deleted. Past bookings are kept. This action can not be reversed. Are you sure you want to proceed?',
        action: () async {
          Navigator.of(confirmContext).pop();
          setBusy(true);
          final provider = returnRoomsProvider();
          final res =
              fromSelection
                  ? await provider.deleteSelectedRooms()
                  : await provider.deleteRooms(rooms);
          setBusy(false);
          if (!context.mounted) return;
          if (res.blocked.isNotEmpty) {
            _showBlocked(context, theme, res);
          } else if (res.failed.isNotEmpty) {
            showDialog(
              context: context,
              builder:
                  (_) => InfoAlert(
                    theme: theme,
                    title: 'An Error Occurred',
                    message:
                        'An error occurred while deleting ${single ? 'the room' : 'the selected rooms'}. Please try again.',
                  ),
            );
          }
          onDone?.call(res);
        },
      );
    },
  );
}

void _showBlocked(
  BuildContext context,
  ThemeProvider theme,
  RoomsDeleteResult res,
) {
  final now = DateTime.now();
  final lines = res.blocked.entries.map((entry) {
    final booking = entry.value.first;
    final when =
        booking.start.isAfter(now)
            ? 'booked from ${formatDateWithTime(booking.start)}'
            : 'booked until ${formatDateWithTime(booking.end)}';
    final who =
        booking.customerName == null ? '' : ' (${booking.customerName})';
    final more =
        entry.value.length > 1
            ? ', +${entry.value.length - 1} more booking${entry.value.length > 2 ? 's' : ''}'
            : '';
    return '• ${entry.key.name}: $when$who$more';
  });
  final single =
      res.blocked.length == 1 && res.deleted.isEmpty && res.failed.isEmpty;
  final deletedText =
      res.deleted.isEmpty
          ? ''
          : '${res.deleted.length} room${res.deleted.length == 1 ? ' was' : 's were'} deleted. ';
  final failedText =
      res.failed.isEmpty
          ? ''
          : '\n\n${res.failed.length} other room${res.failed.length == 1 ? '' : 's'} could not be deleted because of an error.';
  showDialog(
    context: context,
    builder: (_) {
      return InfoAlert(
        theme: theme,
        title: single ? 'Room Not Deleted' : 'Some Rooms Were Not Deleted',
        message:
            single
                ? 'This room has a current or upcoming booking, so it was not deleted. Cancel or finish the booking first:\n\n${lines.join('\n')}'
                : '${deletedText}These rooms have a current or upcoming booking, so they were not deleted. Cancel or finish the booking first:\n\n${lines.join('\n')}$failedText',
      );
    },
  );
}
