import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/pin_code_widget/my_pin_code_widget.dart';
import 'package:stockall/constants/app_version_compare.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/sell_service/service_tile_cart_search.dart';

const String serviceUnavailableTitle = 'Service Unavailable';
const String serviceUnavailableMessage =
    'This service is set to Unavailable, so it can\'t be added to a '
    'cart. Make it available on its details page first.';
const String serviceUpdateTitle = 'Update Stockall';
const String serviceUpdateMessage =
    'Update Stockall to sell services. This device runs an older '
    'version than the one published. Update the app, then try '
    'again.';

// Why [service] can't be added to the cart now, or null.
// [appIsOlder] is appIsOlderThanPublished for this device.
String? serviceAddBlockedReason({
  required ServiceModel service,
  required bool appIsOlder,
}) {
  if (!serviceIsAvailable(service)) {
    return serviceUnavailableMessage;
  }
  if (appIsOlder) {
    return serviceUpdateMessage;
  }
  return null;
}

// Tapping a service in the picker or the desktop pane. Unavailable
// services and outdated devices get a message; otherwise the sale
// dialog opens and the line goes straight to the current cart
// ("Add List" holds items only).
Future<void> addServiceToCartFromList({
  required BuildContext context,
  required ServiceModel service,
  Function()? onAdded,
}) async {
  final theme = returnTheme(context, listen: false);
  final blocked = serviceAddBlockedReason(
    service: service,
    appIsOlder: appIsOlderThanPublished(context),
  );
  if (blocked != null) {
    await showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: theme,
            title:
                blocked == serviceUnavailableMessage
                    ? serviceUnavailableTitle
                    : serviceUpdateTitle,
            message: blocked,
          ),
    );
    return;
  }
  final added = await showDialog<bool>(
    context: context,
    builder: (_) => ServiceSaleDialog(service: service),
  );
  if (added == true) onAdded?.call();
}

// Tapping a service line in the cart: edit it in the sale dialog.
Future<void> editServiceLine({
  required BuildContext context,
  required TempCartItem line,
}) async {
  await showDialog<bool>(
    context: context,
    builder:
        (_) => ServiceSaleDialog(
          service: findService(line.serviceUuid),
          editLine: line,
        ),
  );
}

// Sells a service: price choice, quantity (whole for a fixed
// price, decimals in the unit for unit-based), custom price when
// allowed, discount, and the live total. No stock, wastage,
// dimensions or pack units.
class ServiceSaleDialog extends StatefulWidget {
  // The live service; null when editing a line whose service was
  // deleted (the line's own snapshot is used).
  final ServiceModel? service;
  final TempCartItem? editLine;

  const ServiceSaleDialog({
    super.key,
    required this.service,
    this.editLine,
  }) : assert(service != null || editLine != null);

  @override
  State<ServiceSaleDialog> createState() =>
      _ServiceSaleDialogState();
}

class _ServiceSaleDialogState extends State<ServiceSaleDialog> {
  late final TempCartItem base;
  late final bool isUnitBased;
  late final bool allowsCustomPrice;
  late final bool requiresCustomPrice;
  late final bool allowsDiscount;
  late final String unitName;

  final quantityController = TextEditingController();
  final customPriceController = TextEditingController();
  final discountController = TextEditingController();
  String? priceUuid;
  bool isPercentDiscount = true;
  String? error;
  bool isSaving = false;

  bool get isEdit => widget.editLine != null;

  @override
  void initState() {
    super.initState();
    final service = widget.service;
    final line = widget.editLine;
    base =
        line?.copyWith() ??
        serviceCartLine(service: service!, quantity: 1);
    unitName = base.getPrimaryUnit().name;
    isUnitBased =
        service != null
            ? service.pricingMethodEnum ==
                ServicePricingMethod.unitBased
            : unitName != 'Service';
    requiresCustomPrice =
        service?.pricingMethodEnum == ServicePricingMethod.custom;
    allowsCustomPrice =
        service != null
            ? serviceAllowsCustomPrice(service)
            : base.item.setCustomPrice;
    allowsDiscount = service?.allowDiscount ?? true;
    priceUuid = base.priceUuid;
    quantityController.text = formatDimension(base.quantity);
    if (base.customPrice != null) {
      customPriceController.text = formatDimension(
        base.customPrice!,
      );
    }
    if (base.fixedDiscount != null) {
      isPercentDiscount = false;
      discountController.text = formatDimension(
        base.fixedDiscount!,
      );
    } else if (base.discount != null) {
      discountController.text = formatDimension(base.discount!);
    }
  }

