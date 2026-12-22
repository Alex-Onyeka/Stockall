import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_availability.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/services/components/intake_items_list_field.dart';
import 'package:stockall/pages/services/components/service_attendant_picker.dart';
import 'package:stockall/pages/services/components/service_date_time_picker.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';

/// Lets staff pick an additional service and configure its pricing, cost,
/// discount, attendant(s), mode-aware date/time, drop-off tag/intake, status,
/// and note. Any attendant or date left unset defaults to the parent service's.
Future<ServiceRecordExtraService?>
showExtraServicePickerDialog({
  required BuildContext context,
  required ThemeProvider theme,
  String? excludeServiceUuid,
  DateTime? defaultStart,
  String? defaultAttendantUuid,
  String? defaultAttendantUserId,
  String? defaultAttendantName,
}) {
  return showDialog<ServiceRecordExtraService>(
    context: context,
    builder:
        (_) => _ExtraServicePickerDialog(
          theme: theme,
          excludeServiceUuid: excludeServiceUuid,
          defaultStart: defaultStart,
          defaultAttendantUuid: defaultAttendantUuid,
          defaultAttendantUserId: defaultAttendantUserId,
          defaultAttendantName: defaultAttendantName,
        ),
  );
}

class _ExtraServicePickerDialog extends StatefulWidget {
  final ThemeProvider theme;
  final String? excludeServiceUuid;
  final DateTime? defaultStart;
  final String? defaultAttendantUuid;
  final String? defaultAttendantUserId;
  final String? defaultAttendantName;

  const _ExtraServicePickerDialog({
    required this.theme,
    this.excludeServiceUuid,
    this.defaultStart,
    this.defaultAttendantUuid,
    this.defaultAttendantUserId,
    this.defaultAttendantName,
  });

  @override
  State<_ExtraServicePickerDialog> createState() =>
      _ExtraServicePickerDialogState();
}

typedef _PickedAttendant =
    ({String? uuid, String? userId, String name});

