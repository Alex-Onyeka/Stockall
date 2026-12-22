import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/payment_type_button.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/classes/cart_pin_settings/cart_pin_settings.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/cart_sections.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Opens the Add Items dialog for a [ServiceRecord], mirroring Hotel's
/// [showBookingOrderDialog]. Supports:
/// - **Pay Now** (`cartItemTypeIndex = 1`): Real Sale receipt linked to the record
/// - **Add to Record** (`cartItemTypeIndex = 2`): Invoice added to the record's bill
Future<CheckoutResponse?> showServiceRecordOrderDialog({
  required BuildContext context,
  required ServiceRecord record,
}) async {
  final sales = returnSalesProvider();
  await sales.startServiceRecordCart(
    serviceRecordUuid: record.uuid,
    customerUuid: record.customerUuid,
    customerName: record.customerName,
  );
  if (!context.mounted) {
    sales.endServiceRecordCart();
    return null;
  }
  final res = await showDialog<CheckoutResponse>(
    context: context,
    barrierDismissible: false,
    builder:
        (_) => ServiceRecordOrderDialog(record: record),
  );
  sales.endServiceRecordCart();
  return res;
}

class ServiceRecordOrderDialog extends StatefulWidget {
  final ServiceRecord record;

  const ServiceRecordOrderDialog({
    super.key,
    required this.record,
  });

  @override
  State<ServiceRecordOrderDialog> createState() =>
      _ServiceRecordOrderDialogState();
}

