import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/alert_dialogues/select_range_dialog.dart';
import 'package:stockall/components/major/empty_widget_display.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/product_filter_button_category.dart';
import 'package:stockall/pages/products/total_products/platforms/total_products_desktop.dart'
    show ProductSelectionActionButton;
import 'package:stockall/pages/services/components/service_tile_main.dart';
import 'package:stockall/pages/services/service_categories/service_categories_page.dart';
import 'package:stockall/pages/services/service_details/service_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

enum _ServiceAvailabilityFilter { all, available, unavailable }

class TotalServicesView extends StatefulWidget {
  final ThemeProvider theme;
  final int filterIndex;
  final String? categoryUuid;
  final Future<void> Function() onRefresh;
  final VoidCallback onAddService;

  const TotalServicesView({
    super.key,
    required this.theme,
    required this.filterIndex,
    this.categoryUuid,
    required this.onRefresh,
    required this.onAddService,
  });

  @override
  State<TotalServicesView> createState() => _TotalServicesViewState();
}

class _TotalServicesViewState extends State<TotalServicesView> {
  final Set<String> _selectedServiceUuids = {};
  String? _selectedCategoryUuid;
  bool _isBusy = false;
  _ServiceAvailabilityFilter _availabilityFilter =
      _ServiceAvailabilityFilter.all;

  List<ServiceModel> _selectedServices() {
    final all = returnServicesProvider().servicesInCurrentDepartment;
    return all
        .where((s) => _selectedServiceUuids.contains(s.uuid))
        .toList();
  }

  void _cancelSelection() {
    setState(() => _selectedServiceUuids.clear());
    returnData().toggleIsSelectProduct(false);
  }

