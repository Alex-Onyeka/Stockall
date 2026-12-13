import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_appointments.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_line_status.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/small_button_main.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/components/on_screen_keyboard_pin.dart/on_screen_keyboard_pin.dart';
import 'package:stockall/components/pin_code_widget/my_pin_code_widget.dart';
import 'package:stockall/constants/app_version_compare.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/sales_auth.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/customers/customers_list/customer_list.dart';
import 'package:stockall/pages/products/product_details/platforms/components/price_selection_widget.dart';
import 'package:stockall/pages/services/components/appointment_time_fields.dart';
import 'package:stockall/pages/services/components/service_staff_picker.dart';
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
// dimensions or pack units. Laid out as the item dialog
// (selectProductSales): fields on the left and, on screens wider
// than tabletScreenSmall, the on-screen keypad on the right, typing
// into the field last tapped.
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
  final quantityNode = FocusNode();
  String? priceUuid;
  bool isPercentDiscount = true;
  // Set Custom Price is on (always, when the service needs a price
  // per sale).
  late bool customPriceOn;
  bool isSaving = false;

  // The line's time and who does it. Both optional.
  late final AppointmentTime appointment;
  ServiceStaffAssignment? staff;
  // For the clash note: those on the device, then those other devices
  // booked for the chosen day, once they load.
  late List<Appointment> knownAppointments =
      returnServicesProvider().appointments();
  DateTime? checkedDay;

  Future<void> checkDay() async {
    final day = appointment.date;
    if (day == null || day == checkedDay) return;
    checkedDay = day;
    final services = returnServicesProvider();
    await services.loadAppointments(from: day, to: day);
    if (!mounted) return;
    setState(() => knownAppointments = services.appointments());
  }

  // The field the keypad types into.
  _KeypadTarget keypadTarget = _KeypadTarget.quantity;
  // The keypad's first digit replaces the field's text, as in the
  // item dialog; later digits are added to it.
  bool keypadTyping = false;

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
    appointment = AppointmentTime.of(base.scheduledStart, base.scheduledEnd);
    staff = base.assignedStaff;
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
    customPriceOn =
        allowsCustomPrice &&
        (requiresCustomPrice || base.customPrice != null);
  }

  @override
  void dispose() {
    quantityController.dispose();
    customPriceController.dispose();
    discountController.dispose();
    quantityNode.dispose();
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
        customPriceOn ? _parse(customPriceController) : null;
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
      scheduledStart: appointment.start,
      scheduledEnd: appointment.end,
      assignedStaffType: staff?.staffType.value,
      assignedStaffId: staff?.effectiveId,
      assignedStaffName: staff?.staffName,
    );
  }

  // The appointment fields show for a service that uses scheduling,
  // and on a line that has a time already.
  bool get showsAppointment =>
      widget.service?.enableScheduling == true || base.isAppointment;

  // Moving a saved appointment through Edit needs the permission, as
  // rescheduling it does.
  bool get canChangeTime =>
      !base.isAppointment ||
      !returnSalesProvider().currentCart().isReceiptEdit ||
      userCanManageAppointments();

  bool get canChangeStaff => userCanAssignServiceStaff();

  // Paying on arrival is an order: said on a sale's cart when this
  // user can switch it to one. A booking's cart is never an order.
  bool get showsOrderHint {
    final cart = returnSalesProvider().currentCart();
    return appointment.start != null &&
        cart.cartItemTypeIndex == 1 &&
        !cart.isReceiptEdit &&
        cart.bookingUuid == null &&
        authorization(authorized: Authorizations().manageOrders);
  }

  // Who else the chosen person is down for at this time, or null.
  String? clashNote(TempCartItem line) {
    if (!line.isAppointment || line.assignedStaff == null) return null;
    final name = line.assignedStaffName ?? 'This person';
    final saved = clashingAppointments(
      line,
      knownAppointments,
      exceptLineUuid: line.uuid,
    ).firstOrNull;
    if (saved != null) {
      return appointmentClashText(line.assignedStaffName, saved);
    }
    final inCart =
        returnSalesProvider()
            .currentCart()
            .getCartItems()
            .where(
              (other) =>
                  other.uuid != line.uuid && appointmentsClash(line, other),
            )
            .firstOrNull;
    return inCart == null
        ? null
        : '$name already has ${inCart.item.name} at '
            '${appointmentTimeText(inCart.scheduledStart!)} in this cart.';
  }

  Future<void> pickStaff() async {
    final picked = await showServiceStaffPicker(
      context: context,
      current: staff,
    );
    if (picked == null || !mounted) return;
    setState(() => staff = picked.staff);
  }

  // An appointment usually has a customer. Asks for one when the cart
  // has none; it can go on without.
  Future<void> askForCustomer() async {
    final cart = returnSalesProvider().currentCart();
    if (cart.selectedCustomer != null ||
        (cart.selectedCustomerName ?? '').trim().isNotEmpty ||
        cart.bookingUuid != null ||
        !SalesAuthAction().addCustomerToSaleAction(context: context)) {
      return;
    }
    final choose = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => ConfirmationAlert(
            key: const ValueKey('appointmentCustomerPrompt'),
            theme: returnTheme(context, listen: false),
            title: 'Add a Customer?',
            message:
                'This appointment has no customer. Add one so you know '
                'who is coming.',
            actionButtonText: 'Select Customer',
            cancelButtonText: 'Continue Without',
            action: () => Navigator.of(dialogContext).pop(true),
          ),
    );
    if (choose != true || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CustomerList(isSales: true)),
    );
  }

  // What stops [line] being saved, titled as the item dialog's
  // alerts are, or null.
  ({String title, String message})? validate(TempCartItem line) {
    const quantityTitle = 'Invalid Quantity';
    const priceTitle = 'Custom Price Not Set';
    const discountTitle = 'Invalid Discount';
    final quantity = _parse(quantityController);
    if (quantity == null || quantity <= 0) {
      return (
        title: quantityTitle,
        message: 'Enter a quantity greater than 0.',
      );
    }
    if (!isUnitBased && quantity != quantity.roundToDouble()) {
      return (
        title: quantityTitle,
        message: 'Enter a whole number of services.',
      );
    }
    if (requiresCustomPrice && line.customPrice == null) {
      return (title: priceTitle, message: 'Enter the price for this sale.');
    }
    if (customPriceOn && line.customPrice == null) {
      return (
        title: priceTitle,
        message:
            'Enter the custom price, or tap Cancel Custom Price to '
            'use the service\'s price.',
      );
    }
    if (line.customPrice != null && line.customPrice! < 0) {
      return (
        title: 'Invalid Price',
        message: 'The price can\'t be negative.',
      );
    }
    if (appointment.isUnfinished) {
      return (
        title: 'Appointment Not Complete',
        message:
            appointment.date == null
                ? 'Choose the date too, or tap Clear for no appointment.'
                : 'Choose the time too, or tap Clear for no appointment.',
      );
    }
    final discountValue = _parse(discountController);
    if (discountValue != null) {
      if (discountValue < 0) {
        return (
          title: discountTitle,
          message: 'The discount can\'t be negative.',
        );
      }
      if (isPercentDiscount && discountValue > 100) {
        return (
          title: discountTitle,
          message: 'A percentage discount can\'t be more than 100.',
        );
      }
      if (!isPercentDiscount &&
          discountValue > line.totalCost() + 1e-9) {
        return (
          title: discountTitle,
          message: 'The discount can\'t be more than the line total.',
        );
      }
    }
    return null;
  }

  Future<void> save() async {
    final line = currentLine();
    final problem = validate(line);
    if (problem != null) {
      await showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              key: const ValueKey('serviceSaleError'),
              theme: returnTheme(context, listen: false),
              title: problem.title,
              message: problem.message,
            ),
      );
      return;
    }
    setState(() => isSaving = true);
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
      if (line.isAppointment && !base.isAppointment) {
        await askForCustomer();
        if (!mounted) return;
      }
      Navigator.of(context).pop(true);
    }
  }

  TextEditingController keypadController() {
    switch (keypadTarget) {
      case _KeypadTarget.customPrice:
        return customPriceController;
      case _KeypadTarget.discount:
        return discountController;
      case _KeypadTarget.quantity:
        return quantityController;
    }
  }

  // Tapping a field points the keypad at it.
  void target(_KeypadTarget field) {
    setState(() {
      keypadTarget = field;
      keypadTyping = false;
    });
  }

  // The keypad: digits, '.' and '00' (backspace), as the item
  // dialog's keypad sends them.
  void onKeypad(String value) {
    // A field that is hidden now can't be typed into.
    if ((keypadTarget == _KeypadTarget.customPrice && !customPriceOn) ||
        (keypadTarget == _KeypadTarget.discount && !allowsDiscount)) {
      keypadTarget = _KeypadTarget.quantity;
    }
    final controller = keypadController();
    var text = controller.text.replaceAll(',', '');
    if (value == '00') {
      if (text.isNotEmpty) text = text.substring(0, text.length - 1);
    } else if (value == '.') {
      // Whole services take no decimal point.
      final wholeOnly =
          keypadTarget == _KeypadTarget.quantity && !isUnitBased;
      if (wholeOnly) return;
      if (!keypadTyping) {
        text = '0.';
      } else if (!text.contains('.')) {
        text = text.isEmpty ? '0.' : '$text.';
      }
    } else {
      text = keypadTyping ? '$text$value' : value;
    }
    keypadTyping = true;
    controller.text = text;
    setState(() {});
  }

  void step(double by) {
    final next = (_parse(quantityController) ?? 0) + by;
    if (next < 0) return;
    setState(() {
      quantityController.text = formatDimension(next);
      keypadTyping = false;
    });
  }

  void toggleCustomPrice() {
    setState(() {
      customPriceOn = !customPriceOn;
      customPriceController.clear();
      keypadTarget =
          customPriceOn
              ? _KeypadTarget.customPrice
              : _KeypadTarget.quantity;
      keypadTyping = false;
    });
  }

  Widget stepButton({
    required Key key,
    required IconData icon,
    required Function() onTap,
  }) {
    return Ink(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        color: Colors.grey.shade100,
      ),
      child: InkWell(
        key: key,
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(5),
        onTap: onTap,
        child: SizedBox(height: 30, width: 50, child: Icon(icon)),
      ),
    );
  }

  Widget sectionTitle(String text) {
    final theme = returnTheme(context, listen: false);
    return Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b3.fontSize,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  // The appointment time and who does the service.
  Widget detailsFields(TempCartItem line) {
    final theme = returnTheme(context, listen: false);
    final clash = clashNote(line);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        if (showsAppointment) ...[
          sectionTitle('Appointment (Optional)'),
          if (canChangeTime)
            AppointmentTimeFields(
              value: appointment,
              theme: theme,
              onChanged: () {
                setState(() {});
                checkDay();
              },
            )
          else
            ServiceChoiceBox(
              key: const ValueKey('appointmentReadOnly'),
              theme: theme,
              icon: Icons.calendar_month_outlined,
              text: appointmentTimeText(base.scheduledStart!),
              isEmpty: false,
              onTap: null,
            ),
          if (showsOrderHint)
            Text(
              'Paying on arrival? Save this cart as an Order.',
              key: const ValueKey('appointmentOrderHint'),
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade700,
              ),
            ),
        ],
        if (canChangeStaff || staff != null) ...[
          const SizedBox(height: 2),
          sectionTitle('Staff (Optional)'),
          ServiceChoiceBox(
            key: const ValueKey('serviceStaffField'),
            theme: theme,
            icon: Icons.person_outline,
            text: staff == null ? 'Unassigned' : (staff!.staffName ?? 'Staff'),
            isEmpty: staff == null,
            onTap: canChangeStaff ? pickStaff : null,
          ),
        ],
        if (clash != null)
          ServiceNote(
            key: const ValueKey('appointmentClashNote'),
            theme: theme,
            icon: Icons.warning_amber_rounded,
            text: clash,
          ),
      ],
    );
  }

  Widget totalRow({
    required String label,
    required String value,
    Key? valueKey,
  }) {
    final theme = returnTheme(context, listen: false);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
        ),
        Text(
          value,
          key: valueKey,
          style: TextStyle(
            fontSize: theme.mobileTexts.b3.fontSize,
            fontWeight: theme.mobileTexts.b2.fontWeightBold,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final line = currentLine();
    final total = line.revenue();
    final wide = screenWidth(context) > tabletScreenSmall;
    final quantity = _parse(quantityController) ?? 0;
    // As the item dialog: choosing among prices needs Select Multiple
    // Price During Sales. Without it the menu is hidden and the line
    // keeps its price (the primary price for a new line).
    final canChoosePrice = authorization(
      authorized: Authorizations().selectMultiplePriceDuringSales,
    );
    final quantityText =
        '${formatLargeNumberDouble(quantity)}'
        '${isUnitBased ? ' $unitName' : ''}';

    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (prices.length > 1 && canChoosePrice)
          KeyedSubtree(
            key: const ValueKey('servicePriceSelection'),
            child: PriceSelectionWidget(
              priceList: prices,
              conversion: 1,
              theme: theme,
              priceUuid:
                  prices.any((price) => price.uuid == priceUuid)
                      ? priceUuid
                      : (prices
                              .where((price) => price.isPrimary)
                              .firstOrNull ??
                          prices.first)
                          .uuid,
              setPriceUuid:
                  (uuid) => setState(() {
                    if (uuid != null) priceUuid = uuid;
                  }),
            ),
          ),
        EditCartTextField(
          key: const ValueKey('serviceQuantityField'),
          focusNode: quantityNode,
          autoFocus: wide,
          onTap: () => target(_KeypadTarget.quantity),
          onChanged: (_) => setState(() => keypadTyping = true),
          title:
              isUnitBased
                  ? 'Enter Quantity ($unitName)'
                  : 'Enter Quantity',
          hint: isUnitBased ? 'e.g. 2.5' : 'Quantity',
          controller: quantityController,
          theme: theme,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 15,
          children: [
            stepButton(
              key: const ValueKey('serviceQuantityMinus'),
              icon: Icons.remove,
              onTap: () => step(-1),
            ),
            Text(
              formatLargeNumberDouble(quantity),
              style: TextStyle(
                fontSize: theme.mobileTexts.h4.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            stepButton(
              key: const ValueKey('serviceQuantityPlus'),
              icon: Icons.add,
              onTap: () => step(1),
            ),
          ],
        ),
        if (customPriceOn) ...[
          const SizedBox(height: 20),
          MoneyTextfield(
            key: const ValueKey('serviceCustomPriceField'),
            autoFocus: false,
            onTap: () => target(_KeypadTarget.customPrice),
            onChanged: (_) => setState(() => keypadTyping = true),
            title:
                isUnitBased
                    ? 'Price per $unitName'
                    : 'Individual Price',
            hint: 'Enter Price',
            controller: customPriceController,
            theme: theme,
          ),
        ],
        if (allowsCustomPrice && !requiresCustomPrice) ...[
          const SizedBox(height: 10),
          Center(
            child: InkWell(
              key: const ValueKey('serviceCustomPriceToggle'),
              mouseCursor: SystemMouseCursors.click,
              onTap: toggleCustomPrice,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 5,
                  horizontal: 10,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    Text(
                      customPriceOn
                          ? 'Cancel Custom Price'
                          : 'Set Custom Price',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Icon(
                      customPriceOn ? Icons.clear : Icons.edit_outlined,
                      size: 20,
                      color: theme.lightModeColor.secColor200,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (allowsDiscount) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: DiscountSelectionTab(
                  key: const ValueKey('serviceDiscountPercent'),
                  genNum: isPercentDiscount ? 0 : 1,
                  myNum: 0,
                  title: 'Discount %',
                  theme: theme,
                  action: () => setState(() => isPercentDiscount = true),
                ),
              ),
              Expanded(
                child: DiscountSelectionTab(
                  key: const ValueKey('serviceDiscountAmount'),
                  genNum: isPercentDiscount ? 0 : 1,
                  myNum: 1,
                  title: 'Discount Amount',
                  theme: theme,
                  action: () => setState(() => isPercentDiscount = false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          EditCartTextField(
            key: const ValueKey('serviceDiscountField'),
            autoFocus: false,
            discount: isPercentDiscount,
            showTitle: false,
            onTap: () => target(_KeypadTarget.discount),
            onChanged: (_) => setState(() => keypadTyping = true),
            title: '',
            hint:
                isPercentDiscount
                    ? 'Enter Discount Percent (optional)'
                    : 'Enter Discount Amount (optional)',
            controller: discountController,
            theme: theme,
          ),
        ],
        if (showsAppointment || canChangeStaff || staff != null) ...[
          const SizedBox(height: 20),
          detailsFields(line),
        ],
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Colors.grey.shade100,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 10,
          ),
          child: Column(
            children: [
              totalRow(label: 'Total Quantity:', value: quantityText),
              const Divider(height: 5),
              totalRow(
                label: 'Total Price',
                value: formatMoneyMid(amount: total, context: context),
                valueKey: const ValueKey('serviceLineTotal'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 5,
          children: [
            MaterialButton(
              key: const ValueKey('serviceSaleCancel'),
              mouseCursor: SystemMouseCursors.click,
              onPressed:
                  isSaving ? null : () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            SmallButtonMain(
              key: const ValueKey('serviceSaleSave'),
              theme: theme,
              action: isSaving ? null : save,
              buttonText: isEdit ? 'Save' : 'Add To Cart',
            ),
          ],
        ),
      ],
    );

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 15),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 20,
      ),
      backgroundColor: Colors.white,
      title: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Enter Service Sales',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: theme.mobileTexts.h4.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            base.item.name,
            key: const ValueKey('serviceSaleName'),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 10),
          Divider(color: Colors.grey.shade300),
        ],
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: screenWidth(context) * (wide ? 0.7 : 0.85),
          child: Row(
            children: [
              Expanded(child: fields),
              if (wide)
                Expanded(
                  child: Row(
                    children: [
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 15),
                        color: Colors.grey.shade400,
                        width: 1,
                        height: 400,
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: Colors.white,
                          ),
                          child: OnScreenKeyboardPin(
                            key: const ValueKey('serviceSaleKeypad'),
                            action: onKeypad,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _KeypadTarget { quantity, customPrice, discount }
