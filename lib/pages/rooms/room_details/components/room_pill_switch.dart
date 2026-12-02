import 'package:flutter/material.dart';
import 'package:stockall/providers/theme_provider.dart';

// The pill switch from ManageThisItemToggleSwitch (item details), without
// its item logic: the caller decides what a tap does.
class RoomPillSwitch extends StatelessWidget {
  final bool value;
  final bool isLoading;
  final ThemeProvider theme;
  final Function() onTap;

  const RoomPillSwitch({
    super.key,
    required this.value,
    required this.theme,
    required this.onTap,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      borderRadius: BorderRadius.circular(20),
      onTap: isLoading ? null : onTap,
      child: Opacity(
        opacity: isLoading ? 0.5 : 1,
        child: Container(
          width: 50,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: value ? theme.lightModeColor.prColor250 : Colors.grey,
            ),
            color:
                value
                    ? theme.lightModeColor.prColor250
                    : Colors.grey.shade200,
          ),
          child: Row(
            mainAxisAlignment:
                value ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: value ? Colors.white : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