  void _showNoneSelected() {
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: widget.theme,
            title: 'No Services Selected',
            message: 'Select at least one service first.',
          ),
    );
  }

  void _showBulkError(String action) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: widget.theme,
            title: 'An Error Occurred',
            message:
                'Some selected services could not be $action. Please try again.',
          ),
    );
  }

  Future<void> _confirmDuplicate() async {
    final selected = _selectedServices();
    if (selected.isEmpty) {
      _showNoneSelected();
      return;
    }
    final theme = widget.theme;
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => ConfirmationAlert(
            theme: theme,
            title: 'Duplicate Selected Services?',
            message:
                'Copies of the ${selected.length} selected ${selected.length == 1 ? 'service' : 'services'} will be added with the same pricing, settings, and categories. Proceed?',
            actionButtonText: 'Duplicate',
            action: () => Navigator.of(ctx).pop(true),
          ),
    );
    if (ok != true || !mounted) return;
    setState(() => _isBusy = true);
    final now = DateTime.now();
    final copies = <ServiceModel>[
      for (final svc in selected)
        (() {
          final newUuid = uuidGen();
          return svc.copyWith(
            uuid: newUuid,
            name: '${svc.name} Copy ${randomCode()}',
            status: ServiceStatus.available.value,
            isActive: true,
            clearUnavailableReason: true,
            createdAt: now,
            updatedAt: now,
            categories: [...?svc.categories],
            departmentUuids: [...?svc.departmentUuids],
            attendantUuids: [...?svc.attendantUuids],
            allowedStatusesRaw:
                svc.allowedStatuses
                    .map((s) => s.toJson())
                    .toList(),
            pricesList:
                svc.pricesList
                    ?.map(
                      (p) => ProductPricesClass(
                        uuid: uuidGen(),
                        itemUuid: newUuid,
                        staffUuid: p.staffUuid,
                        staffName: p.staffName,
                        createdAt: now,
                        name: p.name,
                        priceValue: p.priceValue,
                        isPrimary: p.isPrimary,
                        isFixed: p.isFixed,
                        priceType: p.priceType,
                      ),
                    )
                    .toList(),
          );
        })(),
    ];
    final failed = await returnServicesProvider().createServices(copies);
    if (!mounted) return;
    setState(() => _isBusy = false);
    _cancelSelection();
    if (failed.isNotEmpty) _showBulkError('duplicated');
  }

  Future<void> _confirmEditAvailability() async {
    final selected = _selectedServices();
    if (selected.isEmpty) {
      _showNoneSelected();
      return;
    }
    final theme = widget.theme;
    final noteController = TextEditingController();
    bool pickedAvailable = true;
    String? pickedNote;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final primary = theme.lightModeColor.prColor300;
            const options = [
              (true, 'Available', Icons.check_circle_outline_rounded),
              (false, 'Unavailable', Icons.block_outlined),
            ];
            return DialogTemplate(
              theme: theme,
              title: 'Edit Availability',
              message:
                  'Set availability for ${selected.length} selected ${selected.length == 1 ? 'service' : 'services'}.',
              actionButtonText: 'Save',
              cancelText: 'Cancel',
              cancelAction: () => Navigator.of(dialogCtx).pop(false),
              action: () {
                pickedNote = noteController.text.trim();
                Navigator.of(dialogCtx).pop(true);
              },
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  for (final opt in options)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap:
                          () => setDialogState(
                            () => pickedAvailable = opt.$1,
                          ),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color:
                              pickedAvailable == opt.$1
                                  ? primary.withValues(alpha: 0.08)
                                  : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                pickedAvailable == opt.$1
                                    ? primary
                                    : Colors.grey.shade300,
                            width: pickedAvailable == opt.$1 ? 1.4 : 1,
                          ),
                        ),
                        child: Row(
                          spacing: 10,
                          children: [
                            Icon(
                              pickedAvailable == opt.$1
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 18,
                              color:
                                  pickedAvailable == opt.$1
                                      ? primary
                                      : Colors.grey.shade500,
                            ),
                            Icon(
                              opt.$3,
                              size: 18,
                              color:
                                  pickedAvailable == opt.$1
                                      ? primary
                                      : Colors.grey.shade700,
                            ),
                            Text(
                              opt.$2,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight:
                                    pickedAvailable == opt.$1
                                        ? FontWeight.bold
                                        : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  GeneralTextField(
                    title: 'Note (Optional)',
                    hint: 'Reason (applies when Unavailable)',
                    controller: noteController,
                    lines: 2,
                    theme: theme,
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    Future.delayed(
      const Duration(milliseconds: 300),
      noteController.dispose,
    );
    if (ok != true || !mounted) return;
    setState(() => _isBusy = true);
    final sid = shopId();
    var anyFailed = false;
    for (final svc in selected) {
      final updated = await returnServicesProvider()
          .updateServiceCatalogStatus(
            serviceUuid: svc.uuid,
            shopId: sid,
            status:
                pickedAvailable
                    ? ServiceStatus.available
                    : ServiceStatus.unavailable,
            unavailableReason: pickedAvailable ? null : pickedNote,
          );
      if (!updated) anyFailed = true;
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    _cancelSelection();
    if (anyFailed) _showBulkError('updated');
  }

  Future<void> _confirmDelete() async {
    final selected = _selectedServices();
    if (selected.isEmpty) {
      _showNoneSelected();
      return;
    }
    final theme = widget.theme;
    final openBookings = selected.fold<int>(
      0,
      (sum, svc) =>
          sum +
          returnServiceRecordsProvider()
              .recordsForService(svc.uuid)
              .where((r) => !isServiceRecordEnded(r))
              .length,
    );
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => ConfirmationAlert(
            theme: theme,
            title: 'Delete Selected Services?',
            message:
                openBookings == 0
                    ? 'Are you sure you want to delete ${selected.length} selected ${selected.length == 1 ? 'service' : 'services'}?'
                    : 'These services have $openBookings open ${openBookings == 1 ? 'booking' : 'bookings'}. Existing bookings will stay, but can no longer be edited once deleted. Delete anyway?',
            actionButtonText: 'Delete',
            action: () => Navigator.of(ctx).pop(true),
          ),
    );
    if (ok != true || !mounted) return;
    setState(() => _isBusy = true);
    final sid = shopId();
    var anyFailed = false;
    for (final svc in selected) {
      final deleted = await returnServicesProvider().deleteService(
        svc.uuid,
        sid,
      );
      if (!deleted) anyFailed = true;
    }
    if (!mounted) return;
    setState(() => _isBusy = false);
    _cancelSelection();
    if (anyFailed) _showBulkError('deleted');
  }

  Widget _buildSelectionActionBar(List<ServiceModel> visibleServices) {
    final visibleUuids = visibleServices.map((s) => s.uuid).toList();
    final allSelected =
        visibleUuids.isNotEmpty &&
        visibleUuids.every(_selectedServiceUuids.contains);
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 4),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ProductSelectionActionButton(
                title: allSelected ? 'Deselect All' : 'Select All',
                icon:
                    allSelected
                        ? Icons.deselect_outlined
                        : Icons.select_all_rounded,
                color: widget.theme.lightModeColor.prColor300,
                action: () {
                  setState(() {
                    if (allSelected) {
                      _selectedServiceUuids.removeAll(visibleUuids);
                    } else {
                      _selectedServiceUuids.addAll(visibleUuids);
                    }
                  });
                },
              ),
              ProductSelectionActionButton(
                title: 'Select Range',
                icon: Icons.linear_scale_rounded,
                color: widget.theme.lightModeColor.prColor300,
                action: () async {
                  final range = await showSelectRangeDialog(
                    context: context,
                    theme: widget.theme,
                    itemNames: visibleServices.map((s) => s.name).toList(),
                    itemLabel: 'services',
                  );
                  if (range == null || !mounted) return;
                  setState(() {
                    _selectedServiceUuids.addAll(
                      visibleServices
                          .sublist(range.start, range.end + 1)
                          .map((s) => s.uuid),
                    );
                  });
                },
              ),
              if (authorization(authorized: Authorizations().addServices))
                ProductSelectionActionButton(
                  title: 'Duplicate',
                  icon: Icons.control_point_duplicate_rounded,
                  color: Colors.grey,
                  action: _confirmDuplicate,
                ),
              if (authorization(authorized: Authorizations().updateServices))
                ProductSelectionActionButton(
                  title: 'Edit Availability',
                  icon: Icons.event_available_outlined,
                  color: widget.theme.lightModeColor.prColor300,
                  action: _confirmEditAvailability,
                ),
              if (authorization(authorized: Authorizations().deleteServices))
                ProductSelectionActionButton(
                  title: 'Delete',
                  icon: Icons.delete_outline_rounded,
                  color: Colors.red.shade600,
                  action: _confirmDelete,
                ),
              ProductSelectionActionButton(
                title: 'Cancel',
                icon: Icons.clear,
                color: Colors.grey,
                action: _cancelSelection,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<ServiceModel> _applyAvailabilityFilter(List<ServiceModel> list) {
    switch (_availabilityFilter) {
      case _ServiceAvailabilityFilter.all:
        return list;
      case _ServiceAvailabilityFilter.available:
        return list
            .where((s) => s.serviceStatusEnum == ServiceStatus.available)
            .toList();
      case _ServiceAvailabilityFilter.unavailable:
        return list
            .where((s) => s.serviceStatusEnum == ServiceStatus.unavailable)
            .toList();
    }
  }

  Widget _buildAvailabilityFilterBar(
    List<ServiceModel> source,
    bool isSelectMode,
  ) {
    if (isSelectMode) {
      return _buildSelectionActionBar(_applyAvailabilityFilter(source));
    }
    final allCount = source.length;
    final availCount =
        source
            .where((s) => s.serviceStatusEnum == ServiceStatus.available)
            .length;
    final unavailCount =
        source
            .where((s) => s.serviceStatusEnum == ServiceStatus.unavailable)
            .length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 10, 15, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 6,
          children: [
            ProductFilterButtonCategory(
              theme: widget.theme,
              title: 'All Services ($allCount)',
              uuid: _ServiceAvailabilityFilter.all.name,
              currentSelected: _availabilityFilter.name,
              action:
                  () => setState(() {
                    _availabilityFilter = _ServiceAvailabilityFilter.all;
                    _selectedServiceUuids.clear();
                  }),
            ),
            ProductFilterButtonCategory(
              theme: widget.theme,
              title: 'Available ($availCount)',
              uuid: _ServiceAvailabilityFilter.available.name,
              currentSelected: _availabilityFilter.name,
              action:
                  () => setState(() {
                    _availabilityFilter =
                        _ServiceAvailabilityFilter.available;
                    _selectedServiceUuids.clear();
                  }),
            ),
            ProductFilterButtonCategory(
              theme: widget.theme,
              title: 'Unavailable ($unavailCount)',
              uuid: _ServiceAvailabilityFilter.unavailable.name,
              currentSelected: _availabilityFilter.name,
              action:
                  () => setState(() {
                    _availabilityFilter =
                        _ServiceAvailabilityFilter.unavailable;
                    _selectedServiceUuids.clear();
                  }),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildServicesList(
    BuildContext context,
    List<ServiceModel> services,
    bool isSelectMode,
  ) {
    return Stack(
      children: [
        RefreshIndicator(
          onRefresh: widget.onRefresh,
          color: widget.theme.lightModeColor.prColor300,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 110),
            itemCount: services.length,
            itemBuilder: (context, index) {
              final service = services[index];
              final isSelected = _selectedServiceUuids.contains(service.uuid);

              return ServiceTileMain(
                theme: widget.theme,
                service: service,
                isSelectService: isSelectMode,
                uuidList: _selectedServiceUuids.toList(),
                longPress: () {
                  if (!authorization(
                        authorized: Authorizations().addServices,
                      ) &&
                      !authorization(
                        authorized: Authorizations().updateServices,
                      ) &&
                      !authorization(
                        authorized: Authorizations().deleteServices,
                      )) {
                    return;
                  }
                  if (!isSelectMode) {
                    returnData().toggleIsSelectProduct(true);
                  }
                  setState(() {
                    if (isSelected) {
                      _selectedServiceUuids.remove(service.uuid);
                    } else {
                      _selectedServiceUuids.add(service.uuid);
                    }
                  });
                },
                action:
                    isSelectMode
                        ? () {
                          setState(() {
                            if (isSelected) {
                              _selectedServiceUuids.remove(service.uuid);
                            } else {
                              _selectedServiceUuids.add(service.uuid);
                            }
                          });
                        }
                        : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (context) => ServiceDetailsPage(
                                    serviceUuid: service.uuid,
                                  ),
                            ),
                          );
                        },
              );
            },
          ),
        ),
        if (_isBusy)
          returnCompProvider(
            context,
            listen: false,
          ).showLoader(message: 'Processing...'),
      ],
    );
  }

  void _openManageCategories() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ServiceCategoriesPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final servicesProvider = returnServicesProvider(context: context);
    final allServices = servicesProvider.filteredServices;
    final isSelectMode = returnData(context: context).isSelectProducts;
    if (!isSelectMode && _selectedServiceUuids.isNotEmpty) {
      _selectedServiceUuids.clear();
    }

    // Categories mode: uses dedicated Service Categories + filter buttons
    if (widget.filterIndex == 1 && widget.categoryUuid == null) {
      final categories =
          returnServiceCategoriesProvider(context: context).categories();
      if (categories.isEmpty) {
        return Center(
          child: EmptyWidgetDisplay(
            buttonText: 'Add Service Category',
            subText: 'Create service categories to group your services.',
            title: 'No Service Categories Yet',
            svg: productIconSvg,
            height: 35,
            action: _openManageCategories,
            theme: widget.theme,
            altAction: widget.onRefresh,
            altActionText: 'Refresh',
            altIcon: Icons.refresh,
          ),
        );
      }

      final String activeCatUuid =
          (_selectedCategoryUuid != null &&
                  categories.any((c) => c.uuid == _selectedCategoryUuid))
              ? _selectedCategoryUuid!
              : categories.first.uuid;
      final activeCat = categories.firstWhere((c) => c.uuid == activeCatUuid);

      final catServicesAll =
          allServices
              .where((s) => s.categories?.contains(activeCat.uuid) ?? false)
              .toList();
      final catServices = _applyAvailabilityFilter(catServicesAll);

      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 12, 15, 4),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      spacing: 6,
                      children:
                          categories
                              .map(
                                (cat) => ProductFilterButtonCategory(
                                  theme: widget.theme,
                                  action: () {
                                    setState(() {
                                      _selectedCategoryUuid = cat.uuid;
                                      _selectedServiceUuids.clear();
                                    });
                                  },
                                  title: cat.name,
                                  uuid: cat.uuid,
                                  currentSelected: activeCat.uuid,
                                ),
                              )
                              .toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Manage Service Categories',
                  onPressed: _openManageCategories,
                  icon: Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: widget.theme.lightModeColor.prColor300,
                  ),
                ),
              ],
            ),
          ),
          _buildAvailabilityFilterBar(catServicesAll, isSelectMode),
          Expanded(
            child:
                catServices.isEmpty
                    ? Center(
                      child: EmptyWidgetDisplay(
                        buttonText: 'Add Service',
                        subText:
                            'No services in "${activeCat.name}" match this filter.',
                        title: 'No Services Found',
                        svg: productIconSvg,
                        height: 35,
                        action: widget.onAddService,
                        theme: widget.theme,
                        altAction: widget.onRefresh,
                        altActionText: 'Refresh',
                        altIcon: Icons.refresh,
                      ),
                    )
                    : _buildServicesList(context, catServices, isSelectMode),
          ),
        ],
      );
    }

    // Standard All Services mode
    final scoped =
        widget.categoryUuid != null
            ? allServices
                .where(
                  (s) => s.categories?.contains(widget.categoryUuid) ?? false,
                )
                .toList()
            : allServices;
    final filtered = _applyAvailabilityFilter(scoped);

    if (scoped.isEmpty) {
      return Center(
        child: EmptyWidgetDisplay(
          buttonText: 'Add Service',
          subText: 'Create your first service to start booking and recording.',
          title: 'No Services Yet',
          svg: productIconSvg,
          height: 35,
          action: widget.onAddService,
          theme: widget.theme,
          altAction: widget.onRefresh,
          altActionText: 'Refresh',
          altIcon: Icons.refresh,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildAvailabilityFilterBar(scoped, isSelectMode),
        Expanded(
          child:
              filtered.isEmpty
                  ? Center(
                    child: EmptyWidgetDisplay(
                      buttonText: 'Show All Services',
                      subText: 'No services match this availability filter.',
                      title: 'No Matching Services',
                      svg: productIconSvg,
                      height: 35,
                      action:
                          () => setState(
                            () =>
                                _availabilityFilter =
                                    _ServiceAvailabilityFilter.all,
                          ),
                      theme: widget.theme,
                      altAction: widget.onRefresh,
                      altActionText: 'Refresh',
                      altIcon: Icons.refresh,
                    ),
                  )
                  : _buildServicesList(context, filtered, isSelectMode),
        ),
      ],
    );
  }
}
