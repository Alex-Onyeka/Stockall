import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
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
