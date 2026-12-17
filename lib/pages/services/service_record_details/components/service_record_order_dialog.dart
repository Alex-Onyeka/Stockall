import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/classes/cart_pin_settings/cart_pin_settings.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/compnents/cart_item_main.dart';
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
  String payMethod = PaymentMethods.cash;

  ServiceRecord get record => widget.record;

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
    final total = sales.calcFinalTotal();
    if (payMethod == PaymentMethods.cash) {
      return [
        PaymentEntry(
          method: PaymentMethods.cash,
          amount: total,
        ),
      ];
    }
    if (payMethod == PaymentMethods.bank) {
      return [
        PaymentEntry(
          method: PaymentMethods.bank,
          amount: total,
        ),
      ];
    }
    final cash = amount(cashController);
    final bank = amount(bankController);
    return [
      if (cash > 0)
        PaymentEntry(
          method: PaymentMethods.cash,
          amount: cash,
        ),
      if (bank > 0)
        PaymentEntry(
          method: PaymentMethods.bank,
          amount: bank,
        ),
    ];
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
    // Add to Record (Invoice)
    final total = formatMoneyMid(
      amount: sales.calcFinalTotal(),
      context: context,
    );
    final custLabel =
        record.customerName?.isNotEmpty == true
            ? record.customerName!
            : 'Walk-in Customer';
    final ok = await _confirm(
      theme,
      'Add to Record?',
      'These items ($total) will be added to "${record.serviceName}" for $custLabel as an unpaid bill. Proceed?',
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
      'Record Payment?',
      'A sale of $total will be recorded and linked to "${record.serviceName}". Proceed?',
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

    final cart = sales.currentCart();
    final items = cart.getCartItems();
    final type = cart.cartItemTypeIndex ?? 1;
    final isMobile = screenWidth(context) < mobileScreen;

    final content = Material(
      color: Colors.white,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  12,
                  8,
                  10,
                ),
                child: Row(
                  children: [
                    if (isPaying)
                      IconButton(
                        onPressed:
                            () => setState(
                              () => isPaying = false,
                            ),
                        icon: const Icon(
                          Icons.arrow_back,
                          size: 20,
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            isPaying
                                ? 'Pay Now'
                                : 'Add Items to Service Record',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .h4
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${record.serviceName} · ${record.customerName?.isNotEmpty == true ? record.customerName : 'Walk-in Customer'}',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isPaying && items.isNotEmpty)
                      TextButton(
                        onPressed: () => _clear(theme),
                        child: const Text(
                          'Clear',
                          style: TextStyle(
                            color: Colors.red,
                          ),
                        ),
                      ),
                    IconButton(
                      onPressed:
                          () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close,
                        size: 20,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: Colors.grey.shade300,
              ),
              // Body
              Expanded(
                child:
                    isPaying
                        ? SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: [
                              Container(
                                padding:
                                    const EdgeInsets.all(
                                      14,
                                    ),
                                decoration: BoxDecoration(
                                  color:
                                      Colors.grey.shade50,
                                  borderRadius:
                                      BorderRadius.circular(
                                        10,
                                      ),
                                  border: Border.all(
                                    color:
                                        Colors
                                            .grey
                                            .shade300,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment
                                          .spaceBetween,
                                  children: [
                                    Text(
                                      'Total Due',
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
                                      formatMoneyBig(
                                        amount:
                                            sales
                                                .calcFinalTotal(),
                                        context: context,
                                      ),
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .h4
                                                .fontSize,
                                        fontWeight:
                                            FontWeight.bold,
                                        color:
                                            theme
                                                .lightModeColor
                                                .prColor300,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              DropdownButtonFormField<
                                String
                              >(
                                value: payMethod,
                                decoration:
                                    const InputDecoration(
                                      labelText:
                                          'Payment Method',
                                      border:
                                          OutlineInputBorder(),
                                    ),
                                items: const [
                                  DropdownMenuItem(
                                    value:
                                        PaymentMethods.cash,
                                    child: Text('Cash'),
                                  ),
                                  DropdownMenuItem(
                                    value:
                                        PaymentMethods.bank,
                                    child: Text(
                                      'Bank / Transfer',
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value:
                                        PaymentMethods
                                            .split,
                                    child: Text(
                                      'Split (Cash + Bank)',
                                    ),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(
                                      () => payMethod = v,
                                    );
                                  }
                                },
                              ),
                              if (payMethod ==
                                  PaymentMethods.split) ...[
                                TextField(
                                  controller:
                                      cashController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration:
                                      const InputDecoration(
                                        labelText:
                                            'Cash Amount',
                                        border:
                                            OutlineInputBorder(),
                                      ),
                                ),
                                TextField(
                                  controller:
                                      bankController,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  decoration:
                                      const InputDecoration(
                                        labelText:
                                            'Bank Amount',
                                        border:
                                            OutlineInputBorder(),
                                      ),
                                ),
                              ],
                            ],
                          ),
                        )
                        : Column(
                          children: [
                            // Mode switcher: Pay Now vs Add to Record
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(
                                    16,
                                    12,
                                    16,
                                    8,
                                  ),
                              child: Row(
                                spacing: 8,
                                children: [
                                  Expanded(
                                    child: ChoiceChip(
                                      label: const Center(
                                        child: Text(
                                          'Pay Now',
                                        ),
                                      ),
                                      selected: type == 1,
                                      onSelected: (_) {
                                        sales
                                            .switchInvoiceSale(
                                              value: 1,
                                              context:
                                                  context,
                                            );
                                      },
                                    ),
                                  ),
                                  Expanded(
                                    child: ChoiceChip(
                                      label: const Center(
                                        child: Text(
                                          'Add to Record',
                                        ),
                                      ),
                                      selected: type == 2,
                                      onSelected: (_) {
                                        sales
                                            .switchInvoiceSale(
                                              value: 2,
                                              context:
                                                  context,
                                            );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                              child: OutlinedButton.icon(
                                onPressed: _addItem,
                                icon: const Icon(
                                  Icons.add,
                                  size: 18,
                                ),
                                label: const Text(
                                  'Add Item',
                                ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize:
                                      const Size.fromHeight(
                                        42,
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child:
                                  items.isEmpty
                                      ? Center(
                                        child: Text(
                                          'No items added yet.\nTap "Add Item" to select products.',
                                          textAlign:
                                              TextAlign
                                                  .center,
                                          style: TextStyle(
                                            fontSize:
                                                theme
                                                    .mobileTexts
                                                    .b3
                                                    .fontSize,
                                            color:
                                                Colors
                                                    .grey
                                                    .shade600,
                                          ),
                                        ),
                                      )
                                      : ListView.builder(
                                        padding:
                                            const EdgeInsets.symmetric(
                                              horizontal:
                                                  12,
                                            ),
                                        itemCount:
                                            items.length,
                                        itemBuilder: (
                                          ctx,
                                          i,
                                        ) {
                                          final item =
                                              items[i];
                                          return CartItemMain(
                                            cartItem: item,
                                            theme: theme,
                                            editAction:
                                                () =>
                                                    _editItem(
                                                      theme,
                                                      item,
                                                    ),
                                            deleteCartItem:
                                                () =>
                                                    _removeItem(
                                                      theme,
                                                      item,
                                                    ),
                                          );
                                        },
                                      ),
                            ),
                            if (items.isNotEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 6,
                                    ),
                                child: DiscountSetterWidget(
                                  discountPercentController:
                                      discountPercentController,
                                  addListener: () {},
                                  removeListener: () {},
                                ),
                              ),
                          ],
                        ),
              ),
              Divider(
                height: 1,
                color: Colors.grey.shade300,
              ),
              // Footer
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total (${items.length} item${items.length == 1 ? '' : 's'})',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b2
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          formatMoneyBig(
                            amount: sales.calcFinalTotal(),
                            context: context,
                          ),
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .h4
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                            color:
                                theme
                                    .lightModeColor
                                    .prColor300,
                          ),
                        ),
                      ],
                    ),
                    MainButtonP(
                      themeProvider: theme,
                      action:
                          isBusy || items.isEmpty
                              ? () {}
                              : () =>
                                  isPaying
                                      ? _pay(theme)
                                      : _checkOut(theme),
                      text:
                          isPaying
                              ? 'Confirm Payment'
                              : type == 2
                              ? 'Add to Record'
                              : 'Continue to Payment',
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (isBusy)
            Container(
              color: Colors.black26,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );

    if (isMobile) {
      return Dialog.fullscreen(
        child: SafeArea(child: content),
      );
    }
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 560,
          maxHeight: 680,
        ),
        child: content,
      ),
    );
  }
}
