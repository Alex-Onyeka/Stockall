import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/empty_widget_display_only.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/book_room/components/booking_price_breakdown.dart';
import 'package:stockall/pages/bookings/booking_details/components/change_room_dialog.dart';
import 'package:stockall/pages/bookings/components/booking_customer_picker.dart';
import 'package:stockall/pages/bookings/components/booking_discount_section.dart';
import 'package:stockall/pages/bookings/components/booking_payment_selector.dart';
import 'package:stockall/pages/bookings/components/early_checkin_billing_menu.dart';
import 'package:stockall/pages/bookings/components/room_date_time_picker.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/pages/rooms/components/room_tile.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';

// "Is the guest checking in now?", after Book Room saved [booking] (not
// checked in) in [room]. A room that isn't Ready is mentioned, with
// Check In Anyway. True: check in; false (Not Now, or dismissed): leave
// it reserved.
Future<bool> askGuestCheckingInNow({
  required BuildContext context,
  required ThemeProvider theme,
  required RoomClass room,
  required BookingRecord booking,
}) async {
  final housekeeping = room.housekeeping;
  final isReady = housekeeping == RoomHousekeepingStatus.clean;
  final label = RoomHousekeepingStatus.label(housekeeping);
  final question =
      'The booking for ${bookingCustomerText(booking)} in ${room.name} is saved. Is the guest checking in now?';
  final checkIn = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => ConfirmationAlert(
          theme: theme,
          title: 'Is the Guest Checking In Now?',
          message:
              isReady
                  ? question
                  : '${room.name} is currently marked "$label". $question',
          actionButtonText: isReady ? 'Check In' : 'Check In Anyway',
          cancelButtonText: 'Not Now',
          action: () => Navigator.of(dialogContext).pop(true),
        ),
  );
  return checkIn == true;
}

