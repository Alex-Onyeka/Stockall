import 'package:flutter/material.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/providers/theme_provider.dart';

/// The permissions the Customize Staff Role page lists: the general list,
/// then the Services group.
class RolePermissionGroups {
  final List<String> general;
  final List<String> services;

  const RolePermissionGroups({
    required this.general,
    required this.services,
  });
}

/// Splits the permissions for the Customize Staff Role page.
///
/// [catalogue] is the Owner role's access, the server's list of every
/// permission. The Services permissions come from the app
/// ([servicesPermissions]), so an Owner can grant them even before the
/// server's list has them. They are listed only when [servicesOn], under
/// their own heading, and never in the general list. [query] filters both
/// lists, ignoring case.
RolePermissionGroups groupRolePermissions({
  required List<String> catalogue,
  required String query,
  required bool servicesOn,
}) {
  final services = servicesPermissions();
  final q = query.trim().toLowerCase();
  bool matches(String p) => q.isEmpty || p.toLowerCase().contains(q);

  final general =
      catalogue
          .where((p) => !services.contains(p) && matches(p))
          .toSet()
          .toList()
        ..sort();
  return RolePermissionGroups(
    general: general,
    services:
        servicesOn ? services.where(matches).toList() : const <String>[],
  );
}

/// Heading above a group of permissions (e.g. "Services").
class PermissionGroupHeading extends StatelessWidget {
  final String title;
  final ThemeProvider theme;

  const PermissionGroupHeading({
    super.key,
    required this.title,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: 16,
        bottom: 4,
        left: 10,
        right: 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Divider(height: 1, color: Colors.grey.shade300),
          Text(
            title,
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
              color: theme.lightModeColor.prColor300,
            ),
          ),
        ],
      ),
    );
  }
}
