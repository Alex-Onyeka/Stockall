import 'package:flutter/material.dart';
import 'package:stockall/providers/theme_provider.dart';

// Marks a Group Product (a bundle of items sold as one line)
// wherever items are listed.
class GroupProductBadge extends StatelessWidget {
  final ThemeProvider theme;
  const GroupProductBadge({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 2),
      padding: const EdgeInsets.symmetric(
        horizontal: 6,
        vertical: 1,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: theme.lightModeColor.prColor300.withAlpha(30),
        border: Border.all(
          color: theme.lightModeColor.prColor300,
          width: 0.6,
        ),
      ),
      child: Text(
        'Group',
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          fontWeight: FontWeight.bold,
          color: theme.lightModeColor.prColor300,
        ),
      ),
    );
  }
}
