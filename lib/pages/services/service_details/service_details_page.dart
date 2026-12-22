import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/product_details/platforms/components/bottom_info_section.dart';
import 'package:stockall/pages/products/product_details/platforms/components/edit_button.dart';
import 'package:stockall/pages/services/add_service/add_service_page.dart';
import 'package:stockall/pages/services/components/service_date_time_picker.dart';
import 'package:stockall/pages/services/record_service/record_service_page.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/pages/services/service_records/service_records_page.dart';
import 'package:stockall/pages/services/sold_services/sold_services_view.dart';
import 'package:stockall/providers/theme_provider.dart';

class ServiceDetailsPage extends StatefulWidget {
  final String serviceUuid;
  const ServiceDetailsPage({
    super.key,
    required this.serviceUuid,
  });

  @override
  State<ServiceDetailsPage> createState() =>
      _ServiceDetailsPageState();
}

class _ServiceDetailsPageState
    extends State<ServiceDetailsPage> {
  bool _isLoading = false;
  String _loadingMessage = 'Deleting Service...';

  String _unitName(ServiceModel service) {
    final unit = service.pricingConfig.unitName;
    return (unit?.isNotEmpty ?? false) ? unit! : 'Unit';
  }

  String _pricingMethodLabel(ServiceModel service) {
    switch (service.pricingConfig.method) {
      case ServicePricingMethod.fixed:
        return 'Fixed Price';
      case ServicePricingMethod.unitBased:
        return 'Unit-Based';
      case ServicePricingMethod.custom:
        return 'Custom Price';
    }
  }

  String _formatPricingValue(
    BuildContext context,
    ServiceModel service,
  ) {
    final config = service.pricingConfig;
    final price = service.effectivePrice;
    switch (config.method) {
      case ServicePricingMethod.fixed:
        return formatMoneyBig(
          amount: price,
          context: context,
        );
      case ServicePricingMethod.unitBased:
        return '${formatMoneyBig(amount: price, context: context)} per ${_unitName(service)}';
      case ServicePricingMethod.custom:
        return price > 0
            ? formatMoneyBig(
              amount: price,
              context: context,
            )
            : 'Entered at Sale';
    }
  }

  // The app's "Are you sure…?" dialog. True only when Proceed is tapped.
  Future<bool> _confirm({
    required String title,
    required String message,
    String? actionButtonText,
  }) async {
    final theme = returnTheme(context, listen: false);
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (confirmContext) => ConfirmationAlert(
            theme: theme,
            title: title,
            message: message,
            actionButtonText: actionButtonText,
            action:
                () =>
                    Navigator.of(confirmContext).pop(true),
          ),
    );
    return ok == true;
  }

  // "Booked", "Booked and Paid", "Booked, Paid and Done".
  String _labelList(
    List<ServiceStatusDefinition> statuses,
  ) {
    final labels = statuses.map((s) => s.label).toList();
    if (labels.length <= 1) return labels.join();
    return '${labels.sublist(0, labels.length - 1).join(', ')} and ${labels.last}';
  }

  Future<void> _toggleAvailability(
    ServiceModel service,
    int shopI,
    bool isAvailable,
  ) async {
    final theme = returnTheme(context, listen: false);
    if (isAvailable) {
      final reasonController = TextEditingController();
      final activeCount =
          returnServiceRecordsProvider()
              .recordsForService(service.uuid)
              .where((r) => !isServiceRecordEnded(r))
              .length;
      final warning =
          activeCount > 0
              ? 'Note: This service has $activeCount active/scheduled record(s). '
              : '';
      String? pickedReason;
      final ok = await showDialog<bool>(
        context: context,
        builder:
            (dialogCtx) => DialogTemplate(
              theme: theme,
              title: 'Make Service Unavailable?',
              message:
                  '${warning}Are you sure you want to make "${service.name}" unavailable? New records cannot be booked while unavailable.',
              actionButtonText: 'Proceed',
              cancelText: 'Cancel',
              cancelAction:
                  () => Navigator.of(dialogCtx).pop(false),
              action: () {
                pickedReason = reasonController.text.trim();
                Navigator.of(dialogCtx).pop(true);
              },
              widget: TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Reason (Optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
      );
      Future.delayed(
        const Duration(milliseconds: 300),
        reasonController.dispose,
      );
      if (ok != true || !mounted) return;
      await returnServicesProvider()
          .updateServiceCatalogStatus(
            serviceUuid: service.uuid,
            shopId: shopI,
            status: ServiceStatus.unavailable,
            unavailableReason: pickedReason,
          );
      return;
    }

    final ok = await _confirm(
      title: 'Make Service Available?',
      message:
          'Are you sure you want to make "${service.name}" available?',
    );
    if (!ok || !mounted) return;
    await returnServicesProvider()
        .updateServiceCatalogStatus(
          serviceUuid: service.uuid,
          shopId: shopI,
          status: ServiceStatus.available,
        );
  }

  void _viewServiceRecords(ServiceModel service) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (_) => ServiceRecordsPage(
              serviceUuid: service.uuid,
            ),
      ),
    );
  }

  void _editService(ServiceModel service) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) => AddServicePage(service: service),
      ),
    );
  }

  void _deleteService(
    ThemeProvider theme,
    ServiceModel service,
    int shopI,
  ) {
    final openBookings =
        returnServiceRecordsProvider()
            .recordsForService(service.uuid)
            .where((r) => !isServiceRecordEnded(r))
            .length;
    final safeContext = context;
    showDialog(
      context: safeContext,
      builder: (confirmDialog) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Delete Service?',
          message:
              openBookings == 0
                  ? 'Are you sure you want to delete "${service.name}"?'
                  : '"${service.name}" has $openBookings open ${openBookings == 1 ? 'booking' : 'bookings'}. They stay, but can no longer be edited or moved once the service is deleted. Delete it anyway?',
          action: () async {
            Navigator.of(confirmDialog).pop();
            setState(() {
              _loadingMessage = 'Deleting Service...';
              _isLoading = true;
            });
            await returnServicesProvider().deleteService(
              service.uuid,
              shopI,
            );
            if (!mounted) return;
            setState(() {
              _isLoading = false;
            });
            if (safeContext.mounted) {
              Navigator.of(safeContext).pop();
            }
          },
        );
      },
    );
  }

  Widget _serviceDetailsMenu(
    ThemeProvider theme,
    ServiceModel service,
    int shopI,
  ) {
    final canUpdate = authorization(
      authorized: Authorizations().updateServices,
    );
    final canDelete = authorization(
      authorized: Authorizations().deleteServices,
    );

    return Padding(
      padding: const EdgeInsets.only(right: 6.0),
      child: PopupMenuButton<String>(
        key: const ValueKey('serviceDetailsMoreMenu'),
        tooltip: 'More Options',
        offset: const Offset(-10, 40),
        color: Colors.white,
        icon: const Icon(Icons.more_vert_rounded),
        onSelected: (value) {
          switch (value) {
            case 'view_records':
              _viewServiceRecords(service);
              break;
            case 'edit_service':
              _editService(service);
              break;
            case 'delete_service':
              _deleteService(theme, service, shopI);
              break;
          }
        },
        itemBuilder:
            (_) => [
              PopupMenuItem<String>(
                key: const ValueKey(
                  'serviceMenuViewRecords',
                ),
                value: 'view_records',
                child: Row(
                  spacing: 10,
                  children: [
                    Icon(
                      Icons.event_note_rounded,
                      size: 18,
                      color:
                          theme.lightModeColor.prColor300,
                    ),
                    Text(
                      'View Service Records',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (canUpdate)
                PopupMenuItem<String>(
                  key: const ValueKey(
                    'serviceMenuEditService',
                  ),
                  value: 'edit_service',
                  child: Row(
                    spacing: 10,
                    children: [
                      Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color:
                            theme.lightModeColor.prColor300,
                      ),
                      Text(
                        'Edit Service',
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              if (canDelete)
                PopupMenuItem<String>(
                  key: const ValueKey(
                    'serviceMenuDeleteService',
                  ),
                  value: 'delete_service',
                  child: Row(
                    spacing: 10,
                    children: [
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 18,
                        color: Colors.red.shade600,
                      ),
                      Text(
                        'Delete Service',
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.w600,
                          color: Colors.red.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
      ),
    );
  }

  void _bookService(
    ThemeProvider theme,
    ServiceModel service,
  ) {
    if (!authorization(
      authorized: Authorizations().createServiceRecord,
    )) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Not Allowed',
              message:
                  'You need the "Create Service Record" permission to record or book a service.',
            ),
      );
      return;
    }
    if (service.serviceStatusEnum ==
            ServiceStatus.unavailable ||
        !service.isActive) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Service Unavailable',
              message:
                  'Turn "${service.name}" available first before booking a new service record.',
            ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RecordServicePage(service: service),
      ),
    );
  }

  Future<void> _removeSaleStatus(
    ServiceModel service,
    int shopI,
    ServiceStatusDefinition status,
  ) async {
    final ok = await _confirm(
      title: 'Remove Status?',
      message:
          'Are you sure you want to remove "${status.label}" from this service\'s sale statuses?',
      actionButtonText: 'Remove',
    );
    if (!ok || !mounted) return;
    await _saveSaleStatuses(
      service,
      shopI,
      service.saleStatuses
          .where((x) => x.key != status.key)
          .toList(),
    );
  }

  // Saves the sale statuses; Available/Unavailable entries are kept.
  Future<void> _saveSaleStatuses(
    ServiceModel service,
    int shopI,
    List<ServiceStatusDefinition> saleStatuses,
  ) async {
    final theme = returnTheme(context, listen: false);
    final kept =
        service.allowedStatuses
            .where((s) => !s.isTransactionStatus)
            .toList();
    setState(() {
      _loadingMessage = 'Saving Statuses...';
      _isLoading = true;
    });
    final ok = await returnServicesProvider()
        .updateServiceAllowedStatuses(
          serviceUuid: service.uuid,
          shopId: shopI,
          statuses: [...kept, ...saleStatuses],
        );
    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });
    if (!ok) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Save Failed',
              message:
                  'Could not save the statuses. Please try again.',
            ),
      );
    }
  }

  void _showAddStatusDialog(
    ServiceModel service,
    int shopI,
  ) {
    final theme = returnTheme(context, listen: false);
    final current = service.saleStatuses;
    final options =
        ServiceStatusCatalog.transactionDefaults
            .where(
              (d) => !current.any((s) => s.key == d.key),
            )
            .toList();
    if (options.isEmpty) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'All Statuses Added',
              message:
                  'This service already has every status in the list.',
            ),
      );
      return;
    }
    final picked = <ServiceStatusDefinition>[];
    showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return DialogTemplate(
              theme: theme,
              title: 'Add Statuses',
              message:
                  'Choose the statuses a sale of this service can move through.',
              actionButtonText: 'Add Statuses',
              cancelText: 'Cancel',
              cancelAction:
                  () => Navigator.of(dialogContext).pop(),
              action: () async {
                if (picked.isEmpty) return;
                Navigator.of(dialogContext).pop();
                final ok = await _confirm(
                  title: 'Add Statuses?',
                  message:
                      'Are you sure you want to add ${_labelList(picked)} to this service\'s sale statuses?',
                  actionButtonText: 'Add',
                );
                if (!ok || !mounted) return;
                await _saveSaleStatuses(service, shopI, [
                  ...current,
                  ...picked,
                ]);
              },
              widget: Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    options.map((def) {
                      final isPicked = picked.any(
                        (s) => s.key == def.key,
                      );
                      return FilterChip(
                        label: Text(def.label),
                        selected: isPicked,
                        labelStyle: TextStyle(
                          color:
                              isPicked
                                  ? def.color
                                  : Colors.grey.shade700,
                          fontWeight:
                              isPicked
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                        ),
                        mouseCursor:
                            SystemMouseCursors.click,
                        onSelected: (checked) {
                          setDialogState(() {
                            if (checked) {
                              picked.add(def);
                            } else {
                              picked.removeWhere(
                                (s) => s.key == def.key,
                              );
                            }
                          });
                        },
                      );
                    }).toList(),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSaleStatuses(
    BuildContext context,
    ThemeProvider theme,
    ServiceModel service,
    int shopI,
    bool canUpdate,
  ) {
    final statuses = service.saleStatuses;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Sale Statuses',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (canUpdate)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    key: const ValueKey('addSaleStatus'),
                    onTap:
                        () => _showAddStatusDialog(
                          service,
                          shopI,
                        ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6.0,
                        horizontal: 10,
                      ),
                      child: Row(
                        spacing: 5,
                        children: [
                          const Icon(Icons.add, size: 16),
                          Text(
                            'Add Status',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Text(
            statuses.isEmpty
                ? 'No sale statuses. A sale of this service will have no status.'
                : 'A new sale of this service starts at the first status.',
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              color: Colors.grey.shade600,
            ),
          ),
          ...statuses.asMap().entries.map((entry) {
            final s = entry.value;
            final isStarting = entry.key == 0;
            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                color: s.color.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: s.color.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                spacing: 8,
                children: [
                  CircleAvatar(
                    backgroundColor: s.color,
                    radius: 4,
                  ),
                  Expanded(
                    child: Text(
                      s.label,
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.w600,
                        color: s.color,
                      ),
                    ),
                  ),
                  if (isStarting)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme
                            .lightModeColor
                            .prColor300
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(
                          20,
                        ),
                      ),
                      child: Text(
                        'Starting status',
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.w600,
                          color:
                              theme
                                  .lightModeColor
                                  .prColor300,
                        ),
                      ),
                    ),
                  if (canUpdate)
                    InkWell(
                      key: ValueKey(
                        'removeSaleStatus-${s.key}',
                      ),
                      mouseCursor: SystemMouseCursors.click,
                      onTap:
                          () => _removeSaleStatus(
                            service,
                            shopI,
                            s,
                          ),
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  String _formatCategories(
    BuildContext context,
    ServiceModel service,
  ) {
    final catUuids = service.categories ?? [];
    if (catUuids.isNotEmpty) {
      final allCats =
          returnServiceCategoriesProvider(
            context: context,
          ).categories();
      if (catUuids.length == 1) {
        return allCats
                .where((c) => c.uuid == catUuids.first)
                .firstOrNull
                ?.name ??
            '(1) Category';
      }
      return '(${catUuids.length}) Categories';
    }
    return 'Not Set';
  }

  String _formatAttendants(
    BuildContext context,
    ServiceModel service,
  ) {
    final attendants = returnServiceAttendantsProvider(
      context: context,
    ).attendantsOf(service);
    return switch (attendants.length) {
      0 => 'Not Set',
      1 => attendants.first.name,
      final count => '($count) Attendants',
    };
  }

  String _formatDepartments(
    BuildContext context,
    ServiceModel service,
  ) {
    final deptUuids = service.effectiveDepartmentUuids;
    if (deptUuids.isEmpty) return 'Not Set';
    if (deptUuids.length == 1) {
      return returnDepartmentProvider().departments
              .where((d) => d.uuid == deptUuids.first)
              .firstOrNull
              ?.name ??
          '(1) Department';
    }
    return '(${deptUuids.length}) Department(s)';
  }

  Widget _buildActiveAndUpcomingSection(
    BuildContext context,
    ThemeProvider theme,
    ServiceModel service,
    List<ServiceRecord> serviceRecords,
  ) {
    final now = DateTime.now();
    final recordsProvider = returnServiceRecordsProvider(
      context: context,
    );

    final activeRecords =
        serviceRecords
            .where(
              (r) =>
                  serviceRecordStateOf(r, now: now) ==
                  ServiceRecordState.active,
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));

    final allUpcoming =
        serviceRecords
            .where(
              (r) =>
                  serviceRecordStateOf(r, now: now) ==
                  ServiceRecordState.upcoming,
            )
            .toList()
          ..sort((a, b) => a.start.compareTo(b.start));
    final upcomingRecords = allUpcoming.take(2).toList();

    if (activeRecords.isEmpty && upcomingRecords.isEmpty) {
      return const SizedBox.shrink();
    }

    Widget sectionHeader({
      required String title,
      required Color dotColor,
      int? moreCount,
    }) {
      return Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
          if (moreCount != null && moreCount > 0)
            InkWell(
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(5),
              onTap: () => _viewServiceRecords(service),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                child: Text(
                  'View All ($moreCount)',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.w600,
                    color: theme.lightModeColor.prColor300,
                  ),
                ),
              ),
            ),
        ],
      );
    }

    Widget buildTile(ServiceRecord rec) {
      return ServiceRecordTile(
        key: ValueKey('serviceDetailsRecord-${rec.uuid}'),
        record: rec,
        money: recordsProvider.moneyOf(rec),
        hasClash: recordsProvider.clashesOf(rec).isNotEmpty,
        theme: theme,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder:
                  (_) => ServiceRecordDetailsPage(
                    recordUuid: rec.uuid,
                  ),
            ),
          );
        },
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (activeRecords.isNotEmpty) ...[
            sectionHeader(
              title:
                  activeRecords.length == 1
                      ? 'Active Service Record'
                      : 'Active Service Records (${activeRecords.length})',
              dotColor: Colors.green.shade600,
            ),
            const SizedBox(height: 8),
            for (final rec in activeRecords) ...[
              buildTile(rec),
              const SizedBox(height: 8),
            ],
          ],
          if (upcomingRecords.isNotEmpty) ...[
            if (activeRecords.isNotEmpty)
              const SizedBox(height: 6),
            sectionHeader(
              title:
                  upcomingRecords.length == 1
                      ? 'Upcoming Service Record'
                      : 'Upcoming Service Records',
              dotColor: Colors.blue.shade600,
              moreCount:
                  allUpcoming.length > 2
                      ? allUpcoming.length
                      : null,
            ),
            const SizedBox(height: 8),
            for (final rec in upcomingRecords) ...[
              buildTile(rec),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildPricingCard(
    BuildContext context,
    ThemeProvider theme,
    ServiceModel service,
  ) {
    final isUnitBased =
        service.pricingConfig.method ==
        ServicePricingMethod.unitBased;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Row(
            mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      _pricingMethodLabel(service),
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (isUnitBased)
                      Text(
                        'Unit: ${_unitName(service)}',
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    Text(
                      _formatPricingValue(context, service),
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.h4.fontSize,
                        fontWeight: FontWeight.bold,
                        color:
                            theme.lightModeColor.prColor300,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4,
                children: [
                  Text(
                    isUnitBased
                        ? 'Cost per ${_unitName(service)}'
                        : 'Service Cost',
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    formatMoneyBig(
                      amount: service.cost,
                      context: context,
                    ),
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b2.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (service.setCustomPrice)
            Text(
              'Custom price can be set at sale',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade700,
                fontStyle: FontStyle.italic,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ThemeProvider theme,
    ServiceModel service,
    int shopI,
  ) {
    final statusDef = service.serviceStatusDefinition;
    final isAvailable =
        service.serviceStatusEnum ==
        ServiceStatus.available;
    final recordsProvider = returnServiceRecordsProvider(
      context: context,
    );
    final serviceRecords = recordsProvider
        .recordsForService(service.uuid);
    // The badge also changes with the attendants.
    returnServiceAttendantsProvider(context: context);
    final availability = recordsProvider.availabilityOf(
      service,
    );
    final badgeLabel =
        isAvailable ? availability.label : statusDef.label;
    final badgeColor =
        !isAvailable
            ? statusDef.color
            : switch (availability.status) {
              ServiceLiveStatus.available =>
                statusDef.color,
              ServiceLiveStatus.inUse =>
                Colors.orange.shade700,
              ServiceLiveStatus.unavailable =>
                Colors.grey.shade600,
            };
    final canUpdate = authorization(
      authorized: Authorizations().updateServices,
    );
    final canDelete = authorization(
      authorized: Authorizations().deleteServices,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.0),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 10),
                  Text(
                    service.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.h4.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Date Created: ${formatDateTime(service.createdAt)}',
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b2.fontSize,
                      color:
                          theme.lightModeColor.secColor200,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment:
                        WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(
                            alpha: 0.12,
                          ),
                          border: Border.all(
                            color: badgeColor.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          borderRadius:
                              BorderRadius.circular(20),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                            color: badgeColor,
                          ),
                        ),
                      ),
                      if (availability.ongoingCount > 0)
                        Container(
                          padding:
                              const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            border: Border.all(
                              color: Colors.orange.shade300,
                            ),
                            borderRadius:
                                BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${availability.ongoingCount} ongoing',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                              color: Colors.orange.shade800,
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (!isAvailable &&
                      (service
                              .unavailableReason
                              ?.isNotEmpty ??
                          false)) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Reason: ${service.unavailableReason}',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: MainButtonP(
                          themeProvider: theme,
                          action:
                              () => _bookService(
                                theme,
                                service,
                              ),
                          text: 'Record Service',
                        ),
                      ),
                      Material(
                        color: Colors.transparent,
                        child: Ink(
                          decoration: BoxDecoration(
                            borderRadius:
                                BorderRadius.circular(5),
                            border: Border.all(
                              color:
                                  theme
                                      .lightModeColor
                                      .prColor250,
                              width: 0.6,
                            ),
                            color: Colors.white,
                          ),
                          child: InkWell(
                            onTap: () {
                              showServiceCalendarDialog(
                                context: context,
                                service: service,
                                onOpenRecord: (rec) {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder:
                                          (_) =>
                                              ServiceRecordDetailsPage(
                                                recordUuid:
                                                    rec.uuid,
                                              ),
                                    ),
                                  );
                                },
                              );
                            },
                            mouseCursor:
                                SystemMouseCursors.click,
                            child: Container(
                              padding: EdgeInsets.fromLTRB(
                                10,
                                10,
                                10,
                                10,
                              ),
                              child: Row(
                                spacing: 5,
                                children: [
                                  Icon(
                                    Icons.calendar_month,
                                    size: 16,
                                    color:
                                        theme
                                            .lightModeColor
                                            .prColor250,
                                  ),
                                  Text(
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.bold,
                                      color:
                                          theme
                                              .lightModeColor
                                              .prColor250,
                                    ),
                                    'Calendar',
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  _buildActiveAndUpcomingSection(
                    context,
                    theme,
                    service,
                    serviceRecords,
                  ),
                  const SizedBox(height: 18),
                  _buildPricingCard(
                    context,
                    theme,
                    service,
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10.0,
                    ),
                    child: Column(
                      children: [
                        if (canUpdate)
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(
                                  vertical: 5.0,
                                ),
                            child: Row(
                              mainAxisAlignment:
                                  MainAxisAlignment
                                      .spaceBetween,
                              children: [
                                Text(
                                  'Service Available?',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b2
                                            .fontSize,
                                  ),
                                ),
                                MyToggleButton(
                                  key: const ValueKey(
                                    'serviceAvailableToggle',
                                  ),
                                  theme: theme,
                                  isSmall: true,
                                  boolValue: isAvailable,
                                  toggle:
                                      () =>
                                          _toggleAvailability(
                                            service,
                                            shopI,
                                            isAvailable,
                                          ),
                                ),
                              ],
                            ),
                          ),
                        if (service.description != null &&
                            service.description!
                                .trim()
                                .isNotEmpty)
                          BottomInfoSection(
                            theme: theme,
                            text: 'Description',
                            mainText: cutLongText(
                              service.description!,
                              28,
                            ),
                          ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Can Set Custom Price?',
                          mainText:
                              service.setCustomPrice
                                  ? 'True'
                                  : 'False',
                        ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Multiple Prices',
                          mainText:
                              service.useMultiplePrices
                                  ? '${service.pricesList?.length ?? 0} Price(s)'
                                  : 'Disabled',
                        ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Service Style',
                          mainText:
                              service.timingModeEnum.label,
                        ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Multiple Active Records',
                          mainText:
                              service.allowsConcurrentBookings
                                  ? 'Allowed'
                                  : 'One at a Time',
                        ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Categories',
                          mainText: _formatCategories(
                            context,
                            service,
                          ),
                        ),
                        if ((service.durationMinutes ?? 0) >
                            0)
                          BottomInfoSection(
                            theme: theme,
                            text: 'Duration',
                            mainText: serviceDurationLabel(
                              service.durationMinutes!,
                            ),
                          ),
                        if ((service.bufferMinutes ?? 0) >
                            0)
                          BottomInfoSection(
                            theme: theme,
                            text: 'Gap After Each Booking',
                            mainText: serviceDurationLabel(
                              service.bufferMinutes!,
                            ),
                          ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Attendants',
                          mainText: _formatAttendants(
                            context,
                            service,
                          ),
                        ),
                        Visibility(
                          visible:
                              shop(
                                context,
                              )?.manageDepartments ==
                              true,
                          child: BottomInfoSection(
                            theme: theme,
                            text: 'Department(s)',
                            mainText: _formatDepartments(
                              context,
                              service,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (service.useMultiplePrices &&
                      (service.pricesList?.isNotEmpty ??
                          false)) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10.0,
                      ),
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        spacing: 6,
                        children: [
                          Text(
                            'Selling Prices',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          ...service.pricesList!.map((p) {
                            final name =
                                (p.name?.isNotEmpty ??
                                        false)
                                    ? p.name!
                                    : 'Price';
                            return Row(
                              spacing: 8,
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b3
                                              .fontSize,
                                    ),
                                  ),
                                ),
                                if (p.isPrimary)
                                  Text(
                                    'Primary',
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b4
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.w600,
                                      color:
                                          theme
                                              .lightModeColor
                                              .prColor300,
                                    ),
                                  ),
                                Text(
                                  service
                                              .pricingConfig
                                              .method ==
                                          ServicePricingMethod
                                              .unitBased
                                      ? '${formatMoneyBig(amount: p.priceValue, context: context)} per ${_unitName(service)}'
                                      : formatMoneyBig(
                                        amount:
                                            p.priceValue,
                                        context: context,
                                      ),
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                    fontWeight:
                                        p.isPrimary
                                            ? FontWeight
                                                .bold
                                            : FontWeight
                                                .w500,
                                  ),
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  _buildSaleStatuses(
                    context,
                    theme,
                    service,
                    shopI,
                    canUpdate,
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (canUpdate || canDelete)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 8,
              children: [
                if (canUpdate)
                  Expanded(
                    child: EditButton(
                      text: 'Edit',
                      icon: Icons.edit_outlined,
                      color:
                          theme.lightModeColor.prColor300,
                      theme: theme,
                      action: () => _editService(service),
                    ),
                  ),
                if (canDelete)
                  Expanded(
                    child: EditButton(
                      text: 'Delete',
                      icon: Icons.delete_outline,
                      color: Colors.red,
                      theme: theme,
                      action:
                          () => _deleteService(
                            theme,
                            service,
                            shopI,
                          ),
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shopI =
        returnShopProvider().userShop()?.shopId ?? 0;
    final service =
        returnServicesProvider(context: context).services
            .where((s) => s.uuid == widget.serviceUuid)
            .firstOrNull;

    if (service == null) {
      return Scaffold(
        appBar: appBar(
          context: context,
          title: 'Service Details',
        ),
        body: returnCompProvider(
          context,
          listen: false,
        ).showLoader(message: 'Loading...'),
      );
    }

    final isDesktop =
        screenWidth(context) >= tabletScreenSmall;

    if (!isDesktop) {
      return Stack(
        children: [
          Scaffold(
            appBar: appBar(
              context: context,
              title: 'Service Details',
              widget: _serviceDetailsMenu(
                theme,
                service,
                shopI,
              ),
            ),
            body: SafeArea(
              child: _buildBody(
                context,
                theme,
                service,
                shopI,
              ),
            ),
          ),
          if (_isLoading)
            returnCompProvider(
              context,
              listen: false,
            ).showLoader(message: _loadingMessage),
        ],
      );
    }

    return Scaffold(
      body: Row(
        spacing: 15,
        children: [
          Container(
            width:
                screenWidth(context) < tabletScreenSmall
                    ? 50
                    : (screenWidth(context) >
                            tabletScreenSmall &&
                        screenWidth(context) <
                            tabletScreen + 100)
                    ? 100
                    : 230,
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(
                vertical: 15,
              ),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(15),
                boxShadow: const [
                  BoxShadow(
                    color: Color.fromARGB(39, 4, 1, 41),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Scaffold(
                    appBar: appBar(
                      context: context,
                      title: 'Service Details',
                      widget: _serviceDetailsMenu(
                        theme,
                        service,
                        shopI,
                      ),
                    ),
                    body: _buildBody(
                      context,
                      theme,
                      service,
                      shopI,
                    ),
                  ),
                  if (_isLoading)
                    returnCompProvider(
                      context,
                      listen: false,
                    ).showLoader(message: _loadingMessage),
                ],
              ),
            ),
          ),
          Container(
            width:
                screenWidth(context) < tabletScreenSmall
                    ? 50
                    : (screenWidth(context) >
                            tabletScreenSmall &&
                        screenWidth(context) <
                            tabletScreen + 100)
                    ? 100
                    : 230,
          ),
        ],
      ),
    );
  }
}