class _ServiceRecordOrderDialogState
    extends State<ServiceRecordOrderDialog> {
  final searchController = TextEditingController();
  final priceController = TextEditingController();
  final quantityController = TextEditingController();
  final discountPercentController = TextEditingController();
  final cashController = TextEditingController();
  final bankController = TextEditingController();
  final accountController = TextEditingController();
  final qttyNode = FocusNode();
  final priceNode = FocusNode();

  bool isPaying = false;
  bool isBusy = false;

  ServiceRecord get record => widget.record;

  String get _customerLabel =>
      record.customerName?.isNotEmpty == true
          ? record.customerName!
          : 'Walk-in Customer';

  @override
  void dispose() {
    searchController.dispose();
    priceController.dispose();
    quantityController.dispose();
    discountPercentController.dispose();
    cashController.dispose();
    bankController.dispose();
    accountController.dispose();
    qttyNode.dispose();
    priceNode.dispose();
    super.dispose();
  }

  bool _isOwnCart(SalesProvider sales) =>
      sales.isServiceRecordCartActive &&
      sales.activeServiceRecordUuid == record.uuid;

  void _info(
    ThemeProvider theme,
    String title,
    String message,
  ) {
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: theme,
            title: title,
            message: message,
          ),
    );
  }

  Future<bool> _confirm(
    ThemeProvider theme,
    String title,
    String message,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (confirmCtx) => ConfirmationAlert(
            theme: theme,
            title: title,
            message: message,
            action:
                () => Navigator.of(confirmCtx).pop(true),
          ),
    );
    return ok == true;
  }

  void _addItem() {
    showGeneralDialog(
      context: context,
      pageBuilder:
          (panelContext, animation, secondaryAnimation) =>
              CustomBottomPanel(
                searchController: searchController,
                servicesOnly: false,
                close: () {
                  Navigator.of(panelContext).pop();
                  searchController.clear();
                },
              ),
    );
  }

  void _editItem(ThemeProvider theme, TempCartItem item) {
    final exists = returnData().productList().any(
      (p) => p.uuid == (item.itemUuid ?? item.item.uuid),
    );
    if (!exists) {
      _info(
        theme,
        'Item Not Found',
        'This item is no longer in your items, so it can\'t be edited here. Remove it instead.',
      );
      return;
    }
    selectProductSales(
      useTempCart: false,
      priceNode: priceNode,
      isEdit: true,
      theme: theme,
      closeAction: () {},
      priceController: priceController,
      qttyNode: qttyNode,
      quantityController: quantityController,
      searchController: searchController,
      context: context,
      cartItemTemp: item.copyWith(),
    );
  }

  void _removeItem(ThemeProvider theme, TempCartItem item) {
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          message:
              'You want to remove an item from the list. Are you sure you want to proceed?',
          title: 'Remove Item?',
          action: () async {
            final res =
                await verifyCartPinActionWithComment(
                  activity: CartPinActivity.deleteItem,
                  context: context,
                );
            if (!res.verified || !confirmContext.mounted)
              return;
            if (confirmContext.mounted)
              Navigator.of(confirmContext).pop();
            if (mounted) {
              returnSalesProvider().removeItemFromCart(
                item,
                context,
                voidReason: res.comment,
              );
            }
          },
        );
      },
    );
  }

  Future<void> _clear(ThemeProvider theme) async {
    final ok = await _confirm(
      theme,
      'Clear Items?',
      'All items will be removed from this list. Are you sure you want to proceed?',
    );
    if (!ok) return;
    await returnSalesProvider().clearCart(
      keepCustomer: true,
    );
  }

  List<PaymentEntry> _payments() {
    double amount(TextEditingController c) =>
        double.tryParse(c.text.replaceAll(',', '')) ?? 0;
    final sales = returnSalesProvider();
    return sales.resolvePayments(
      cash: amount(cashController),
      bank: amount(bankController),
      account: amount(accountController),
      splitPayments: sales.currentCart().splitPayments,
      selectedBankMethod:
          sales.currentCart().selectedBankName,
    );
  }

  Future<void> _checkOut(ThemeProvider theme) async {
    final sales = returnSalesProvider();
    if (sales.currentCart().getCartItems().isEmpty) return;
    final stockErr = sales.checkoutStockConflict();
    if (stockErr != null) {
      _info(theme, 'Stock Check', stockErr);
      return;
    }
    final type = sales.currentCart().cartItemTypeIndex ?? 1;
    if (type == 1) {
      // Pay Now -> proceed to payment step
      cashController.text =
          sales.calcFinalTotal().toString();
      bankController.text = '0';
      accountController.text = '0';
      setState(() => isPaying = true);
      return;
    }
    // Add to Bill (Invoice)
    final total = formatMoneyMid(
      amount: sales.calcFinalTotal(),
      context: context,
    );
    final ok = await _confirm(
      theme,
      'Add to Bill?',
      'An invoice for these items ($total) will be added to "${record.serviceName}" for $_customerLabel. Are you sure you want to proceed?',
    );
    if (!ok) return;
    await _save(theme, [
      PaymentEntry(
        method: PaymentMethods.cash,
        amount: sales.calcFinalTotal(),
      ),
    ]);
  }

  Future<void> _pay(ThemeProvider theme) async {
    final sales = returnSalesProvider();
    final stockErr = sales.checkoutStockConflict();
    if (stockErr != null) {
      _info(theme, 'Stock Check', stockErr);
      return;
    }
    final payments = _payments();
    final err = sales.validatePayments(payments);
    if (err != null) {
      _info(theme, 'Check Payment', err);
      return;
    }
    final total = formatMoneyMid(
      amount: sales.calcFinalTotal(),
      context: context,
    );
    final ok = await _confirm(
      theme,
      'Record Sale?',
      'A sale of $total will be added to "${record.serviceName}". Are you sure you want to proceed?',
    );
    if (!ok) return;
    await _save(theme, payments);
  }

  Future<void> _save(
    ThemeProvider theme,
    List<PaymentEntry> payments,
  ) async {
    final sales = returnSalesProvider();
    setState(() => isBusy = true);
    final res = await sales.checkoutMain(
      context: context,
      salesCartItem: sales.currentCart(),
      shopId: shopId(),
      payments: payments,
    );
    if (!mounted) return;
    setState(() => isBusy = false);
    if (res == null) {
      _info(
        theme,
        'Not Saved',
        'An error occurred while saving these items. Please try again.',
      );
      return;
    }
    Navigator.of(context).pop(res);
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final sales = returnSalesProviderContext(context);
    if (!_isOwnCart(sales)) return const SizedBox.shrink();

    final isMobile = screenWidth(context) < mobileScreen;
    final body = Material(
      color: Colors.white,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(theme),
              Divider(
                height: 1,
                color: Colors.grey.shade300,
              ),
              Expanded(
                child:
                    isPaying
                        ? _paymentStep(theme)
                        : _cartStep(theme),
              ),
              Divider(
                height: 1,
                color: Colors.grey.shade300,
              ),
              _footer(theme),
            ],
          ),
          if (isBusy)
            Positioned.fill(
              child: Container(
                color: const Color.fromARGB(
                  120,
                  255,
                  255,
                  255,
                ),
                alignment: Alignment.center,
                child: CircularProgressIndicator(
                  color: theme.lightModeColor.prColor300,
                ),
              ),
            ),
        ],
      ),
    );
    if (isMobile) {
      return Dialog.fullscreen(
        child: SafeArea(child: body),
      );
    }
    return Dialog(
      backgroundColor: Colors.white,
      clipBehavior: Clip.antiAlias,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 720,
          maxHeight: screenHeight(context) * 0.9,
        ),
        child: body,
      ),
    );
  }

  Widget _header(ThemeProvider theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
      child: Row(
        children: [
          if (isPaying)
            IconButton(
              tooltip: 'Back',
              mouseCursor: SystemMouseCursors.click,
              onPressed:
                  isBusy
                      ? null
                      : () =>
                          setState(() => isPaying = false),
              icon: const Icon(Icons.arrow_back_rounded),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPaying
                      ? 'Select Payment Method'
                      : 'Order Items',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b1.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${record.serviceName}  |  $_customerLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            mouseCursor: SystemMouseCursors.click,
            onPressed:
                isBusy
                    ? null
                    : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.clear, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _typeSwitch(ThemeProvider theme, int current) {
    const types = [(1, 'Pay Now'), (2, 'Add to Bill')];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        spacing: 8,
        children: [
          for (final (type, label) in types)
            Expanded(
              child: InkWell(
                mouseCursor: SystemMouseCursors.click,
                borderRadius: BorderRadius.circular(6),
                onTap:
                    isBusy || type == current
                        ? null
                        : () => returnSalesProvider()
                            .switchInvoiceSale(
                              value: type,
                              context: context,
                            ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color:
                        type == current
                            ? theme
                                .lightModeColor
                                .prColor300
                            : Colors.grey.shade100,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                      color:
                          type == current
                              ? Colors.white
                              : Colors.black87,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _cartStep(ThemeProvider theme) {
    final sales = returnSalesProviderContext(context);
    final cart = sales.currentCart();
    final items = cart.getCartItems();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _typeSwitch(theme, cart.cartItemTypeIndex ?? 1),
        Expanded(
          child:
              items.isEmpty
                  ? Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 8,
                        children: [
                          Icon(
                            Icons.shopping_basket_outlined,
                            size: 40,
                            color: Colors.grey.shade400,
                          ),
                          Text(
                            'No items yet',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b1
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Add items as on Make Sales: pick an item, then set the quantity, unit and price.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: 200,
                            child: MainButtonP(
                              themeProvider: theme,
                              text: 'Add Item',
                              action:
                                  isBusy ? null : _addItem,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  : ListView(
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      8,
                      16,
                      16,
                    ),
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed:
                              isBusy ? null : _addItem,
                          icon: const Icon(
                            Icons.add,
                            size: 18,
                          ),
                          label: Text(
                            'Add Item',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                            ),
                          ),
                        ),
                      ),
                      for (final entry
                          in cartSectionEntries(items))
                        if (entry.isHeading)
                          CartSectionHeading(
                            title: entry.heading!,
                            theme: theme,
                          )
                        else
                          CartItemMain(
                            theme: theme,
                            cartItem: entry.line!,
                            editAction:
                                () => _editItem(
                                  theme,
                                  entry.line!,
                                ),
                            deleteCartItem:
                                () => _removeItem(
                                  theme,
                                  entry.line!,
                                ),
                          ),
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _paymentStep(ThemeProvider theme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        PaymentTypeDropdown(
          cashController: cashController,
          bankController: bankController,
          accountController: accountController,
        ),
      ],
    );
  }

  Widget _row(
    ThemeProvider theme,
    String label,
    String value, {
    bool big = false,
  }) {
    final style = TextStyle(
      fontSize:
          big
              ? theme.mobileTexts.b2.fontSize
              : theme.mobileTexts.b4.fontSize,
      fontWeight: big ? FontWeight.bold : null,
    );
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(value, style: style),
      ],
    );
  }

  Widget _footer(ThemeProvider theme) {
    final sales = returnSalesProviderContext(context);
    final cart = sales.currentCart();
    final hasItems = cart.getCartItems().isNotEmpty;
    String money(double v) =>
        formatMoneyBig(amount: v, context: context);
    final hasDiscount =
        cart.discount != null || cart.fixedDiscount != null;
    final appliesVat =
        returnShopProvider().userShop()?.applyVAT == true;
    final serviceChargePercent =
        returnShopProvider().getServiceChargePercent();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          _row(
            theme,
            'Subtotal',
            money(sales.calcSubTotal()),
          ),
          if (hasDiscount)
            _row(
              theme,
              cart.discount != null
                  ? 'Discount (${cart.discount}%)'
                  : 'Discount',
              '- ${money(sales.calcDiscountMain())}',
            ),
          if (appliesVat)
            _row(
              theme,
              'VAT (${returnShopProvider().getVat()}%)',
              money(sales.calcVatAmount()),
            ),
          if (serviceChargePercent > 0)
            _row(
              theme,
              'Service Charge ($serviceChargePercent%)',
              money(sales.calcServiceChargeAmount()),
            ),
          _row(
            theme,
            'Total',
            money(sales.calcFinalTotal()),
            big: true,
          ),
          if (!isPaying && hasItems) ...[
            const SizedBox(height: 4),
            DiscountSetterWidget(
              discountPercentController:
                  discountPercentController,
              addListener: () {},
              removeListener: () {},
            ),
          ],
          const SizedBox(height: 6),
          Row(
            spacing: 10,
            children: [
              if (!isPaying)
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        isBusy || !hasItems
                            ? null
                            : () => _clear(theme),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade600,
                      side: BorderSide(
                        color:
                            hasItems
                                ? Colors.red.shade600
                                : Colors.grey.shade300,
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          5,
                        ),
                      ),
                    ),
                    child: Text(
                      'Clear',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              Expanded(
                flex: 2,
                child: MainButtonP(
                  themeProvider: theme,
                  text:
                      isPaying
                          ? 'Check Out'
                          : (cart.cartItemTypeIndex ?? 1) ==
                              2
                          ? 'Add to Bill'
                          : 'Check Out',
                  action:
                      isBusy || !hasItems
                          ? null
                          : () =>
                              isPaying
                                  ? _pay(theme)
                                  : _checkOut(theme),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
