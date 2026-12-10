import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stockall/classes/temp_permission/temp_permission_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/pin_code.dart';
import 'package:stockall/constants/subscription/employee_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Mode switcher + form fields for creating a Username+PIN staff account
/// (or switching to the legacy User ID linking flow).
class CreateStaffFormSection extends StatefulWidget {
  final ThemeProvider theme;
  final bool createWithPin;
  final ValueChanged<bool> onModeChanged;
  final TextEditingController idC;
  final TextEditingController nameC;
  final TextEditingController usernameC;
  final TextEditingController pinC;
  final TextEditingController phoneC;
  final ValueChanged<bool?>? onUsernameAvailabilityChanged;

  const CreateStaffFormSection({
    super.key,
    required this.theme,
    required this.createWithPin,
    required this.onModeChanged,
    required this.idC,
    required this.nameC,
    required this.usernameC,
    required this.pinC,
    required this.phoneC,
    this.onUsernameAvailabilityChanged,
  });

  @override
  State<CreateStaffFormSection> createState() => _CreateStaffFormSectionState();
}

class _CreateStaffFormSectionState extends State<CreateStaffFormSection> {
  Timer? _debounce;
  bool _checkingUsername = false;
  bool? _usernameAvailable;
  String _lastChecked = '';

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    final clean = value.trim().toLowerCase();
    _debounce?.cancel();

    if (clean.length < 3) {
      setState(() {
        _checkingUsername = false;
        _usernameAvailable = null;
        _lastChecked = '';
      });
      widget.onUsernameAvailabilityChanged?.call(null);
      return;
    }

    if (clean == _lastChecked) return;

    setState(() {
      _checkingUsername = true;
    });

    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final available = await returnUserProviderSingle().isUsernameAvailable(clean);
      if (!mounted) return;
      if (widget.usernameC.text.trim().toLowerCase() != clean) return;
      setState(() {
        _checkingUsername = false;
        _usernameAvailable = available;
        _lastChecked = clean;
      });
      widget.onUsernameAvailabilityChanged?.call(available);
    });
  }

  Widget _buildTab({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(5),
          mouseCursor: SystemMouseCursors.click,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: selected
                    ? widget.theme.lightModeColor.secColor200
                    : Colors.grey.shade400,
                width: selected ? 2 : 1,
              ),
              color: selected
                  ? const Color.fromARGB(29, 255, 193, 7)
                  : Colors.transparent,
            ),
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected ? Colors.grey.shade800 : Colors.grey.shade600,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 10),
        Row(
          spacing: 10,
          children: [
            _buildTab(
              label: 'Username & PIN',
              selected: widget.createWithPin,
              onTap: () => widget.onModeChanged(true),
            ),
            _buildTab(
              label: 'Link Staff ID',
              selected: !widget.createWithPin,
              onTap: () => widget.onModeChanged(false),
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (!widget.createWithPin)
          GeneralTextField(
            isEnabled: true,
            title: 'Enter Staff Id',
            hint: 'Enter Staff\'s Id',
            controller: widget.idC,
            lines: 1,
            theme: widget.theme,
          )
        else ...[
          GeneralTextField(
            isEnabled: true,
            title: 'Staff Full Name',
            hint: 'e.g. John Doe',
            controller: widget.nameC,
            lines: 1,
            theme: widget.theme,
          ),
          const SizedBox(height: 15),
          GeneralTextField(
            isEnabled: true,
            title: 'Username (for Staff Login)',
            hint: 'e.g. john_store1',
            controller: widget.usernameC,
            lines: 1,
            theme: widget.theme,
            onChanged: _onUsernameChanged,
          ),
          const SizedBox(height: 6),
          if (_checkingUsername)
            Row(
              spacing: 6,
              children: [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: widget.theme.lightModeColor.prColor250,
                  ),
                ),
                Text(
                  'Checking username availability...',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ],
            )
          else if (_usernameAvailable == true)
            Row(
              spacing: 5,
              children: [
                Icon(Icons.check_circle, size: 15, color: Colors.green.shade600),
                Text(
                  'Username is available',
                  style: TextStyle(fontSize: 12, color: Colors.green.shade700),
                ),
              ],
            )
          else if (_usernameAvailable == false)
            Row(
              spacing: 5,
              children: [
                Icon(Icons.error_outline, size: 15, color: Colors.red.shade600),
                Text(
                  'Username is already taken. Try adding your store name.',
                  style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                ),
              ],
            ),
          const SizedBox(height: 15),
          Text(
            '4-Digit Login PIN',
            style: TextStyle(
              fontSize: widget.theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
              color: widget.theme.lightModeColor.shadesColorBlack,
            ),
          ),
          const SizedBox(height: 8),
          PinCodeWidget(
            controller: widget.pinC,
            hideText: false,
            length: 4,
            focus: false,
          ),
          const SizedBox(height: 12),
          GeneralTextField(
            isEnabled: true,
            title: 'Phone Number (Optional)',
            hint: 'e.g. +234...',
            controller: widget.phoneC,
            lines: 1,
            theme: widget.theme,
          ),
        ],
      ],
    );
  }
}

