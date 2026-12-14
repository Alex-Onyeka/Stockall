import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/local_database/users/user_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// Who can be picked to do a service: the shop's sub-staff (current
// department) and its login users, each by name.
({
  List<ServiceStaffAssignment> subStaff,
  List<ServiceStaffAssignment> users,
})
serviceStaffChoices() {
  final usersMain = returnUserProviderSingle().usersMain;
  final users = usersMain.isNotEmpty ? usersMain : UserFunc().getUsers();
  int byName(ServiceStaffAssignment a, ServiceStaffAssignment b) =>
      (a.staffName ?? '').toLowerCase().compareTo(
        (b.staffName ?? '').toLowerCase(),
      );
  return (
    subStaff: [
      for (final staff in returnSubStaffProvider().subStaffs())
        if (staff.uuid != null)
          ServiceStaffAssignment.subStaff(
            subStaffUuid: staff.uuid!,
            staffName: staff.staffName ?? 'Sub-staff',
          ),
    ]..sort(byName),
    users: [
      for (final user in users)
        if (user.userId != null)
          ServiceStaffAssignment.realUser(
            userId: user.userId!,
            staffName: serviceStaffFullName(user.name, user.lastName),
          ),
    ]..sort(byName),
  );
}

bool sameServiceStaff(ServiceStaffAssignment? a, ServiceStaffAssignment? b) =>
    a?.staffType == b?.staffType && a?.effectiveId == b?.effectiveId;

// Picks who does a service. Returns null when closed; otherwise the
// choice, whose staff is null for Unassigned.
Future<({ServiceStaffAssignment? staff})?> showServiceStaffPicker({
  required BuildContext context,
  required ServiceStaffAssignment? current,
}) {
  return showDialog<({ServiceStaffAssignment? staff})>(
    context: context,
    builder: (_) => ServiceStaffPickerDialog(current: current),
  );
}

class ServiceStaffPickerDialog extends StatefulWidget {
  final ServiceStaffAssignment? current;

  const ServiceStaffPickerDialog({super.key, required this.current});

  @override
  State<ServiceStaffPickerDialog> createState() =>
      _ServiceStaffPickerDialogState();
}

class _ServiceStaffPickerDialogState extends State<ServiceStaffPickerDialog> {
  final searchController = TextEditingController();

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Widget heading(String text, ThemeProvider theme) => Padding(
    padding: const EdgeInsets.fromLTRB(5, 12, 5, 4),
    child: Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b4.fontSize,
        fontWeight: FontWeight.bold,
        color: Colors.grey.shade600,
      ),
    ),
  );

  Widget tile(
    ServiceStaffAssignment? staff,
    ThemeProvider theme, {
    IconData icon = Icons.person_outline_rounded,
  }) {
    final selected = sameServiceStaff(staff, widget.current);
    return ListTile(
      key: ValueKey('serviceStaff-${staff?.effectiveId ?? 'none'}'),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 5),
      mouseCursor: SystemMouseCursors.click,
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: Colors.grey.shade200,
        child: Icon(icon, size: 18, color: Colors.grey.shade700),
      ),
      title: Text(
        staff == null ? 'Unassigned' : (staff.staffName ?? 'Staff'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      trailing:
          selected
              ? Icon(
                Icons.check_circle_rounded,
                size: 20,
                color: theme.lightModeColor.prColor250,
              )
              : null,
      onTap: () => Navigator.of(context).pop((staff: staff)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final query = searchController.text.trim().toLowerCase();
    List<ServiceStaffAssignment> matching(
      List<ServiceStaffAssignment> staff,
    ) =>
        staff
            .where((s) => (s.staffName ?? '').toLowerCase().contains(query))
            .toList();
    final choices = serviceStaffChoices();
    final subStaff = matching(choices.subStaff);
    final users = matching(choices.users);
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Who Does This Service?',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    mouseCursor: SystemMouseCursors.click,
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.clear, size: 20),
                  ),
                ],
              ),
              TextField(
                key: const ValueKey('serviceStaffSearch'),
                controller: searchController,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontSize: theme.mobileTexts.b2.fontSize),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Search staff',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (query.isEmpty)
                      tile(null, theme, icon: Icons.person_off_outlined),
                    if (subStaff.isNotEmpty) ...[
                      heading('Sub-Staff', theme),
                      for (final staff in subStaff) tile(staff, theme),
                    ],
                    if (users.isNotEmpty) ...[
                      heading('Staff With a Login', theme),
                      for (final staff in users) tile(staff, theme),
                    ],
                    if (query.isNotEmpty && subStaff.isEmpty && users.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 25),
                        child: Text(
                          'No staff match this search.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