// Book Room form shared by book_room_mobile.dart and book_room_desktop.dart.
// Creating: dates, type, rate, discount, custom amount (when the room
// allows it), customer and the first payment. Editing (editingBooking
// set): room, dates, type, rate, discount and custom amount only; the
// payments stay and the new amount, amount paid and balance are shown.
mixin BookRoomFormState<T extends StatefulWidget> on State<T> {
  // The room to book (creating), or null when editing.
  String? get initialRoomUuid;

  // The booking being edited, or null when creating.
  BookingRecord? get editingBooking;

  // Previous booking to prefill from when rebooking (creates a new booking).
  BookingRecord? get rebookFromBooking => null;

  BookingRecord? get _prefill => editingBooking ?? rebookFromBooking;

  bool get isEditing => editingBooking != null;

  late String roomUuid = _prefill?.roomUuid ?? initialRoomUuid ?? '';
  late DateTime? start = editingBooking?.start;
  late DateTime? end = editingBooking?.end;
  late int bookingType = _prefill?.bookingType ?? BookingType.fullTime;
  late int billingMode =
      _prefill?.billingMode ??
      returnShopProvider()
          .userShop()
          ?.effectiveDefaultEarlyCheckInBillingMode ??
      FullTimeBillingMode.roundUp;
  late final TextEditingController extraHoursCustomAmountController =
      TextEditingController(
        text: () {
          final prefillVal = _prefill?.extraHoursCustomAmount;
          if (prefillVal != null && prefillVal > 0) {
            return formatLargeNumberDouble(prefillVal);
          }
          if (_prefill == null) {
            final shopDefault =
                returnShopProvider()
                    .userShop()
                    ?.defaultEarlyCheckInCustomAmount;
            if (shopDefault != null && shopDefault > 0) {
              return formatLargeNumberDouble(shopDefault);
            }
          }
          return '';
        }(),
      );
  late int lateCheckOutBillingMode =
      _prefill?.lateCheckOutBillingMode ??
      returnShopProvider()
          .userShop()
          ?.effectiveDefaultLateCheckOutBillingMode ??
      FullTimeBillingMode.roundUp;
  late final TextEditingController lateCheckOutCustomAmountController =
      TextEditingController(
        text: () {
          final prefillVal = _prefill?.lateCheckOutCustomAmount;
          if (prefillVal != null && prefillVal > 0) {
            return formatLargeNumberDouble(prefillVal);
          }
          if (_prefill == null) {
            final shopDefault =
                returnShopProvider()
                    .userShop()
                    ?.defaultLateCheckOutCustomAmount;
            if (shopDefault != null && shopDefault > 0) {
              return formatLargeNumberDouble(shopDefault);
            }
          }
          return '';
        }(),
      );
  // Null = the default rate.
  late String? selectedPriceUuid =
      _prefill?.isCustomRate == true ? _prefill!.ratePriceUuid : null;
  // Percentage or fixed amount; each has its own field.
  late int discountType =
      BookingDiscountType.isFixed(_prefill?.discountType)
          ? BookingDiscountType.fixed
          : BookingDiscountType.percentage;
  late final TextEditingController discountController = TextEditingController(
    text: _initialDiscount(),
  );
  late final TextEditingController fixedDiscountController =
      TextEditingController(
        text:
            (isEditing ||
                        authorization(
                          authorized: Authorizations().applyBookingDiscount,
                        )) &&
                    BookingDiscountType.isFixed(_prefill?.discountType) &&
                    (_prefill!.discount ?? 0) > 0
                ? formatLargeNumberDouble(_prefill!.discount!)
                : '',
      );
  late final TextEditingController customAmountController =
      TextEditingController(
        text:
            _prefill?.isCustomAmount == true
                ? formatLargeNumberDouble(_prefill!.amount)
                : '',
      );
  late BookingCustomer? customer =
      _prefill?.customerName == null
          ? null
          : BookingCustomer(
            uuid: _prefill!.customerUuid,
            name: _prefill!.customerName!,
            phone: _prefill!.customerPhone,
            idNumber: _prefill!.customerIdNumber,
            additionalInfo: _prefill!.customerAdditionalInfo,
          );
  BookingPayNow payNow = BookingPayNow.paid;
  bool checkInNow = true;
  final TextEditingController partController = TextEditingController();
  BookingPaymentChoice paymentChoice = const BookingPaymentChoice();
  bool isSaving = false;
  String? _lastAltKey;

  // A new booking keeps one uuid while the form is open.
  late final String _newUuid = uuidGen();
  late final DateTime _openedAt = DateTime.now();

  // The percentage field: the booking's when editing/rebooking a percentage,
  // the room's saved discount for a new booking.
  String _initialDiscount() {
    if (!isEditing &&
        !authorization(authorized: Authorizations().applyBookingDiscount)) {
      return '';
    }
    final prefill = _prefill;
    final value =
        prefill != null
            ? (BookingDiscountType.isFixed(prefill.discountType)
                ? null
                : prefill.discount)
            : returnRoomsProvider().roomByUuid(roomUuid)?.discount;
    return value == null || value == 0 ? '' : formatLargeNumberDouble(value);
  }

  String get _discountText =>
      BookingDiscountType.isFixed(discountType)
          ? fixedDiscountController.text
          : discountController.text;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        returnBookingRecordsProvider().getActiveBookings();
      }
    });
  }

  @override
  void dispose() {
    returnMultiDisplayProvider().clearHotelView();
    discountController.dispose();
    fixedDiscountController.dispose();
    customAmountController.dispose();
    extraHoursCustomAmountController.dispose();
    lateCheckOutCustomAmountController.dispose();
    partController.dispose();
    super.dispose();
  }

  void _info(ThemeProvider theme, String title, String message) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder:
          (_) => InfoAlert(theme: theme, title: title, message: message),
    );
  }

  //
  // Derived values
  //

  bool _isEarlyCheckIn(RoomClass? room) {
    final s = start;
    if (s == null) return false;
    final shopDefault = returnShopProvider().userShop()?.effectiveBookingStartTime;
    final checkInTime =
        room != null
            ? room.effectiveCheckInTime(shopDefault: shopDefault)
            : (shopDefault ?? const TimeOfDay(hour: 12, minute: 0));
    final startMinutes = s.hour * 60 + s.minute;
    final checkInMinutes = checkInTime.hour * 60 + checkInTime.minute;
    return startMinutes < checkInMinutes;
  }

  BookingPrice? priceFor(RoomClass room) {
    final s = start;
    final e = end;
    if (s == null || e == null || !e.isAfter(s)) return null;
    final customText = customAmountController.text.trim();
    final early = _isEarlyCheckIn(room);
    final extraHoursCustom =
        early ? parseRoomAmount(extraHoursCustomAmountController.text) : null;
    return priceBooking(
      prices: room.getPrices(),
      start: s,
      end: e,
      bookingType: bookingType,
      billingMode: early ? billingMode : FullTimeBillingMode.roundUp,
      selectedPriceUuid: selectedPriceUuid,
      discount: parseRoomAmount(_discountText),
      discountType: discountType,
      allowCustomAmount: room.setCustomPrice,
      customAmount:
          room.setCustomPrice && customText.isNotEmpty
              ? parseRoomAmount(customText)
              : null,
      extraHoursCustomAmount: extraHoursCustom,
    );
  }

  // The booking as it would be saved (used for the clash check too).
  bool get _canCheckInNow =>
      !isEditing &&
      authorization(authorized: Authorizations().checkInBookings) &&
      start != null &&
      startsNow(start!, DateTime.now());

  BookingRecord draftFor(RoomClass room, BookingPrice price) {
    final staff = currentUser();
    // None when bookings aren't managed under departments (Room Settings).
    final dept = returnBookingRecordsProvider().departmentForNewBooking();
    final shouldCheckInNow = _canCheckInNow && checkInNow;
    final base =
        editingBooking ??
        BookingRecord(
          uuid: _newUuid,
          shopId: shopId(),
          roomUuid: room.uuid,
          roomName: room.name,
          customerUuid: customer?.uuid,
          customerName: customer?.name,
          customerPhone: customer?.phone,
          customerIdNumber: customer?.idNumber,
          customerAdditionalInfo: customer?.additionalInfo,
          start: start!,
          end: end!,
          bookingType: bookingType,
          billedHours: 0,
          subtotal: 0,
          amount: 0,
          status:
              shouldCheckInNow
                  ? BookingStatus.active
                  : BookingStatus.reserved,
          checkedInAt: shouldCheckInNow ? DateTime.now() : null,
          staffId: AuthService().currentUser ?? staff.userId,
          staffName: '${staff.name} ${staff.lastName ?? ''}'.trim(),
          departmentUuid: dept?.uuid,
          departmentName: dept?.name,
          createdAt: _openedAt,
        );
    return applyBookingPrice(
      base: base,
      roomUuid: room.uuid,
      roomName: room.name,
      start: start!,
      end: end!,
      bookingType: bookingType,
      price: price,
      billingMode: billingMode,
      extraHoursCustomAmount: parseRoomAmount(
        extraHoursCustomAmountController.text,
      ),
      lateCheckOutBillingMode: lateCheckOutBillingMode,
      lateCheckOutCustomAmount: parseRoomAmount(
        lateCheckOutCustomAmountController.text,
      ),
    );
  }

  double _payAmount(BookingPrice price) => bookingPayNowAmount(
    payNow: payNow,
    total: price.total,
    partAmount: parseRoomAmount(partController.text),
  );

  //
  // Actions
  //

  bool get _hasStartedBooking {
    return start != null ||
        end != null ||
        customer != null ||
        selectedPriceUuid != null ||
        discountController.text.trim().isNotEmpty ||
        fixedDiscountController.text.trim().isNotEmpty ||
        customAmountController.text.trim().isNotEmpty ||
        partController.text.trim().isNotEmpty ||
        roomUuid != (initialRoomUuid ?? '');
  }

  Future<void> handleBack(ThemeProvider theme) async {
    if (isEditing) {
      final ok = await confirmHotelAction(
        context: context,
        theme: theme,
        title: 'Exit Without Saving?',
        message:
            'Your changes to this booking will not be saved if you exit now. Are you sure you want to leave?',
        actionButtonText: 'Exit Without Saving',
      );
      if (!ok || !mounted) return;
    } else if (_hasStartedBooking) {
      final ok = await confirmHotelAction(
        context: context,
        theme: theme,
        title: 'Discard Booking?',
        message:
            'Your booking process will not be saved if you exit. Are you sure you want to leave?',
      );
      if (!ok || !mounted) return;
    }
    Navigator.of(context).pop();
  }

  Future<void> _pickStart(ThemeProvider theme, RoomClass room) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final shop = returnShopProvider().userShop();
    final picked = await showRoomDateTimePicker(
      context: context,
      room: room,
      title: 'Start',
      initial: start,
      minDay: isEditing ? null : today,
      ignoreBookingUuid: editingBooking?.uuid,
      defaultTime: room.effectiveCheckInTime(
        shopDefault: shop?.effectiveBookingStartTime,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      start = picked;
      final e = end;
      if (e != null && !e.isAfter(picked)) end = null;
    });
  }

  Future<void> _pickEnd(ThemeProvider theme, RoomClass room) async {
    final s = start;
    if (s == null) {
      _info(theme, 'Choose the Start First', 'Pick when the booking starts.');
      return;
    }
    final shop = returnShopProvider().userShop();
    final picked = await showRoomDateTimePicker(
      context: context,
      room: room,
      title: 'End',
      initial: end,
      notBefore: s,
      ignoreBookingUuid: editingBooking?.uuid,
      defaultTime: room.effectiveCheckOutTime(
        shopDefault: shop?.effectiveBookingEndTime,
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => end = picked);
  }

  Future<void> _handleEditChangeRoom(ThemeProvider theme) async {
    final booking = editingBooking;
    if (booking == null) {
      await _pickRoom();
      return;
    }
    final choice = await showChangeRoomDialog(
      context: context,
      theme: theme,
      booking: booking,
    );
    if (choice == null || !mounted) return;
    setState(() => isSaving = true);
    final res = await returnBookingRecordsProvider().changeRoom(
      booking: booking,
      newRoom: choice.newRoom,
      newSubtotal: choice.newSubtotal,
      newAmount: choice.newAmount,
      rateUnit: choice.rateUnit,
      ratePriceUuid: choice.ratePriceUuid,
      rateName: choice.rateName,
      rateValue: choice.rateValue,
      isCustomRate: choice.isCustomRate,
      isCustomAmount: choice.isCustomAmount,
      discount: choice.discount,
      discountType: choice.discountType,
      transferNote: choice.transferNote,
    );
    if (!mounted) return;
    setState(() => isSaving = false);
    if (!res.isOk) {
      _info(
        theme,
        'Room Change Failed',
        res.error ??
            '${choice.newRoom.name} clashes with another booking or unavailable period.',
      );
      return;
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _handleUndoCheckIn(ThemeProvider theme) async {
    final booking = editingBooking;
    if (booking == null || !booking.isCheckedIn) return;
    final ok = await confirmHotelAction(
      context: context,
      theme: theme,
      title: 'Undo Check-In?',
      message:
          'Revert ${bookingCustomerText(booking)} in ${booking.roomName} back to Reserved (not checked in)? All payments and records stay on this booking, and the room will stop showing as Active until the guest checks in again.',
      actionButtonText: 'Undo Check-In',
    );
    if (!ok || !mounted) return;
    setState(() => isSaving = true);
    final res = await returnBookingRecordsProvider().undoCheckIn(booking);
    if (!mounted) return;
    setState(() => isSaving = false);
    if (!res.isOk) {
      _info(
        theme,
        'Could Not Undo Check-In',
        res.error ?? 'Please try again.',
      );
      return;
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _pickRoom() async {
    final rooms = returnRoomsProvider().rooms();
    final picked = await showDialog<RoomClass>(
      context: context,
      builder: (dialogContext) {
        final theme = returnTheme(dialogContext);
        return SimpleDialog(
          backgroundColor: Colors.white,
          title: Text(
            'Choose Room',
            style: TextStyle(
              fontSize: theme.mobileTexts.b1.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
          children: [
            for (final room in rooms)
              SimpleDialogOption(
                onPressed: () => Navigator.of(dialogContext).pop(room),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        room.name,
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b2.fontSize,
                          fontWeight:
                              room.uuid == roomUuid ? FontWeight.bold : null,
                        ),
                      ),
                    ),
                    RoomStatusChip(
                      status: returnRoomsProvider().statusOf(room).status,
                      theme: theme,
                      overdue: returnRoomsProvider().statusOf(room).isOverdue,
                      awaitingCheckIn:
                          returnRoomsProvider().statusOf(room).awaitingCheckIn,
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
    if (picked == null || picked.uuid == roomUuid || !mounted) return;
    setState(() {
      roomUuid = picked.uuid;
      // Prices belong to the room.
      selectedPriceUuid = null;
      if (!picked.setCustomPrice) customAmountController.clear();
    });
  }

  // "This room is currently occupied by an overstaying guest (...)" when
  // a guest past check-out (not the booking being edited) is still in
  // [room] and isn't already listed as a clash.
  String? _overstayWarning(RoomClass room, BookingConflicts? conflicts) {
    final overstay = overstayingBookingFor(
      roomUuid: room.uuid,
      bookings: returnBookingRecordsProvider().bookingsForRoom(room.uuid),
      now: DateTime.now(),
    );
    if (overstay == null || overstay.uuid == editingBooking?.uuid) {
      return null;
    }
    if (conflicts?.bookings.any((b) => b.uuid == overstay.uuid) == true) {
      return null;
    }
    return 'This room is currently occupied by an overstaying guest (${bookingCustomerText(overstay)}, due out ${formatDateWithTime(overstay.end)}).';
  }

  void _showClash(ThemeProvider theme, BookingConflicts conflicts) {
    _info(
      theme,
      'Room Not Free',
      'The room is booked or unavailable during these dates, so the booking was not saved:\n\n${bookingClashLines(conflicts).join('\n')}',
    );
  }

  Future<void> save(ThemeProvider theme) async {
    if (isSaving) return;
    final provider = returnBookingRecordsProvider();
    final room = returnRoomsProvider().roomByUuid(roomUuid);
    if (room == null) {
      _info(theme, 'Room Not Found', 'This room may have been deleted.');
      return;
    }
    final dateError = validateBookingDates(start: start, end: end);
    if (dateError != null) {
      _info(theme, 'Check the Dates', dateError);
      return;
    }
    final price = priceFor(room)!;
    final formError = validateBookingForm(
      discountText: _discountText,
      discountType: discountType,
      subtotal: price.subtotal,
      customAmountText: customAmountController.text,
      allowCustomAmount: room.setCustomPrice,
      hasRate: price.hasRate,
    );
    if (formError != null) {
      _info(theme, 'Check the Booking', formError);
      return;
    }
    // A room that isn't Ready is warned about at check in (_offerCheckIn),
    // not here: the booking itself doesn't check the guest in.
    final draft = draftFor(room, price);
    if (!isEditing || editingBooking!.roomUuid != room.uuid) {
      final off = provider.roomSwitchedOffMessage(room);
      if (off != null) {
        _info(theme, 'Room Unavailable', off);
        return;
      }
    }
    final conflicts = provider.conflictsFor(draft);
    if (!conflicts.isEmpty) {
      _showClash(theme, conflicts);
      return;
    }

    var entries = <PaymentEntry>[];
    var payAmount = 0.0;
    if (!isEditing) {
      payAmount = _payAmount(price);
      if (payNow == BookingPayNow.part) {
        final partError = validatePartPayment(
          amount: parseRoomAmount(partController.text),
          total: price.total,
        );
        if (partError != null) {
          _info(theme, 'Check the Payment', partError);
          return;
        }
      }
      if (payAmount > 0) {
        entries = paymentChoice.entriesFor(payAmount);
        final payError = validateBookingPayment(
          amount: payAmount,
          balance: price.total,
          entries: entries,
          accountBalance: provider.accountBalanceFor(customer?.uuid),
        );
        if (payError != null) {
          _info(theme, 'Check the Payment', payError);
          return;
        }
      }
    }

    if (!isEditing && (customer == null || customer!.name.trim().isEmpty)) {
      final proceedWithoutCustomer = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => ConfirmationAlert(
              theme: theme,
              title: 'No Customer Added',
              message:
                  'No customer has been selected or entered for this booking. Do you want to proceed without a customer, or go back to add one?',
              actionButtonText: 'Proceed Without Customer',
              cancelButtonText: 'Add Customer',
              action: () => Navigator.of(dialogContext).pop(true),
            ),
      );
      if (proceedWithoutCustomer != true || !mounted) return;
    }

    if (!isEditing) {
      final deptUuid =
          returnShopProvider().userShop()?.manageDepartments == true
              ? currentDepartment()?.uuid
              : null;
      final isOpen = await ensureBusinessOpenForRecord(
        context,
        recordType: BusinessSessionRecordTypes.bookings,
        departmentUuid: deptUuid,
        departmentName: currentDepartment()?.name,
      );
      if (!isOpen || !mounted) return;
      if (payAmount > 0) {
        final receiptOpen = await ensureBusinessOpenForRecord(
          context,
          recordType: BusinessSessionRecordTypes.receipts,
          departmentUuid: deptUuid,
          departmentName: currentDepartment()?.name,
        );
        if (!receiptOpen || !mounted) return;
      }
    }

    var revertCheckIn = false;
    if (isEditing &&
        editingBooking!.isCheckedIn &&
        draft.start.isAfter(DateTime.now())) {
      final switchToReserved = await showDialog<bool>(
        context: context,
        builder:
            (dialogContext) => ConfirmationAlert(
              theme: theme,
              title: 'Guest Already Checked In',
              message:
                  'This guest is already checked in, so moving the check-in date forward cannot stay Active. Saving these dates will switch the booking back to Reserved / Awaiting Check-In (not checked in) until the new check-in time.\n\nDo you want to proceed?',
              actionButtonText: 'Switch to Reserved & Save',
              cancelButtonText: 'Cancel',
              action: () => Navigator.of(dialogContext).pop(true),
            ),
      );
      if (switchToReserved != true || !mounted) return;
      revertCheckIn = true;
    }

    final confirmed = await _confirm(theme, room, draft, payAmount, entries);
    if (confirmed != true || !mounted) return;

    setState(() => isSaving = true);
    final usesBank =
        paymentChoice.option == BookingPaymentOption.bank ||
        paymentChoice.option == BookingPaymentOption.split;
    final result =
        isEditing
            ? await provider.editBooking(draft, revertCheckIn: revertCheckIn)
            : await provider.createBookingWithPayment(
              booking: draft,
              entries: entries,
              selectedBank: usesBank ? paymentChoice.bank : null,
            );
    if (!mounted) return;
    setState(() => isSaving = false);
    if (result.isOk) {
      Navigator.of(context).pop(true);
    } else if (result.conflicts != null) {
      _showClash(theme, result.conflicts!);
    } else {
      _info(
        theme,
        'Booking Not Saved',
        result.error ?? 'Please try again.',
      );
    }
  }

  Future<bool?> _confirm(
    ThemeProvider theme,
    RoomClass room,
    BookingRecord draft,
    double payAmount,
    List<PaymentEntry> entries,
  ) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final dates =
        '${formatDateWithTime(draft.start)} to ${formatDateWithTime(draft.end)}';
    final String message;
    if (isEditing) {
      final balance = bookingBalance(draft);
      message =
          '${room.name}, $dates\nNew amount: ${money(draft.amount)}\nAmount paid: ${money(draft.paid)}\n${balance < 0 ? 'Overpaid by ${money(-balance)}' : 'Balance: ${money(balance)}'}\n\nAre you sure you want to save the changes to this booking?';
    } else {
      final payText =
          payAmount > 0
              ? 'Paying now: ${money(payAmount)} by ${PaymentBreakdown(entries).label}'
              : 'Not paid now';
      message =
          '${room.name}, $dates\nAmount: ${money(draft.amount)}\n$payText\n\nAre you sure you want to proceed to create this booking?';
    }
    return showDialog<bool>(
      context: context,
      builder:
          (confirmContext) => ConfirmationAlert(
            theme: theme,
            title: isEditing ? 'Save Changes?' : 'Create Booking?',
            message: message,
            action: () => Navigator.of(confirmContext).pop(true),
          ),
    );
  }

  //
  // Form
  //

  Widget bookingForm(ThemeProvider theme) {
    // Rebuild when rooms, bookings or customers change.
    final room = returnRoomsProvider(context: context).roomByUuid(roomUuid);
    returnBookingRecordsProvider(context: context);
    if (room == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 60),
        child: EmptyWidgetDisplayOnly(
          title: 'Room Not Found',
          subText: 'This room may have been deleted.',
          icon: Icons.hotel_rounded,
          theme: theme,
          height: 35,
        ),
      );
    }
    final price = priceFor(room);
    final conflicts =
        price == null
            ? null
            : returnBookingRecordsProvider().conflictsFor(
              draftFor(room, price),
            );
    final switchedOff =
        !isEditing || editingBooking!.roomUuid != room.uuid
            ? returnBookingRecordsProvider().roomSwitchedOffMessage(room)
            : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _projectBookingForm(room, price);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _roomRow(theme, room),
        if (switchedOff != null) ...[
          const SizedBox(height: 10),
          _warning(theme, switchedOff),
        ],
        const SizedBox(height: 20),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: _pickerBox(
                theme,
                title: 'Start',
                text: start == null ? 'Select Start' : formatDateWithTime(start!),
                isSet: start != null,
                icon: Icons.login_rounded,
                onTap: () => _pickStart(theme, room),
              ),
            ),
            Expanded(
              child: _pickerBox(
                theme,
                title: 'End',
                text: end == null ? 'Select End' : formatDateWithTime(end!),
                isSet: end != null,
                icon: Icons.logout_rounded,
                onTap: () => _pickEnd(theme, room),
              ),
            ),
          ],
        ),
        if (_canCheckInNow) ...[
          const SizedBox(height: 12),
          InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => checkInNow = !checkInNow),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Customer is Checking in Now?',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                  ),
                  Checkbox(
                    value: checkInNow,
                    activeColor: theme.lightModeColor.prColor300,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    onChanged:
                        (v) => setState(() => checkInNow = v ?? true),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (conflicts != null && !conflicts.isEmpty) ...[
          const SizedBox(height: 10),
          BookingClashBox(theme: theme, conflicts: conflicts),
        ],
        // A guest past check-out still in the room: later dates can be
        // booked (today's clash above), with this warning.
        if (_overstayWarning(room, conflicts) case final warning?) ...[
          const SizedBox(height: 10),
          _warning(theme, warning),
        ],
        const SizedBox(height: 20),
        _label(theme, 'Booking Type'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            _chip(
              theme,
              BookingType.label(BookingType.fullTime),
              bookingType == BookingType.fullTime,
              () => setState(() => bookingType = BookingType.fullTime),
            ),
            _chip(
              theme,
              BookingType.label(BookingType.shortTime),
              bookingType == BookingType.shortTime,
              () => setState(() => bookingType = BookingType.shortTime),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _hint(
          theme,
          bookingType == BookingType.shortTime
              ? 'Short-time charges the exact hours (a part hour counts as a full hour) at the hourly price.'
              : 'Full-time charges by the day. Choose below how early check-in or extra hours are billed.',
        ),
        if (bookingType == BookingType.fullTime) ...[
          if (_isEarlyCheckIn(room)) ...[
            const SizedBox(height: 14),
            _label(theme, 'Early Check-In'),
            const SizedBox(height: 6),
            EarlyCheckInBillingMenu(
              theme: theme,
              selectedMode: billingMode,
              enabled: authorization(
                authorized: Authorizations().manageEarlyBookingExtraHoursCost,
              ),
              customAmountController: extraHoursCustomAmountController,
              customAmountTitle: 'Custom Early Check-In Amount',
              customAmountHint: 'Enter custom early check-in amount',
              optionCosts: earlyCheckInOptionCosts(
                prices: room.getPrices(),
                start: start,
                end: end,
                selectedPriceUuid: selectedPriceUuid,
                extraHoursCustomAmount: parseRoomAmount(
                  extraHoursCustomAmountController.text,
                ),
              ),
              onSelected: (mode) => setState(() => billingMode = mode),
              onCustomAmountChanged: () => setState(() {}),
            ),
          ],
          const SizedBox(height: 14),
          _label(theme, 'Late Check-Out'),
          const SizedBox(height: 6),
          EarlyCheckInBillingMenu(
            theme: theme,
            selectedMode: lateCheckOutBillingMode,
            enabled: authorization(
              authorized: Authorizations().manageEarlyBookingExtraHoursCost,
            ),
            customAmountController: lateCheckOutCustomAmountController,
            customAmountTitle: 'Custom Late Check-Out Amount',
            customAmountHint: 'Enter custom late check-out amount',
            optionCosts: earlyCheckInOptionCosts(
              prices: room.getPrices(),
              selectedPriceUuid: selectedPriceUuid,
              extraHoursCustomAmount: parseRoomAmount(
                lateCheckOutCustomAmountController.text,
              ),
            ),
            onSelected:
                (mode) => setState(() => lateCheckOutBillingMode = mode),
            onCustomAmountChanged: () => setState(() {}),
          ),
        ],
        const SizedBox(height: 20),
        _rateSection(theme, room, price),
        const SizedBox(height: 20),
        if (authorization(authorized: Authorizations().applyBookingDiscount))
          BookingDiscountSection(
            theme: theme,
            discountType: discountType,
            percentController: discountController,
            fixedController: fixedDiscountController,
            roomDiscount: room.discount,
            subtotal: price?.subtotal,
            onType: (type) => setState(() => discountType = type),
            onChanged: () => setState(() {}),
          ),
        if (room.setCustomPrice) ...[
          const SizedBox(height: 20),
          MoneyTextfield(
            title: 'Custom Amount (Optional)',
            hint: 'Leave empty to use the calculated price',
            controller: customAmountController,
            theme: theme,
            autoFocus: false,
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 20),
        if (price != null)
          BookingPriceBreakdown(
            theme: theme,
            price: price,
            bookingType: bookingType,
          )
        else
          _hint(theme, 'Pick the start and end to see the amount.'),
        const SizedBox(height: 20),
        if (isEditing) ...[
          if (editingBooking!.isCheckedIn &&
              authorization(
                authorized: Authorizations().checkInBookings,
              )) ...[
            _undoCheckInSection(theme),
            const SizedBox(height: 16),
          ],
          _customerReadOnly(theme),
          if (price != null) ...[
            const SizedBox(height: 20),
            _editSummary(theme, draftFor(room, price)),
          ],
        ] else ...[
          BookingCustomerField(
            theme: theme,
            customer: customer,
            onChanged: (c) => setState(() => customer = c),
          ),
          const SizedBox(height: 20),
          _paymentSection(theme, price),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  Widget bookingBottomButton(
    ThemeProvider theme, {
    double horizontalPadding = 20,
  }) {
    final room = returnRoomsProvider(context: context).roomByUuid(roomUuid);
    if (room == null) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Colors.grey.shade200)),
        ),
        padding: EdgeInsets.fromLTRB(
          horizontalPadding,
          24,
          horizontalPadding,
          12,
        ),
        child: MainButtonP(
          themeProvider: theme,
          text:
              isSaving
                  ? 'Saving...'
                  : isEditing
                  ? 'Save Changes'
                  : 'Create Booking',
          action: isSaving ? () {} : () => save(theme),
        ),
      ),
    );
  }

  void _projectBookingForm(RoomClass room, BookingPrice? price) {
    final images = room.effectiveImageUrls;
    final total = price?.total ?? 0;
    final payingNow =
        isEditing
            ? editingBooking!.paid
            : switch (payNow) {
              BookingPayNow.paid => total,
              BookingPayNow.part => parseRoomAmount(partController.text) ?? 0,
              BookingPayNow.unpaid => 0.0,
            };
    final balance = (total - payingNow).clamp(0, double.infinity).toDouble();
    final rateName =
        selectedPriceUuid != null
            ? (room
                    .getPrices()
                    .where((p) => p.uuid == selectedPriceUuid)
                    .firstOrNull
                    ?.name ??
                'Custom Rate')
            : 'Default Rate';
    final payload = <String, dynamic>{
      'mode': 'booking_form',
      'window_title': isEditing ? 'Edit Booking - ${room.name}' : 'New Booking - ${room.name}',
      'is_editing': isEditing,
      'room_name': room.name,
      'room_image': images.isNotEmpty ? images.first : '',
      'customer_name': customer?.name ?? 'Walk-in / Not selected',
      'booking_type_label': BookingType.label(bookingType),
      'rate_label': rateName,
      'start_text': start == null ? 'Not selected' : formatDateWithTime(start!),
      'end_text': end == null ? 'Not selected' : formatDateWithTime(end!),
      'subtotal': price?.subtotal ?? 0,
      'discount_amount': price?.discountAmount ?? 0,
      'total': total,
      'paying_now': payingNow,
      'balance': balance,
      'payment_method':
          !isEditing && payingNow > 0 ? paymentChoice.summary : '',
    };
    final key = payload.toString();
    if (key == _lastAltKey) return;
    _lastAltKey = key;
    returnMultiDisplayProvider().showHotelView(payload);
  }

  Widget _roomRow(ThemeProvider theme, RoomClass room) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.grey.shade100,
      ),
      child: Row(
        spacing: 10,
        children: [
          const Icon(Icons.hotel_rounded),
          Expanded(
            child: Text(
              room.name,
              style: TextStyle(
                fontSize: theme.mobileTexts.b1.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (isEditing)
            TextButton(
              onPressed: isSaving ? null : () => _handleEditChangeRoom(theme),
              child: Text(
                'Change Room',
                style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              ),
            )
          else if (rebookFromBooking != null)
            TextButton(
              onPressed: _pickRoom,
              child: Text(
                'Change Room',
                style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              ),
            )
          else
            RoomStatusChip(
              status: returnRoomsProvider().statusOf(room).status,
              theme: theme,
              overdue: returnRoomsProvider().statusOf(room).isOverdue,
              awaitingCheckIn:
                  returnRoomsProvider().statusOf(room).awaitingCheckIn,
            ),
        ],
      ),
    );
  }

  Widget _rateSection(
    ThemeProvider theme,
    RoomClass room,
    BookingPrice? price,
  ) {
    final options =
        sortRoomPrices(
          room.getPrices().where((p) => p.priceValue > 0).toList(),
        );
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final defaultName =
        price != null && !price.isCustomRate && price.hasRate
            ? 'Default (${price.rateName})'
            : 'Default';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        _label(theme, 'Rate'),
        if (options.isEmpty)
          _hint(
            theme,
            room.setCustomPrice
                ? 'This room has no prices. Type a custom amount, or add prices in Edit Room.'
                : 'This room has no prices. Add prices in Edit Room.',
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _chip(
                theme,
                defaultName,
                selectedPriceUuid == null,
                () => setState(() => selectedPriceUuid = null),
              ),
              for (final option in options)
                _chip(
                  theme,
                  option.isCustom
                      ? '${option.displayName()}: ${money(option.priceValue)}'
                      : '${RoomPriceUnit.label(option.unit)}: ${money(option.priceValue)}',
                  selectedPriceUuid == option.uuid,
                  () => setState(() => selectedPriceUuid = option.uuid),
                ),
            ],
          ),
        if (options.isNotEmpty)
          _hint(
            theme,
            'The default uses the largest unit the booking reaches. A custom price is one amount for the whole booking.',
          ),
      ],
    );
  }

  Widget _paymentSection(ThemeProvider theme, BookingPrice? price) {
    final total = price?.total ?? 0;
    final payAmount = price == null ? 0.0 : _payAmount(price);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        _label(theme, 'Payment'),
        Wrap(
          spacing: 8,
          children: [
            for (final option in BookingPayNow.values)
              _chip(
                theme,
                option.label,
                payNow == option,
                () => setState(() => payNow = option),
              ),
          ],
        ),
        if (payNow == BookingPayNow.part)
          MoneyTextfield(
            title: 'Amount Paid Now',
            hint: 'e.g. 20,000',
            controller: partController,
            theme: theme,
            autoFocus: false,
            onChanged: (_) => setState(() {}),
          ),
        if (payNow != BookingPayNow.unpaid) ...[
          if (price != null)
            _hint(
              theme,
              'Paying now: ${formatMoneyMid(amount: payAmount, context: context)} of ${formatMoneyMid(amount: total, context: context)}',
            ),
          BookingPaymentSelector(
            amount: payAmount,
            initial: paymentChoice,
            accountBalance: returnBookingRecordsProvider().accountBalanceFor(
              customer?.uuid,
            ),
            onChanged: (choice) => setState(() => paymentChoice = choice),
          ),
        ] else
          _hint(
            theme,
            'The booking is saved with nothing paid. Payments can be added later.',
          ),
      ],
    );
  }

  Widget _undoCheckInSection(ThemeProvider theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.orange.shade50,
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  'Guest is Checked In',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange.shade900,
                  ),
                ),
                Text(
                  'Checked in by mistake? Revert back to Reserved without checking out.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.orange.shade900,
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: isSaving ? null : () => _handleUndoCheckIn(theme),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.orange.shade900,
              side: BorderSide(color: Colors.orange.shade400),
            ),
            icon: const Icon(Icons.undo_rounded, size: 16),
            label: Text(
              'Undo Check-In',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _customerReadOnly(ThemeProvider theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        _label(theme, 'Customer'),
        Text(
          customer?.name ?? 'No customer',
          style: TextStyle(
            fontSize: theme.mobileTexts.b2.fontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        _hint(
          theme,
          'To change the customer, remove them on Booking Details, then add another.',
        ),
      ],
    );
  }

  Widget _editSummary(ThemeProvider theme, BookingRecord draft) {
    String money(double v) => formatMoneyMid(amount: v, context: context);
    final balance = bookingBalance(draft);
    final overpaid = balance < -bookingMoneyTolerance;
    final rows = <(String, String, Color?)>[
      ('New amount', money(draft.amount), null),
      ('Amount paid', money(draft.paid), null),
      (
        overpaid ? 'Overpaid by' : 'Balance',
        money(overpaid ? -balance : balance),
        overpaid ? Colors.orange.shade800 : null,
      ),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        spacing: 6,
        children: [
          for (final row in rows)
            Row(
              children: [
                Expanded(
                  child: Text(
                    row.$1,
                    style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
                  ),
                ),
                Text(
                  row.$2,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b2.fontSize,
                    fontWeight: FontWeight.bold,
                    color: row.$3,
                  ),
                ),
              ],
            ),
          if (overpaid)
            _hint(
              theme,
              'Payments are kept. Any overpayment can be refunded from Booking Details using Refund Overpayment.',
            ),
        ],
      ),
    );
  }

  //
  // Small pieces
  //

  Widget _label(ThemeProvider theme, String text) =>
      Text(text, style: theme.mobileTexts.b3.textStyleBold);

  Widget _hint(ThemeProvider theme, String text) => Text(
    text,
    style: TextStyle(
      fontSize: theme.mobileTexts.b4.fontSize,
      color: Colors.grey.shade700,
    ),
  );

  Widget _warning(ThemeProvider theme, String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      color: Colors.red.shade50,
      border: Border.all(color: Colors.red.shade300),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b3.fontSize,
        color: Colors.red.shade900,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _chip(
    ThemeProvider theme,
    String text,
    bool selected,
    VoidCallback onTap,
  ) {
    return ChoiceChip(
      label: Text(text),
      selected: selected,
      showCheckmark: false,
      selectedColor: theme.lightModeColor.prColor250,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: theme.mobileTexts.b3.fontSize,
        fontWeight: selected ? FontWeight.bold : null,
        color: selected ? Colors.white : Colors.black87,
      ),
      onSelected: (_) {
        FocusManager.instance.primaryFocus?.unfocus();
        onTap();
      },
    );
  }

  Widget _pickerBox(
    ThemeProvider theme, {
    required String title,
    required String text,
    required bool isSet,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        _label(theme, title),
        InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(
                color: isSet ? theme.lightModeColor.prColor300 : Colors.grey,
                width: isSet ? 1.3 : 1,
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              spacing: 6,
              children: [
                Icon(icon, size: 18, color: Colors.grey.shade700),
                Expanded(
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight: isSet ? FontWeight.bold : null,
                      color: isSet ? null : Colors.grey.shade500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
