import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/product_details/platforms/components/bottom_info_section.dart';
import 'package:stockall/pages/products/product_details/platforms/components/edit_button.dart';
import 'package:stockall/pages/services/add_service/add_service_page.dart';
import 'package:stockall/providers/theme_provider.dart';

class ServiceDetailsPage extends StatefulWidget {
  final String serviceUuid;
  const ServiceDetailsPage({
    super.key,
    required this.serviceUuid,
  });

  @override
  State<ServiceDetailsPage> createState() => _ServiceDetailsPageState();
}

class _ServiceDetailsPageState extends State<ServiceDetailsPage> {
  bool _isLoading = false;

  String _formatPricingValue(BuildContext context, ServiceModel service) {
    final config = service.pricingConfig;
    final price = service.effectivePrice;
    switch (config.method) {
      case ServicePricingMethod.fixed:
        return formatMoneyBig(
          amount: price,
          context: context,
        );
      case ServicePricingMethod.unitBased:
        final unit = (config.unitName?.isNotEmpty ?? false)
            ? config.unitName!
            : 'Unit';
        return '${formatMoneyBig(amount: price, context: context)} / $unit';
      case ServicePricingMethod.custom:
        return price > 0
            ? formatMoneyBig(amount: price, context: context)
            : 'Entered at Sale';
    }
  }

