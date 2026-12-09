import 'package:flutter/material.dart';
import 'package:stockall/components/text_fields/pin_code.dart';
import 'package:stockall/pages/authentication/components/email_text_field.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Two-tab switcher matching `EmpAuth`'s PIN / Password switcher style,
/// letting users toggle between Email Login and Staff PIN Login.
class LoginModeSwitcher extends StatelessWidget {
  final ThemeProvider theme;
  final bool isPinLogin;
  final ValueChanged<bool> onChanged;

  const LoginModeSwitcher({
    super.key,
    required this.theme,
    required this.isPinLogin,
    required this.onChanged,
  });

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
                    ? theme.lightModeColor.secColor200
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
    return Row(
      spacing: 10,
      children: [
        _buildTab(
          label: 'Email Login',
          selected: !isPinLogin,
          onTap: () => onChanged(false),
        ),
        _buildTab(
          label: 'PIN Login',
          selected: isPinLogin,
          onTap: () => onChanged(true),
        ),
      ],
    );
  }
}

/// Shared Username + 4-digit PIN form for staff login on mobile and desktop.
class StaffPinLoginFields extends StatelessWidget {
  final ThemeProvider theme;
  final TextEditingController usernameController;
  final TextEditingController pinController;
  final FocusNode pinFocusNode;
  final VoidCallback onSubmit;

  const StaffPinLoginFields({
    super.key,
    required this.theme,
    required this.usernameController,
    required this.pinController,
    required this.pinFocusNode,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EmailTextField(
          title: 'Username',
          hint: 'Enter your staff username',
          isEmail: true,
          controller: usernameController,
          theme: theme,
          onSubmit: (_) {
            pinFocusNode.requestFocus();
          },
        ),
        const SizedBox(height: 15),
        Text(
          '4-Digit PIN',
          style: TextStyle(
            fontSize: theme.mobileTexts.b3.fontSize,
            fontWeight: FontWeight.bold,
            color: theme.lightModeColor.shadesColorBlack,
          ),
        ),
        const SizedBox(height: 8),
        PinCodeWidget(
          controller: pinController,
          focusNode: pinFocusNode,
          hideText: true,
          length: 4,
          focus: false,
          action: onSubmit,
        ),
      ],
    );
  }
}
