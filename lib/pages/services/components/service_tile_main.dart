import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Polished service card modeled after Hotel's RoomTile.
class ServiceTileMain extends StatelessWidget {
  final Function() action;
  final ServiceModel service;
  final bool? isSelectService;
  final List<String>? uuidList;
  final Function()? longPress;
  final ThemeProvider theme;

  const ServiceTileMain({
    super.key,
    required this.theme,
    required this.service,
    required this.action,
    this.isSelectService,
    this.uuidList,
    this.longPress,
  });

  String _formatPrice(BuildContext context) {
    final config = service.pricingConfig;
    final price = service.effectivePrice;
    final extraCount =
        service.useMultiplePrices && (service.pricesList?.length ?? 0) > 1
            ? ' (+${service.pricesList!.length - 1})'
            : '';
    switch (config.method) {
      case ServicePricingMethod.fixed:
        return '${formatMoneyBig(amount: price, context: context)}$extraCount';
      case ServicePricingMethod.unitBased:
        final unit =
            (config.unitName?.isNotEmpty ?? false) ? config.unitName! : 'Unit';
        return '${formatMoneyBig(amount: price, context: context)} / $unit$extraCount';
      case ServicePricingMethod.custom:
        return price > 0
            ? '${formatMoneyBig(amount: price, context: context)}$extraCount'
            : 'Custom Price';
    }
  }

  String _categoriesText(BuildContext context) {
    final provider = returnServiceCategoriesProvider(context: context);
    final names =
        (service.categories ?? [])
            .map((uuid) => provider.categoryByUuid(uuid)?.name)
            .whereType<String>()
            .toList();
    return names.isEmpty ? 'Uncategorized' : names.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final primary = theme.lightModeColor.prColor300;
    final activeBorder = theme.lightModeColor.prColor250;
    final isSelected =
        uuidList != null && uuidList!.contains(service.uuid);
    final selectMode = isSelectService == true;

    final recordsProvider = returnServiceRecordsProvider(context: context);
    // The badge also changes with the attendants.
    returnServiceAttendantsProvider(context: context);
    final availability = recordsProvider.availabilityOf(service);
    final statusLabel = availability.label;

    final (accentColor, chipBg, chipText) = switch (availability.status) {
      ServiceLiveStatus.available => (
        primary,
        primary.withValues(alpha: 0.10),
        primary,
      ),
      ServiceLiveStatus.inUse => (
        Colors.green.shade600,
        Colors.green.shade50,
        Colors.green.shade800,
      ),
      ServiceLiveStatus.unavailable => (
        Colors.grey.shade400,
        Colors.grey.shade200,
        Colors.grey.shade700,
      ),
    };

    final deptLabel =
        service.effectiveDepartmentUuids.isEmpty
            ? null
            : returnDepartmentProvider().departments
                .where(
                  (d) => d.uuid == service.effectiveDepartmentUuids.first,
                )
                .firstOrNull
                ?.name;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color:
              isSelected
                  ? activeBorder.withValues(alpha: 0.06)
                  : Colors.white,
          border: Border.all(
            color: isSelected ? activeBorder : Colors.grey.shade200,
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(12),
            onTap: action,
            onLongPress: longPress,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Left status accent bar (matches RoomTile)
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Row(
                        children: [
                          if (selectMode) ...[
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    isSelected
                                        ? activeBorder
                                        : Colors.transparent,
                                border: Border.all(
                                  color:
                                      isSelected
                                          ? activeBorder
                                          : Colors.grey.shade500,
                                  width: 1.5,
                                ),
                              ),
                              child:
                                  isSelected
                                      ? const Icon(
                                        Icons.check,
                                        size: 13,
                                        color: Colors.white,
                                      )
                                      : null,
                            ),
                            const SizedBox(width: 10),
                          ],
                          // Polished gradient icon box (matches RoomTile)
                          Container(
                            height: 54,
                            width: 54,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  accentColor.withValues(alpha: 0.14),
                                  accentColor.withValues(alpha: 0.04),
                                ],
                              ),
                              border: Border.all(
                                color: accentColor.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Icon(
                              Icons.design_services_rounded,
                              size: 24,
                              color: accentColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            service.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b2
                                                      .fontSize,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.label_outline_rounded,
                                                size: 12,
                                                color:
                                                    theme
                                                        .lightModeColor
                                                        .secColor200,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  _categoriesText(context),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme
                                                            .mobileTexts
                                                            .b4
                                                            .fontSize,
                                                    fontWeight: FontWeight.w500,
                                                    color:
                                                        theme
                                                            .lightModeColor
                                                            .secColor200,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (availability.ongoingCount > 0)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.orange.shade50,
                                          borderRadius:
                                              BorderRadius.circular(20),
                                          border: Border.all(
                                            color: Colors.orange.shade300,
                                          ),
                                        ),
                                        child: Text(
                                          '${availability.ongoingCount} ongoing',
                                          style: TextStyle(
                                            fontSize:
                                                theme.mobileTexts.b4.fontSize,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.orange.shade800,
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: chipBg,
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          border: Border.all(
                                            color: accentColor.withValues(
                                              alpha: 0.35,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          statusLabel,
                                          style: TextStyle(
                                            fontSize:
                                                theme.mobileTexts.b4.fontSize,
                                            fontWeight: FontWeight.w600,
                                            color: chipText,
                                          ),
                                        ),
                                      ),
                                    if (!selectMode) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: Colors.grey.shade400,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Divider(
                                  height: 1,
                                  color: Colors.grey.shade100,
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Text(
                                      _formatPrice(context),
                                      style: TextStyle(
                                        fontSize:
                                            theme.mobileTexts.b3.fontSize,
                                        fontWeight: FontWeight.bold,
                                        color: primary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        service.pricingConfig.method.label,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                    ),
                                    if (deptLabel != null) ...[
                                      const Spacer(),
                                      Flexible(
                                        child: Text(
                                          deptLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize:
                                                theme.mobileTexts.b4.fontSize,
                                            color: Colors.grey.shade600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
