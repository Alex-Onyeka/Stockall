import 'package:flutter/material.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/major/empty_widget_display.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/product_filter_button_category.dart';
import 'package:stockall/pages/services/components/service_tile_main.dart';
import 'package:stockall/pages/services/service_details/service_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';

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
  State<TotalServicesView> createState() =>
      _TotalServicesViewState();
}

class _TotalServicesViewState
    extends State<TotalServicesView> {
  final Set<String> _selectedServiceUuids = {};
  String? _selectedCategoryUuid;

  Widget _buildServicesList(
    BuildContext context,
    List<ServiceModel> services,
    bool isSelectMode,
  ) {
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: widget.theme.lightModeColor.prColor300,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(15, 10, 15, 110),
        itemCount: services.length,
        itemBuilder: (context, index) {
          final service = services[index];
          final isSelected = _selectedServiceUuids.contains(
            service.uuid,
          );

          return ServiceTileMain(
            theme: widget.theme,
            service: service,
            isSelectService: isSelectMode,
            uuidList: _selectedServiceUuids.toList(),
            action: isSelectMode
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
                        builder: (context) => ServiceDetailsPage(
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

  @override
  Widget build(BuildContext context) {
    final servicesProvider = returnServicesProvider(
      context: context,
    );
    final allServices = servicesProvider.filteredServices;
    final services =
        widget.categoryUuid != null
            ? allServices
                .where(
                  (s) =>
                      s.categories?.contains(
                        widget.categoryUuid,
                      ) ??
                      false,
                )
                .toList()
            : allServices;
    final isSelectMode =
        returnData(context: context).isSelectProducts;

    if (widget.filterIndex == 1 &&
        widget.categoryUuid == null) {
      final categories =
          returnCategoriesProvider(
            context: context,
          ).categories();
      if (categories.isEmpty) {
        return Center(
          child: EmptyWidgetDisplay(
            buttonText: 'Add Service',
            subText: 'No categories created yet.',
            title: 'No Categories Yet',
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

      final String activeCatUuid =
          (_selectedCategoryUuid != null &&
                  categories.any(
                    (c) => c.uuid == _selectedCategoryUuid,
                  ))
              ? _selectedCategoryUuid!
              : categories.first.uuid;
      final activeCat = categories.firstWhere(
        (c) => c.uuid == activeCatUuid,
      );

      final catServices =
          allServices
              .where(
                (s) =>
                    s.categories?.contains(
                      activeCat.uuid,
                    ) ??
                    false,
              )
              .toList();

      return Padding(
        padding: const EdgeInsets.fromLTRB(
          10.0,
          15,
          10,
          15,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 10.0,
              ),
              child: Center(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    spacing: 6,
                    mainAxisAlignment:
                        MainAxisAlignment.center,
                    children:
                        categories
                            .map(
                              (
                                cat,
                              ) => ProductFilterButtonCategory(
                                theme: widget.theme,
                                action: () {
                                  setState(() {
                                    _selectedCategoryUuid =
                                        cat.uuid;
                                  });
                                },
                                currentSelected:
                                    activeCatUuid,
                                title: cat.name,
                                uuid: cat.uuid,
                              ),
                            )
                            .toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child:
                  catServices.isEmpty
                      ? Center(
                        child: SingleChildScrollView(
                          child: RefreshIndicator(
                            onRefresh: widget.onRefresh,
                            color:
                                widget
                                    .theme
                                    .lightModeColor
                                    .prColor300,
                            backgroundColor: Colors.white,
                            displacement: 10,
                            child: EmptyWidgetDisplay(
                              buttonText: 'Add Service',
                              subText:
                                  'No Services found under ${activeCat.name}.',
                              title:
                                  'No Services Under this Category',
                              svg: productIconSvg,
                              height: 35,
                              action: widget.onAddService,
                              theme: widget.theme,
                              altAction: widget.onRefresh,
                              altActionText: 'Refresh',
                              altIcon: Icons.refresh,
                            ),
                          ),
                        ),
                      )
                      : _buildServicesList(
                        context,
                        catServices,
                        isSelectMode,
                      ),
            ),
          ],
        ),
      );
    }

    if (services.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            color: widget.theme.lightModeColor.prColor300,
            backgroundColor: Colors.white,
            displacement: 10,
            child: EmptyWidgetDisplay(
              buttonText: 'Add Service',
              subText:
                  widget.categoryUuid == null
                      ? 'Click on the button below to start adding Services to your store.'
                      : 'No Services found under this Category.',
              title:
                  widget.categoryUuid == null
                      ? 'You have no Services Yet'
                      : 'No Services Under this Category',
              svg: productIconSvg,
              height: 35,
              action: widget.onAddService,
              theme: widget.theme,
              altAction: widget.onRefresh,
              altActionText: 'Refresh',
              altIcon: Icons.refresh,
            ),
          ),
        ),
      );
    }

    return _buildServicesList(
      context,
      services,
      isSelectMode,
    );
  }
}
