import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/theme_provider.dart';

// "₦5,000", "₦5,000 per Hour", or "Price set at sale".
String servicePriceText(
  ServiceModel service,
  BuildContext context,
) {
  if (service.pricingMethodEnum == ServicePricingMethod.custom) {
    return 'Price set at sale';
  }
  final amount = formatMoneyMid(
    amount: service.effectivePrice,
    context: context,
  );
  if (service.pricingMethodEnum ==
      ServicePricingMethod.unitBased) {
    return '$amount per ${serviceUnitName(service)}';
  }
  return amount;
}

bool serviceIsAvailable(ServiceModel service) =>
    service.isActive;

// A service in the Add Item picker and the desktop item pane.
// Unavailable services are shown greyed out; tapping still calls
// [action], which says why it can't be added.
class ServiceTileCartSearch extends StatelessWidget {
  final ServiceModel service;
  final ThemeProvider theme;
  final Function() action;

  const ServiceTileCartSearch({
    super.key,
    required this.service,
    required this.theme,
    required this.action,
  });

  @override
  Widget build(BuildContext context) {
    final available = serviceIsAvailable(service);
    final textColor =
        available ? Colors.black : Colors.grey.shade500;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 3,
      ),
      child: Material(
        color:
            available ? Colors.grey.shade100 : Colors.grey.shade50,
        borderRadius: BorderRadius.circular(5),
        child: InkWell(
          key: ValueKey('serviceTile-${service.uuid}'),
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: action,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
            child: Row(
              spacing: 10,
              children: [
                Icon(
                  Icons.design_services_outlined,
                  size: 22,
                  color:
                      available
                          ? theme.lightModeColor.secColor200
                          : Colors.grey.shade400,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        service.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      Text(
                        servicePriceText(service, context),
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!available)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Unavailable',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
