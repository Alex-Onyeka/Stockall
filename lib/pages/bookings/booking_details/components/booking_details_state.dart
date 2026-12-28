import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/checkout_response.dart';
import 'package:stockall/classes/services/service_quantity_label.dart';
import 'package:stockall/classes/temp_main_cart/temp_main_cart.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_orders_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/constants/booking_print_and_download.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/book_room_page.dart';
import 'package:stockall/pages/bookings/book_room/components/booking_price_breakdown.dart';
import 'package:stockall/pages/bookings/booking_details/components/admin_booking_edit_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_cancel_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_delete_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_overpayment_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_order_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_order_tile.dart';
import 'package:stockall/pages/bookings/booking_details/components/booking_payment_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/early_checkin_charge_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/extra_service_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/overstay_charge_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/room_service_dialog.dart';
import 'package:stockall/pages/bookings/booking_details/components/waive_balance_dialog.dart';
import 'package:stockall/pages/bookings/components/booking_chips.dart';
import 'package:stockall/pages/bookings/components/booking_customer_picker.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/pages/rooms/room_reports/components/room_report_dialogs.dart';
import 'package:stockall/pages/sales/make_sales/receipt_page/receipt_page.dart';
import 'package:stockall/pages/services/components/service_status_control.dart';
import 'package:stockall/providers/theme_provider.dart';

// After Check Out, "Balance Remaining" offers Add Payment only when money
// is still owed and the user may take booking payments (Manage Booking
// Payments, as the Add Payment button).
bool offerPaymentAfterCheckOut(BookingMoney money) =>
    money.owes &&
    authorization(
      authorized: Authorizations().manageBookingPayments,
    );

