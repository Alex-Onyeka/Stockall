import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/major/empty_widget_display.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/product_filter_button_category.dart';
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
  _ServiceAvailabilityFilter _availabilityFilter =
      _ServiceAvailabilityFilter.all;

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

  Widget _buildAvailabilityFilterBar(List<ServiceModel> source) {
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
                  () => setState(
                    () => _availabilityFilter = _ServiceAvailabilityFilter.all,
                  ),
            ),
            ProductFilterButtonCategory(
              theme: widget.theme,
              title: 'Available ($availCount)',
              uuid: _ServiceAvailabilityFilter.available.name,
              currentSelected: _availabilityFilter.name,
              action:
                  () => setState(
                    () =>
                        _availabilityFilter =
                            _ServiceAvailabilityFilter.available,
                  ),
            ),
            ProductFilterButtonCategory(
              theme: widget.theme,
              title: 'Unavailable ($unavailCount)',
              uuid: _ServiceAvailabilityFilter.unavailable.name,
              currentSelected: _availabilityFilter.name,
              action:
                  () => setState(
                    () =>
                        _availabilityFilter =
                            _ServiceAvailabilityFilter.unavailable,
                  ),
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
    return RefreshIndicator(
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
          _buildAvailabilityFilterBar(catServicesAll),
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
        _buildAvailabilityFilterBar(scoped),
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