  @override
  void dispose() {
    quantityController.dispose();
    customPriceController.dispose();
    discountController.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController controller) {
    final text = controller.text.replaceAll(',', '').trim();
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  List<ProductPricesClass> get prices =>
      base.item.pricesList ?? const [];

  // The line as it would be added now.
  TempCartItem currentLine() {
    final discountValue =
        allowsDiscount ? _parse(discountController) : null;
    final customPrice =
        allowsCustomPrice ? _parse(customPriceController) : null;
    return TempCartItem(
      item: base.item,
      itemUuid: base.itemUuid,
      serviceUuid: base.serviceUuid,
      quantity: _parse(quantityController) ?? 0,
      discount: isPercentDiscount ? discountValue : null,
      fixedDiscount: isPercentDiscount ? null : discountValue,
      customPrice: customPrice,
      setCustomPrice: customPrice != null,
      addToStock: false,
      setTotalPrice: false,
      useWholeSalePrice: false,
      useGroupQuantity: false,
      qttyPerGroup: null,
      isVoid: false,
      uuid: base.uuid,
      unitUuid: base.unitUuid,
      priceUuid: priceUuid,
      widthDimension: null,
      heightDimension: null,
      quantityType: 1,
      manageSalesWastage: null,
      isPercentageWastage: null,
      wastageAmount: null,
    );
  }

  String? validate(TempCartItem line) {
    final quantity = _parse(quantityController);
    if (quantity == null || quantity <= 0) {
      return 'Enter a quantity greater than 0.';
    }
    if (!isUnitBased && quantity != quantity.roundToDouble()) {
      return 'Enter a whole number of services.';
    }
    if (requiresCustomPrice && line.customPrice == null) {
      return 'Enter the price for this sale.';
    }
    if (line.customPrice != null && line.customPrice! < 0) {
      return 'The price can\'t be negative.';
    }
    final discountValue = _parse(discountController);
    if (discountValue != null) {
      if (discountValue < 0) {
        return 'The discount can\'t be negative.';
      }
      if (isPercentDiscount && discountValue > 100) {
        return 'A percentage discount can\'t be more than 100.';
      }
      if (!isPercentDiscount &&
          discountValue > line.totalCost() + 1e-9) {
        return 'The discount can\'t be more than the line total.';
      }
    }
    return null;
  }

  Future<void> save() async {
    final line = currentLine();
    final problem = validate(line);
    if (problem != null) {
      setState(() => error = problem);
      return;
    }
    setState(() {
      error = null;
      isSaving = true;
    });
    final sales = returnSalesProvider();
    String result;
    if (isEdit) {
      final existing =
          sales
              .currentCart()
              .getCartItems()
              .where((item) => item.uuid == base.uuid)
              .firstOrNull;
      if (existing == null) {
        setState(() => isSaving = false);
        if (mounted) Navigator.of(context).pop(false);
        return;
      }
      // As the item dialog: lowering a tracked cart needs the PIN.
      if (returnShopProvider().userShop()?.trackCart == true &&
          line.quantity < existing.quantity) {
        final ok = await pinCodeAction(
          context: context,
          isMain: false,
        );
        if (!ok) {
          if (mounted) setState(() => isSaving = false);
          return;
        }
      }
      result = await sales.replaceCartItem(
        existingLine: existing,
        newItem: line,
        isCustomEdit: false,
      );
    } else {
      if (!mounted) return;
      result = await sales.addItemToCart(
        context: context,
        newItem: line,
        isCustomEdit: false,
      );
    }
    if (!mounted) return;
    setState(() => isSaving = false);
    if (result.isNotEmpty &&
        result != 'Quantity Limit Exceeded') {
      Navigator.of(context).pop(true);
    }
  }

  Widget numberField({
    required Key key,
    required TextEditingController controller,
    required String label,
    String? hint,
    bool decimals = true,
  }) {
    final theme = returnTheme(context, listen: false);
    return TextField(
      key: key,
      controller: controller,
      keyboardType: TextInputType.numberWithOptions(
        decimal: decimals,
      ),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          RegExp(decimals ? r'[0-9.,]' : r'[0-9,]'),
        ),
      ],
      onChanged: (_) => setState(() => error = null),
      style: TextStyle(fontSize: theme.mobileTexts.b2.fontSize),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final line = currentLine();
    final total = line.revenue();
    final maxWidth =
        screenWidth(context) < mobileScreen ? double.infinity : 460.0;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 20,
      ),
      backgroundColor: Colors.white,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 2,
        children: [
          Text(
            isEdit ? 'Edit Service' : 'Add Service to Cart',
            style: TextStyle(
              fontSize: theme.mobileTexts.b1.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            base.item.name,
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              if (prices.length > 1)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    Text(
                      'Price',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children:
                          prices.map((price) {
                            return ChoiceChip(
                              key: ValueKey(
                                'servicePrice-${price.uuid}',
                              ),
                              selected: price.uuid == priceUuid,
                              label: Text(
                                '${price.name}: ${formatMoneyMid(amount: price.priceValue, context: context)}',
                              ),
                              onSelected:
                                  (_) => setState(() {
                                    priceUuid = price.uuid;
                                    error = null;
                                  }),
                            );
                          }).toList(),
                    ),
                  ],
                ),
              numberField(
                key: const ValueKey('serviceQuantityField'),
                controller: quantityController,
                decimals: isUnitBased,
                label:
                    isUnitBased
                        ? 'Quantity ($unitName)'
                        : 'Quantity',
                hint: isUnitBased ? 'e.g. 2.5' : '1',
              ),
              if (allowsCustomPrice)
                numberField(
                  key: const ValueKey('serviceCustomPriceField'),
                  controller: customPriceController,
                  label:
                      requiresCustomPrice
                          ? (isUnitBased
                              ? 'Price per $unitName'
                              : 'Price')
                          : (isUnitBased
                              ? 'Custom price per $unitName (optional)'
                              : 'Custom price (optional)'),
                ),
              if (allowsDiscount)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [
                    // Wraps on a narrow dialog.
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          key: const ValueKey(
                            'serviceDiscountPercent',
                          ),
                          selected: isPercentDiscount,
                          label: const Text('Discount %'),
                          onSelected:
                              (_) => setState(() {
                                isPercentDiscount = true;
                                error = null;
                              }),
                        ),
                        ChoiceChip(
                          key: const ValueKey(
                            'serviceDiscountAmount',
                          ),
                          selected: !isPercentDiscount,
                          label: const Text('Discount amount'),
                          onSelected:
                              (_) => setState(() {
                                isPercentDiscount = false;
                                error = null;
                              }),
                        ),
                      ],
                    ),
                    numberField(
                      key: const ValueKey('serviceDiscountField'),
                      controller: discountController,
                      label:
                          isPercentDiscount
                              ? 'Discount (%) (optional)'
                              : 'Discount amount (optional)',
                    ),
                  ],
                ),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      formatMoneyMid(amount: total, context: context),
                      key: const ValueKey('serviceLineTotal'),
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              if (error != null)
                Text(
                  error!,
                  key: const ValueKey('serviceSaleError'),
                  style: TextStyle(
                    color: Colors.red.shade700,
                    fontSize: theme.mobileTexts.b3.fontSize,
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              isSaving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        SizedBox(
          width: 160,
          child: MainButtonP(
            key: const ValueKey('serviceSaleSave'),
            themeProvider: theme,
            text: isEdit ? 'Save' : 'Add To Cart',
            action: isSaving ? null : save,
          ),
        ),
      ],
    );
  }
}