// Body and actions shared by booking_details_mobile.dart and
// booking_details_desktop.dart. The booking is read by uuid on every
// build. On open (online), the amount paid is checked against the
// server's receipts, which also fills in older payments.
mixin BookingDetailsState<T extends StatefulWidget>
    on State<T> {
  String get bookingUuid;

  bool isBusy = false;
  bool isCheckingPayments = false;
  String? _lastAltKey;

  @override
  void initState() {
    super.initState();
    returnShopProvider().loadCachedLogo();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnShopProvider().getLogoImage(context);
      final booking = returnBookingRecordsProvider()
          .bookingByUuid(bookingUuid);
      if (booking != null) _projectBookingDetails(booking);
      checkPayments();
    });
  }

  @override
  void dispose() {
    returnMultiDisplayProvider().clearHotelView();
    super.dispose();
  }

  void _projectBookingDetails(BookingRecord booking) {
    final now = DateTime.now();
    final provider = returnBookingRecordsProvider();
    final money = provider.bookingMoneyFor(booking);
    final orders = provider.ordersForBooking(booking.uuid);
    final services = roomServicesNewestFirst(booking);
    final payload = <String, dynamic>{
      'mode': 'booking_details',
      'window_title': booking.roomName,
      'room_name': booking.roomName,
      'status_label': bookingStateOf(booking, now).label,
      'customer_name': bookingCustomerText(booking),
      'dates_text': bookingDatesText(booking),
      'booking_type_label':
          '${BookingType.label(booking.bookingType)} • ${billedTimeText(bookingPriceOf(booking), booking.bookingType)}',
      'room_amount': money.room,
      'overstay_amount': money.overstay,
      'extra_services_amount': money.extraServicesTotal,
      'items_amount': money.items,
      'total': money.total,
      'paid': money.paid,
      'balance': money.balance,
      'is_cancelled': booking.isCancelled,
      'payment_status_label':
          booking.isCancelled
              ? ''
              : bookingPaymentStatusLabel(money.status),
      'extra_services': [
        for (final es in bookingExtraServiceLines(
          booking,
          orders,
        ).take(6))
          {
            'title': es.name,
            'subtitle':
                es.line == null
                    ? formatDateWithTime(es.time)
                    : '${serviceQuantityLabel(es.quantity, es.unit)} • ${formatDateWithTime(es.time)}',
            'total': es.total,
          },
      ],
      'orders': [
        for (final o in bookingItemOrders(orders).take(6))
          {
            'title': '${o.kind.label} #${o.number}',
            'subtitle': formatDateWithTime(o.createdAt),
            'total': o.total,
          },
      ],
      'services': [
        for (final s in services.take(6))
          {
            'title':
                s.note?.trim().isNotEmpty == true
                    ? s.note!.trim()
                    : 'Room Service',
            'subtitle': formatDateWithTime(s.time),
          },
      ],
    };
    final key = payload.toString();
    if (key == _lastAltKey) return;
    _lastAltKey = key;
    returnMultiDisplayProvider().showHotelView(payload);
  }

  void _projectRoomGallery(
    String roomName,
    List<String> images,
    int index,
  ) {
    _lastAltKey = null;
    returnMultiDisplayProvider().showHotelView({
      'mode': 'room_gallery',
      'window_title': '$roomName - Photos',
      'room_name': roomName,
      'images': images,
      'current_index': index,
    });
  }

  Future<void> checkPayments() async {
    if (!mounted) return;
    setState(() => isCheckingPayments = true);
    await returnBookingRecordsProvider()
        .refreshBookingPayments(bookingUuid);
    // Its sales, invoices and orders, including older ones.
    await returnBookingRecordsProvider().loadBookingOrders(
      bookingUuid,
    );
    if (mounted) setState(() => isCheckingPayments = false);
  }

  Widget appBarActions(ThemeProvider theme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Check Payments',
          mouseCursor: SystemMouseCursors.click,
          onPressed: checkPayments,
          icon: const Icon(Icons.refresh_rounded),
        ),
        PopupMenuButton<String>(
          tooltip: 'More Options',
          offset: const Offset(-10, 40),
          color: Colors.white,
          onSelected: (value) async {
            if (value == 'settings') {
              await showPrinterSettingsDialog(context);
              return;
            }
            if (value == 'restrict_room') {
              final booking = returnBookingRecordsProvider()
                  .bookingByUuid(bookingUuid);
              if (booking == null) return;
              final room = returnRoomsProvider().roomByUuid(
                booking.roomUuid,
              );
              if (room != null)
                await toggleRoomRestriction(theme, room);
              return;
            }
            final provider = returnBookingRecordsProvider();
            final booking = provider.bookingByUuid(
              bookingUuid,
            );
            if (booking == null) return;
            final money = provider.bookingMoneyFor(booking);
            final payments = provider.visiblePaymentsForBooking(
              booking.uuid,
            );
            final orders = provider.ordersForBooking(
              booking.uuid,
            );
            final services = roomServicesNewestFirst(
              booking,
            );
            if (value == 'admin_edit') {
              final updated = await showAdminBookingEditDialog(
                context: context,
                theme: theme,
                booking: booking,
              );
              if (updated == true && mounted) {
                _lastAltKey = null;
                final latest = provider.bookingByUuid(bookingUuid);
                if (latest != null) _projectBookingDetails(latest);
                setState(() {});
                _snack('Booking updated.');
              }
              return;
            }
            if (value == 'print') {
              await printBookingDetails(
                context: context,
                theme: theme,
                booking: booking,
                money: money,
                payments: payments,
                orders: orders,
                services: services,
              );
            } else if (value == 'download') {
              await downloadBookingDetailsPdf(
                context: context,
                theme: theme,
                booking: booking,
                money: money,
                payments: payments,
                orders: orders,
                services: services,
              );
            }
          },
          itemBuilder:
              (_) => [
                if (authorization(
                  authorized:
                      Authorizations().printBookingDetails,
                )) ...[
                  PopupMenuItem<String>(
                    value: 'print',
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          Icons.print_outlined,
                          size: 18,
                          color:
                              theme
                                  .lightModeColor
                                  .prColor300,
                        ),
                        Text(
                          'Print',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'download',
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          Icons.download_outlined,
                          size: 18,
                          color:
                              theme
                                  .lightModeColor
                                  .prColor300,
                        ),
                        Text(
                          'Download PDF',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (authorization(
                  authorized: Authorizations().adminRecordEdit,
                ))
                  PopupMenuItem<String>(
                    value: 'admin_edit',
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(
                          Icons.admin_panel_settings_outlined,
                          size: 18,
                          color:
                              theme
                                  .lightModeColor
                                  .prColor300,
                        ),
                        Text(
                          'Admin Edit',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                if (canRestrictRoomOrders())
                  () {
                    final booking =
                        returnBookingRecordsProvider()
                            .bookingByUuid(bookingUuid);
                    final room =
                        booking == null
                            ? null
                            : returnRoomsProvider()
                                .roomByUuid(
                                  booking.roomUuid,
                                );
                    final restricted =
                        room?.ordersRestricted == true;
                    return PopupMenuItem<String>(
                      value: 'restrict_room',
                      enabled: room != null,
                      child: Row(
                        spacing: 10,
                        children: [
                          Icon(
                            restricted
                                ? Icons.lock_open_rounded
                                : Icons.block_rounded,
                            size: 18,
                            color:
                                restricted
                                    ? Colors.green.shade700
                                    : Colors.red.shade700,
                          ),
                          Text(
                            restricted
                                ? 'Allow Room Orders'
                                : 'Restrict Room Orders',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  }(),
                PopupMenuItem<String>(
                  value: 'settings',
                  child: Row(
                    spacing: 10,
                    children: [
                      Icon(
                        Icons.settings_outlined,
                        size: 18,
                        color: Colors.grey.shade700,
                      ),
                      Text(
                        'Printer Settings',
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
          icon: const Icon(Icons.more_vert_rounded),
        ),
      ],
    );
  }

  Future<void> toggleRoomRestriction(
    ThemeProvider theme,
    RoomClass room,
  ) async {
    if (!canRestrictRoomOrders()) return;
    final choice = await promptRoomOrderRestriction(
      context: context,
      theme: theme,
      room: room,
    );
    if (choice == null || !mounted) return;
    _setBusy(true);
    final res = await returnRoomsProvider()
        .setRoomOrderRestriction(
          room,
          ordersRestricted: choice.ordersRestricted,
          reason: choice.reason,
        );
    _setBusy(false);
    if (res != 1) {
      _info(
        theme,
        'An Error Occurred',
        'The room could not be updated. Please try again.',
      );
      return;
    }
    _snack(
      choice.ordersRestricted
          ? '${room.name} restricted from orders and services.'
          : '${room.name} can take orders and services again.',
    );
  }

  // New Order: the cart dialog; what it saves shows under Orders.
  Future<void> newOrder(BookingRecord booking) async {
    final now = DateTime.now();
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final blocked = newOrderBlockedReason(
      holdsRoom: booking.holdsRoom,
      isCancelled: booking.isCancelled,
      isEnded:
          booking.holdsRoom && !booking.end.isAfter(now),
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (blocked != null) {
      _info(
        returnTheme(context, listen: false),
        'Not Allowed',
        blocked,
      );
      return;
    }
    final sales = returnSalesProvider();
    final sessionOpen = await ensureBusinessOpenForRecord(
      context,
      recordType: BusinessSessionRecordTypes.bookingOrders,
      departmentUuid: sales.departmentUuid(),
      departmentName: sales.departmentName(),
    );
    if (!sessionOpen || !mounted) return;
    final res = await showBookingOrderDialog(
      context: context,
      booking: booking,
    );
    _lastAltKey = null;
    if (mounted) {
      final latest = returnBookingRecordsProvider()
          .bookingByUuid(bookingUuid);
      if (latest != null) _projectBookingDetails(latest);
    }
    if (res == null) return;
    _snack(
      res.invoice != null
          ? 'Order added to the bill.'
          : res.order != null
          ? 'Order saved.'
          : 'Sale saved.',
    );
  }

  // Whether Order Service is offered: Services is on for the shop (with
  // it off, Extra Services offers the manual Add instead), as New Order
  // (the booking holds the room, hasn't ended, the room isn't
  // restricted), and the user may manage the booking's extra services
  // and make sales (a service order is a sale or an invoice, and Make
  // Sales makes both under Make Sale).
  bool canOrderService(BookingRecord booking) {
    if (!returnShopProvider().isServicesOn()) return false;
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    return newOrderBlockedReason(
              holdsRoom: booking.holdsRoom,
              isCancelled: booking.isCancelled,
              isEnded:
                  booking.holdsRoom &&
                  !booking.end.isAfter(DateTime.now()),
              isRoomRestricted:
                  room?.ordersRestricted == true,
              restrictedReason: room?.restrictedReason,
            ) ==
            null &&
        authorization(
          authorized:
              Authorizations().manageBookingExtraServices,
        ) &&
        authorization(
          authorized: Authorizations().createServiceRecord,
        ) &&
        authorization(
          authorized: Authorizations().makeSale,
        );
  }

  // Order Service: the booking's services cart (Pay Now or Add to Bill);
  // what it saves is a real service sale or invoice, shown under Extra
  // Services and in Sales > Services. Business must be open for Extra
  // Service Orders (checkout checks again).
  Future<void> orderService(BookingRecord booking) async {
    final theme = returnTheme(context, listen: false);
    if (!returnShopProvider().isServicesOn()) {
      _info(
        theme,
        'Services Is Off',
        'Turn on Services to order services. Extra services can be added with Add.',
      );
      return;
    }
    final now = DateTime.now();
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final blocked = newOrderBlockedReason(
      holdsRoom: booking.holdsRoom,
      isCancelled: booking.isCancelled,
      isEnded:
          booking.holdsRoom && !booking.end.isAfter(now),
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (blocked != null) {
      _info(theme, 'Not Allowed', blocked);
      return;
    }
    final sales = returnSalesProvider();
    final sessionOpen = await ensureBusinessOpenForRecord(
      context,
      recordType:
          BusinessSessionRecordTypes.extraServiceOrders,
      departmentUuid: sales.departmentUuid(),
      departmentName: sales.departmentName(),
    );
    if (!sessionOpen || !mounted) return;
    final res = await showBookingOrderDialog(
      context: context,
      booking: booking,
      services: true,
    );
    _lastAltKey = null;
    if (mounted) {
      final latest = returnBookingRecordsProvider()
          .bookingByUuid(bookingUuid);
      if (latest != null) _projectBookingDetails(latest);
    }
    if (res == null) return;
    _snack(
      res.invoice != null
          ? 'Service order added to the bill.'
          : 'Service sale saved.',
    );
  }

  void openOrder(BookingOrderEntry entry) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => ReceiptPage(
              isMain: false,
              response: CheckoutResponse(
                receipt: entry.receipt,
                invoice: entry.invoice,
                order: entry.order,
              ),
            ),
      ),
    );
  }

  void _setBusy(bool value) {
    if (mounted) setState(() => isBusy = value);
  }

  void _info(
    ThemeProvider theme,
    String title,
    String message,
  ) {
    if (!mounted) return;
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

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: TextStyle(
            fontSize:
                returnTheme(
                  context,
                  listen: false,
                ).mobileTexts.b3.fontSize,
          ),
        ),
      ),
    );
  }

  //
  // Actions
  //

  void openReceipt(TempMainReceipt receipt) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (_) => ReceiptPage(
              isMain: false,
              response: CheckoutResponse(receipt: receipt),
            ),
      ),
    );
  }

  Future<void> addPayment(BookingRecord booking) async {
    if (!authorization(
      authorized: Authorizations().manageBookingPayments,
    )) {
      _info(
        returnTheme(context, listen: false),
        'Not Allowed',
        'Adding a payment needs the Manage Booking Payments permission.',
      );
      return;
    }
    final deptUuid =
        returnShopProvider()
                    .userShop()
                    ?.manageDepartments ==
                true
            ? (booking.departmentUuid ??
                currentDepartment()?.uuid)
            : null;
    final sessionOpen = await ensureBusinessOpenForRecord(
      context,
      recordType: BusinessSessionRecordTypes.receipts,
      departmentUuid: deptUuid,
      departmentName: currentDepartment()?.name,
    );
    if (!sessionOpen || !mounted) return;

    final saved = await showAddBookingPaymentDialog(
      context: context,
      booking: booking,
    );
    _lastAltKey = null;
    if (mounted) {
      final latest = returnBookingRecordsProvider()
          .bookingByUuid(bookingUuid);
      if (latest != null) _projectBookingDetails(latest);
    }
    if (saved) _snack('Payment saved.');
  }

  Future<void> waiveBalance(
    ThemeProvider theme,
    BookingRecord booking,
  ) async {
    if (!authorization(
      authorized: Authorizations().waiveBookingBalance,
    )) {
      _info(
        theme,
        'Not Allowed',
        'Waiving balance needs the Waive Booking Balance permission.',
      );
      return;
    }
    final provider = returnBookingRecordsProvider();
    final maxWaive = provider.waivableBalanceFor(booking);
    if (maxWaive <= bookingMoneyTolerance) {
      _info(
        theme,
        'No Balance to Waive',
        'This booking has no remaining room balance to waive.',
      );
      return;
    }
    final amount = await showWaiveBalanceDialog(
      context: context,
      theme: theme,
      booking: booking,
      maxBalance: maxWaive,
    );
    if (amount == null || !mounted) return;
    _setBusy(true);
    final res = await provider.waiveBalance(
      booking: booking,
      amount: amount,
    );
    _setBusy(false);
    if (!mounted) return;
    if (!res.isOk) {
      _info(
        theme,
        'Waive Failed',
        res.error ?? 'Could not waive balance. Please try again.',
      );
      return;
    }
    _lastAltKey = null;
    final latest = provider.bookingByUuid(bookingUuid);
    if (latest != null) _projectBookingDetails(latest);
    _snack(
      'Waived ${formatMoneyMid(amount: amount, context: context)} from balance.',
    );
  }

  Future<void> refundOverpayment(
    BookingRecord booking,
  ) async {
    final deptUuid =
        returnShopProvider()
                    .userShop()
                    ?.manageDepartments ==
                true
            ? (booking.departmentUuid ??
                currentDepartment()?.uuid)
            : null;
    final sessionOpen = await ensureBusinessOpenForRecord(
      context,
      recordType: BusinessSessionRecordTypes.receipts,
      departmentUuid: deptUuid,
      departmentName: currentDepartment()?.name,
    );
    if (!sessionOpen || !mounted) return;

    final receipt = await showRefundOverpaymentDialog(
      context: context,
      booking: booking,
    );
    if (receipt != null) _snack('Refund saved.');
  }

  // Delete Booking, once it's cancelled or checked out (otherwise the
  // button is grey and says why). The confirmation can also delete its
  // payments and orders. Goes back to the previous page when done.
  Future<void> deleteBooking(
    ThemeProvider theme,
    BookingRecord booking,
  ) async {
    final blocked = deleteBookingBlockedReason(booking);
    if (blocked != null) {
      _info(theme, 'Can\'t Delete Yet', blocked);
      return;
    }
    // "Also delete payments and orders" needs to be online.
    final online =
        await returnBookingRecordsProvider()
            .canDeleteRecordsOnline();
    if (!mounted) return;
    final withRecords = await confirmDeleteBooking(
      context: context,
      theme: theme,
      booking: booking,
      online: online,
    );
    if (withRecords == null || !mounted) return;
    _setBusy(true);
    final result = await returnBookingRecordsProvider()
        .deleteBooking(booking, withRecords: withRecords);
    _setBusy(false);
    if (!mounted) return;
    if (!result.isOk) {
      _info(
        theme,
        'Booking Not Deleted',
        result.error ?? 'Please try again.',
      );
      return;
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    await Navigator.of(context).maybePop();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          withRecords
              ? 'Booking and its payments and orders deleted.'
              : 'Booking deleted.',
          style: TextStyle(
            fontSize: theme.mobileTexts.b3.fontSize,
          ),
        ),
      ),
    );
  }

  // Remove the customer. When they paid on this booking from their
  // account, the confirmation also asks (ticked by default) whether to
  // refund that to their account: one refund receipt; their payment
  // receipts stay.
  void removeCustomer(
    ThemeProvider theme,
    BookingRecord booking,
  ) {
    final provider = returnBookingRecordsProvider();
    String money(double v) =>
        formatMoneyMid(amount: v, context: context);
    final name = bookingCustomerText(booking);
    final accountPaid = provider.accountRefundFor(booking);
    final canRefund =
        accountPaid > 0 &&
        provider.canRefundToAccount(booking);
    var refund = canRefund;
    final accountNote =
        accountPaid > 0 && !canRefund
            ? ' ${money(accountPaid)} was paid from their account; with Manage Customer Account off it can\'t be refunded to the account here.'
            : '';
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Remove Customer?',
          message:
              '$name will be removed from this booking. Payments already made stay on the booking, and you can add another customer afterwards.$accountNote',
          actionButtonText: 'Remove',
          content:
              canRefund
                  ? StatefulBuilder(
                    builder:
                        (
                          context,
                          setState,
                        ) => CheckboxListTile(
                          value: refund,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity:
                              ListTileControlAffinity
                                  .leading,
                          onChanged:
                              (v) => setState(
                                () => refund = v ?? false,
                              ),
                          title: Text(
                            'Refund ${money(accountPaid)} to $name\'s account',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b2
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'What they paid from their account on this booking. The booking\'s balance goes up by this amount.',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                            ),
                          ),
                        ),
                  )
                  : null,
          action: () async {
            Navigator.of(confirmContext).pop();
            _setBusy(true);
            final result = await provider.removeCustomer(
              booking,
              refundAccount: refund,
            );
            _setBusy(false);
            if (!result.isOk) {
              _info(
                theme,
                'Customer Not Removed',
                result.error ?? 'Please try again.',
              );
              return;
            }
            _snack(
              result.receipt != null
                  ? 'Customer removed and ${money(accountPaid)} refunded to their account.'
                  : 'Customer removed.',
            );
          },
        );
      },
    );
  }

  // Add a customer to a booking that has none, picked as on Book Room.
  Future<void> addCustomer(
    ThemeProvider theme,
    BookingRecord booking,
  ) async {
    final picked = await showBookingCustomerPicker(
      context: context,
    );
    if (picked == null || !mounted) return;
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Add Customer?',
      message:
          'Are you sure you want to add ${picked.name} to this booking?',
    );
    if (!ok || !mounted) return;
    _setBusy(true);
    final result = await returnBookingRecordsProvider()
        .setCustomer(
          booking.uuid,
          customerUuid: picked.uuid,
          customerName: picked.name,
          customerPhone: picked.phone,
          customerIdNumber: picked.idNumber,
          customerAdditionalInfo: picked.additionalInfo,
        );
    _setBusy(false);
    if (!result.isOk) {
      _info(
        theme,
        'Customer Not Added',
        result.error ?? 'Please try again.',
      );
      return;
    }
    _snack('${picked.name} added to the booking.');
  }

  // Room service: the dialog confirms, then the record is saved here.
  Future<void> saveRoomService(
    ThemeProvider theme,
    BookingRecord booking, {
    BookingRoomService? editing,
  }) async {
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final blocked = roomServiceBlockedReason(
      booking,
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (blocked != null) {
      _info(theme, 'Not Allowed', blocked);
      return;
    }
    final record = await showRoomServiceDialog(
      context: context,
      roomUuid: booking.roomUuid,
      roomName: booking.roomName,
      booking: booking,
      editing: editing,
    );
    if (record == null || !mounted) return;
    _setBusy(true);
    final result = await returnBookingRecordsProvider()
        .saveRoomService(booking.uuid, record);
    _setBusy(false);
    if (!result.isOk) {
      _info(
        theme,
        'Not Saved',
        result.error ?? 'Please try again.',
      );
      return;
    }
    _snack(
      editing == null
          ? 'Room service added.'
          : 'Room service updated.',
    );
  }

  void removeRoomService(
    ThemeProvider theme,
    BookingRecord booking,
    BookingRoomService record,
  ) {
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final blocked = roomServiceBlockedReason(
      booking,
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (blocked != null) {
      _info(theme, 'Not Allowed', blocked);
      return;
    }
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Remove Room Service?',
          message:
              '"${record.note ?? 'Room service'}" on ${formatDateWithTime(record.time)} will be removed from this booking. Are you sure you want to proceed?',
          action: () async {
            Navigator.of(confirmContext).pop();
            _setBusy(true);
            final result =
                await returnBookingRecordsProvider()
                    .removeRoomService(
                      booking.uuid,
                      record.uuid,
                    );
            _setBusy(false);
            if (!result.isOk) {
              _info(
                theme,
                'Not Removed',
                result.error ?? 'Please try again.',
              );
              return;
            }
            _snack('Room service removed.');
          },
        );
      },
    );
  }

  // The manual extra service (note, amount, time, attendant, Pay now or
  // add to the bill), offered while Services is off for the shop (with it
  // on, Order Service is offered instead). Pay now writes a booking
  // payment, so business must be open for Sales & Receipts in the
  // booking's department, as Add Payment.
  Future<void> saveExtraService(
    ThemeProvider theme,
    BookingRecord booking, {
    BookingRoomService? editing,
  }) async {
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final blocked = roomServiceBlockedReason(
      booking,
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (blocked != null) {
      _info(theme, 'Not Allowed', blocked);
      return;
    }
    final res = await showExtraServiceDialog(
      context: context,
      booking: booking,
      editing: editing,
    );
    if (res == null || !mounted) return;
    if (res.payNow) {
      final deptUuid =
          returnShopProvider()
                      .userShop()
                      ?.manageDepartments ==
                  true
              ? (booking.departmentUuid ??
                  currentDepartment()?.uuid)
              : null;
      final sessionOpen = await ensureBusinessOpenForRecord(
        context,
        recordType: BusinessSessionRecordTypes.receipts,
        departmentUuid: deptUuid,
        departmentName: currentDepartment()?.name,
      );
      if (!sessionOpen || !mounted) return;
    }
    _setBusy(true);
    final result = await returnBookingRecordsProvider()
        .addExtraService(
          bookingUuid: booking.uuid,
          service: res.service,
          payNow: res.payNow,
          entries:
              res.payNow && res.paymentChoice != null
                  ? res.paymentChoice!.entriesFor(
                    res.service.amount ?? 0,
                  )
                  : const [],
          selectedBank: res.paymentChoice?.bank,
        );
    _setBusy(false);
    if (!result.isOk) {
      _info(
        theme,
        'Not Saved',
        result.error ?? 'Please try again.',
      );
      return;
    }
    _snack(
      editing == null
          ? (res.payNow
              ? 'Extra service saved & paid.'
              : 'Extra service added to bill.')
          : 'Extra service updated.',
    );
  }

  void removeExtraService(
    ThemeProvider theme,
    BookingRecord booking,
    BookingRoomService record,
  ) {
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final blocked = roomServiceBlockedReason(
      booking,
      isRoomRestricted: room?.ordersRestricted == true,
      restrictedReason: room?.restrictedReason,
    );
    if (blocked != null) {
      _info(theme, 'Not Allowed', blocked);
      return;
    }
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Remove Extra Service?',
          message:
              '"${record.note ?? 'Extra service'}" (${formatMoneyMid(amount: record.amount ?? 0, context: context)}) will be removed from this booking\'s bill. Are you sure you want to proceed?',
          action: () async {
            Navigator.of(confirmContext).pop();
            _setBusy(true);
            final result =
                await returnBookingRecordsProvider()
                    .removeRoomService(
                      booking.uuid,
                      record.uuid,
                    );
            _setBusy(false);
            if (!result.isOk) {
              _info(
                theme,
                'Not Removed',
                result.error ?? 'Please try again.',
              );
              return;
            }
            _snack('Extra service removed.');
          },
        );
      },
    );
  }

  Future<void> editBooking(BookingRecord booking) async {
    if (!booking.holdsRoom) {
      _info(
        returnTheme(context, listen: false),
        'Not Allowed',
        'Only an active or reserved booking can be edited.',
      );
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookRoomPage(booking: booking),
      ),
    );
    _lastAltKey = null;
    if (mounted) {
      final latest = returnBookingRecordsProvider()
          .bookingByUuid(bookingUuid);
      if (latest != null) _projectBookingDetails(latest);
    }
    if (saved == true) _snack('Booking updated.');
  }

  Future<void> checkInBooking(
    ThemeProvider theme,
    BookingRecord booking,
  ) async {
    final now = DateTime.now();
    // Within bookingCheckInTolerance of the start is on time (as checkIn).
    final isEarly = !startsNow(booking.start, now);
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    // As in Book Room: a room that isn't Ready is allowed, after a warning.
    final housekeeping =
        room?.housekeeping ?? RoomHousekeepingStatus.clean;
    final isReady =
        housekeeping == RoomHousekeepingStatus.clean;
    final label = RoomHousekeepingStatus.label(
      housekeeping,
    );

    int? chosenBillingMode;
    double? chosenCustomAmount;

    if (isEarly &&
        booking.bookingType == BookingType.fullTime &&
        !booking.isCustomAmount &&
        room != null) {
      final choice = await showEarlyCheckInChargeDialog(
        context: context,
        booking: booking,
        room: room,
        checkInTime: now,
        housekeepingWarning:
            isReady
                ? null
                : '${booking.roomName} is currently marked "$label".',
      );
      if (choice == null || !mounted) return;
      chosenBillingMode = choice.billingMode;
      chosenCustomAmount = choice.customAmount;
    } else {
      final message =
          isEarly
              ? '${bookingCustomerText(booking)} is checking in before ${formatDateWithTime(booking.start)}. Checking in now will immediately make ${booking.roomName} Active, update the stay start to Now, and recalculate the bill to include the early check-in.'
              : 'Check in ${bookingCustomerText(booking)} to ${booking.roomName}?';
      final ok = await confirmHotelAction(
        context: context,
        theme: theme,
        title:
            !isReady
                ? 'Room $label'
                : isEarly
                ? 'Early Check-In?'
                : 'Check In Guest?',
        message:
            isReady
                ? message
                : '${booking.roomName} is currently marked "$label". $message',
        actionButtonText:
            isReady ? null : 'Check In Anyway',
      );
      if (!ok || !mounted) return;
    }

    _setBusy(true);
    final res = await returnBookingRecordsProvider()
        .checkIn(
          booking,
          billingMode: chosenBillingMode,
          extraHoursCustomAmount: chosenCustomAmount,
        );
    _setBusy(false);
    if (!res.isOk) {
      final msg =
          res.conflicts != null && !res.conflicts!.isEmpty
              ? 'This room is not available between now and ${formatDateWithTime(booking.start)}.'
              : (res.error ?? 'Please try again.');
      _info(theme, 'Not Checked In', msg);
      return;
    }
    _snack('Guest checked in.');
  }

  Future<void> markNoShowBooking(
    ThemeProvider theme,
    BookingRecord booking,
  ) async {
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Mark No-Show?',
      message:
          'Mark ${bookingCustomerText(booking)} as No-Show and free ${booking.roomName}?',
    );
    if (!ok || !mounted) return;
    _setBusy(true);
    final res = await returnBookingRecordsProvider()
        .markNoShow(booking);
    _setBusy(false);
    if (!res.isOk) {
      _info(
        theme,
        'Not Updated',
        res.error ?? 'Please try again.',
      );
      return;
    }
    _snack('Booking marked as No-Show.');
  }

  Future<void> rebookBooking(BookingRecord booking) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookRoomPage(rebookFrom: booking),
      ),
    );
    _lastAltKey = null;
    if (mounted) {
      final latest = returnBookingRecordsProvider()
          .bookingByUuid(bookingUuid);
      if (latest != null) _projectBookingDetails(latest);
    }
    if (saved == true) _snack('Booking created.');
  }

  // What happens to the amount, for the check-out confirmation.
  String _checkOutAmountText(
    BookingRecord booking,
    BookingCheckOut out,
  ) {
    String money(double v) =>
        formatMoneyMid(amount: v, context: context);
    if (!out.recalculated) {
      return 'The amount stays ${money(booking.amount)}.';
    }
    if (out.keptAtPaid) {
      return 'For the time stayed the amount would be ${money(out.stayedAmount!)}, but it can\'t go below the ${money(booking.paid)} already paid, so it becomes ${money(out.amount)} (was ${money(booking.amount)}).';
    }
    return 'The amount is recalculated for the time stayed: ${money(out.amount)} (was ${money(booking.amount)}).';
  }

  // Check Out and Cancel wait while the booking's New Order or Order
  // Service has lines not checked out (neither can be opened afterwards).
  // True when there are none, or once Discard Order has discarded them.
  Future<bool> _newOrderCleared(
    ThemeProvider theme,
    BookingRecord booking,
  ) async {
    final sales = returnSalesProvider();
    final pending = pendingBookingCartText(
      items: sales.bookingCartItemCount(booking.uuid),
      services: sales.bookingCartItemCount(
        booking.uuid,
        kind: BookingCartKind.services,
      ),
    );
    if (pending == null) return true;
    var discard = false;
    await showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: pending.title,
          message: pending.message,
          actionButtonText: 'Discard Order',
          action: () {
            discard = true;
            Navigator.of(confirmContext).pop();
          },
        );
      },
    );
    if (!discard) return false;
    await sales.discardBookingCart(booking.uuid);
    return mounted;
  }

  Future<void> checkOut(
    ThemeProvider theme,
    BookingRecord booking,
  ) async {
    if (!await _newOrderCleared(theme, booking)) return;
    if (!mounted) return;
    // Past the booked end and the grace period: the charge comes first.
    final overstay = returnBookingRecordsProvider()
        .overstayChargeOf(booking);
    var overstayAmount = 0.0;
    if (overstay != null) {
      final chosen = await showOverstayChargeDialog(
        context: context,
        booking: booking,
        charge: overstay,
      );
      if (chosen == null || !mounted) return;
      overstayAmount = chosen;
    }
    final overstayText =
        overstay == null
            ? ''
            : overstayAmount > 0
            ? ' An overstay charge of ${formatMoneyMid(amount: overstayAmount, context: context)} is added to the bill.'
            : ' No overstay charge is added.';
    final out = checkOutFor(booking, DateTime.now());
    showDialog(
      context: context,
      builder: (confirmContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Check Out?',
          message:
              'The booking ends at ${formatDateWithTime(out.end)} and ${booking.roomName} is free from then. ${_checkOutAmountText(booking, out)}$overstayText Are you sure you want to proceed?',
          action: () async {
            Navigator.of(confirmContext).pop();
            _setBusy(true);
            final result =
                await returnBookingRecordsProvider()
                    .checkOut(
                      booking,
                      overstay: overstay,
                      overstayAmount: overstayAmount,
                    );
            _setBusy(false);
            if (result.isOk) {
              _snack('Checked out.');
              final updated = result.booking;
              if (updated != null &&
                  offerPaymentAfterCheckOut(
                    returnBookingRecordsProvider()
                        .bookingMoneyFor(updated),
                  )) {
                _offerPayment(theme, updated);
              }
            } else {
              _info(
                theme,
                'Not Checked Out',
                result.error ?? 'Please try again.',
              );
            }
          },
        );
      },
    );
  }

  // After check out, when money is still owed and the user may take
  // booking payments (offerPaymentAfterCheckOut): Add Payment opens the
  // usual payment dialog.
  void _offerPayment(
    ThemeProvider theme,
    BookingRecord booking,
  ) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          title: 'Balance Remaining',
          message:
              'Checked out. ${formatMoneyMid(amount: returnBookingRecordsProvider().bookingMoneyFor(booking).balance, context: context)} is still owed on this booking. Would you like to add a payment now?',
          actionButtonText: 'Add Payment',
          action: () {
            Navigator.of(dialogContext).pop();
            addPayment(booking);
          },
        );
      },
    );
  }

  Future<void> cancel(
    ThemeProvider theme,
    BookingRecord booking,
  ) async {
    if (!await _newOrderCleared(theme, booking)) return;
    if (!mounted) return;
    final result = await showCancelBookingDialog(
      context: context,
      booking: booking,
    );
    if (result == null) return;
    _snack(
      result.receipt == null
          ? 'Booking cancelled.'
          : 'Booking cancelled and refund saved.',
    );
  }

  //
  // Body
  //

  Widget detailsBody(ThemeProvider theme) {
    final provider = returnBookingRecordsProvider(
      context: context,
    );
    // Receipts list and the rooms' status timer.
    returnReceiptProvider(context);
    returnRoomsProvider(context: context);
    // The Orders section.
    returnInvoicesProvider(context: context);
    returnOrdersProvider(context: context);
    final booking = provider.bookingByUuid(bookingUuid);
    if (booking == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 60),
        child: EmptyWidgetDisplayOnly(
          title: 'Booking Not Found',
          subText: 'This booking may have been deleted.',
          icon: Icons.event_note_rounded,
          theme: theme,
          height: 35,
        ),
      );
    }
    final now = DateTime.now();
    // The booking's payments and refunds, and its invoices' payments,
    // scoped to receipts the current user is allowed to view.
    final totalPaymentsCount =
        provider.receiptsForBooking(booking.uuid).length +
        provider.invoicePaymentsForBooking(booking.uuid).length;
    final receipts = provider.visiblePaymentsForBooking(booking.uuid);
    final money = provider.bookingMoneyFor(booking);
    final room = returnRoomsProvider(
      context: context,
    ).roomByUuid(booking.roomUuid);
    final roomImages =
        room?.effectiveImageUrls ?? const <String>[];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _projectBookingDetails(booking);
    });
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(theme, booking, now),
            if (room?.ordersRestricted == true) ...[
              const SizedBox(height: 12),
              _restrictedBanner(theme, room!),
            ],
            if (roomImages.isNotEmpty) ...[
              const SizedBox(height: 15),
              _roomPicturesSection(
                theme,
                roomName: booking.roomName,
                roomUuid: room?.uuid ?? booking.roomUuid,
                images: roomImages,
              ),
            ],
            const SizedBox(height: 15),
            _actions(theme, booking, money, now),
            const SizedBox(height: 25),
            _moneySection(theme, booking, money),
            const SizedBox(height: 25),
            _paymentsSection(
              theme,
              receipts,
              hasHiddenPayments:
                  receipts.isEmpty && totalPaymentsCount > 0,
            ),
            const SizedBox(height: 25),
            _ordersSection(theme, booking),
            const SizedBox(height: 25),
            _extraServicesSection(theme, booking),
            const SizedBox(height: 25),
            _roomServiceSection(theme, booking),
            const SizedBox(height: 25),
            RoomReportsSectionCard(
              theme: theme,
              booking: booking,
            ),
            const SizedBox(height: 25),
            _section(theme, 'Price'),
            const SizedBox(height: 8),
            BookingPriceBreakdown(
              theme: theme,
              price: bookingPriceOf(booking),
              bookingType: booking.bookingType,
            ),
            const SizedBox(height: 25),
            _infoSection(theme, booking),
            const SizedBox(height: 30),
            _deleteButton(theme, booking),
            const SizedBox(height: 20),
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
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 80),
              child: CircularProgressIndicator(
                color: theme.lightModeColor.prColor300,
              ),
            ),
          ),
      ],
    );
  }

  Widget _section(
    ThemeProvider theme,
    String text, {
    Widget? trailing,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.2,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Color _headerAccentColor(BookingState state) {
    switch (state) {
      case BookingState.active:
        return Colors.green.shade600;
      case BookingState.reserved:
        return Colors.indigo.shade400;
      case BookingState.upcoming:
        return Colors.blue.shade500;
      case BookingState.ended:
        return Colors.orange.shade500;
      case BookingState.awaitingCheckIn:
        return Colors.amber.shade700;
      case BookingState.checkedOut:
      case BookingState.noShow:
      case BookingState.notCheckedIn:
        return Colors.grey.shade400;
      case BookingState.cancelled:
        return Colors.red.shade400;
    }
  }

  Widget _header(
    ThemeProvider theme,
    BookingRecord booking,
    DateTime now,
  ) {
    final state = bookingStateOf(booking, now);
    final accent = _headerAccentColor(state);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4.5,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(14),
                  bottomLeft: Radius.circular(14),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Builder(
                      builder: (context) {
                        final isMobile =
                            screenWidth(context) <
                            mobileScreen;
                        final leftSection = Row(
                          mainAxisSize:
                              isMobile
                                  ? MainAxisSize.max
                                  : MainAxisSize.min,
                          crossAxisAlignment:
                              CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                borderRadius:
                                    BorderRadius.circular(
                                      11,
                                    ),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end:
                                      Alignment.bottomRight,
                                  colors: [
                                    accent.withValues(
                                      alpha: 0.16,
                                    ),
                                    accent.withValues(
                                      alpha: 0.06,
                                    ),
                                  ],
                                ),
                                border: Border.all(
                                  color: accent.withValues(
                                    alpha: 0.22,
                                  ),
                                ),
                              ),
                              child: Icon(
                                Icons.king_bed_rounded,
                                size: 22,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment
                                        .start,
                                children: [
                                  Text(
                                    booking.roomName,
                                    maxLines: 1,
                                    overflow:
                                        TextOverflow
                                            .ellipsis,
                                    style: TextStyle(
                                      fontSize:
                                          theme
                                              .mobileTexts
                                              .h4
                                              .fontSize,
                                      fontWeight:
                                          FontWeight.bold,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${BookingType.label(booking.bookingType)}  •  ${billedTimeText(bookingPriceOf(booking), booking.bookingType)}',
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
                                          FontWeight.w500,
                                      color:
                                          Colors
                                              .grey
                                              .shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                        return SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment:
                                WrapAlignment.spaceBetween,
                            crossAxisAlignment:
                                WrapCrossAlignment.center,
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              if (isMobile)
                                SizedBox(
                                  width: double.infinity,
                                  child: leftSection,
                                )
                              else
                                leftSection,
                              BookingChip.state(
                                state,
                                theme,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      thickness: 0.7,
                      color: Colors.grey.shade200,
                    ),
                    const SizedBox(height: 10),
                    _customerLine(theme, booking),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 14 * 0.8,
                          color:
                              theme
                                  .lightModeColor
                                  .secColor200,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            bookingDatesText(booking),
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize *
                                  0.8,
                              color:
                                  theme
                                      .lightModeColor
                                      .secColor200,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (bookingCheckInText(booking) !=
                        null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.login_rounded,
                            size: 14,
                            color:
                                booking.isReserved
                                    ? Colors.amber.shade800
                                    : Colors.grey.shade700,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              bookingCheckInText(booking)!,
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                                color:
                                    booking.isReserved
                                        ? Colors
                                            .brown
                                            .shade700
                                        : Colors
                                            .grey
                                            .shade800,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (booking.isCancelled) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius:
                              BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.red.shade200,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.cancel_outlined,
                              size: 16,
                              color: Colors.red.shade700,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Cancelled${booking.cancelledAt == null ? '' : ' on ${formatDateWithTime(booking.cancelledAt!)}'}${booking.cancelReason?.trim().isNotEmpty == true ? ': ${booking.cancelReason!.trim()}' : ''}',
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                  color:
                                      Colors.red.shade800,
                                  fontWeight:
                                      FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // The customer, with X to remove them or Add Customer when there is
  // none (only while the booking holds the room).
  Widget _customerLine(
    ThemeProvider theme,
    BookingRecord booking,
  ) {
    final canChange =
        customerChangeBlockedReason(booking) == null &&
        authorization(
          authorized: Authorizations().updateBookings,
        );
    final hasCustomer =
        booking.customerUuid != null ||
        booking.customerName != null;
    final savedCustomer =
        booking.customerUuid != null
            ? returnCustomersSingle().customers
                .where(
                  (c) => c.uuid == booking.customerUuid,
                )
                .firstOrNull
            : null;
    final effectivePhone =
        (booking.customerPhone?.trim().isNotEmpty ?? false)
            ? booking.customerPhone!.trim()
            : ((savedCustomer?.phone.trim().isNotEmpty ??
                    false)
                ? savedCustomer!.phone.trim()
                : null);
    final effectiveId =
        (booking.customerIdNumber?.trim().isNotEmpty ??
                false)
            ? booking.customerIdNumber!.trim()
            : ((savedCustomer?.idNumber
                        ?.trim()
                        .isNotEmpty ??
                    false)
                ? savedCustomer!.idNumber!.trim()
                : null);
    final effectiveAdditionalInfo =
        (booking.customerAdditionalInfo?.trim().isNotEmpty ??
                false)
            ? booking.customerAdditionalInfo!.trim()
            : null;
    final subParts = <String>[
      if (effectivePhone != null) 'Phone: $effectivePhone',
      if (effectiveId != null) 'ID: $effectiveId',
      if (effectiveAdditionalInfo != null)
        'Info: $effectiveAdditionalInfo',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.person_outline_rounded,
              size: 16,
              color:
                  hasCustomer
                      ? theme.lightModeColor.prColor300
                      : Colors.grey.shade500,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                bookingCustomerText(booking),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.w600,
                  color:
                      hasCustomer
                          ? Colors.black87
                          : Colors.grey.shade600,
                ),
              ),
            ),
            if (canChange && hasCustomer) ...[
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Remove Customer',
                mouseCursor: SystemMouseCursors.click,
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 28,
                  minHeight: 28,
                ),
                onPressed:
                    isBusy
                        ? null
                        : () =>
                            removeCustomer(theme, booking),
                icon: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: Colors.red.shade600,
                ),
              ),
            ],
            if (canChange && !hasCustomer) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                ),
                onPressed:
                    isBusy
                        ? null
                        : () => addCustomer(theme, booking),
                icon: const Icon(
                  Icons.person_add_alt_1_outlined,
                  size: 16,
                ),
                label: Text(
                  'Add Customer',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (hasCustomer && subParts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(
              left: 24,
              top: 2,
            ),
            child: Text(
              subParts.join('  •  '),
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade700,
              ),
            ),
          ),
      ],
    );
  }

  // Add Payment while the room or the booking's invoices owe money
  // (combined balance).
  Widget _actions(
    ThemeProvider theme,
    BookingRecord booking,
    BookingMoney money,
    DateTime now,
  ) {
    final canPay = money.owes;
    // The room's overpayment less what the invoices still owe.
    final refundable =
        booking.isCancelled
            ? 0.0
            : overpaidAmount(
              booking,
              invoicesOwed: money.invoicesOwed,
            );
    final isOverstay =
        booking.isCheckedIn && !booking.end.isAfter(now);
    final buttons = <Widget>[
      if (booking.isReserved) ...[
        if (authorization(
          authorized: Authorizations().checkInBookings,
        ))
          _outlinedButton(
            theme,
            text: 'Check In',
            icon: Icons.login_rounded,
            color: Colors.green.shade700,
            onTap: () => checkInBooking(theme, booking),
          ),
        if (authorization(
          authorized: Authorizations().cancelBookings,
        ))
          _outlinedButton(
            theme,
            text: 'No-Show',
            icon: Icons.person_off_outlined,
            color: Colors.orange.shade800,
            onTap: () => markNoShowBooking(theme, booking),
          ),
      ],
      if (booking.holdsRoom &&
          authorization(
            authorized: Authorizations().updateBookings,
          ))
        _outlinedButton(
          theme,
          text: isOverstay ? 'Extend Stay' : 'Edit',
          icon: Icons.edit_outlined,
          color: theme.lightModeColor.prColor300,
          onTap: () => editBooking(booking),
        ),
      if (canCheckOut(booking, now) &&
          authorization(
            authorized: Authorizations().checkOutBookings,
          ))
        _outlinedButton(
          theme,
          text: 'Check Out',
          icon: Icons.logout_rounded,
          color: theme.lightModeColor.prColor300,
          onTap: () => checkOut(theme, booking),
        ),
      if (booking.holdsRoom &&
          !isOverstay &&
          authorization(
            authorized: Authorizations().cancelBookings,
          ))
        _outlinedButton(
          theme,
          text: 'Cancel',
          icon: Icons.cancel_outlined,
          color: Colors.red.shade600,
          onTap: () => cancel(theme, booking),
        ),
      if ((!booking.holdsRoom || isOverstay) &&
          authorization(
            authorized: Authorizations().createBookings,
          ))
        _outlinedButton(
          theme,
          text: 'Rebook',
          icon: Icons.replay_rounded,
          color: theme.lightModeColor.prColor300,
          onTap: () => rebookBooking(booking),
        ),
    ];
    final hasPrimaryPay =
        canPay &&
        authorization(
          authorized:
              Authorizations().manageBookingPayments,
        );
    final waivable =
        canPay
            ? returnBookingRecordsProvider().waivableBalanceFor(booking)
            : 0.0;
    final hasWaiveBalance =
        waivable > bookingMoneyTolerance &&
        authorization(
          authorized:
              Authorizations().waiveBookingBalance,
        );
    final hasRefund =
        refundable > bookingMoneyTolerance &&
        authorization(
          authorized:
              Authorizations().manageBookingPayments,
        );
    final showCheckOutHint =
        booking.holdsRoom &&
        booking.end.isAfter(now) &&
        !canCheckOut(booking, now);

    if (!hasPrimaryPay &&
        !hasWaiveBalance &&
        !hasRefund &&
        buttons.isEmpty &&
        !showCheckOutHint) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (hasPrimaryPay)
            MainButtonP(
              themeProvider: theme,
              text: 'Add Payment',
              action: () => addPayment(booking),
            ),
          if (hasWaiveBalance)
            _outlinedButton(
              theme,
              text: 'Waive Balance',
              icon: Icons.money_off_csred_rounded,
              color: Colors.teal.shade700,
              onTap: () => waiveBalance(theme, booking),
            ),
          if (hasRefund)
            _outlinedButton(
              theme,
              text:
                  'Refund Overpayment (${formatMoneyMid(amount: refundable, context: context)})',
              icon: Icons.undo_rounded,
              color: Colors.purple.shade700,
              onTap: () => refundOverpayment(booking),
            ),
          if (buttons.isNotEmpty)
            LayoutBuilder(
              builder: (context, constraints) {
                const gap = 10.0;
                final isMobile =
                    screenWidth(context) < mobileScreen;
                final cols =
                    isMobile
                        ? (buttons.length == 1 ? 1 : 2)
                        : buttons.length;
                final itemWidth = ((constraints.maxWidth -
                            gap * (cols - 1)) /
                        cols)
                    .clamp(0.0, constraints.maxWidth);
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final b in buttons)
                      SizedBox(width: itemWidth, child: b),
                  ],
                );
              },
            ),
          if (showCheckOutHint)
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: Colors.grey.shade600,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    booking.isReserved
                        ? 'Check the guest in first to check out.'
                        : 'Check out is available once the booking has started.',
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  // Room (the booking's amount), Items (sales, invoices, and orders as
  // far as delivered), their Total, what was Paid on both, and the
  // Balance (bookingMoneyOf).
  Widget _roomPicturesSection(
    ThemeProvider theme, {
    required String roomName,
    required String roomUuid,
    required List<String> images,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        _section(theme, 'Room Pictures'),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: images.length,
            separatorBuilder:
                (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap:
                    () => showFullItemImageDialog(
                      context,
                      itemName: roomName,
                      imageUrls: images,
                      initialIndex: i,
                      onPageChanged:
                          (idx) => _projectRoomGallery(
                            roomName,
                            images,
                            idx,
                          ),
                      onClose: () {
                        if (mounted) {
                          final latest =
                              returnBookingRecordsProvider()
                                  .bookingByUuid(
                                    bookingUuid,
                                  );
                          if (latest != null)
                            _projectBookingDetails(latest);
                        }
                      },
                    ),
                child: ItemImageWidget(
                  itemUuid: roomUuid,
                  imageUrl: images[i],
                  allImageUrls: images,
                  itemName: roomName,
                  width: 80,
                  height: 80,
                  borderRadius: 8,
                  fallbackIcon: Icons.hotel_rounded,
                  enableClickToEnlarge: false,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _moneySection(
    ThemeProvider theme,
    BookingRecord booking,
    BookingMoney totals,
  ) {
    String money(double v) =>
        formatMoneyMid(amount: v, context: context);
    final balance = totals.balance;
    final status = totals.status;
    final overpaid =
        status == BookingPaymentStatus.overpaid;
    final rows = <(String, String, Color?)>[
      ('Room', money(totals.room), null),
      if (totals.overstay > 0)
        (
          overstayChargeLabel(booking),
          money(totals.overstay),
          null,
        ),
      if (totals.extraServicesTotal > 0)
        (
          'Extra Services',
          money(totals.extraServicesTotal),
          null,
        ),
      ('Items', money(totals.items), null),
      ('Total', money(totals.total), null),
      ('Paid', money(totals.paid), null),
      if (!booking.isCancelled)
        (
          overpaid ? 'Overpaid by' : 'Balance',
          money(overpaid ? -balance : balance),
          overpaid
              ? Colors.purple.shade800
              : balance > bookingMoneyTolerance
              ? Colors.red.shade800
              : Colors.green.shade800,
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(
          theme,
          'Payment',
          trailing:
              booking.isCancelled
                  ? null
                  : BookingChip.payment(status, theme),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            spacing: 6,
            children: [
              for (final row in rows) ...[
                if (row.$1 == 'Total')
                  Divider(
                    height: 6,
                    color: Colors.grey.shade200,
                  ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ),
                    Text(
                      row.$2,
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                        color: row.$3,
                      ),
                    ),
                  ],
                ),
              ],
              if (isCheckingPayments)
                Row(
                  spacing: 8,
                  children: [
                    SizedBox(
                      height: 12,
                      width: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color:
                            theme.lightModeColor.prColor300,
                      ),
                    ),
                    Text(
                      'Checking payments with the server...',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _paymentsSection(
    ThemeProvider theme,
    List<TempMainReceipt> receipts, {
    bool hasHiddenPayments = false,
  }) {
    final rejected =
        returnReceiptProviderSingle()
            .rejectedReceipts()
            .map((r) => r.uuid)
            .toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(theme, 'Payments and Refunds'),
        const SizedBox(height: 8),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          clipBehavior: Clip.antiAlias,
          child:
              receipts.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      hasHiddenPayments
                          ? 'No payments recorded by you yet.'
                          : 'No payments yet.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (
                        var i = 0;
                        i < receipts.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade300,
                          ),
                        _receiptRow(
                          theme,
                          receipts[i],
                          rejected.contains(
                            receipts[i].uuid,
                          ),
                        ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _receiptRow(
    ThemeProvider theme,
    TempMainReceipt receipt,
    bool isRejected,
  ) {
    final isRefund =
        receipt.salesTypeIndex == BookingReceiptType.refund;
    final isInvoicePayment = receipt.invoiceUuid != null;
    final methods = receipt
        .displayPayments()
        .map((p) => p.method)
        .toSet()
        .join(', ');
    return ListTile(
      dense: true,
      mouseCursor: SystemMouseCursors.click,
      onTap: () => openReceipt(receipt),
      title: Text(
        '${isRefund
            ? 'Refund'
            : isInvoicePayment
            ? 'Invoice payment'
            : 'Payment'}  |  $methods',
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${formatDateWithTime(receipt.createdAt)}${receipt.staffName == null ? '' : '  |  ${receipt.staffName}'}${isRejected ? '\nRejected by the server, waiting on this device' : ''}',
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          color: isRejected ? Colors.red.shade700 : null,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Text(
            formatMoneyMid(
              amount: receipt.getTotalRevenue(),
              context: context,
            ),
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
              color:
                  isRefund
                      ? Colors.red.shade700
                      : theme.lightModeColor.prColor300,
            ),
          ),
          Icon(
            Icons.arrow_forward_ios_rounded,
            size: 14,
            color: Colors.grey.shade500,
          ),
        ],
      ),
    );
  }

  // Sales, invoices and orders made from this booking, newest first.
  // New Order while the booking holds the room (upcoming included), for
  // staff who can make sales.
  Widget _restrictedBanner(
    ThemeProvider theme,
    RoomClass room,
  ) {
    final reason = room.restrictedReason?.trim();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.red.shade300),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Icon(
            Icons.block_rounded,
            size: 20,
            color: Colors.red.shade700,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  'Room Orders Restricted',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b2.fontSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.red.shade900,
                  ),
                ),
                Text(
                  reason != null && reason.isNotEmpty
                      ? 'No order, extra service, or room service can be entered ($reason).'
                      : 'No order, extra service, or room service can be entered for this room.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.red.shade800,
                  ),
                ),
              ],
            ),
          ),
          if (canRestrictRoomOrders())
            TextButton(
              onPressed:
                  isBusy
                      ? null
                      : () => toggleRoomRestriction(
                        theme,
                        room,
                      ),
              child: Text(
                'Allow',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                  fontWeight: FontWeight.bold,
                  color: Colors.red.shade900,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // New Order's sales, invoices and orders; service orders are under
  // Extra Services.
  Widget _ordersSection(
    ThemeProvider theme,
    BookingRecord booking,
  ) {
    final entries = bookingItemOrders(
      returnBookingRecordsProvider().ordersForBooking(
        booking.uuid,
      ),
    );
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final canOrder =
        newOrderBlockedReason(
              holdsRoom: booking.holdsRoom,
              isCancelled: booking.isCancelled,
              isEnded:
                  booking.holdsRoom &&
                  !booking.end.isAfter(DateTime.now()),
              isRoomRestricted:
                  room?.ordersRestricted == true,
              restrictedReason: room?.restrictedReason,
            ) ==
            null &&
        authorization(
          authorized: Authorizations().makeSale,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(
          theme,
          'Orders',
          trailing:
              canOrder
                  ? TextButton.icon(
                    onPressed:
                        isBusy
                            ? null
                            : () => newOrder(booking),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      'Order Items',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                      ),
                    ),
                  )
                  : null,
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          clipBehavior: Clip.antiAlias,
          child:
              entries.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(15),
                    child: Text(
                      'No orders yet.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (
                        var i = 0;
                        i < entries.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade300,
                          ),
                        BookingOrderTile(
                          theme: theme,
                          entry: entries[i],
                          onTap:
                              () => openOrder(entries[i]),
                        ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  // Services on: new extra services are ordered with Order Service, and
  // those recorded manually (notes kept on the booking) are read-only:
  // they can only be removed. Services off: the manual Add, as before
  // Services, and those can be edited (tap) and removed. Either way both
  // kinds are listed and counted.
  Widget _extraServicesSection(
    ThemeProvider theme,
    BookingRecord booking,
  ) {
    final servicesOn = returnShopProvider().isServicesOn();
    final rows = bookingExtraServiceLines(
      booking,
      returnBookingRecordsProvider().ordersForBooking(
        booking.uuid,
      ),
    );
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final canChange =
        roomServiceBlockedReason(
              booking,
              isRoomRestricted:
                  room?.ordersRestricted == true,
              restrictedReason: room?.restrictedReason,
            ) ==
            null &&
        authorization(
          authorized:
              Authorizations().manageBookingExtraServices,
        );
    final canOrder = canOrderService(booking);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(
          theme,
          'Extra Services',
          trailing:
              servicesOn
                  ? (canOrder
                      ? TextButton.icon(
                        onPressed:
                            isBusy
                                ? null
                                : () =>
                                    orderService(booking),
                        icon: const Icon(
                          Icons.add,
                          size: 18,
                        ),
                        label: Text(
                          'Order Service',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                          ),
                        ),
                      )
                      : null)
                  : (canChange
                      ? TextButton.icon(
                        onPressed:
                            isBusy
                                ? null
                                : () => saveExtraService(
                                  theme,
                                  booking,
                                ),
                        icon: const Icon(
                          Icons.add,
                          size: 18,
                        ),
                        label: Text(
                          'Add',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                          ),
                        ),
                      )
                      : null),
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          clipBehavior: Clip.antiAlias,
          child:
              rows.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'No extra services yet.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (
                        var i = 0;
                        i < rows.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade300,
                          ),
                        if (rows[i].legacy != null)
                          _extraServiceRow(
                            theme,
                            booking,
                            rows[i].legacy!,
                            canChange,
                            servicesOn: servicesOn,
                          )
                        else
                          _serviceOrderLineRow(
                            theme,
                            rows[i],
                          ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  // A line of a service order: the service, its quantity, the order it
  // is on and where that stands (Paid / Balance), and its status (changed
  // here as on the receipt and invoice pages). Tapping opens the order.
  Widget _serviceOrderLineRow(
    ThemeProvider theme,
    BookingExtraServiceLine row,
  ) {
    final entry = row.order!;
    String money(double v) =>
        formatMoneyMid(amount: v, context: context);
    final doneBy =
        row.doneBy != null ? '  |  ${row.doneBy}' : '';
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      onTap: isBusy ? null : () => openOrder(entry),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 8,
        ),
        child: Row(
          spacing: 10,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    row.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade700,
                      ),
                      children: [
                        TextSpan(
                          text:
                              '${serviceQuantityLabel(row.quantity, row.unit)}  |  ${entry.label} #${entry.number}  |  ',
                        ),
                        TextSpan(
                          text: bookingOrderStatusText(
                            entry,
                            money,
                          ),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color:
                                switch (bookingOrderStatus(
                                  entry,
                                )) {
                                  BookingOrderStatus.paid ||
                                  BookingOrderStatus
                                      .delivered =>
                                    Colors.green.shade700,
                                  BookingOrderStatus
                                      .partPaid ||
                                  BookingOrderStatus
                                      .partDelivered ||
                                  BookingOrderStatus
                                      .notDelivered =>
                                    Colors.orange.shade800,
                                  BookingOrderStatus
                                      .unpaid =>
                                    Colors.red.shade700,
                                },
                          ),
                        ),
                        TextSpan(
                          text:
                              '\n${formatDateWithTime(row.time)}$doneBy',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 130,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 4,
                children: [
                  Text(
                    money(row.total),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.bold,
                      color:
                          theme.lightModeColor.prColor300,
                    ),
                  ),
                  ServiceStatusControl(
                    line: row.line!,
                    receiptUuid: entry.receipt?.uuid,
                    invoiceUuid: entry.invoice?.uuid,
                    theme: theme,
                    onChanged: (_) {
                      if (mounted) setState(() {});
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // A manual extra service. Services on: recorded before Services,
  // read-only, can be removed. Services off: tap to edit, as before.
  Widget _extraServiceRow(
    ThemeProvider theme,
    BookingRecord booking,
    BookingRoomService record,
    bool canChange, {
    required bool servicesOn,
  }) {
    final amountText = formatMoneyMid(
      amount: record.amount ?? 0,
      context: context,
    );
    final staffPart =
        record.subStaffName != null
            ? '  |  ${record.subStaffName}'
            : '';
    final canEdit = canChange && !servicesOn;
    return ListTile(
      dense: true,
      mouseCursor:
          canEdit ? SystemMouseCursors.click : null,
      onTap:
          canEdit && !isBusy
              ? () => saveExtraService(
                theme,
                booking,
                editing: record,
              )
              : null,
      title: Text(
        record.note ?? 'Extra service',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        servicesOn
            ? '${formatDateWithTime(record.time)}$staffPart\nRecorded before Services'
            : '${formatDateWithTime(record.time)}$staffPart',
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            amountText,
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
              color: theme.lightModeColor.prColor300,
            ),
          ),
          if (canChange)
            IconButton(
              tooltip: 'Remove',
              mouseCursor: SystemMouseCursors.click,
              onPressed:
                  isBusy
                      ? null
                      : () => removeExtraService(
                        theme,
                        booking,
                        record,
                      ),
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: Colors.red.shade600,
              ),
            ),
        ],
      ),
    );
  }

  // Latest first. Add, edit (tap) and remove, except on a cancelled
  // booking.
  Widget _roomServiceSection(
    ThemeProvider theme,
    BookingRecord booking,
  ) {
    final records = roomServicesNewestFirst(booking);
    final room = returnRoomsProvider().roomByUuid(
      booking.roomUuid,
    );
    final canChange =
        roomServiceBlockedReason(
              booking,
              isRoomRestricted:
                  room?.ordersRestricted == true,
              restrictedReason: room?.restrictedReason,
            ) ==
            null &&
        authorization(
          authorized:
              Authorizations().manageBookingRoomServices,
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(
          theme,
          'Room Service',
          trailing:
              canChange
                  ? TextButton.icon(
                    onPressed:
                        isBusy
                            ? null
                            : () => saveRoomService(
                              theme,
                              booking,
                            ),
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(
                      'Add',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                      ),
                    ),
                  )
                  : null,
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          clipBehavior: Clip.antiAlias,
          child:
              records.isEmpty
                  ? Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'No room service yet.',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  )
                  : Column(
                    children: [
                      for (
                        var i = 0;
                        i < records.length;
                        i++
                      ) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade300,
                          ),
                        _roomServiceRow(
                          theme,
                          booking,
                          records[i],
                          canChange,
                        ),
                      ],
                    ],
                  ),
        ),
      ],
    );
  }

  Widget _roomServiceRow(
    ThemeProvider theme,
    BookingRecord booking,
    BookingRoomService record,
    bool canChange,
  ) {
    return ListTile(
      dense: true,
      mouseCursor:
          canChange ? SystemMouseCursors.click : null,
      onTap:
          canChange && !isBusy
              ? () => saveRoomService(
                theme,
                booking,
                editing: record,
              )
              : null,
      title: Text(
        record.note ?? 'Room service',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        '${formatDateWithTime(record.time)}  |  ${record.subStaffName ?? 'No attendant'}',
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
        ),
      ),
      trailing:
          canChange
              ? IconButton(
                tooltip: 'Remove Room Service',
                mouseCursor: SystemMouseCursors.click,
                onPressed:
                    isBusy
                        ? null
                        : () => removeRoomService(
                          theme,
                          booking,
                          record,
                        ),
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: Colors.red.shade600,
                ),
              )
              : null,
    );
  }

  // Red once the booking is cancelled or checked out; grey before, and
  // tapping it then says why.
  Widget _deleteButton(
    ThemeProvider theme,
    BookingRecord booking,
  ) {
    if (!authorization(
      authorized: Authorizations().deleteBookings,
    )) {
      return const SizedBox.shrink();
    }
    final blocked =
        deleteBookingBlockedReason(booking) != null;
    return Row(
      children: [
        Expanded(
          child: _outlinedButton(
            theme,
            text: 'Delete Booking',
            icon: Icons.delete_outline_rounded,
            color:
                blocked
                    ? Colors.grey.shade500
                    : Colors.red.shade600,
            onTap:
                isBusy
                    ? () {}
                    : () => deleteBooking(theme, booking),
          ),
        ),
      ],
    );
  }

  Widget _infoSection(
    ThemeProvider theme,
    BookingRecord booking,
  ) {
    final checkedInAt = checkInTimeOf(booking);
    final checkedOutAt =
        booking.checkedOutAt ??
        (booking.status == BookingStatus.checkedOut
            ? booking.end
            : null);
    final rows = <(String, String)>[
      ('Booked', formatDateWithTime(booking.createdAt)),
      if (booking.staffName != null)
        ('Booked By', booking.staffName!),
      if (checkedInAt != null)
        ('Checked In', formatDateWithTime(checkedInAt))
      else if (booking.isReserved)
        ('Checked In', 'Not checked in yet')
      else
        ('Checked In', 'Nil'),
      (
        'Checked Out',
        checkedOutAt != null
            ? formatDateWithTime(checkedOutAt)
            : 'Nil',
      ),
      // With Manage Bookings Under Department off, bookings belong to
      // no department (an older booking's department is history).
      if (booking.departmentName != null &&
          returnShopProvider()
                  .userShop()
                  ?.manageBookingsUnderDepartment !=
              false)
        ('Department', booking.departmentName!),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(theme, 'Details'),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    color: Colors.grey.shade300,
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  child: Row(
                    spacing: 15,
                    children: [
                      Expanded(
                        child: Text(
                          rows[i].$1,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          rows[i].$2,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b3
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _outlinedButton(
    ThemeProvider theme, {
    required String text,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: isBusy ? null : onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color),
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
      ),
      icon: Icon(icon, size: 18),
      label: Text(
        text,
        style: TextStyle(
          fontSize: theme.mobileTexts.b3.fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
