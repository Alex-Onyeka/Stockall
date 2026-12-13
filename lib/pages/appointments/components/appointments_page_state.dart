import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/appointments/components/appointment_days.dart';
import 'package:stockall/pages/appointments/components/appointment_tile.dart';
import 'package:stockall/providers/services_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// State and body shared by appointments_mobile.dart and
// appointments_desktop.dart: the days shown, the filters, loading by
// appointment date, and the list grouped by day.
mixin AppointmentsPageState<T extends StatefulWidget> on State<T> {
  final TextEditingController searchController = TextEditingController();
  final DateTime today = dayOf(DateTime.now());

  // The days listed, both included. None: today and everything after.
  DateTime? from;
  DateTime? to;
  // The week or month the day pickers show.
  late DateTime shownDay = today;
  String? staffKey;
  String? statusKey;

  bool isBusy = false;
  int loads = 0;
  // Past days already asked for; today's month and everything after
  // come with the first load.
  final Set<String> loadedDays = {};
  late final DateTime loadedFrom = canSeePast ? calendarStart(today) : today;

  // As on the Sales and Orders pages, earlier days need View Date.
  bool get canSeePast =>
      authorization(authorized: Authorizations().viewDate);
  DateTime? get firstDay => canSeePast ? null : today;

  DateTime? get selectedDay => from != null && from == to ? from : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) load(loadedFrom, null);
    });
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> load(DateTime from, DateTime? to) async {
    setState(() => loads++);
    await ServicesProvider().loadAppointments(from: from, to: to);
    if (mounted) setState(() => loads--);
  }

  // Loads days before the first load's, once.
  void loadPast(DateTime from, DateTime to) {
    if (!from.isBefore(loadedFrom)) return;
    if (loadedDays.add('$from|$to')) unawaited(load(from, to));
  }

  Future<void> refreshAppointments() async {
    loadedDays.clear();
    final first = from;
    final last = to;
    await load(loadedFrom, null);
    if (first != null && last != null && first.isBefore(loadedFrom)) {
      loadedDays.add('$first|$last');
      await load(first, last);
    }
  }

  void showDays(DateTime first, DateTime last) {
    setState(() {
      from = dayOf(first);
      to = dayOf(last);
      shownDay = from!;
    });
    loadPast(from!, to!);
  }

  void showUpcoming() => setState(() {
    from = null;
    to = null;
    shownDay = today;
  });

  // Picking the day already shown goes back to the upcoming list.
  void selectDay(DateTime day) =>
      day == selectedDay ? showUpcoming() : showDays(day, day);

  void pickDates(ThemeProvider theme) {
    mainDatePicker(
      context: context,
      theme: theme,
      singleDate: (date) {
        if (date != null && mounted) showDays(date, date);
      },
      rangeDate: (first, last) {
        if (first != null && mounted) showDays(first, last ?? first);
      },
    );
  }

  Widget refreshButton() => Padding(
    padding: const EdgeInsets.only(right: 10.0),
    child: IconButton(
      tooltip: 'Refresh',
      mouseCursor: SystemMouseCursors.click,
      onPressed:
          isBusy
              ? null
              : () async {
                setState(() => isBusy = true);
                await refreshAppointments();
                if (mounted) setState(() => isBusy = false);
              },
      icon: const Icon(Icons.refresh_rounded),
    ),
  );

  // Everyone's or the user's own, in the current department.
  List<Appointment> appointmentsHere() {
    // Rebuilds when a document, a service or the department changes.
    returnOrdersProvider(context: context);
    returnInvoicesProvider(context: context);
    returnReceiptProvider(context);
    final services = returnServicesProvider(context: context);
    final departments = returnDepartmentProvider(context: context);
    return appointmentsVisibleTo(
          currentUser().userId,
          services.appointments(),
          canManage: userCanManageAppointments(),
        )
        .where(
          (appointment) =>
              (canSeePast || !appointmentDay(appointment).isBefore(today)) &&
              departments.matchesCurrentDepartment(
                departmentUuid: appointment.departmentUuid,
              ),
        )
        .toList();
  }

  String dayTitle(DateTime day) {
    final text = DateFormat(
      day.year == today.year ? 'EEE d MMM' : 'EEE d MMM yyyy',
    ).format(day);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    if (day == today) return 'Today · $text';
    if (day == tomorrow) return 'Tomorrow · $text';
    return text;
  }

  String get daysText {
    if (from == null) return 'Upcoming';
    if (selectedDay != null) return dayTitle(from!);
    return '${dayTitle(from!)} – ${dayTitle(to!)}';
  }

  Widget appointmentsBody(
    ThemeProvider theme, {
    required bool showsCalendar,
  }) {
    final all = appointmentsHere();
    // A choice whose last appointment is gone is dropped.
    final staff = <String, String>{};
    for (final appointment in all) {
      final key = appointmentStaffKey(appointment.line);
      if (key == unassignedStaffFilter) continue;
      staff.putIfAbsent(
        key,
        () => appointment.line.assignedStaffName ?? 'Staff',
      );
    }
    final staffKeys =
        staff.keys.toList()..sort(
          (a, b) =>
              staff[a]!.toLowerCase().compareTo(staff[b]!.toLowerCase()),
        );
    if (staffKey != unassignedStaffFilter && !staff.containsKey(staffKey)) {
      staffKey = null;
    }
    final statuses = {
      for (final status in appointmentStatuses) status.key: status.label,
      for (final appointment in all)
        if (appointment.status != null)
          appointment.status!:
              serviceStatusDefinition(
                appointment.status!,
                appointment.line.serviceUuid,
              ).label,
    };
    if (!statuses.containsKey(statusKey)) statusKey = null;

    final matching = filterAppointments(
      all,
      staffKey: staffKey,
      statusKey: statusKey,
      search: searchController.text,
    );
    final listed = filterAppointments(
      matching,
      from: from ?? today,
      to: to,
    );
    final counts = appointmentCounts(matching);

    final filters = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _FilterButton(
          key: const ValueKey('appointmentsDays'),
          theme: theme,
          text: daysText,
          icon:
              from != null
                  ? Icons.clear
                  : canSeePast
                  ? Icons.date_range_outlined
                  : null,
          onTap:
              from != null
                  ? showUpcoming
                  : canSeePast
                  ? () => pickDates(theme)
                  : null,
        ),
        _menu(
          theme,
          name: 'Staff',
          value: staffKey,
          choices: {
            unassignedStaffFilter: 'Unassigned',
            for (final key in staffKeys) key: staff[key]!,
          },
          onSelected: (key) => setState(() => staffKey = key),
        ),
        _menu(
          theme,
          name: 'Status',
          value: statusKey,
          choices: statuses,
          onSelected: (key) => setState(() => statusKey = key),
        ),
      ],
    );
    final search = GeneralTextfieldOnly(
      hint: 'Search Customer or Service',
      controller: searchController,
      lines: 1,
      theme: theme,
      onChanged: (_) => setState(() {}),
    );
    final list = _list(theme, all, listed);
    final progress = SizedBox(
      height: 2,
      child: loads > 0 ? const LinearProgressIndicator() : null,
    );

    if (showsCalendar) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 20,
          children: [
            SizedBox(
              width: 300,
              child: SingleChildScrollView(
                child: AppointmentMonthCalendar(
                  theme: theme,
                  month: shownDay,
                  selected: selectedDay,
                  firstDay: firstDay,
                  counts: counts,
                  onSelect: selectDay,
                  onMonthChanged: (month) {
                    setState(() => shownDay = month);
                    loadPast(calendarStart(month), calendarEnd(month));
                  },
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  search,
                  const SizedBox(height: 10),
                  filters,
                  const SizedBox(height: 8),
                  progress,
                  Expanded(child: list),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          search,
          const SizedBox(height: 5),
          AppointmentWeekStrip(
            theme: theme,
            week: shownDay,
            selected: selectedDay,
            firstDay: firstDay,
            counts: counts,
            onSelect: selectDay,
            onWeekChanged: (day) {
              setState(() => shownDay = day);
              final start = weekStart(day);
              loadPast(
                start,
                DateTime(start.year, start.month, start.day + 6),
              );
            },
          ),
          const SizedBox(height: 10),
          filters,
          const SizedBox(height: 8),
          progress,
          Expanded(child: list),
        ],
      ),
    );
  }

  Widget _list(
    ThemeProvider theme,
    List<Appointment> all,
    List<Appointment> listed,
  ) {
    final isFiltered =
        staffKey != null ||
        statusKey != null ||
        searchController.text.trim().isNotEmpty;
    final customers = {
      for (final customer in returnCustomers(context).customers)
        if (customer.uuid != null) customer.uuid!: customer.phone,
    };
    // Each day's title, then its appointments.
    final rows = <Object>[
      for (final day in appointmentsByDay(listed).entries) ...[
        day.key,
        ...day.value,
      ],
    ];
    return RefreshIndicator(
      onRefresh: refreshAppointments,
      color: theme.lightModeColor.prColor300,
      backgroundColor: Colors.white,
      child:
          rows.isEmpty
              ? ListView(
                children: [
                  const SizedBox(height: 30),
                  EmptyWidgetDisplayOnly(
                    title: 'No Appointments',
                    subText:
                        isFiltered
                            ? 'No appointment matches this search or filter.'
                            : from != null
                            ? 'Nothing is booked for these days.'
                            : userCanManageAppointments()
                            ? 'Set a date and time when you add a service '
                                'to a sale, and it shows here.'
                            : 'Appointments assigned to you or booked by '
                                'you show here.',
                    icon: Icons.event_available_outlined,
                    theme: theme,
                    height: 35,
                  ),
                ],
              )
              : ListView.builder(
                padding: const EdgeInsets.only(bottom: 30),
                itemCount: rows.length,
                itemBuilder: (_, index) {
                  final row = rows[index];
                  if (row is DateTime) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(2, 8, 2, 6),
                      child: Text(
                        dayTitle(row),
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    );
                  }
                  final appointment = row as Appointment;
                  return AppointmentTile(
                    key: ValueKey(
                      '${appointment.documentUuid}-${appointment.lineUuid}',
                    ),
                    appointment: appointment,
                    phone: customers[appointment.customerUuid],
                    theme: theme,
                  );
                },
              ),
    );
  }

  // "Staff: All ▾", as the Services view's status filter.
  Widget _menu(
    ThemeProvider theme, {
    required String name,
    required String? value,
    required Map<String, String> choices,
    required ValueChanged<String?> onSelected,
  }) {
    final style = TextStyle(fontSize: theme.mobileTexts.b3.fontSize);
    // All is '' here: a null value would close the menu as a cancel.
    return PopupMenuButton<String>(
      key: ValueKey('appointments$name'),
      tooltip: 'Filter by ${name.toLowerCase()}',
      color: Colors.white,
      initialValue: value ?? '',
      onSelected: (key) => onSelected(key.isEmpty ? null : key),
      itemBuilder:
          (_) => [
            for (final choice in {'': 'All', ...choices}.entries)
              PopupMenuItem<String>(
                value: choice.key,
                child: Text(choice.value, style: style),
              ),
          ],
      child: _FilterButton(
        theme: theme,
        text: '$name: ${choices[value] ?? 'All'}',
        icon: Icons.arrow_drop_down,
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  final ThemeProvider theme;
  final String text;
  final IconData? icon;
  // Null inside a menu button, which takes the taps itself.
  final VoidCallback? onTap;

  const _FilterButton({
    super.key,
    required this.theme,
    required this.text,
    this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = theme.lightModeColor.prColor300;
    final box = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: color,
              ),
            ),
          ),
          if (icon != null) Icon(icon, size: 16, color: color),
        ],
      ),
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(5),
        onTap: onTap,
        child: box,
      ),
    );
  }
}
