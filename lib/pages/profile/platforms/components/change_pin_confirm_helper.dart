import 'package:flutter/material.dart';
import 'package:stockall/classes/user_class/temp_user_class.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/pin_code.dart';
import 'package:stockall/pages/authentication/components/email_text_field.dart';
import 'package:stockall/pages/profile/edit/edit.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Prompts the user to verify their current credential before opening the
/// Change PIN screen:
/// - PIN-only staff accounts verify with their **Old 4-digit PIN**.
/// - Standard email/password accounts verify with their **Account Password**.
Future<void> confirmAndOpenChangePin({
  required BuildContext context,
  required ThemeProvider theme,
  required TempUserClass user,
  required TextEditingController passwordController,
  required VoidCallback onReturned,
}) async {
  final isPinStaff = user.isStaffAccount || (user.password ?? '').isEmpty;

  if (isPinStaff) {
    final oldPinController = TextEditingController();
    await showDialog(
      context: context,
      builder: (confirmDialog) {
        return DialogTemplate(
          theme: theme,
          title: 'Proceed To Change PIN?',
          message: 'Enter your current 4-digit PIN before setting a new PIN.',
          action: () {
            final entered = oldPinController.text.trim();
            if (entered.length != 4 || entered != (user.pin ?? '').trim()) {
              showDialog(
                context: context,
                builder: (_) => InfoAlert(
                  theme: theme,
                  title: 'Incorrect PIN',
                  message:
                      'The current PIN you entered is incorrect. Please check it and try again.',
                ),
              );
              return;
            }
            Navigator.of(confirmDialog).pop();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Edit(user: user, action: 'PIN'),
              ),
            ).then((_) => onReturned());
          },
          widget: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              PinCodeWidget(
                controller: oldPinController,
                hideText: true,
                length: 4,
                focus: true,
              ),
            ],
          ),
        );
      },
    ).then((_) => oldPinController.dispose());
    return;
  }

  await showDialog(
    context: context,
    builder: (confirmDialog) {
      return DialogTemplate(
        theme: theme,
        message:
            'Enter your Account password to confirm. Before proceeding to change your PIN',
        title: 'Proceed To Change PIN?',
        action: () {
          if (passwordController.text != user.password) {
            showDialog(
              context: context,
              builder: (_) => InfoAlert(
                theme: theme,
                message:
                    'The Password you entered is incorrect. Please confirm, and try again.',
                title: 'Incorrect Password.',
              ),
            );
          } else {
            Navigator.of(confirmDialog).pop();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => Edit(user: user, action: 'PIN'),
              ),
            ).then((_) {
              passwordController.clear();
              onReturned();
            });
          }
        },
        widget: EmailTextField(
          controller: passwordController,
          theme: theme,
          isEmail: false,
          hint: 'Enter Password',
          title: 'Password',
        ),
      );
    },
  );
  passwordController.clear();
}
