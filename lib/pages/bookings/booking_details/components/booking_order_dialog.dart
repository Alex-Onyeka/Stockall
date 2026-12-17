import 'package:flutter/material.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_cart_items/temp_cart_item.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/classes/temp_sub_staff/temp_sub_staff.dart';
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
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/pages/sales/make_sales/page1/platforms/components/cart_sections.dart';
import 'package:stockall/pages/services/sell_service/service_sale_dialog.dart';
import 'package:stockall/providers/sales_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

// Booking Details' New Order: a cart for [booking] built from the Make
// Sales pieces (Add Item picker, add-to-cart dialog, cart lines,
// discount, totals and SalesProvider's checkout). Types: Real Sale,
// Invoice and Order (no Draft); no customer picker or date: the booking's
// customer is used. The booking's cart is current while this is open
// (SalesProvider.startBookingCart) and keeps its items when closed.
// Returns what checkout saved, or null.
//
// With [services]: Extra Services' Order Service, on the booking's
// second cart. The picker shows services only, the types are Pay Now
// (Real Sale) and Add to Bill (Invoice), and who did the service can be
// set from the shop's sub-staff. New Order's picker shows items only, so
// each booking sale or invoice is items or services (isServiceOrderLines).
Future<CheckoutResponse?> showBookingOrderDialog({
  required BuildContext context,
  required BookingRecord booking,
  bool services = false,
}) async {
  final sales = returnSalesProvider();
  await sales.startBookingCart(
    bookingUuid: booking.uuid,
    customerUuid: booking.customerUuid,
    customerName: booking.customerName,
    kind:
        services
            ? BookingCartKind.services
            : BookingCartKind.items,
  );
  if (!context.mounted) {
    sales.endBookingCart();
    return null;
  }
  final res = await showDialog<CheckoutResponse>(
    context: context,
    barrierDismissible: false,
    builder:
        (_) => BookingOrderDialog(
          booking: booking,
          services: services,
        ),
  );
  // Make Sales' cart is current again (already, after a checkout).
  sales.endBookingCart();
  return res;
}

class BookingOrderDialog extends StatefulWidget {
  final BookingRecord booking;
  // Order Service rather than New Order.
  final bool services;

  const BookingOrderDialog({
    super.key,
    required this.booking,
    this.services = false,
  });

  @override
  State<BookingOrderDialog> createState() =>
      _BookingOrderDialogState();
}