class _ExtraServicePickerDialogState
    extends State<_ExtraServicePickerDialog> {
  final TextEditingController _searchController =
      TextEditingController();
  final TextEditingController _qtyController =
      TextEditingController(text: '1');
  final TextEditingController _priceController =
      TextEditingController();
  final TextEditingController _costController =
      TextEditingController();
  final TextEditingController _discountController =
      TextEditingController();
  final TextEditingController _tagController =
      TextEditingController();
  List<TextEditingController> _intakeControllers = [
    TextEditingController(),
  ];
  final TextEditingController _noteController =
      TextEditingController();

  ServiceModel? _selected;
  ProductPricesClass? _selectedRate;
  int _discountType = ServiceRecordDiscountType.percentage;
  DateTime? _pickedStart;
  DateTime? _pickedEnd;
  bool _endExplicitlyCleared = false;
  final List<_PickedAttendant> _pickedAttendants = [];

  @override
  void dispose() {
    _searchController.dispose();
    _qtyController.dispose();
    _priceController.dispose();
    _costController.dispose();
    _discountController.dispose();
    _tagController.dispose();
    for (final c in _intakeControllers) {
      c.dispose();
    }
    _noteController.dispose();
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

  double get _effectiveQty {
    if (_selected?.pricingMethodEnum !=
        ServicePricingMethod.unitBased) {
      return 1.0;
    }
    final q = _parseNum(_qtyController.text);
    return q <= 0 ? 1.0 : q;
  }

  double get _effectiveUnitPrice =>
      _parseNum(_priceController.text);

  double get _effectiveCost =>
      _parseNum(_costController.text);

  ServiceRecordPrice get _pricing {
    final allowDiscount = _selected?.allowDiscount ?? true;
    final disc =
        allowDiscount
            ? _parseNum(_discountController.text)
            : 0.0;
    return priceServiceRecord(
      unitPrice: _effectiveUnitPrice,
      quantity: _effectiveQty,
      discount: disc,
      discountType: _discountType,
    );
  }

  DateTime get _resolvedStart =>
      _pickedStart ?? widget.defaultStart ?? DateTime.now();

  DateTime? get _resolvedEnd {
    final svc = _selected;
    if (svc == null) return null;
    if (svc.timingModeEnum == ServiceTimingMode.quick) {
      return null;
    }
    if (_pickedEnd != null) return _pickedEnd;
    if (_endExplicitlyCleared) return null;
    if (svc.timingModeEnum == ServiceTimingMode.scheduled) {
      final length = plannedServiceDuration(
        svc,
        quantity: _effectiveQty,
      );
      return length == null
          ? null
          : _resolvedStart.add(length);
    }
    return null;
  }

  String? get _myUserId =>
      AuthService().currentUser ??
      returnUserProviderSingle().currentUserMain?.userId;

  String get _myDisplayName {
    final user = returnUserProviderSingle().currentUserMain;
    if (user == null) return 'Myself';
    final full =
        '${user.name} ${user.lastName ?? ''}'.trim();
    return full.isEmpty ? 'Myself' : full;
  }

  void _pickService(ServiceModel svc) {
    ProductPricesClass? primaryRate;
    if (svc.useMultiplePrices &&
        svc.pricesList != null &&
        svc.pricesList!.isNotEmpty) {
      primaryRate =
          svc.pricesList!
              .where((p) => p.isPrimary)
              .firstOrNull ??
          svc.pricesList!.first;
    }
    final price =
        primaryRate?.priceValue ?? svc.effectivePrice;
    setState(() {
      _selected = svc;
      _selectedRate = primaryRate;
      _qtyController.text = '1';
      _priceController.text =
          price > 0 ? formatLargeNumberDouble(price) : '';
      _costController.text =
          svc.cost > 0
              ? formatLargeNumberDouble(svc.cost)
              : '';
      _discountController.clear();
      _discountType = ServiceRecordDiscountType.percentage;
      _pickedStart = null;
      _pickedEnd = null;
      _endExplicitlyCleared = false;
      _pickedAttendants.clear();
      _tagController.text =
          svc.timingModeEnum == ServiceTimingMode.dropOff
              ? _generateUniqueTag()
              : '';
      for (final c in _intakeControllers) {
        c.dispose();
      }
      _intakeControllers = [TextEditingController()];
      _noteController.clear();
    });
  }

  Future<void> _pickStartDate() async {
    final svc = _selected;
    if (svc == null) return;
    final title =
        svc.timingModeEnum == ServiceTimingMode.dropOff
            ? 'Drop-off Date'
            : svc.timingModeEnum ==
                ServiceTimingMode.scheduled
            ? 'Start'
            : 'Date & Time';
    final picked = await showServiceDateTimePicker(
      context: context,
      service: svc,
      title: title,
      initial: _resolvedStart,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _pickedStart = picked;
      if (_pickedEnd != null &&
          !_pickedEnd!.isAfter(picked)) {
        _pickedEnd = null;
      }
    });
  }

  Future<void> _pickEndDate() async {
    final svc = _selected;
    if (svc == null) return;
    final baseStart = _resolvedStart;
    final title =
        svc.timingModeEnum == ServiceTimingMode.dropOff
            ? 'Pickup Date'
            : 'End';
    final picked = await showServiceDateTimePicker(
      context: context,
      service: svc,
      title: title,
      initial:
          _resolvedEnd ??
          baseStart.add(const Duration(hours: 1)),
      notBefore: baseStart,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _pickedEnd = picked;
      _endExplicitlyCleared = false;
    });
  }

  void _toggleAttendantOption(AttendantOption option) {
    final name =
        option.userId != null
            ? _myDisplayName
            : option.name;
    final item = (
      uuid: option.attendantUuid,
      userId: option.userId,
      name: name,
    );
    setState(() {
      final idx = _pickedAttendants.indexWhere(
        (a) =>
            a.uuid == item.uuid && a.userId == item.userId,
      );
      if (idx != -1) {
        _pickedAttendants.removeAt(idx);
      } else {
        _pickedAttendants.add(item);
      }
    });
  }

  void _confirm() {
    final svc = _selected;
    if (svc == null) return;
    final pricing = _pricing;
    final discVal =
        svc.allowDiscount
            ? _parseNum(_discountController.text)
            : 0.0;

    // Attendant fallback: if none selected here, inherit the parent service's attendant(s).
    final String? attUuid;
    final String? attUserId;
    final String? attName;
    if (_pickedAttendants.isNotEmpty) {
      attUuid = ServiceRecord.encodeAttendantUuids(
        _pickedAttendants
            .map((a) => a.uuid)
            .whereType<String>(),
      );
      attUserId =
          _pickedAttendants
              .map((a) => a.userId)
              .whereType<String>()
              .firstOrNull;
      attName = _pickedAttendants
          .map((a) => a.name)
          .join(', ');
    } else {
      attUuid = widget.defaultAttendantUuid;
      attUserId = widget.defaultAttendantUserId;
      attName = widget.defaultAttendantName;
    }

    Navigator.of(context).pop(
      ServiceRecordExtraService(
        uuid: uuidGen(),
        serviceUuid: svc.uuid,
        serviceName: svc.name,
        quantity: _effectiveQty,
        unitName:
            svc.pricingMethodEnum ==
                    ServicePricingMethod.unitBased
                ? svc.pricingConfig.unitName
                : null,
        unitPrice: _effectiveUnitPrice,
        cost: _effectiveCost * _effectiveQty,
        rateName: _selectedRate?.name,
        discount: discVal > 0 ? discVal : null,
        discountType: discVal > 0 ? _discountType : null,
        amount: pricing.amount,
        start: _resolvedStart,
        end: _resolvedEnd,
        attendantUuid: attUuid,
        attendantUserId: attUserId,
        attendantName: attName,
        tagNumber:
            _tagController.text.trim().isEmpty
                ? null
                : _tagController.text.trim(),
        intakeNotes: IntakeItemsListField.encode(
          _intakeControllers,
        ),
        note:
            _noteController.text.trim().isEmpty
                ? null
                : _noteController.text.trim(),
      ),
    );
  }

  Widget _dateButton({
    required ThemeProvider theme,
    required String title,
    required String text,
    required bool isSet,
    required IconData icon,
    required VoidCallback onTap,
    VoidCallback? onClear,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        InkWell(
          mouseCursor: SystemMouseCursors.click,
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              border: Border.all(
                color:
                    isSet
                        ? theme.lightModeColor.prColor300
                        : Colors.grey.shade400,
                width: isSet ? 1.3 : 1,
              ),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Row(
              spacing: 6,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: Colors.grey.shade700,
                ),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b4.fontSize,
                      fontWeight:
                          isSet ? FontWeight.bold : null,
                      color:
                          isSet
                              ? Colors.black87
                              : Colors.grey.shade600,
                    ),
                  ),
                ),
                if (onClear != null)
                  InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    onTap: onClear,
                    child: Icon(
                      Icons.clear,
                      size: 15,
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
    final theme = widget.theme;
    final primary = theme.lightModeColor.prColor300;
    final query =
        _searchController.text.trim().toLowerCase();
    final services =
        returnServicesProvider(context: context)
            .servicesInCurrentDepartment
            .where(
              (s) =>
                  s.isActive &&
                  s.uuid != widget.excludeServiceUuid,
            )
            .where(
              (s) =>
                  query.isEmpty ||
                  s.name.toLowerCase().contains(query),
            )
            .toList()
          ..sort(
            (a, b) => a.name.toLowerCase().compareTo(
              b.name.toLowerCase(),
            ),
          );

    final svc = _selected;
    final mode =
        svc?.timingModeEnum ?? ServiceTimingMode.quick;
    final isUnitBased =
        svc?.pricingMethodEnum ==
        ServicePricingMethod.unitBased;
    final unitLabel = svc?.pricingConfig.unitName ?? 'Unit';
    final now = DateTime.now();
    final List<AttendantOption> staffOptions =
        svc == null
            ? const []
            : attendantOptions(
              slot: ServiceSlot(
                serviceUuid: svc.uuid,
                start: _resolvedStart,
                end: _resolvedEnd,
                bufferMinutes: svc.bufferMinutes,
              ),
              attendants:
                  returnServiceAttendantsProvider(
                    context: context,
                  ).attendants(),
              records:
                  returnServiceRecordsProvider(
                    context: context,
                  ).recordsMain,
              myUserId: _myUserId,
              now: now,
            );
    final List<AttendantOption> selectedOptions = [
      for (final opt in staffOptions)
        if (_pickedAttendants.any(
          (a) =>
              a.uuid == opt.attendantUuid &&
              a.userId == opt.userId,
        ))
          opt,
    ];

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 480,
          maxHeight: 640,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            16,
            12,
            16,
            16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      svc == null
                          ? 'Add Additional Service'
                          : 'Configure Additional Service',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed:
                        () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.clear, size: 20),
                  ),
                ],
              ),
              if (svc == null) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 38,
                  child: TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search services...',
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 18,
                      ),
                      isDense: true,
                      contentPadding:
                          const EdgeInsets.symmetric(
                            horizontal: 10,
                          ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(
                          6,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child:
                      services.isEmpty
                          ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(
                                20,
                              ),
                              child: Text(
                                'No other active services found.',
                                style: TextStyle(
                                  color:
                                      Colors.grey.shade600,
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b3
                                          .fontSize,
                                ),
                              ),
                            ),
                          )
                          : ListView.separated(
                            shrinkWrap: true,
                            itemCount: services.length,
                            separatorBuilder:
                                (_, __) => const Divider(
                                  height: 1,
                                ),
                            itemBuilder: (_, index) {
                              final item = services[index];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  item.name,
                                  style: TextStyle(
                                    fontWeight:
                                        FontWeight.w600,
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                  ),
                                ),
                                subtitle: Text(
                                  item.timingModeEnum.label,
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                    color:
                                        Colors
                                            .grey
                                            .shade600,
                                  ),
                                ),
                                trailing: Text(
                                  formatMoneyMid(
                                    amount:
                                        item.effectivePrice,
                                    context: context,
                                  ),
                                  style: TextStyle(
                                    fontWeight:
                                        FontWeight.bold,
                                    color: primary,
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b3
                                            .fontSize,
                                  ),
                                ),
                                onTap:
                                    () =>
                                        _pickService(item),
                              );
                            },
                          ),
                ),
              ] else ...[
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            borderRadius:
                                BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .start,
                                  children: [
                                    Text(
                                      svc.name,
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
                                      mode.label,
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b4
                                                .fontSize,
                                        color:
                                            Colors
                                                .grey
                                                .shade600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 20,
                                      ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize
                                          .shrinkWrap,
                                ),
                                onPressed:
                                    () => setState(
                                      () =>
                                          _selected = null,
                                    ),
                                child: Text(
                                  'Change',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Mode-aware Date / Time selection (defaults to parent service's date)
                        if (mode == ServiceTimingMode.quick)
                          _dateButton(
                            theme: theme,
                            title: 'Date & Time',
                            text:
                                _pickedStart == null
                                    ? 'Same as main (${formatDateWithTime(_resolvedStart)})'
                                    : formatDateWithTime(
                                      _pickedStart!,
                                    ),
                            isSet: _pickedStart != null,
                            icon:
                                Icons
                                    .calendar_today_outlined,
                            onTap: _pickStartDate,
                          )
                        else
                          Row(
                            spacing: 8,
                            children: [
                              Expanded(
                                child: _dateButton(
                                  theme: theme,
                                  title:
                                      mode ==
                                              ServiceTimingMode
                                                  .dropOff
                                          ? 'Drop-off Date'
                                          : 'Start',
                                  text:
                                      _pickedStart == null
                                          ? 'Same as main'
                                          : formatDateWithTime(
                                            _pickedStart!,
                                          ),
                                  isSet:
                                      _pickedStart != null,
                                  icon: Icons.login_rounded,
                                  onTap: _pickStartDate,
                                ),
                              ),
                              Expanded(
                                child: _dateButton(
                                  theme: theme,
                                  title:
                                      mode ==
                                              ServiceTimingMode
                                                  .dropOff
                                          ? 'Pickup (Optional)'
                                          : 'End (Optional)',
                                  text:
                                      _resolvedEnd == null
                                          ? (mode ==
                                                  ServiceTimingMode
                                                      .dropOff
                                              ? 'Not Set'
                                              : 'Open-ended')
                                          : formatDateWithTime(
                                            _resolvedEnd!,
                                          ),
                                  isSet:
                                      _resolvedEnd != null,
                                  icon:
                                      Icons.logout_rounded,
                                  onTap: _pickEndDate,
                                  onClear:
                                      _resolvedEnd != null
                                          ? () => setState(
                                            () {
                                              _pickedEnd =
                                                  null;
                                              _endExplicitlyCleared =
                                                  true;
                                            },
                                          )
                                          : null,
                                ),
                              ),
                            ],
                          ),

                        // Multiple prices selector
                        if (svc.useMultiplePrices &&
                            (svc.pricesList?.isNotEmpty ??
                                false)) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Select Rate',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children:
                                svc.pricesList!.map((rate) {
                                  final active =
                                      _selectedRate?.uuid ==
                                      rate.uuid;
                                  return ChoiceChip(
                                    visualDensity:
                                        VisualDensity
                                            .compact,
                                    label: Text(
                                      '${rate.name ?? 'Price'} (${formatMoneyMid(amount: rate.priceValue, context: context)})',
                                      style: TextStyle(
                                        fontSize:
                                            theme
                                                .mobileTexts
                                                .b4
                                                .fontSize,
                                      ),
                                    ),
                                    selected: active,
                                    selectedColor: primary
                                        .withValues(
                                          alpha: 0.14,
                                        ),
                                    onSelected: (_) {
                                      setState(() {
                                        _selectedRate =
                                            rate;
                                        _priceController
                                                .text =
                                            formatLargeNumberDouble(
                                              rate.priceValue,
                                            );
                                      });
                                    },
                                  );
                                }).toList(),
                          ),
                        ],

                        // Quantity (unit-based only) & Unit Price
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            if (isUnitBased)
                              Expanded(
                                child: EditCartTextField(
                                  title: 'Qty ($unitLabel)',
                                  hint: '1',
                                  controller:
                                      _qtyController,
                                  theme: theme,
                                  onChanged:
                                      (_) =>
                                          setState(() {}),
                                ),
                              ),
                            Expanded(
                              flex: 2,
                              child: MoneyTextfield(
                                title:
                                    isUnitBased
                                        ? 'Price / $unitLabel'
                                        : 'Price',
                                hint: '0',
                                controller:
                                    _priceController,
                                theme: theme,
                                onChanged:
                                    (_) => setState(() {}),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: MoneyTextfield(
                                title:
                                    isUnitBased
                                        ? 'Cost / $unitLabel'
                                        : 'Cost (Optional)',
                                hint: '0',
                                controller: _costController,
                                theme: theme,
                                onChanged:
                                    (_) => setState(() {}),
                              ),
                            ),
                            if (svc.allowDiscount)
                              Expanded(
                                child: MoneyTextfield(
                                  title:
                                      ServiceRecordDiscountType.isFixed(
                                            _discountType,
                                          )
                                          ? 'Discount (Fixed)'
                                          : 'Discount (%)',
                                  hint: '0',
                                  controller:
                                      _discountController,
                                  theme: theme,
                                  onChanged:
                                      (_) =>
                                          setState(() {}),
                                ),
                              ),
                          ],
                        ),
                        if (svc.allowDiscount) ...[
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: [
                              ChoiceChip(
                                visualDensity:
                                    VisualDensity.compact,
                                label: Text(
                                  '% Off',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                  ),
                                ),
                                selected:
                                    !ServiceRecordDiscountType.isFixed(
                                      _discountType,
                                    ),
                                onSelected:
                                    (_) => setState(
                                      () =>
                                          _discountType =
                                              ServiceRecordDiscountType
                                                  .percentage,
                                    ),
                              ),
                              ChoiceChip(
                                visualDensity:
                                    VisualDensity.compact,
                                label: Text(
                                  'Fixed Off',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                  ),
                                ),
                                selected:
                                    ServiceRecordDiscountType.isFixed(
                                      _discountType,
                                    ),
                                onSelected:
                                    (_) => setState(
                                      () =>
                                          _discountType =
                                              ServiceRecordDiscountType
                                                  .fixed,
                                    ),
                              ),
                            ],
                          ),
                        ],

                        // Staff / Attendant selection using ServiceAttendantPicker
                        if (staffOptions.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Attendants (Optional)',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (_pickedAttendants.isEmpty &&
                              (widget.defaultAttendantName
                                      ?.trim()
                                      .isNotEmpty ??
                                  false))
                            Padding(
                              padding:
                                  const EdgeInsets.only(
                                    top: 2,
                                    bottom: 6,
                                  ),
                              child: Text(
                                'Defaults to: ${widget.defaultAttendantName}',
                                style: TextStyle(
                                  fontSize:
                                      theme
                                          .mobileTexts
                                          .b4
                                          .fontSize,
                                  color:
                                      Colors.grey.shade600,
                                ),
                              ),
                            )
                          else
                            const SizedBox(height: 6),
                          ServiceAttendantPicker(
                            theme: theme,
                            at: _resolvedStart,
                            options: staffOptions,
                            selected: selectedOptions,
                            onToggled:
                                _toggleAttendantOption,
                          ),
                        ],

                        // Drop-off Claim Tag & Continuous Intake Items List
                        if (mode ==
                            ServiceTimingMode.dropOff) ...[
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment:
                                CrossAxisAlignment.end,
                            spacing: 6,
                            children: [
                              Expanded(
                                child: GeneralTextField(
                                  theme: theme,
                                  title:
                                      'Claim Tag / Ticket #',
                                  hint:
                                      'Auto-generated 6-char code',
                                  lines: 1,
                                  controller:
                                      _tagController,
                                ),
                              ),
                              IconButton(
                                tooltip:
                                    'Generate New Tag #',
                                onPressed:
                                    () => setState(() {
                                      _tagController.text =
                                          _generateUniqueTag();
                                    }),
                                icon: Icon(
                                  Icons.refresh_rounded,
                                  size: 20,
                                  color: primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          IntakeItemsListField(
                            theme: theme,
                            controllers: _intakeControllers,
                            onChanged:
                                () => setState(() {}),
                          ),
                        ],

                        const SizedBox(height: 10),
                        GeneralTextField(
                          theme: theme,
                          title: 'Note (Optional)',
                          hint: 'Any note for this service',
                          lines: 1,
                          controller: _noteController,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Divider(
                  height: 1,
                  color: Colors.grey.shade200,
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Line Total',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      formatMoneyMid(
                        amount: _pricing.amount,
                        context: context,
                      ),
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                        color: primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                MainButtonP(
                  themeProvider: theme,
                  text: 'Add to Visit',
                  action: _confirm,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
