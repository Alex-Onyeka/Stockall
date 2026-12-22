import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/services/service_availability.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/booking_customer_picker.dart';
import 'package:stockall/pages/bookings/components/booking_discount_section.dart';
import 'package:stockall/pages/bookings/components/booking_payment_selector.dart';
import 'package:stockall/pages/services/components/extra_service_picker_dialog.dart';
import 'package:stockall/pages/services/components/intake_items_list_field.dart';
import 'package:stockall/pages/services/components/service_attendant_picker.dart';
import 'package:stockall/pages/services/components/service_date_time_picker.dart';
import 'package:stockall/pages/services/service_record_details/service_record_details_page.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';

/// Book / Record Service page redesigned to mirror Hotel's BookRoomPage.
/// Features:
/// - Side-by-side Start (defaults to Now) & End (Optional) calendar pickers
/// - Live no-overlap validation
/// - Multiple prices, unit-based quantity, custom price, and BookingDiscountSection
/// - Customizable Service Status chips
/// - BookingCustomerField (Select Saved Customer / Temporary Customer / Clear)
/// - Paid / Part / Add to Record (Unpaid) + BookingPaymentSelector
/// - Confirmation alerts on both exiting the page and creating/saving the record
class RecordServicePage extends StatefulWidget {
  final ServiceModel service;
  final ServiceRecord? editingRecord;

  const RecordServicePage({
    super.key,
    required this.service,
    this.editingRecord,
  });

  @override
  State<RecordServicePage> createState() =>
      _RecordServicePageState();
}

// An attendant (uuid) or "Myself" (userId), with the name to save.
typedef _Attendant =
    ({String? uuid, String? userId, String? name});

typedef _Choice =
    ({
      List<_Attendant> attendants,
      String? encodedAttendantUuid,
      String? attendantUserId,
      String? attendantName,
      List<AttendantOption> options,
      List<AttendantOption> selected,
      List<String> others,
      bool needsAttendant,
      List<ServiceRecord> conflicts,
      List<String> busyNames,
      ServiceRecord? stillRunning,
      String? stillRunningWho,
      DateTime? nextFree,
    });

