import 'package:flutter/material.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/phone_number_text_field.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

// Adds an attendant, or edits [attendant]. True when saved.
Future<bool> showServiceAttendantFormDialog({
  required BuildContext context,
  ServiceAttendant? attendant,
}) async {
  final theme = returnTheme(context, listen: false);
  final nameController = TextEditingController(text: attendant?.name ?? '');
  final phoneController = TextEditingController(text: attendant?.phone ?? '');
  bool isActive = attendant?.isActive ?? true;
  bool isLoading = false;

  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          Future<void> save(String name) async {
            setState(() => isLoading = true);
            final phone = phoneController.text.trim();
            final int res;
            if (attendant != null) {
              res = await returnServiceAttendantsProvider().updateAttendant(
                attendant.copyWith(
                  name: name,
                  phone: phone,
                  clearPhone: phone.isEmpty,
                  isActive: isActive,
                ),
              );
            } else {
              final dept = returnDepartmentProvider().currentDepartment();
              res = await returnServiceAttendantsProvider().createAttendant(
                ServiceAttendant(
                  uuid: uuidGen(),
                  shopId: shopId(),
                  name: name,
                  phone: phone.isEmpty ? null : phone,
                  departmentUuid: dept?.uuid,
                  departmentName: dept?.name,
                  isActive: isActive,
                ),
              );
            }
            if (!dialogContext.mounted) return;
            if (res == 1) {
              Navigator.of(dialogContext).pop(true);
              return;
            }
            setState(() => isLoading = false);
            showDialog(
              context: dialogContext,
              builder:
                  (_) => InfoAlert(
                    theme: theme,
                    title: 'Attendant Not Saved',
                    message: 'The attendant could not be saved. Please try again.',
                  ),
            );
          }

          return DialogTemplate(
            theme: theme,
            title: attendant != null ? 'Update Attendant' : 'Add Attendant',
            message: 'Someone who carries out your services',
            actionButtonText: attendant != null ? 'Update' : 'Save',
            topRightWidget: IconButton(
              tooltip: 'Close',
              mouseCursor: SystemMouseCursors.click,
              onPressed:
                  isLoading
                      ? null
                      : () => Navigator.of(dialogContext).pop(false),
              icon: const Icon(Icons.clear, size: 20),
            ),
            action: () {
              if (isLoading) return;
              final name = nameController.text.trim();
              if (name.isEmpty) {
                showDialog(
                  context: context,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Name Required',
                        message: 'Enter the attendant\'s name first.',
                      ),
                );
                return;
              }
              showDialog(
                context: context,
                builder:
                    (confirmContext) => ConfirmationAlert(
                      theme: theme,
                      title:
                          attendant != null
                              ? 'Update Attendant?'
                              : 'Add Attendant?',
                      message:
                          attendant != null
                              ? 'Are you sure you want to update $name?'
                              : 'Are you sure you want to add $name as a service attendant?',
                      action: () {
                        Navigator.of(confirmContext).pop();
                        save(name);
                      },
                    ),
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
                  Material(
                    color: Colors.transparent,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      mouseCursor: SystemMouseCursors.click,
                      value: isActive,
                      onChanged:
                          isLoading
                              ? null
                              : (value) => setState(() => isActive = value),
                      title: Text(
                        'Active',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b2.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        'Switch off when they are away. They get no new bookings, and the ones they have stay.',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ),
                  if (isLoading)
                    LinearProgressIndicator(
                      color: theme.lightModeColor.prColor300,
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