class _BookingOrderDialogState
    extends State<BookingOrderDialog> {
  final searchController = TextEditingController();
  final priceController = TextEditingController();
  final quantityController = TextEditingController();
  final discountPercentController = TextEditingController();
  final cashController = TextEditingController();
  final bankController = TextEditingController();
  final accountController = TextEditingController();
  final qttyNode = FocusNode();
  final priceNode = FocusNode();

  // The payment step of a Real Sale (Invoice and Order only confirm).
  bool isPaying = false;
  bool isBusy = false;
  String? _lastAltKey;

  @override
  void initState() {
    super.initState();
    returnSalesProvider().addListener(_projectOrder);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _projectOrder();
      // Who did the service is picked from the sub-staff on this device.
      if (services &&
          returnSubStaffProvider().subStaffsMain.isEmpty) {
        returnSubStaffProvider().getSubStaffsOffline();
      }
    });
  }

  @override
  void dispose() {
    returnSalesProvider().removeListener(_projectOrder);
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

  BookingRecord get booking => widget.booking;
  bool get services => widget.services;

  void _projectOrder() {
    if (!mounted) return;
    final sales = returnSalesProvider();
    // Between a checkout closing the booking's cart and this closing.
    if (!_isOwnCart(sales)) return;
    final cart = sales.currentCart();
    final typeLabel =
        services
            ? (cart.cartItemTypeIndex == 2
                ? 'Booking Service Invoice'
                : 'Booking Service Sale')
            : switch (cart.cartItemTypeIndex) {
              2 => 'Booking Invoice',
              3 => 'Booking Order',
              _ => 'Booking Sale',
            };
    final payload = <String, dynamic>{
      'mode': 'booking_order',
      'window_title': '$typeLabel - ${booking.roomName}',
      'order_type_label': typeLabel,
      'room_name': booking.roomName,
      'customer_name': bookingCustomerText(booking),
      'items': [
        for (final item in cart.getCartItems())
          {
            'name': item.item.name,
            'qty': formatLargeNumberDouble(
              item.displayQuantity(),
            ),
            'unit': item.getSelectedUnit().name,
            'total': item.totalCost(),
          },
      ],
      'subtotal': sales.calcSubTotal(),
      'discount': sales.calcDiscountMain(),
      'vat': sales.calcVatAmount(),
      'service_charge': sales.calcServiceChargeAmount(),
      'total': sales.calcFinalTotal(),
    };
    final key = payload.toString();
    if (key == _lastAltKey) return;
    _lastAltKey = key;
    returnMultiDisplayProvider().showHotelView(payload);
  }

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

  //
  // Cart
  //

  // This dialog's cart is the current one.
  bool _isOwnCart(SalesProvider sales) =>
      sales.isBookingCartActive &&
      sales.activeBookingUuid == booking.uuid &&
      sales.isServiceBookingCartActive == services;

  void _addItem() {
    showGeneralDialog(
      context: context,
      pageBuilder:
          (panelContext, animation, secondaryAnimation) =>
              CustomBottomPanel(
                searchController: searchController,
                servicesOnly: services,
                close: () {
                  Navigator.of(panelContext).pop();
                  searchController.clear();
                },
              ),
    );
  }

  void _editItem(ThemeProvider theme, TempCartItem item) {
    // A service line opens the service dialog.
    if (item.isServiceLine) {
      editServiceLine(context: context, line: item);
      return;
    }
    final exists = returnData().productList().any(
      (p) => p.uuid == (item.itemUuid ?? item.item.uuid),
    );
    if (!exists) {
      _info(
        theme,
        'Item Not Found',
        'This item is no longer in your items, so it can\'t be edited here. Remove it from the order instead.',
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

  // As on Make Sales: asks first, and needs the PIN when the shop tracks
  // carts.
  void _removeItem(ThemeProvider theme, TempCartItem item) {
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          message:
              'You want to remove an Item from the List, are you sure you want to proceed?',
          title: 'Remove Item?',
          action: () async {
            final res =
                await verifyCartPinActionWithComment(
                  activity: CartPinActivity.deleteItem,
                  context: context,
                );
            if (!res.verified || !confirmContext.mounted)
              return;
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

  // Empties the order; the booking's customer stays.
  Future<void> _clear(ThemeProvider theme) async {
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Clear Order?',
      message:
          services
              ? 'All services will be removed from this order. Are you sure you want to proceed?'
              : 'All items will be removed from this order. Are you sure you want to proceed?',
    );
    if (!ok) return;
    final sales = returnSalesProvider();
    sales.currentCart()
      ..subStaffUuid = null
      ..subStaffName = null;
    await sales.clearCart(keepCustomer: true);
  }

  void _switchType(ThemeProvider theme, int type) {
    final blocked = bookingOrderTypeBlockedReason(
      cartType: type,
      customerUuid: booking.customerUuid,
    );
    if (blocked != null) {
      _info(theme, 'Saved Customer Needed', blocked);
      return;
    }
    returnSalesProvider().switchInvoiceSale(
      value: type,
      context: context,
    );
  }

  //
  // Checkout
  //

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

  // Checks shared by both steps; null when checkout can go ahead.
  String? _blocked() {
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final roomBlocked = newOrderBlockedReason(
      holdsRoom: booking.holdsRoom,
      isCancelled: booking.isCancelled,
      isEnded:
          booking.holdsRoom &&
          !booking.end.isAfter(DateTime.now()),
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (roomBlocked != null) return roomBlocked;
    final sales = returnSalesProvider();
    final type = sales.currentCart().cartItemTypeIndex ?? 1;
    return bookingCartCheckoutError(
          isServiceCart: services,
          cartType: type,
          lineIsService: sales
              .currentCart()
              .getCartItems()
              .map((item) => item.isServiceLine),
        ) ??
        bookingOrderTypeBlockedReason(
          cartType: type,
          customerUuid: booking.customerUuid,
        ) ??
        sales.checkoutStockConflict();
  }

  // Real Sale: to the payment step. Invoice and Order: confirm, then
  // save (nothing is paid at checkout, as on Make Sales).
  Future<void> _checkOut(ThemeProvider theme) async {
    final sales = returnSalesProvider();
    if (sales.currentCart().getCartItems().isEmpty) return;
    final blocked = _blocked();
    if (blocked != null) {
      _info(theme, 'Check the Order', blocked);
      return;
    }
    final type = sales.currentCart().cartItemTypeIndex ?? 1;
    if (type == 1) {
      cashController.text =
          sales.calcFinalTotal().toString();
      bankController.text = '0';
      accountController.text = '0';
      setState(() => isPaying = true);
      return;
    }
    final total = formatMoneyMid(
      amount: sales.calcFinalTotal(),
      context: context,
    );
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Add to Bill?',
      message:
          services
              ? 'An invoice for these services ($total) will be added to this booking\'s bill for ${bookingCustomerText(booking)}. Are you sure you want to proceed?'
              : 'An invoice for these items ($total) will be added to this booking\'s bill for ${bookingCustomerText(booking)}. Are you sure you want to proceed?',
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
    final blocked = _blocked();
    if (blocked != null) {
      _info(theme, 'Check the Order', blocked);
      return;
    }
    final payments = _payments();
    final error = sales.validatePayments(payments);
    if (error != null) {
      _info(theme, 'Check Payment', error);
      return;
    }
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title:
          services
              ? 'Record Service Sale?'
              : 'Record Sale?',
      message:
          'A ${services ? 'service sale' : 'sale'} of ${formatMoneyMid(amount: sales.calcFinalTotal(), context: context)} will be added to this booking. Are you sure you want to proceed?',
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
        'An error occurred while saving this order. Please try again.',
      );
      return;
    }
    Navigator.of(context).pop(res);
  }

  //
  // Layout
  //

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final sales = returnSalesProviderContext(context);
    // Between a checkout closing the booking's cart and this closing.
    if (!_isOwnCart(sales)) {
      return const SizedBox.shrink();
    }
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
                      : services
                      ? 'Order Service'
                      : 'Order Items',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b1.fontSize,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${booking.roomName}  |  ${bookingCustomerText(booking)}',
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
                        : () => _switchType(theme, type),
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
    final addLabel = services ? 'Add Service' : 'Add Item';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _typeSwitch(theme, cart.cartItemTypeIndex ?? 1),
        if (services) _subStaffRow(theme),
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
                            services
                                ? 'No services yet'
                                : 'No items yet',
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
                            services
                                ? 'Pick a service from your Services list, then set the quantity and price.'
                                : 'Add items as on Make Sales: pick an item, then set the quantity, unit and price.',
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
                              text: addLabel,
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
                            addLabel,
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

  // Order Service: who did the service, from the shop's sub-staff (as a
  // Make Sales cart's sub-staff); recorded on the sale or invoice. Only
  // when the shop has sub-staff.
  Widget _subStaffRow(ThemeProvider theme) {
    final staffList =
        returnSubStaffProvider(
          context: context,
        ).subStaffs();
    if (staffList.isEmpty) return const SizedBox.shrink();
    final current =
        returnSalesProviderContext(
          context,
        ).currentMainCart().subStaff;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          Icon(
            Icons.person_outline,
            size: 18,
            color: Colors.grey.shade700,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              current?.staffName == null
                  ? 'Done by: not set'
                  : 'Done by: ${current!.staffName}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
              ),
            ),
          ),
          if (current != null)
            IconButton(
              tooltip: 'Remove',
              mouseCursor: SystemMouseCursors.click,
              onPressed:
                  isBusy
                      ? null
                      : () => returnSalesProvider()
                          .setBookingCartSubStaff(null),
              icon: const Icon(Icons.close, size: 18),
            ),
          TextButton(
            onPressed:
                isBusy
                    ? null
                    : () => _pickSubStaff(theme, staffList),
            child: Text(
              current == null ? 'Set' : 'Change',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickSubStaff(
    ThemeProvider theme,
    List<TempSubStaff> staffList,
  ) async {
    final picked = await showDialog<TempSubStaff>(
      context: context,
      builder:
          (pickContext) => SimpleDialog(
            title: Text(
              'Done By',
              style: TextStyle(
                fontSize: theme.mobileTexts.b1.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            children: [
              for (final staff in staffList)
                SimpleDialogOption(
                  onPressed:
                      () => Navigator.of(
                        pickContext,
                      ).pop(staff),
                  child: Text(
                    staff.staffName ?? 'Sub-staff',
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b2.fontSize,
                    ),
                  ),
                ),
            ],
          ),
    );
    if (picked == null || !mounted) return;
    await returnSalesProvider().setBookingCartSubStaff(
      picked,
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