/// Shared submission handler for creating a Username+PIN staff account on both
/// mobile and desktop AddEmployee screens.
Future<void> submitCreateStaffWithPin({
  required BuildContext context,
  required ThemeProvider theme,
  required TextEditingController nameC,
  required TextEditingController usernameC,
  required TextEditingController pinC,
  required TextEditingController phoneC,
  required PermissionModel? selectedRole,
  required void Function({required bool loading, required bool success}) onState,
  required VoidCallback onSuccessDone,
}) async {
  final name = nameC.text.trim();
  final username = usernameC.text.trim().toLowerCase();
  final pin = pinC.text.trim();
  final phone = phoneC.text.trim();

  void showErr(String title, String message) {
    showDialog(
      context: context,
      builder: (_) => InfoAlert(theme: theme, title: title, message: message),
    );
  }

  if (name.isEmpty) {
    showErr('Empty Field', 'Staff name cannot be empty.');
    return;
  }
  if (!RegExp(r'^[a-z0-9._-]{3,30}$').hasMatch(username)) {
    showErr(
      'Invalid Username',
      'Username must be 3-30 characters using letters, numbers, ".", "_" or "-".',
    );
    return;
  }
  if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
    showErr('Invalid PIN', 'PIN must be exactly 4 digits.');
    return;
  }
  if (selectedRole == null) {
    showErr('Empty Field', 'Please select a staff role.');
    return;
  }

  final shopId = returnShopProvider().userShop()?.shopId;
  if (shopId == null) {
    showErr('No Shop', 'Could not find your active store.');
    return;
  }

  showDialog(
    context: context,
    builder: (dialogContext) {
      return ConfirmationAlert(
        theme: theme,
        title: 'Create Staff Account?',
        message:
            'Create staff "$name" with username "$username" and role "${selectedRole.role}"?',
        action: () async {
          Navigator.of(dialogContext).pop();
          final isOnline = returnConnectivityProvider().isConnected;
          if (!isOnline) {
            showErr(
              'No Internet Connection',
              'Internet connection is required to create a new staff account.',
            );
            return;
          }

          EmployeesAuthAction().numberOfEmployeesAction(
            context: context,
            action: () async {
              onState(loading: true, success: false);
              final res = await returnUserProviderSingle().createStaffAccount(
                shopId: shopId,
                name: name,
                username: username,
                pin: pin,
                role: selectedRole.role,
                phone: phone.isEmpty ? null : phone,
                access: selectedRole.access,
              );

              if (!context.mounted) return;
              if (!res.ok) {
                onState(loading: false, success: false);
                showErr('Failed', res.message);
                return;
              }

              onState(loading: false, success: false);
              final credentialsText =
                  'Stockall Staff Login\nUsername: $username\nPIN: $pin';

              await showDialog(
                context: context,
                barrierDismissible: false,
                builder: (credDialogCtx) {
                  bool copied = false;
                  return StatefulBuilder(
                    builder: (ctx, setDialogState) {
                      return DialogTemplate(
                        theme: theme,
                        title: 'Staff Account Created',
                        message:
                            'Send these login details to $name. They can log in from any device using "PIN Login".',
                        showBottomActionButtons: false,
                        action: () {},
                        topRightWidget: IconButton(
                          mouseCursor: SystemMouseCursors.click,
                          onPressed: () => Navigator.of(credDialogCtx).pop(),
                          icon: const Icon(Icons.clear, size: 20),
                        ),
                        widget: Padding(
                          padding: const EdgeInsets.only(top: 12.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 10,
                            children: [
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 6,
                                  children: [
                                    SelectableText(
                                      'Username: $username',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    SelectableText(
                                      'PIN: $pin',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              MainButtonTransparent(
                                themeProvider: theme,
                                constraints: const BoxConstraints(),
                                text: copied ? 'Copied!' : 'Copy Details',
                                action: () async {
                                  await Clipboard.setData(
                                    ClipboardData(text: credentialsText),
                                  );
                                  setDialogState(() => copied = true);
                                },
                              ),
                              MainButtonP(
                                themeProvider: theme,
                                text: 'Done',
                                action: () {
                                  Navigator.of(credDialogCtx).pop();
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              );

              if (context.mounted) {
                onSuccessDone();
              }
            },
          );
        },
      );
    },
  );
}
