import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_room_attendants/room_attendant_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/phone_number_text_field.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

Future<bool> showRoomAttendantFormDialog({
  required BuildContext context,
  RoomAttendantClass? attendant,
}) async {
  final theme = returnTheme(context, listen: false);
  final nameController = TextEditingController(text: attendant?.name ?? '');
  final phoneController = TextEditingController(text: attendant?.phone ?? '');
  final emailController = TextEditingController(text: attendant?.email ?? '');
  bool isLoading = false;
  final isEditing = attendant != null;

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          return DialogTemplate(
            theme: theme,
            title: isEditing ? 'Update Attendant' : 'Add Room Attendant',
            message:
                isEditing
                    ? 'Update room attendant details'
                    : 'Enter room attendant details',
            actionButtonText: isEditing ? 'Update' : 'Save',
            topRightWidget: IconButton(
              tooltip: 'Close',
              mouseCursor: SystemMouseCursors.click,
              onPressed:
                  isLoading
                      ? null
                      : () => Navigator.of(dialogContext).pop(false),
              icon: const Icon(Icons.clear, size: 20),
            ),
            action: () async {
              if (isLoading) return;
              final name = nameController.text.trim();
              if (name.isEmpty) {
                showDialog(
                  context: context,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Name Required',
                        message:
                            'Attendant name cannot be empty. Please enter a name and try again.',
                      ),
                );
                return;
              }
              showDialog(
                context: context,
                builder: (confirmContext) {
                  return ConfirmationAlert(
                    theme: theme,
                    title:
                        isEditing
                            ? 'Update Room Attendant?'
                            : 'Create Room Attendant?',
                    message:
                        isEditing
                            ? 'Are you sure you want to update $name?'
                            : 'Are you sure you want to add $name as a room attendant?',
                    action: () async {
                      Navigator.of(confirmContext).pop();
                      setState(() => isLoading = true);
                      final phone = phoneController.text.trim();
                      final email = emailController.text.trim();
                      final dept =
                          returnDepartmentProvider().currentDepartment();
                      int res;
                      if (isEditing) {
                        final updated = RoomAttendantClass(
                          uuid: attendant.uuid,
                          shopId: attendant.shopId,
                          name: name,
                          phone: phone.isEmpty ? null : phone,
                          email: email.isEmpty ? null : email,
                          departmentUuid: attendant.departmentUuid ?? dept?.uuid,
                          departmentName: attendant.departmentName ?? dept?.name,
                          createdAt: attendant.createdAt,
                          updatedAt: DateTime.now(),
                        );
                        res = await returnRoomAttendantsProvider()
                            .updateAttendant(updated);
                      } else {
                        final created = RoomAttendantClass(
                          uuid: uuidGen(),
                          shopId: shopId(),
                          name: name,
                          phone: phone.isEmpty ? null : phone,
                          email: email.isEmpty ? null : email,
                          departmentUuid: dept?.uuid,
                          departmentName: dept?.name,
                          createdAt: DateTime.now(),
                          updatedAt: DateTime.now(),
                        );
                        res = await returnRoomAttendantsProvider()
                            .createAttendant(created);
                      }
                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop(res == 1);
                      }
                    },
                  );
                },
              );
            },
            widget: Padding(
              padding: const EdgeInsets.only(top: 15.0),
              child: Column(
                spacing: 12,
                children: [
                  GeneralTextField(
                    title: 'Attendant Name *',
                    hint: 'Enter full name',
                    controller: nameController,
                    lines: 1,
                    theme: theme,
                  ),
                  PhoneNumberTextField(
                    theme: theme,
                    controller: phoneController,
                    title: 'Phone Number (Optional)',
                    hint: 'Enter phone number',
                  ),
                  GeneralTextField(
                    title: 'Email (Optional)',
                    hint: 'Enter email address',
                    controller: emailController,
                    lines: 1,
                    theme: theme,
                  ),
                  if (isLoading)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: LinearProgressIndicator(
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
  return result == true;
}