  String _formatCategories(BuildContext context, ServiceModel service) {
    final catUuids = service.categories ?? [];
    if (catUuids.isNotEmpty) {
      final allCats =
          returnCategoriesProvider(context: context).categories();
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

  String _formatDepartments(BuildContext context, ServiceModel service) {
    final deptUuids = service.effectiveDepartmentUuids;
    if (deptUuids.isEmpty) return 'Not Set';
    if (deptUuids.length == 1) {
      return returnDepartmentProvider()
              .departments
              .where((d) => d.uuid == deptUuids.first)
              .firstOrNull
              ?.name ??
          '(1) Department';
    }
    return '(${deptUuids.length}) Department(s)';
  }

  Widget _buildPricingCard(
    BuildContext context,
    ThemeProvider theme,
    ServiceModel service,
  ) {
    final config = service.pricingConfig;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                config.method.label,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                _formatPricingValue(context, service),
                style: TextStyle(
                  fontSize: theme.mobileTexts.h4.fontSize,
                  fontWeight: FontWeight.bold,
                  color: theme.lightModeColor.prColor300,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 4,
            children: [
              Text(
                'Service Cost',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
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
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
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
    final isAvailable = service.serviceStatusEnum == ServiceStatus.available;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.0),
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 10),
                  Text(
                    service.name,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.h4.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Date Created: ${formatDateTime(service.createdAt)}',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b2.fontSize,
                      color: theme.lightModeColor.secColor200,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusDef.color.withValues(alpha: 0.12),
                      border: Border.all(
                        color: statusDef.color.withValues(alpha: 0.5),
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusDef.label,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                        color: statusDef.color,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _buildPricingCard(context, theme, service),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10.0),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Service Available?',
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b2.fontSize,
                                ),
                              ),
                              MyToggleButton(
                                theme: theme,
                                isSmall: true,
                                boolValue: isAvailable,
                                toggle: () async {
                                  final nextStatus = isAvailable
                                      ? ServiceStatus.unavailable
                                      : ServiceStatus.available;
                                  await returnServicesProvider()
                                      .updateServiceCatalogStatus(
                                    serviceUuid: service.uuid,
                                    shopId: shopI,
                                    status: nextStatus,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        if (service.description != null &&
                            service.description!.trim().isNotEmpty)
                          BottomInfoSection(
                            theme: theme,
                            text: 'Description',
                            mainText: cutLongText(service.description!, 28),
                          ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Can Set Custom Price?',
                          mainText:
                              service.setCustomPrice ? 'True' : 'False',
                        ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Multiple Prices',
                          mainText: service.useMultiplePrices
                              ? '${service.pricesList?.length ?? 0} Price(s)'
                              : 'Disabled',
                        ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Scheduling',
                          mainText:
                              service.enableScheduling ? 'Enabled' : 'Disabled',
                        ),
                        BottomInfoSection(
                          theme: theme,
                          text: 'Categories',
                          mainText: _formatCategories(context, service),
                        ),
                        Visibility(
                          visible: shop(context)?.manageDepartments == true,
                          child: BottomInfoSection(
                            theme: theme,
                            text: 'Department(s)',
                            mainText: _formatDepartments(context, service),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (service.useMultiplePrices &&
                      (service.pricesList?.isNotEmpty ?? false)) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Configured Selling Prices',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: service.pricesList!.map((p) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: p.isPrimary
                                    ? theme.lightModeColor.prColor300
                                        .withValues(alpha: 0.12)
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: p.isPrimary
                                      ? theme.lightModeColor.prColor300
                                      : Colors.grey.shade300,
                                ),
                              ),
                              child: Text(
                                '${formatMoneyBig(amount: p.priceValue, context: context)}${(p.name?.isNotEmpty ?? false) ? ' (${p.name})' : ''}${p.isPrimary ? ' • Primary' : ''}',
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b4.fontSize,
                                  fontWeight: p.isPrimary
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: p.isPrimary
                                      ? theme.lightModeColor.prColor300
                                      : Colors.grey.shade800,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                  if (service.allowedStatuses.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Configured Service Statuses',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: service.allowedStatuses.map((s) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: s.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: s.color.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                spacing: 6,
                                children: [
                                  CircleAvatar(
                                    backgroundColor: s.color,
                                    radius: 4,
                                  ),
                                  Text(
                                    s.label,
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.w600,
                                      color: s.color,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 8,
            children: [
              Expanded(
                child: EditButton(
                  text: 'Edit',
                  icon: Icons.edit_outlined,
                  color: theme.lightModeColor.prColor300,
                  theme: theme,
                  action: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AddServicePage(service: service),
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: EditButton(
                  text: 'Delete',
                  icon: Icons.delete_outline,
                  color: Colors.red,
                  theme: theme,
                  action: () {
                    final safeContext = context;
                    showDialog(
                      context: safeContext,
                      builder: (confirmDialog) {
                        return ConfirmationAlert(
                          theme: theme,
                          title: 'Delete Service?',
                          message:
                              'Are you sure you want to delete "${service.name}"?',
                          action: () async {
                            Navigator.of(confirmDialog).pop();
                            setState(() {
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
                  },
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
    final shopI = returnShopProvider().userShop()?.shopId ?? 0;
    final service = returnServicesProvider(context: context)
        .services
        .where((s) => s.uuid == widget.serviceUuid)
        .firstOrNull;

    if (service == null) {
      return Scaffold(
        appBar: appBar(context: context, title: 'Service Details'),
        body: returnCompProvider(context, listen: false)
            .showLoader(message: 'Loading...'),
      );
    }

    final isDesktop = screenWidth(context) >= tabletScreenSmall;

    if (!isDesktop) {
      return Stack(
        children: [
          Scaffold(
            appBar: appBar(context: context, title: 'Service Details'),
            body: SafeArea(
              child: _buildBody(context, theme, service, shopI),
            ),
          ),
          if (_isLoading)
            returnCompProvider(context, listen: false)
                .showLoader(message: 'Deleting Service...'),
        ],
      );
    }

    return Scaffold(
      body: Row(
        spacing: 15,
        children: [
          Container(
            width: screenWidth(context) < tabletScreenSmall
                ? 50
                : (screenWidth(context) > tabletScreenSmall &&
                        screenWidth(context) < tabletScreen + 100)
                    ? 100
                    : 230,
          ),
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 15),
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
                    ),
                    body: _buildBody(context, theme, service, shopI),
                  ),
                  if (_isLoading)
                    returnCompProvider(context, listen: false)
                        .showLoader(message: 'Deleting Service...'),
                ],
              ),
            ),
          ),
          Container(
            width: screenWidth(context) < tabletScreenSmall
                ? 50
                : (screenWidth(context) > tabletScreenSmall &&
                        screenWidth(context) < tabletScreen + 100)
                    ? 100
                    : 230,
          ),
        ],
      ),
    );
  }
}