class _RecordServicePageState
    extends State<RecordServicePage> {
  final quantityController = TextEditingController(
    text: '1',
  );
  final customAmountController = TextEditingController();
  final percentDiscountController = TextEditingController();
  final fixedDiscountController = TextEditingController();
  final partPaymentController = TextEditingController();
  final commentController = TextEditingController();
  final tagNumberController = TextEditingController();
  late List<TextEditingController> intakeItemControllers;

  DateTime? start;

  // The end picked here (null: open-ended). Until one is, or it is cleared,
  // the end follows the start and how long the service takes.
  DateTime? _pickedEnd;
  bool _endPicked = false;

  // For Quick / Walk-in services: mark already done when recording at counter.
  bool _markCompletedNow = false;

  // Additional services bundled into the same visit/bill.
  final List<ServiceRecordExtraService> _extraServices = [];

  ServiceTimingMode get _mode => service.timingModeEnum;
  bool get _allowConcurrent =>
      service.allowsConcurrentBookings;

  double get _extraServicesTotal =>
      _extraServices.fold(0.0, (sum, e) => sum + e.amount);

  DateTime? _endFrom(DateTime from) {
    if (_mode == ServiceTimingMode.quick) return null;
    if (_endPicked) return _pickedEnd;
    if (_mode == ServiceTimingMode.dropOff) return null;
    final length = plannedServiceDuration(
      service,
      quantity: _quantity,
    );
    return length == null ? null : from.add(length);
  }

  DateTime? get end => _endFrom(start ?? DateTime.now());

  ProductPricesClass? selectedPrice;
  int discountType = ServiceRecordDiscountType.percentage;
  BookingCustomer? customer;
  String? selectedStatusKey;

  // Who does it, once picked here or already saved on the booking. Until
  // then a new booking goes to the free attendant with the fewest that day
  // (or "Myself" if all staff are busy and "Myself" is free).
  bool _attendantPicked = false;
  List<_Attendant> _pickedAttendants = [];

  ServiceRecordPayNow payNow = ServiceRecordPayNow.paid;
  BookingPaymentChoice paymentChoice =
      const BookingPaymentChoice();
  bool isSaving = false;

  ServiceModel get service => widget.service;
  bool get isEditing => widget.editingRecord != null;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingRecord;
    if (edit != null) {
      start = edit.start;
      _pickedEnd = edit.end;
      _endPicked = true;
      quantityController.text =
          edit.quantity == edit.quantity.roundToDouble()
              ? edit.quantity.toInt().toString()
              : edit.quantity.toString();
      if (edit.isCustomPrice) {
        customAmountController
            .text = formatLargeNumberDouble(edit.unitPrice);
      }
      discountType =
          edit.discountType ??
          ServiceRecordDiscountType.percentage;
      if ((edit.discount ?? 0) > 0) {
        final formatted = formatLargeNumberDouble(
          edit.discount!,
        );
        if (ServiceRecordDiscountType.isFixed(
          discountType,
        )) {
          fixedDiscountController.text = formatted;
        } else {
          percentDiscountController.text = formatted;
        }
      }
      commentController.text = edit.comment ?? '';
      tagNumberController.text = edit.tagNumber ?? '';
      intakeItemControllers = IntakeItemsListField.decode(
        edit.intakeNotes,
      );
      _extraServices.addAll(edit.extraServices);
      selectedStatusKey = edit.serviceStatus;
      if (edit.ratePriceUuid != null &&
          service.pricesList != null) {
        selectedPrice =
            service.pricesList!
                .where((p) => p.uuid == edit.ratePriceUuid)
                .firstOrNull;
      }
      if (edit.customerName != null &&
          edit.customerName!.trim().isNotEmpty) {
        customer = BookingCustomer(
          uuid: edit.customerUuid,
          name: edit.customerName!,
          additionalInfo: edit.customerAdditionalInfo,
        );
      }
      _attendantPicked = true;
      _pickedAttendants = _attendantsFromRecord(edit);
    } else {
      intakeItemControllers = [TextEditingController()];
      if (service.timingModeEnum ==
          ServiceTimingMode.dropOff) {
        tagNumberController.text = _generateUniqueTag();
      }
      selectedStatusKey = service.startingStatus?.key;
      if (service.useMultiplePrices &&
          service.pricesList != null &&
          service.pricesList!.isNotEmpty) {
        selectedPrice =
            service.pricesList!
                .where((p) => p.isPrimary)
                .firstOrNull ??
            service.pricesList!.first;
      }
    }
  }

  @override
  void dispose() {
    quantityController.dispose();
    customAmountController.dispose();
    percentDiscountController.dispose();
    fixedDiscountController.dispose();
    partPaymentController.dispose();
    commentController.dispose();
    tagNumberController.dispose();
    for (final c in intakeItemControllers) {
      c.dispose();
    }
    super.dispose();
  }

  String _generateUniqueTag() {
    final existing =
        returnServiceRecordsProvider().recordsMain
            .map((r) => r.tagNumber)
            .whereType<String>();
    return generateClaimTag(existingTags: existing);
  }

  double _parseNum(String text) =>
      double.tryParse(text.replaceAll(',', '').trim()) ??
      0.0;

  // Editing keeps what the booking was sold at, even if the service's price
  // has changed since, until a rate or a custom price is picked here.
  bool _repriced = false;

  bool get _keepsBookedPrice => isEditing && !_repriced;

  // The service's price now, when it is no longer the booked one.
  double? get _newServicePrice {
    final edit = widget.editingRecord;
    if (edit == null || _repriced || edit.isCustomPrice)
      return null;
    final now =
        selectedPrice?.priceValue ?? service.effectivePrice;
    return (now - edit.unitPrice).abs() > 0.01 ? now : null;
  }

  double get _quantity {
    if (service.pricingMethodEnum !=
        ServicePricingMethod.unitBased) {
      return widget.editingRecord?.quantity ?? 1.0;
    }
    final q = _parseNum(quantityController.text);
    return q <= 0 ? 1.0 : q;
  }

  bool get _hasCustomAmountTyped =>
      customAmountController.text.trim().isNotEmpty;

  double get _unitPrice {
    if (_keepsBookedPrice)
      return widget.editingRecord!.unitPrice;
    if ((service.setCustomPrice ||
            service.pricingMethodEnum ==
                ServicePricingMethod.custom) &&
        _hasCustomAmountTyped) {
      return _parseNum(customAmountController.text);
    }
    if (selectedPrice != null)
      return selectedPrice!.priceValue;
    return service.effectivePrice;
  }

  double get _discountValue {
    // A discount already given stays when the service no longer allows one.
    if (!service.allowDiscount)
      return widget.editingRecord?.discount ?? 0.0;
    return ServiceRecordDiscountType.isFixed(discountType)
        ? _parseNum(fixedDiscountController.text)
        : _parseNum(percentDiscountController.text);
  }

  ServiceRecordPrice get _pricing => priceServiceRecord(
    unitPrice: _unitPrice,
    quantity: _quantity,
    discount: _discountValue,
    discountType: discountType,
  );

  double? _accountBalanceForCustomer() {
    if (customer?.uuid == null) return null;
    if (returnShopProvider()
            .userShop()
            ?.manageCustomerAccount !=
        true) {
      return null;
    }
    final cust =
        returnCustomers(context, listen: false)
            .customersMain()
            .where((c) => c.uuid == customer!.uuid)
            .firstOrNull;
    return cust?.balance;
  }

  String? get _myUserId =>
      AuthService().currentUser ??
      returnUserProviderSingle().currentUserMain?.userId;

  _Attendant? get _myselfAttendant {
    final uid = _myUserId;
    if (uid == null || uid.trim().isEmpty) return null;
    final user = returnUserProviderSingle().currentUserMain;
    final fullName =
        user == null
            ? 'Myself'
            : '${user.name} ${user.lastName ?? ''}'.trim();
    return (
      uuid: null,
      userId: uid,
      name: fullName.isEmpty ? 'Myself' : fullName,
    );
  }

  _Attendant _attendantFromOption(AttendantOption option) =>
      (
        uuid: option.attendantUuid,
        userId: option.userId,
        name:
            option.userId != null
                ? returnUserProviderSingle()
                        .currentUserMain
                        ?.name ??
                    'Myself'
                : option.name,
      );

  List<_Attendant> _attendantsFromRecord(
    ServiceRecord edit,
  ) {
    final result = <_Attendant>[];
    final uuids = edit.attendantUuidList;
    final attendantsProvider =
        returnServiceAttendantsProvider();
    final savedNames =
        (edit.attendantName ?? '')
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();
    for (var i = 0; i < uuids.length; i++) {
      final u = uuids[i];
      final known =
          attendantsProvider.attendantByUuid(u)?.name;
      final fallback =
          i < savedNames.length
              ? savedNames[i]
              : edit.attendantName;
      result.add((
        uuid: u,
        userId: null,
        name: known ?? fallback ?? 'Staff',
      ));
    }
    if (edit.attendantUserId != null &&
        edit.attendantUserId!.trim().isNotEmpty) {
      final isMe = edit.attendantUserId == _myUserId;
      final fallback =
          uuids.isEmpty
              ? edit.attendantName
              : (uuids.length < savedNames.length
                  ? savedNames[uuids.length]
                  : null);
      result.add((
        uuid: null,
        userId: edit.attendantUserId,
        name:
            isMe
                ? (returnUserProviderSingle()
                        .currentUserMain
                        ?.name ??
                    fallback ??
                    'Myself')
                : (fallback ?? 'Myself'),
      ));
    }
    return result;
  }

  // Who would do a booking from [from], and whether they are free for it.
  _Choice _choiceAt(DateTime from, DateTime now) {
    final records =
        returnServiceRecordsProvider().recordsMain;
    final slot = ServiceSlot(
      serviceUuid: service.uuid,
      start: from,
      end: _endFrom(from),
      bufferMinutes: _bufferMinutes,
      ignoreUuid: widget.editingRecord?.uuid,
    );
    final options = attendantOptions(
      slot: slot,
      attendants: returnServiceAttendantsProvider()
          .attendantsOf(service),
      records: records,
      myUserId: _myUserId,
      now: now,
    );
    final auto =
        _attendantPicked
            ? null
            : autoPickAttendant(options);
    // For concurrent / quick / drop-off services, don't force "Myself"
    // onto the record when the cashier is just logging a customer's job.
    final fallbackMyself =
        !isEditing &&
                !_allowConcurrent &&
                _myselfAttendant != null
            ? [_myselfAttendant!]
            : const <_Attendant>[];
    final attendants =
        _attendantPicked
            ? (_pickedAttendants.isNotEmpty
                ? _pickedAttendants
                : fallbackMyself)
            : (auto != null &&
                    (!_allowConcurrent ||
                        auto.attendantUuid != null)
                ? [_attendantFromOption(auto)]
                : fallbackMyself);
    final selected = <AttendantOption>[];
    final others = <String>[];
    for (final a in attendants) {
      final match =
          options
              .where(
                (o) =>
                    o.attendantUuid == a.uuid &&
                    o.userId == a.userId,
              )
              .firstOrNull;
      if (match != null) {
        selected.add(match);
      } else if (a.name != null &&
          a.name!.trim().isNotEmpty) {
        others.add(a.name!.trim());
      }
    }
    final uuids =
        attendants
            .map((a) => a.uuid)
            .whereType<String>()
            .toList();
    final encodedUuid = ServiceRecord.encodeAttendantUuids(
      uuids,
    );
    final userId =
        attendants
            .map((a) => a.userId)
            .whereType<String>()
            .firstOrNull;
    final names =
        attendants
            .map((a) => a.name?.trim() ?? '')
            .where((n) => n.isNotEmpty)
            .toList();
    final combinedName =
        names.isEmpty ? null : names.join(', ');
    final isSet = encodedUuid != null || userId != null;
    final busyNames = [
      for (final o in selected)
        if (!o.isFree) o.name,
    ];
    final runningOption =
        selected
            .where((o) => o.stillRunning != null)
            .firstOrNull;
    final stillRunning =
        runningOption?.stillRunning ??
        (options.isEmpty && !isSet
            ? serviceOnlyOption(
              slot: slot,
              records: records,
              now: now,
            ).stillRunning
            : null);
    final stillRunningWho =
        runningOption?.name ??
        (stillRunning != null ? 'This service' : null);
    return (
      attendants: attendants,
      encodedAttendantUuid: encodedUuid,
      attendantUserId: userId,
      attendantName: combinedName,
      options: options,
      selected: selected,
      others: others,
      // Concurrent services (Quick / Drop-off) never block on clashes or require an attendant.
      needsAttendant:
          !_allowConcurrent && !isSet && !isEditing,
      conflicts:
          _allowConcurrent
              ? const <ServiceRecord>[]
              : serviceRecordClashes(
                slot.bookingFor(
                  attendantUuids: uuids,
                  userId: userId,
                ),
                records,
                now: now,
              ),
      busyNames:
          _allowConcurrent ? const <String>[] : busyNames,
      stillRunning: _allowConcurrent ? null : stillRunning,
      stillRunningWho:
          _allowConcurrent ? null : stillRunningWho,
      nextFree: nextFreeStart(
        slot: slot,
        records: records,
        attendantUuids: uuids,
        userId: userId,
        now: now,
      ),
    );
  }

  // The gap kept after it: what was saved, or the service's for a new one.
  int? get _bufferMinutes =>
      isEditing
          ? widget.editingRecord!.bufferMinutes
          : service.bufferMinutes;

  void _toggleAttendant(
    AttendantOption option,
    List<_Attendant> current,
  ) {
    setState(() {
      final next = List<_Attendant>.from(current);
      final idx = next.indexWhere(
        (a) =>
            a.uuid == option.attendantUuid &&
            a.userId == option.userId,
      );
      if (idx != -1) {
        next.removeAt(idx);
      } else {
        next.add(_attendantFromOption(option));
      }
      if (next.isEmpty &&
          !isEditing &&
          !_allowConcurrent &&
          _myselfAttendant != null) {
        next.add(_myselfAttendant!);
      }
      _attendantPicked = true;
      _pickedAttendants = next;
    });
  }

  String _stillRunningText(
    ServiceRecord running,
    String? who,
  ) {
    final label = who ?? 'This service';
    return '$label still has ${running.serviceName} from ${serviceTimeLabel(running.start, from: DateTime.now())} running. End it if it is done.';
  }

  // The bookings shown while picking a time: the picked attendants' in every
  // service, or this service's.
  List<ServiceRecord>? get _pickerRecords {
    final records =
        returnServiceRecordsProvider().recordsMain;
    if (_pickedAttendants.isEmpty) return null;
    final uuids =
        _pickedAttendants
            .map((a) => a.uuid)
            .whereType<String>()
            .toList();
    final userId =
        _pickedAttendants
            .map((a) => a.userId)
            .whereType<String>()
            .firstOrNull;
    if (uuids.isEmpty && userId == null) return null;
    final wanted = ServiceSlot(
      serviceUuid: service.uuid,
      start: DateTime.now(),
    ).bookingFor(attendantUuids: uuids, userId: userId);
    return records
        .where((r) => serviceRecordsCompete(wanted, r))
        .toList();
  }

  Future<bool> _confirm(
    ThemeProvider theme, {
    required String title,
    required String message,
    String? actionText,
    String? cancelText,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => ConfirmationAlert(
            theme: theme,
            title: title,
            message: message,
            actionButtonText: actionText,
            cancelButtonText: cancelText,
            action: () => Navigator.of(ctx).pop(true),
          ),
    );
    return ok == true;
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

  Future<void> _handleBack(ThemeProvider theme) async {
    if (isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final ok = await _confirm(
      theme,
      title: isEditing ? 'Discard Changes?' : 'Leave Page?',
      message:
          isEditing
              ? 'Your edits to this service record will not be saved. Are you sure you want to exit?'
              : 'Are you sure you want to exit without creating this service record?',
      actionText: 'Exit',
      cancelText: 'Stay',
    );
    if (!ok || !mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _pickStart() async {
    final picked = await showServiceDateTimePicker(
      context: context,
      service: service,
      title: 'Start',
      initial: start ?? DateTime.now(),
      ignoreRecordUuid: widget.editingRecord?.uuid,
      records: _pickerRecords,
    );
    if (picked == null || !mounted) return;
    setState(() => _moveTo(picked));
  }

  // Starts at [moved], keeping the length of the time picked.
  void _moveTo(DateTime moved) {
    final picked = _pickedEnd;
    if (_endPicked && picked != null) {
      _pickedEnd = picked.add(
        moved.difference(start ?? DateTime.now()),
      );
    }
    start = moved;
  }

  Future<void> _pickEnd() async {
    final baseStart = start ?? DateTime.now();
    final picked = await showServiceDateTimePicker(
      context: context,
      service: service,
      title: 'End',
      initial:
          end ?? baseStart.add(const Duration(hours: 1)),
      notBefore: baseStart,
      ignoreRecordUuid: widget.editingRecord?.uuid,
      records: _pickerRecords,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _pickedEnd = picked;
      _endPicked = true;
    });
  }

  // "2 hours" of a service priced by the hour also sets the end.
  void _quantityChanged() {
    setState(() {
      if (serviceTimeUnit(service.pricingConfig.unitName) !=
          null) {
        _endPicked = false;
      }
    });
  }

  // Started more than a few minutes ago: worth a second look when booking.
  bool _startsInThePast(DateTime at) => at.isBefore(
    DateTime.now().subtract(const Duration(minutes: 15)),
  );

  Future<void> _save(ThemeProvider theme) async {
    if (isSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final provider = returnServiceRecordsProvider();
    final effectiveStart = start ?? DateTime.now();
    final end = _endFrom(effectiveStart);

    final dateErr = validateServiceRecordDates(
      start: effectiveStart,
      end: end,
    );
    if (dateErr != null) {
      _info(theme, 'Invalid Date & Time', dateErr);
      return;
    }

    final choice = _choiceAt(
      effectiveStart,
      DateTime.now(),
    );
    if (choice.needsAttendant) {
      final anyFree = choice.options.any((o) => o.isFree);
      _info(
        theme,
        'Pick an Attendant',
        anyFree
            ? 'Select at least one attendant for this service.'
            : 'Nobody is free at this time. End an active service or choose another time.',
      );
      return;
    }
    // A booking that already clashes can still have its note edited.
    final edited = widget.editingRecord;
    final timeChanged =
        edited == null ||
        edited.start != effectiveStart ||
        edited.end != end ||
        edited.attendantUuid !=
            choice.encodedAttendantUuid ||
        edited.attendantUserId != choice.attendantUserId;
    if (timeChanged && choice.conflicts.isNotEmpty) {
      final who =
          choice.busyNames.isNotEmpty
              ? choice.busyNames.join(', ')
              : (choice.attendantName ?? 'This service');
      _info(
        theme,
        'Time Slot Unavailable',
        '$who is already booked during the selected time. Choose another time${choice.options.isEmpty ? '' : ' or attendant'}.',
      );
      return;
    }

    final pricing = _pricing;
    final grandTotal = roundServiceMoney(
      pricing.amount + _extraServicesTotal,
    );
    List<PaymentEntry> payments = const [];
    if (!isEditing &&
        payNow != ServiceRecordPayNow.unpaid) {
      final targetAmount =
          payNow == ServiceRecordPayNow.paid
              ? grandTotal
              : roundServiceMoney(
                _parseNum(partPaymentController.text),
              );
      if (targetAmount <= 0.01) {
        _info(
          theme,
          'Check Payment',
          'Enter a payment amount greater than 0.',
        );
        return;
      }
      if (targetAmount - grandTotal > 0.01) {
        _info(
          theme,
          'Check Payment',
          'Payment cannot exceed the total (${formatMoneyMid(amount: grandTotal, context: context)}).',
        );
        return;
      }
      payments = paymentChoice.entriesFor(targetAmount);
      final breakdown = PaymentBreakdown(payments);
      final payErr = breakdown.validate(
        total: targetAmount,
        accountBalance: _accountBalanceForCustomer(),
      );
      if (payErr != null) {
        _info(theme, 'Check Payment', payErr);
        return;
      }
    }

    if (!isEditing) {
      final department =
          returnShopProvider()
                      .userShop()
                      ?.manageDepartments ==
                  true
              ? currentDepartment()
              : null;
      for (final type in [
        BusinessSessionRecordTypes.services,
        if (payments.isNotEmpty)
          BusinessSessionRecordTypes.receipts,
      ]) {
        final isOpen = await ensureBusinessOpenForRecord(
          context,
          recordType: type,
          departmentUuid: department?.uuid,
          departmentName: department?.name,
        );
        if (!isOpen || !mounted) return;
      }
    }

    final totalStr = formatMoneyMid(
      amount: grandTotal,
      context: context,
    );
    final moved =
        !isEditing ||
        effectiveStart != widget.editingRecord!.start;
    final past =
        moved && _startsInThePast(effectiveStart)
            ? ' It starts in the past: ${formatDateWithTime(effectiveStart)}.'
            : '';
    final running = choice.stillRunning;
    final warning =
        isEditing || running == null
            ? past
            : '$past ${_stillRunningText(running, choice.stillRunningWho)}';
    final withWhom =
        choice.attendantName == null
            ? ''
            : ' with ${choice.attendantName}';
    final confirmed = await _confirm(
      theme,
      title:
          isEditing
              ? 'Save Changes?'
              : 'Create Service Record?',
      message:
          isEditing
              ? 'Save changes to "${service.name}" ($totalStr)?$warning'
              : 'Create service record for "${service.name}"$withWhom ($totalStr)?$warning',
      actionText: isEditing ? 'Save' : 'Create',
    );
    if (!confirmed || !mounted) return;

    setState(() => isSaving = true);

    if (isEditing) {
      final updated = widget.editingRecord!.copyWith(
        customerUuid: customer?.uuid,
        customerName: customer?.name,
        customerAdditionalInfo: customer?.additionalInfo,
        clearCustomer: customer == null,
        start: effectiveStart,
        end: end,
        clearEnd: end == null,
        quantity: _quantity,
        unitName:
            service.pricingMethodEnum ==
                    ServicePricingMethod.unitBased
                ? service.pricingConfig.unitName
                : null,
        ratePriceUuid: selectedPrice?.uuid,
        rateName: selectedPrice?.name,
        unitPrice: _unitPrice,
        isCustomPrice: _hasCustomAmountTyped,
        subtotal: pricing.subtotal,
        discount: _discountValue,
        discountType: discountType,
        amount: pricing.amount,
        serviceStatus: selectedStatusKey,
        clearServiceStatus: selectedStatusKey == null,
        comment:
            commentController.text.trim().isEmpty
                ? null
                : commentController.text.trim(),
        clearComment: commentController.text.trim().isEmpty,
        tagNumber:
            tagNumberController.text.trim().isEmpty
                ? null
                : tagNumberController.text.trim(),
        clearTagNumber:
            tagNumberController.text.trim().isEmpty,
        intakeNotes: IntakeItemsListField.encode(
          intakeItemControllers,
        ),
        clearIntakeNotes:
            IntakeItemsListField.encode(
              intakeItemControllers,
            ) ==
            null,
        extraServicesRaw:
            _extraServices.map((e) => e.toJson()).toList(),
        clearAttendant: true,
        attendantUuid: choice.encodedAttendantUuid,
        attendantUserId: choice.attendantUserId,
        attendantName: choice.attendantName,
        updatedAt: DateTime.now(),
      );
      final res = await provider.editServiceRecord(updated);
      if (!mounted) return;
      setState(() => isSaving = false);
      if (!res.isOk) {
        _info(
          theme,
          'Not Saved',
          res.error ?? 'Could not update record.',
        );
        return;
      }
      Navigator.of(context).pop(res.record);
      return;
    }

    final now = DateTime.now();
    final user = AuthService().currentUser;
    final staffName =
        returnUserProviderSingle().currentUserMain?.name ??
        '';
    final dept =
        returnDepartmentProvider().currentDepartment();

    final completedStatusKey =
        _markCompletedNow
            ? (service.saleStatuses
                    .where(
                      (s) => isCompletedStatusKey(s.key),
                    )
                    .firstOrNull
                    ?.key ??
                selectedStatusKey)
            : selectedStatusKey;

    final record = ServiceRecord(
      uuid: uuidGen(),
      shopId: shopId(),
      serviceUuid: service.uuid,
      serviceName: service.name,
      customerUuid: customer?.uuid,
      customerName: customer?.name,
      customerAdditionalInfo: customer?.additionalInfo,
      start: effectiveStart,
      end: end,
      endedAt:
          _markCompletedNow
              ? (effectiveStart.isAfter(DateTime.now())
                  ? DateTime.now()
                  : effectiveStart)
              : null,
      quantity: _quantity,
      unitName:
          service.pricingMethodEnum ==
                  ServicePricingMethod.unitBased
              ? service.pricingConfig.unitName
              : null,
      ratePriceUuid: selectedPrice?.uuid,
      rateName: selectedPrice?.name,
      unitPrice: _unitPrice,
      isCustomPrice: _hasCustomAmountTyped,
      subtotal: pricing.subtotal,
      discount: _discountValue,
      discountType: discountType,
      amount: pricing.amount,
      amountPaid: 0,
      serviceStatus: completedStatusKey,
      tagNumber:
          tagNumberController.text.trim().isEmpty
              ? null
              : tagNumberController.text.trim(),
      intakeNotes: IntakeItemsListField.encode(
        intakeItemControllers,
      ),
      extraServicesRaw:
          _extraServices.isEmpty
              ? null
              : _extraServices
                  .map((e) => e.toJson())
                  .toList(),
      comment:
          commentController.text.trim().isEmpty
              ? null
              : commentController.text.trim(),
      staffId: user,
      staffName: staffName,
      attendantUuid: choice.encodedAttendantUuid,
      attendantUserId: choice.attendantUserId,
      attendantName: choice.attendantName,
      departmentUuid: dept?.uuid,
      departmentName: dept?.name,
      createdAt: now,
      updatedAt: now,
      bufferMinutes: service.bufferMinutes,
    );

    final res = await provider
        .createServiceRecordWithPayment(
          record: record,
          payments: payments,
          selectedBank: paymentChoice.bank,
        );
    if (!mounted) return;
    setState(() => isSaving = false);
    if (!res.isOk) {
      _info(
        theme,
        'Not Saved',
        res.error ?? 'Could not save service record.',
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder:
            (_) => ServiceRecordDetailsPage(
              recordUuid: record.uuid,
            ),
      ),
    );
  }

  Widget _label(ThemeProvider theme, String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: theme.mobileTexts.b3.fontSize - 1,
        fontWeight: FontWeight.bold,
        color: Colors.black87,
      ),
    );
  }

  Widget _chip(
    ThemeProvider theme,
    String text,
    bool active,
    VoidCallback onTap,
  ) {
    final primary = theme.lightModeColor.prColor300;
    return ChoiceChip(
      visualDensity: VisualDensity.compact,
      label: Text(text),
      selected: active,
      selectedColor: primary.withValues(alpha: 0.14),
      labelStyle: TextStyle(
        color: active ? primary : Colors.grey.shade700,
        fontWeight:
            active ? FontWeight.bold : FontWeight.normal,
        fontSize: theme.mobileTexts.b4.fontSize,
      ),
      onSelected: (_) => onTap(),
    );
  }

  // A coloured note under the time and attendant. With [moveTo], a button
  // that moves the booking there.
  Widget _notice(
    ThemeProvider theme, {
    required MaterialColor color,
    required String text,
    DateTime? moveTo,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.shade300),
      ),
      child: Row(
        spacing: 8,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: color.shade700,
            size: 20,
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color.shade900,
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (moveTo != null)
            TextButton(
              onPressed:
                  () => setState(() => _moveTo(moveTo)),
              child: const Text('Use This Time'),
            ),
        ],
      ),
    );
  }

  Widget _pickerBox(
    ThemeProvider theme, {
    required String title,
    required String text,
    required bool isSet,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onClear,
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
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              border: Border.all(
                color:
                    isSet
                        ? theme.lightModeColor.prColor300
                        : Colors.grey,
                width: isSet ? 1.3 : 1,
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              spacing: 6,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: Colors.grey.shade700,
                ),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      fontWeight:
                          isSet ? FontWeight.bold : null,
                      color:
                          isSet
                              ? null
                              : Colors.grey.shade500,
                    ),
                  ),
                ),
                if (onClear != null)
                  InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: onClear,
                    child: Icon(
                      Icons.clear,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    // Rebuild when bookings or attendants change.
    returnServiceRecordsProvider(context: context);
    returnServiceAttendantsProvider(context: context);
    final now = DateTime.now();
    final startsAt = start ?? now;
    final choice = _choiceAt(startsAt, now);
    final conflicts = choice.conflicts;
    final soonest =
        choice.needsAttendant
            ? soonestAttendant(choice.options)
            : null;
    final pricing = _pricing;
    final isUnitBased =
        service.pricingMethodEnum ==
        ServicePricingMethod.unitBased;
    // Cancelling is done on the booking, where the refund is recorded.
    final statuses =
        service.saleStatuses
            .where(
              (s) =>
                  s.key !=
                  ServiceStatusCatalog.cancelled.key,
            )
            .toList();
    final grandTotal = roundServiceMoney(
      pricing.amount + _extraServicesTotal,
    );
    final payAmount =
        payNow == ServiceRecordPayNow.paid
            ? grandTotal
            : payNow == ServiceRecordPayNow.part
            ? _parseNum(partPaymentController.text)
            : 0.0;

    final isDesktop =
        MediaQuery.of(context).size.width > mobileScreen;
    final formBody = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top Service Header Banner (mirrors BookRoomPage _roomRow)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: Colors.grey.shade100,
          ),
          child: Row(
            spacing: 10,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.lightModeColor.prColor300
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.design_services_rounded,
                  size: 18,
                  color: theme.lightModeColor.prColor300,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      service.name,
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b2.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      isUnitBased
                          ? '${formatMoneyMid(amount: _unitPrice, context: context)} / ${service.pricingConfig.unitName ?? 'Unit'}'
                          : formatMoneyMid(
                            amount: _unitPrice,
                            context: context,
                          ),
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Mode-aware Date / Time pickers
        if (_mode == ServiceTimingMode.quick) ...[
          _pickerBox(
            theme,
            title: 'Date & Time',
            text:
                start == null
                    ? 'Now (Default)'
                    : formatDateWithTime(start!),
            isSet: start != null,
            icon: Icons.calendar_today_outlined,
            onTap: _pickStart,
          ),
          if (!isEditing) ...[
            const SizedBox(height: 10),
            InkWell(
              key: const ValueKey('markCompletedNowToggle'),
              mouseCursor: SystemMouseCursors.click,
              borderRadius: BorderRadius.circular(8),
              onTap:
                  () => setState(
                    () =>
                        _markCompletedNow =
                            !_markCompletedNow,
                  ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.grey.shade200,
                  ),
                ),
                child: Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mark as Completed Now',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade800,
                            ),
                          ),
                          Text(
                            'Check if the service is already done at checkout.',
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
                    Checkbox(
                      value: _markCompletedNow,
                      activeColor:
                          theme.lightModeColor.prColor300,
                      materialTapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      onChanged:
                          (v) => setState(
                            () =>
                                _markCompletedNow =
                                    v ?? false,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ] else ...[
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: _pickerBox(
                  theme,
                  title:
                      _mode == ServiceTimingMode.dropOff
                          ? 'Drop-off Date'
                          : 'Start',
                  text:
                      start == null
                          ? 'Now (Default)'
                          : formatDateWithTime(start!),
                  isSet: start != null,
                  icon: Icons.login_rounded,
                  onTap: _pickStart,
                ),
              ),
              Expanded(
                child: _pickerBox(
                  theme,
                  title:
                      _mode == ServiceTimingMode.dropOff
                          ? 'Pickup Date (Optional)'
                          : 'End (Optional)',
                  text:
                      end == null
                          ? (_mode ==
                                  ServiceTimingMode.dropOff
                              ? 'Not Set'
                              : 'Open-ended')
                          : formatDateWithTime(end!),
                  isSet: end != null,
                  icon: Icons.logout_rounded,
                  onTap: _pickEnd,
                  onClear:
                      end != null
                          ? () => setState(() {
                            _pickedEnd = null;
                            _endPicked = true;
                          })
                          : null,
                ),
              ),
            ],
          ),
          if (end == null &&
              _mode == ServiceTimingMode.scheduled &&
              !_allowConcurrent) ...[
            const SizedBox(height: 6),
            Text(
              (service.durationMinutes ?? 0) > 0
                  ? 'With no end time, selected staff stay occupied until you manually end this service.'
                  : 'With no end time, selected staff stay occupied until you manually end this service. Add a duration to the service to fill in the end automatically.',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ],

        // Drop-off Claim Tag (auto-generated 6-char unique) & Continuous Intake Items List
        if (_mode == ServiceTimingMode.dropOff) ...[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 8,
            children: [
              Expanded(
                child: GeneralTextField(
                  theme: theme,
                  title: 'Claim Tag / Ticket #',
                  hint: 'Auto-generated 6-char code',
                  lines: 1,
                  controller: tagNumberController,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: IconButton(
                  tooltip: 'Generate New Tag #',
                  mouseCursor: SystemMouseCursors.click,
                  onPressed:
                      () => setState(() {
                        tagNumberController.text =
                            _generateUniqueTag();
                      }),
                  icon: Icon(
                    Icons.refresh_rounded,
                    color: theme.lightModeColor.prColor300,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          IntakeItemsListField(
            theme: theme,
            controllers: intakeItemControllers,
            onChanged: () => setState(() {}),
          ),
        ],

        if (choice.options.isNotEmpty) ...[
          const SizedBox(height: 18),
          _label(theme, 'Attendants'),
          const SizedBox(height: 6),
          ServiceAttendantPicker(
            theme: theme,
            at: startsAt,
            options: choice.options,
            selected: choice.selected,
            onToggled:
                (option) => _toggleAttendant(
                  option,
                  choice.attendants,
                ),
            others: choice.others,
          ),
        ],

        if (choice.needsAttendant)
          if (choice.options.any((o) => o.isFree))
            _notice(
              theme,
              color: Colors.orange,
              text:
                  'Select at least one attendant for this service.',
            )
          else
            _notice(
              theme,
              color: Colors.red,
              text:
                  soonest != null &&
                          soonest.nextFree != null
                      ? 'Nobody is free at this time. ${soonest.name} is free from ${serviceTimeLabel(soonest.nextFree!, from: startsAt)}.'
                      : 'Nobody is free at this time. End an active service or choose another time.',
              moveTo: soonest?.nextFree,
            )
        else if (conflicts.isNotEmpty)
          _notice(
            theme,
            color: Colors.red,
            text: () {
              final who =
                  choice.busyNames.isNotEmpty
                      ? choice.busyNames.join(', ')
                      : (choice.attendantName ??
                          'This service');
              if (choice.nextFree != null) {
                return '$who already has ${conflicts.first.serviceName} at ${serviceTimeLabel(conflicts.first.start, from: startsAt)}. Free from ${serviceTimeLabel(choice.nextFree!, from: startsAt)}.';
              }
              return '$who is occupied with ${conflicts.first.serviceName} (from ${serviceTimeLabel(conflicts.first.start, from: startsAt)}) until it is manually ended.';
            }(),
            moveTo: choice.nextFree,
          )
        else if (!isEditing && choice.stillRunning != null)
          _notice(
            theme,
            color: Colors.orange,
            text: _stillRunningText(
              choice.stillRunning!,
              choice.stillRunningWho,
            ),
          ),

        // Multiple Prices selector
        if (service.useMultiplePrices &&
            (service.pricesList?.isNotEmpty ?? false)) ...[
          const SizedBox(height: 20),
          _label(theme, 'Select Rate'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                service.pricesList!
                    .map(
                      (p) => _chip(
                        theme,
                        '${p.name ?? 'Price'} (${formatMoneyMid(amount: p.priceValue, context: context)})',
                        selectedPrice?.uuid == p.uuid &&
                            !_hasCustomAmountTyped,
                        () => setState(() {
                          _repriced = true;
                          selectedPrice = p;
                          customAmountController.clear();
                        }),
                      ),
                    )
                    .toList(),
          ),
        ],

        // Quantity (Unit-based)
        if (isUnitBased) ...[
          const SizedBox(height: 18),
          GeneralTextField(
            theme: theme,
            title:
                'Quantity (${service.pricingConfig.unitName ?? 'Units'})',
            hint: 'Enter quantity',
            lines: 1,
            controller: quantityController,
            onChanged: (_) => _quantityChanged(),
          ),
        ],

        // Discount section (exact same widget as BookRoomPage!)
        if (service.allowDiscount) ...[
          const SizedBox(height: 20),
          BookingDiscountSection(
            theme: theme,
            discountType: discountType,
            percentController: percentDiscountController,
            fixedController: fixedDiscountController,
            roomDiscount: null,
            subtotal: pricing.subtotal,
            onType:
                (type) =>
                    setState(() => discountType = type),
            onChanged: () => setState(() {}),
          ),
        ],

        // Custom Amount (exact same MoneyTextfield as BookRoomPage!)
        if (service.setCustomPrice ||
            service.pricingMethodEnum ==
                ServicePricingMethod.custom) ...[
          const SizedBox(height: 18),
          MoneyTextfield(
            title: 'Custom Price (Optional)',
            hint: 'Leave empty to use the service price',
            controller: customAmountController,
            theme: theme,
            onChanged:
                (_) => setState(() => _repriced = true),
          ),
        ],

        if (_newServicePrice != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Booked at ${formatMoneyMid(amount: _unitPrice, context: context)}. The service is now ${formatMoneyMid(amount: _newServicePrice!, context: context)}.',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    color: Colors.grey.shade700,
                  ),
                ),
              ),
              TextButton(
                onPressed:
                    () => setState(() => _repriced = true),
                child: const Text('Use New Price'),
              ),
            ],
          ),
        ],

        // Price Breakdown Box (mirrors BookingPriceBreakdown)
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            spacing: 6,
            children: [
              _BreakdownRow(
                label: 'Subtotal',
                value: formatMoneyMid(
                  amount: pricing.subtotal,
                  context: context,
                ),
              ),
              if (pricing.discountAmount > 0)
                _BreakdownRow(
                  label: 'Discount',
                  value:
                      '-${formatMoneyMid(amount: pricing.discountAmount, context: context)}',
                  valueColor: Colors.green.shade700,
                ),
              if (_extraServices.isNotEmpty)
                _BreakdownRow(
                  label:
                      'Additional Services (${_extraServices.length})',
                  value: formatMoneyMid(
                    amount: _extraServicesTotal,
                    context: context,
                  ),
                ),
              const Divider(),
              _BreakdownRow(
                label: 'Total Amount',
                value: formatMoneyBig(
                  amount: grandTotal,
                  context: context,
                ),
                bold: true,
                valueColor: theme.lightModeColor.prColor300,
              ),
            ],
          ),
        ),

        // Customizable Service Statuses
        if (statuses.isNotEmpty) ...[
          const SizedBox(height: 20),
          _label(theme, 'Service Status'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children:
                statuses
                    .map(
                      (s) => ChoiceChip(
                        label: Text(s.label),
                        selected:
                            selectedStatusKey == s.key,
                        selectedColor: s.color.withValues(
                          alpha: 0.16,
                        ),
                        labelStyle: TextStyle(
                          color:
                              selectedStatusKey == s.key
                                  ? s.color
                                  : Colors.grey.shade700,
                          fontWeight:
                              selectedStatusKey == s.key
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                        ),
                        visualDensity:
                            VisualDensity.compact,
                        onSelected:
                            (_) => setState(
                              () =>
                                  selectedStatusKey = s.key,
                            ),
                      ),
                    )
                    .toList(),
          ),
        ],

        // Additional Services bundled into this visit/bill
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.grey.shade400),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    spacing: 4,
                    children: [
                      Icon(
                        Icons.design_services_outlined,
                        size: 16,
                        color:
                            theme.lightModeColor.prColor300,
                      ),
                      _label(
                        theme,
                        'Additional Services (Optional)',
                      ),
                    ],
                  ),
                  TextButton.icon(
                    key: const ValueKey(
                      'addExtraServiceButton',
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 20,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () async {
                      final picked =
                          await showExtraServicePickerDialog(
                            context: context,
                            theme: theme,
                            excludeServiceUuid:
                                service.uuid,
                            defaultStart: startsAt,
                            defaultAttendantUuid:
                                choice.encodedAttendantUuid,
                            defaultAttendantUserId:
                                choice.attendantUserId,
                            defaultAttendantName:
                                choice.attendantName,
                          );
                      if (picked != null && mounted) {
                        setState(
                          () => _extraServices.add(picked),
                        );
                      }
                    },
                    icon: const Icon(Icons.add, size: 16),
                    label: Text(
                      'Add Service',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b4.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              if (_extraServices.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    'Add other Services to this Service Record.',
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade600,
                    ),
                  ),
                )
              else ...[
                const SizedBox(height: 8),
                Column(
                  spacing: 6,
                  children: [
                    for (
                      var i = 0;
                      i < _extraServices.length;
                      i++
                    )
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius:
                              BorderRadius.circular(5),
                          border: Border.all(
                            color: Colors.grey.shade300,
                          ),
                        ),
                        child: ListTile(
                          dense: true,
                          title: Text(
                            _extraServices[i].serviceName,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            [
                              if (_extraServices[i]
                                      .unitName !=
                                  null)
                                'Qty: ${_extraServices[i].quantity == _extraServices[i].quantity.roundToDouble() ? _extraServices[i].quantity.toInt() : _extraServices[i].quantity} ${_extraServices[i].unitName}',
                              if (_extraServices[i]
                                      .attendantName
                                      ?.trim()
                                      .isNotEmpty ==
                                  true)
                                _extraServices[i]
                                    .attendantName!
                                    .trim(),
                              if (_extraServices[i].start !=
                                  null)
                                formatDateWithTime(
                                  _extraServices[i].start!,
                                ),
                              if (_extraServices[i]
                                      .tagNumber
                                      ?.trim()
                                      .isNotEmpty ==
                                  true)
                                'Tag: ${_extraServices[i].tagNumber!.trim()}',
                            ].join(' · '),
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                formatMoneyMid(
                                  amount:
                                      _extraServices[i]
                                          .amount,
                                  context: context,
                                ),
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b3
                                          .fontSize,
                                  fontWeight:
                                      FontWeight.bold,
                                  color:
                                      theme
                                          .lightModeColor
                                          .prColor300,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Remove',
                                visualDensity:
                                    VisualDensity.compact,
                                onPressed:
                                    () => setState(
                                      () => _extraServices
                                          .removeAt(i),
                                    ),
                                icon: Icon(
                                  Icons.close,
                                  size: 16,
                                  color:
                                      Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),

        // Customer Field (EXACT pattern from BookRoomPage!)
        const SizedBox(height: 20),
        BookingCustomerField(
          theme: theme,
          customer: customer,
          onChanged: (c) => setState(() => customer = c),
        ),

        const SizedBox(height: 18),
        GeneralTextField(
          theme: theme,
          title: 'Notes (Optional)',
          hint: 'Add any notes for this service record',
          lines: 2,
          controller: commentController,
        ),

        // Payment Section (mirrors BookRoomPage)
        if (!isEditing) ...[
          const SizedBox(height: 20),
          _label(theme, 'Payment'),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _chip(
                theme,
                'Pay Now (Full)',
                payNow == ServiceRecordPayNow.paid,
                () => setState(
                  () => payNow = ServiceRecordPayNow.paid,
                ),
              ),
              _chip(
                theme,
                'Part Payment',
                payNow == ServiceRecordPayNow.part,
                () => setState(
                  () => payNow = ServiceRecordPayNow.part,
                ),
              ),
              _chip(
                theme,
                'Add to Record (Unpaid)',
                payNow == ServiceRecordPayNow.unpaid,
                () => setState(
                  () => payNow = ServiceRecordPayNow.unpaid,
                ),
              ),
            ],
          ),
          if (payNow == ServiceRecordPayNow.part) ...[
            const SizedBox(height: 12),
            MoneyTextfield(
              title: 'Amount Paying Now',
              hint: 'Enter partial payment amount',
              controller: partPaymentController,
              theme: theme,
              onChanged: (_) => setState(() {}),
            ),
          ],
          if (payNow != ServiceRecordPayNow.unpaid) ...[
            const SizedBox(height: 14),
            BookingPaymentSelector(
              amount: payAmount,
              accountBalance: _accountBalanceForCustomer(),
              initial: paymentChoice,
              onChanged:
                  (choice) => setState(
                    () => paymentChoice = choice,
                  ),
            ),
          ],
        ],

        const SizedBox(height: 24),
        Builder(
          builder: (_) {
            final edited = widget.editingRecord;
            final timeChanged =
                edited == null ||
                edited.start != startsAt ||
                edited.end != end ||
                edited.attendantUuid !=
                    choice.encodedAttendantUuid ||
                edited.attendantUserId !=
                    choice.attendantUserId;
            final blockedByConflict =
                timeChanged && conflicts.isNotEmpty;
            return MainButtonP(
              themeProvider: theme,
              text:
                  isSaving
                      ? 'Saving...'
                      : isEditing
                      ? 'Save Changes'
                      : 'Create Service Record',
              action:
                  isSaving || blockedByConflict
                      ? () {}
                      : () => _save(theme),
            );
          },
        ),
        const SizedBox(height: 16),
      ],
    );

    final innerScaffold = Scaffold(
      backgroundColor: Colors.white,
      appBar: appBar(
        context: context,
        title:
            isEditing
                ? 'Edit Service Record'
                : 'Book Service',
        backAction: () => _handleBack(theme),
      ),
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding:
                  isDesktop
                      ? const EdgeInsets.fromLTRB(
                        25,
                        10,
                        25,
                        30,
                      )
                      : const EdgeInsets.fromLTRB(
                        20,
                        10,
                        20,
                        30,
                      ),
              child: formBody,
            ),
          ),
          if (isSaving)
            Container(
              color: Colors.black26,
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack(theme);
      },
      child: GestureDetector(
        onTap:
            () =>
                FocusManager.instance.primaryFocus
                    ?.unfocus(),
        child:
            isDesktop
                ? Scaffold(
                  backgroundColor: Colors.grey.shade100,
                  body: Center(
                    child: Container(
                      constraints: const BoxConstraints(
                        maxWidth: 700,
                      ),
                      margin: const EdgeInsets.symmetric(
                        vertical: 30,
                        horizontal: 20,
                      ),
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(
                          15,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color.fromARGB(
                              39,
                              4,
                              1,
                              41,
                            ),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: innerScaffold,
                    ),
                  ),
                )
                : innerScaffold,
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  final Color? valueColor;

  const _BreakdownRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize:
                bold
                    ? theme.mobileTexts.b3.fontSize
                    : theme.mobileTexts.b4.fontSize,
            fontWeight:
                bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize:
                bold
                    ? theme.mobileTexts.b2.fontSize
                    : theme.mobileTexts.b4.fontSize,
            fontWeight:
                bold ? FontWeight.bold : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
