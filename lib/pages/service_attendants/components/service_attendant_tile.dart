import 'package:flutter/material.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/providers/theme_provider.dart';

class ServiceAttendantTile extends StatelessWidget {
  final ServiceAttendant attendant;
  final ThemeProvider theme;
  final VoidCallback action;

  const ServiceAttendantTile({
    super.key,
    required this.attendant,
    required this.theme,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    final name = attendant.name.trim();
    final phone = attendant.phone?.trim() ?? '';
    final subtitle =
        phone.isNotEmpty
            ? phone
            : (attendant.departmentName ?? 'Service Attendant');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7.0),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: action,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              spacing: 15,
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.grey.shade100,
                  child: Text(
                    name.isEmpty ? 'A' : name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        attendant.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b2.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.lightModeColor.secColor200,
                          fontSize: theme.mobileTexts.b3.fontSize,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!attendant.isActive) InactiveAttendantTag(theme: theme),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: Colors.grey.shade400,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class InactiveAttendantTag extends StatelessWidget {
  final ThemeProvider theme;

  const InactiveAttendantTag({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'Inactive',
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          fontWeight: FontWeight.w600,
          color: Colors.grey.shade700,
        ),
      ),
    );
  }
}
