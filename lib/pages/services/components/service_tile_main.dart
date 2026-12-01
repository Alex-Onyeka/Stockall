import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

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
        service.useMultiplePrices &&
                (service.pricesList?.length ?? 0) > 1
            ? ' (+${service.pricesList!.length - 1})'
            : '';
    switch (config.method) {
      case ServicePricingMethod.fixed:
        return '${formatMoneyBig(amount: price, context: context)}$extraCount';
      case ServicePricingMethod.unitBased:
        final unit =
            (config.unitName?.isNotEmpty ?? false)
                ? config.unitName!
                : 'Unit';
        return '${formatMoneyBig(amount: price, context: context)} / $unit$extraCount';
      case ServicePricingMethod.custom:
        return price > 0
            ? '${formatMoneyBig(amount: price, context: context)}$extraCount'
            : 'Custom Price';
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusDef = service.serviceStatusDefinition;
    final subtitleParts = <String>[
      service.pricingConfig.method.label,
      if (service.enableScheduling) 'Schedulable',
    ];

    final deptLabel =
        service.effectiveDepartmentUuids.isEmpty
            ? null
            : returnDepartmentProvider().departments
                .where(
                  (d) =>
                      d.uuid ==
                      service.effectiveDepartmentUuids.first,
                )
                .firstOrNull
                ?.name;

    return Padding(
      padding: const EdgeInsets.all(5.0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          color: Colors.white,
          boxShadow: const [
            BoxShadow(
              color: Color.fromARGB(24, 158, 158, 158),
              blurRadius: 5,
            ),
          ],
        ),
        child: Material(
          borderRadius: BorderRadius.circular(5),
          elevation: 0,
          color: Colors.white,
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(5),
            onTap: action,
            onLongPress: longPress,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              child: Row(
                children: [
                  Visibility(
                    visible: isSelectService == true,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(1),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.grey.shade600,
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(
                              5,
                            ),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color:
                                  uuidList != null &&
                                          uuidList!
                                              .contains(
                                                service
                                                    .uuid,
                                              )
                                      ? theme
                                          .lightModeColor
                                          .prColor250
                                      : Colors.transparent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                    ),
                  ),
                  Container(
                    height: 50,
                    width: 30,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        5,
                      ),
                      color: Colors.grey.shade200,
                    ),
                    child: const Icon(
                      Icons.miscellaneous_services_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment
                                  .spaceBetween,
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,
                                children: [
                                  Text(
                                    service.name,
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .b2
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    subtitleParts.join(
                                      '  |  ',
                                    ),
                                    maxLines: 1,
                                    overflow:
                                        TextOverflow
                                            .ellipsis,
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
                                              .secColor200,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (deptLabel != null &&
                                shop(
                                      context,
                                    )?.manageDepartments ==
                                    true)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(
                                      horizontal: 5.0,
                                    ),
                                child: Text(
                                  cutLongText(
                                    deptLabel,
                                    10,
                                  ),
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                    color:
                                        theme
                                            .lightModeColor
                                            .secColor200,
                                  ),
                                ),
                              ),
                            Visibility(
                              visible:
                                  isSelectService != true,
                              child: Icon(
                                size: 18,
                                color: Colors.grey.shade400,
                                Icons
                                    .arrow_forward_ios_rounded,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment:
                              MainAxisAlignment
                                  .spaceBetween,
                          children: [
                            Text(
                              _formatPrice(context),
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b3
                                        .fontSize,
                                fontWeight: FontWeight.bold,
                                color:
                                    theme
                                        .lightModeColor
                                        .prColor300,
                              ),
                            ),
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                              decoration: BoxDecoration(
                                color: statusDef.color
                                    .withValues(
                                      alpha: 0.12,
                                    ),
                                border: Border.all(
                                  color: statusDef.color
                                      .withValues(
                                        alpha: 0.5,
                                      ),
                                ),
                                borderRadius:
                                    BorderRadius.circular(
                                      5,
                                    ),
                              ),
                              child: Text(
                                statusDef.label,
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.bold,
                                  color: statusDef.color,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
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
