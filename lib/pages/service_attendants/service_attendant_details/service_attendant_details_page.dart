import 'package:flutter/material.dart';
import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/major/desktop_page_container.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/customers/customer_details_page/components/customer_details_section_widget.dart';
import 'package:stockall/pages/invoices/invoice_page/invoice_page_desktop.dart';
import 'package:stockall/pages/service_attendants/components/service_attendant_form_dialog.dart';
import 'package:stockall/pages/service_attendants/components/service_attendant_tile.dart';
import 'package:stockall/pages/services/components/service_record_badge.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

// One attendant: their details, the services they do, and their bookings
// today, ahead and past. One file for mobile and desktop: on a wide screen
// the cards sit side by side.
class ServiceAttendantDetailsPage extends StatefulWidget {
  final String attendantUuid;

  const ServiceAttendantDetailsPage({super.key, required this.attendantUuid});

  @override
  State<ServiceAttendantDetailsPage> createState() =>
      _ServiceAttendantDetailsPageState();
}

class _ServiceAttendantDetailsPageState
    extends State<ServiceAttendantDetailsPage> {
  bool isBusy = false;
  // Past bookings shown; more on request.
  int pastShown = 10;

  Future<void> _delete(ServiceAttendant attendant) async {
    final theme = returnTheme(context, listen: false);
    final provider = returnServiceAttendantsProvider();
    final open = provider.openBookingsOf(attendant.uuid).length;
    if (open > 0) {
      final canDeactivate =
          attendant.isActive &&
          authorization(authorized: Authorizations().updateServiceAttendants);
      final bookings = open == 1 ? '1 booking' : '$open bookings';
      final others =
          authorization(authorized: Authorizations().updateServiceRecord)
              ? (provider.attendantsMain
                  .where((a) => a.isActive && a.uuid != attendant.uuid)
                  .toList()
                ..sort(
                  (a, b) =>
                      a.name.toLowerCase().compareTo(b.name.toLowerCase()),
                ))
              : const <ServiceAttendant>[];
      if (others.isNotEmpty) {
        return _giveBookings(
          theme,
          attendant,
          others,
          bookings: bookings,
          canDeactivate: canDeactivate,
        );
      }
      final deactivate = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) =>
                canDeactivate
                    ? ConfirmationAlert(
                      theme: theme,
                      title: 'Can\'t Delete Yet',
                      message:
                          '${attendant.name} still has $bookings to do. Give them to another attendant first, or make ${attendant.name} inactive: no new bookings, and these stay.',
                      actionButtonText: 'Make Inactive',
                      cancelButtonText: 'Close',
                      action: () => Navigator.of(dialogContext).pop(true),
                    )
                    : InfoAlert(
                      theme: theme,
                      title: 'Can\'t Delete Yet',
                      message:
                          '${attendant.name} still has $bookings to do. Give them to another attendant first.',
                    ),
      );
      if (deactivate != true || !mounted) return;
      await _run(
        () => provider.updateAttendant(attendant.copyWith(isActive: false)),
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => ConfirmationAlert(
            theme: theme,
            title: 'Delete Attendant?',
            message:
                'Are you sure you want to delete ${attendant.name}? Past bookings keep the name. This cannot be undone.',
            action: () => Navigator.of(dialogContext).pop(true),
          ),
    );
    if (confirmed != true || !mounted) return;
    final res = await _run(() => provider.deleteAttendant(attendant));
    if (res == 1 && mounted) Navigator.of(context).pop();
  }

  // Asks who takes [attendant]'s bookings before a delete, or makes them
  // inactive instead.
  Future<void> _giveBookings(
    ThemeProvider theme,
    ServiceAttendant attendant,
    List<ServiceAttendant> others, {
    required String bookings,
    required bool canDeactivate,
  }) async {
    var to = others.first;
    final choice = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => StatefulBuilder(
            builder:
                (context, setDialogState) => DialogTemplate(
                  theme: theme,
                  title: 'Can\'t Delete Yet',
                  message:
                      '${attendant.name} still has $bookings to do. Give them to another attendant first.',
                  actionButtonText: 'Reassign',
                  cancelText: 'Close',
                  cancelAction: () => Navigator.of(dialogContext).pop(),
                  action: () => Navigator.of(dialogContext).pop('reassign'),
                  widget: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 10,
                    children: [
                      DropdownButtonFormField<ServiceAttendant>(
                        initialValue: to,
                        decoration: const InputDecoration(
                          labelText: 'Give Bookings To',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final other in others)
                            DropdownMenuItem(
                              value: other,
                              child: Text(other.name),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) setDialogState(() => to = v);
                        },
                      ),
                      if (canDeactivate)
                        TextButton(
                          onPressed:
                              () =>
                                  Navigator.of(dialogContext).pop('inactive'),
                          child: const Text('Make Inactive Instead'),
                        ),
                    ],
                  ),
                ),
          ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'inactive') {
      await _run(
        () => returnServiceAttendantsProvider().updateAttendant(
          attendant.copyWith(isActive: false),
        ),
      );
      return;
    }
    setState(() => isBusy = true);
    final res = await returnServiceRecordsProvider().reassignBookings(
      fromAttendantUuid: attendant.uuid,
      to: to,
    );
    if (!mounted) return;
    setState(() => isBusy = false);
    await showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: theme,
            title: res.moved == 0 ? 'Nothing Moved' : 'Bookings Moved',
            message: [
              if (res.moved > 0)
                '${res.moved} booking${res.moved == 1 ? '' : 's'} given to ${to.name}.',
              if (res.stayed > 0)
                '${res.stayed} stayed with ${attendant.name}: ${to.name} is busy then, or doesn\'t do that service.'
              else
                'You can delete ${attendant.name} now.',
            ].join(' '),
          ),
    );
  }

  Future<int> _run(Future<int> Function() action) async {
    setState(() => isBusy = true);
    final res = await action();
    if (mounted) setState(() => isBusy = false);
    return res;
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final provider = returnServiceAttendantsProvider(context: context);
    // Only the bookings this user may see ("View All Services").
    final records = returnServiceRecordsProvider(context: context).records();
    // Rebuild when services change.
    returnServicesProvider(context: context);
    final attendant = provider.attendantByUuid(widget.attendantUuid);

    if (attendant == null) {
      return Scaffold(
        appBar: appBar(
          context: context,
          title: 'Service Attendant',
          backAction: () => Navigator.of(context).pop(),
        ),
        body: Center(
          child: Text(
            'This attendant was not found.',
            style: TextStyle(fontSize: theme.mobileTexts.b2.fontSize),
          ),
        ),
      );
    }

    final services = provider.servicesOf(attendant.uuid);
    final bookings =
        records.where((r) => r.hasAttendantUuid(attendant.uuid)).toList()
          ..sort((a, b) => b.start.compareTo(a.start));
    final today = serviceDayStart(DateTime.now());
    final tomorrow = serviceDayEnd(today);
    bool isToday(ServiceRecord r) =>
        !r.start.isBefore(today) && r.start.isBefore(tomorrow);
    // Still running from an earlier day counts as today's.
    final todays =
        bookings
            .where(
              (r) =>
                  isToday(r) ||
                  (r.start.isBefore(today) && !isServiceRecordEnded(r)),
            )
            .toList()
            .reversed
            .toList();
    final ahead =
        bookings
            .where((r) => !r.start.isBefore(tomorrow))
            .toList()
            .reversed
            .toList();
    final past =
        bookings
            .where((r) => r.start.isBefore(today) && isServiceRecordEnded(r))
            .toList();

    final bookingCards = [
      _bookingsCard(theme, 'TODAY', Icons.today_outlined, todays),
      _bookingsCard(theme, 'UPCOMING', Icons.event_outlined, ahead),
      _bookingsCard(
        theme,
        'PAST',
        Icons.history_rounded,
        past,
        shown: pastShown,
        onMore: () => setState(() => pastShown += 10),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= tabletScreenSmall;
        final scaffold = Scaffold(
          appBar: appBar(
            context: context,
            title: attendant.name,
            backAction: () => Navigator.of(context).pop(),
          ),
          body: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 25 : 15,
              10,
              isDesktop ? 25 : 15,
              30,
            ),
            child:
                isDesktop
                    ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 15,
                      children: [
                        Expanded(
                          child: Column(
                            spacing: 15,
                            children: [
                              _detailsCard(theme, attendant),
                              _servicesCard(theme, services),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(spacing: 15, children: bookingCards),
                        ),
                      ],
                    )
                    : Column(
                      spacing: 15,
                      children: [
                        _detailsCard(theme, attendant),
                        ...bookingCards,
                        _servicesCard(theme, services),
                      ],
                    ),
          ),
        );

        if (!isDesktop) return scaffold;
        return Scaffold(
          backgroundColor: Colors.grey.shade100,
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: DesktopPageContainer(widget: scaffold),
            ),
          ),
        );
      },
    );
  }

  Widget _card({
    required ThemeProvider theme,
    required IconData icon,
    required String title,
    List<Widget> actions = const [],
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        boxShadow: const [
          BoxShadow(color: Color.fromARGB(26, 0, 0, 0), blurRadius: 10),
        ],
        color: Colors.white,
      ),
      // ListTiles need a Material above the card's colour.
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: Colors.grey.shade100,
                  child: Icon(icon, size: 16, color: Colors.black),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                ...actions,
              ],
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _emptyText(ThemeProvider theme, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: theme.mobileTexts.b3.fontSize,
          color: Colors.grey.shade600,
        ),
      ),
    );
  }

  Widget _detailsCard(ThemeProvider theme, ServiceAttendant attendant) {
    String orNotSet(String? v) =>
        (v == null || v.trim().isEmpty) ? 'Not Set' : v.trim();

    Widget field(String title, String text) => Expanded(
      child: CustomerDetailsColumnSection(
        theme: theme,
        title: title,
        text: text,
      ),
    );

    return _card(
      theme: theme,
      icon: Icons.badge_outlined,
      title: 'DETAILS',
      actions: [
        if (!attendant.isActive) InactiveAttendantTag(theme: theme),
        if (authorization(
          authorized: Authorizations().updateServiceAttendants,
        ))
          ActionButtonSmall(
            isLoading: isBusy,
            action:
                isBusy
                    ? null
                    : () => showServiceAttendantFormDialog(
                      context: context,
                      attendant: attendant,
                    ),
            text: 'Edit',
            textColor: Colors.grey.shade600,
            icon: Icon(size: 16, color: Colors.grey.shade600, Icons.edit),
          ),
        if (authorization(
          authorized: Authorizations().deleteServiceAttendants,
        ))
          ActionButtonSmall(
            isLoading: isBusy,
            action: isBusy ? null : () => _delete(attendant),
            text: 'Delete',
            textColor: Colors.red.shade400,
            icon: Icon(
              size: 16,
              color: Colors.red.shade400,
              Icons.delete_outline_rounded,
            ),
          ),
      ],
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            field('Name', attendant.name),
            field('Phone Number', orNotSet(attendant.phone)),
          ],
        ),
        const SizedBox(height: 15),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            field('Department', orNotSet(attendant.departmentName)),
            field(
              'Date Added',
              attendant.createdAt == null
                  ? 'Not Set'
                  : formatDateTime(attendant.createdAt!),
            ),
          ],
        ),
      ],
    );
  }

  Widget _servicesCard(ThemeProvider theme, List<ServiceModel> services) {
    return _card(
      theme: theme,
      icon: Icons.design_services_outlined,
      title: 'SERVICES (${services.length})',
      children: [
        if (services.isEmpty)
          _emptyText(
            theme,
            'No services yet. Choose this attendant when adding or editing a service.',
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final service in services)
                Chip(
                  backgroundColor: Colors.grey.shade100,
                  side: BorderSide.none,
                  label: Text(
                    service.name,
                    style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _bookingsCard(
    ThemeProvider theme,
    String title,
    IconData icon,
    List<ServiceRecord> bookings, {
    int? shown,
    VoidCallback? onMore,
  }) {
    final visible =
        shown == null ? bookings : bookings.take(shown).toList();
    return _card(
      theme: theme,
      icon: icon,
      title: '$title (${bookings.length})',
      children: [
        if (bookings.isEmpty) _emptyText(theme, 'No bookings.'),
        for (var i = 0; i < visible.length; i++) ...[
          if (i > 0) Divider(height: 1, color: Colors.grey.shade200),
          _bookingTile(theme, visible[i]),
        ],
        if (visible.length < bookings.length)
          TextButton(
            onPressed: onMore,
            child: Text(
              'Show More',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }

  Widget _bookingTile(ThemeProvider theme, ServiceRecord booking) {
    final badge = serviceRecordBadge(booking);
    final customer = booking.customerName?.trim() ?? '';
    final end = booking.effectiveEnd;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      mouseCursor: SystemMouseCursors.click,
      title: Text(
        '${booking.serviceName} · ${customer.isEmpty ? 'Walk-in Customer' : customer}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        end == null
            ? formatDateWithTime(booking.start)
            : '${formatDateWithTime(booking.start)} - ${formatDateWithTime(end)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          color: Colors.grey.shade600,
        ),
      ),
      trailing: Text(
        badge.label,
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          fontWeight: FontWeight.bold,
          color: badge.color,
        ),
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ServiceRecordDetailsPage(recordUuid: booking.uuid),
          ),
        );
      },
    );
  }
}
