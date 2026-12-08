import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/providers/theme_provider.dart';

// The app's "Are you sure…?" ConfirmationAlert for a hotel save, add,
// rename, delete, create or cancel. True = Proceed was tapped.
Future<bool> confirmHotelAction({
  required BuildContext context,
  required ThemeProvider theme,
  required String title,
  required String message,
  String? actionButtonText,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (confirmContext) {
      return ConfirmationAlert(
        theme: theme,
        title: title,
        message: message,
        actionButtonText: actionButtonText,
        action: () => Navigator.of(confirmContext).pop(true),
      );
    },
  );
  return ok == true;
}

/// Prompts the user to restrict [room] from making orders/services (with an
/// optional reason) or to lift an existing restriction. Returns null if
/// cancelled.
Future<({bool ordersRestricted, String? reason})?>
promptRoomOrderRestriction({
  required BuildContext context,
  required ThemeProvider theme,
  required RoomClass room,
}) async {
  if (room.ordersRestricted) {
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Allow Room Orders?',
      message:
          '${room.name} will be allowed to make orders, extra services, and room services again. Are you sure you want to proceed?',
      actionButtonText: 'Allow Orders',
    );
    if (!ok) return null;
    return (ordersRestricted: false, reason: null);
  }

  final reasonController = TextEditingController();
  final result = await showDialog<({bool ordersRestricted, String? reason})>(
    context: context,
    builder: (dialogContext) {
      return DialogTemplate(
        theme: theme,
        title: 'Restrict Orders?',
        message:
            'No order, extra service, or room service can be entered for ${room.name} until an authorized user lifts the restriction.',
        actionButtonText: 'Restrict Room',
        topRightWidget: IconButton(
          mouseCursor: SystemMouseCursors.click,
          onPressed: () => Navigator.of(dialogContext).pop(),
          icon: const Icon(Icons.clear, size: 20),
        ),
        action: () {
          Navigator.of(dialogContext).pop((
            ordersRestricted: true,
            reason: reasonController.text,
          ));
        },
        widget: Padding(
          padding: const EdgeInsets.only(top: 15.0),
          child: GeneralTextField(
            title: 'Reason (Optional)',
            hint: 'e.g. Unpaid balance',
            controller: reasonController,
            lines: 1,
            theme: theme,
          ),
        ),
      );
    },
  );
  reasonController.dispose();
  return result;
}
