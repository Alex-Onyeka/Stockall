import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/temp_service.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/major/desktop_center_container.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/main_dropdown.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/add_product_one/platforms/components/allow_to_set_custom_price_add_item_page.dart';
import 'package:stockall/pages/products/add_product_one/platforms/components/markup_margin_fields.dart';
import 'package:stockall/pages/products/add_product_one/platforms/components/use_multiple_toggle_add_item_page.dart';
import 'package:stockall/pages/products/add_product_one/product_prices_page/product_prices_page.dart';
import 'package:stockall/pages/rooms/components/room_multi_select_sheet.dart';
import 'package:stockall/pages/services/add_service/components/multi_service_form.dart';
import 'package:stockall/pages/services/add_service/components/service_draft.dart';
import 'package:stockall/pages/services/service_categories/service_categories_page.dart';

class AddServicePage extends StatefulWidget {
  final ServiceModel? service;
  const AddServicePage({super.key, this.service});

  @override
  State<AddServicePage> createState() =>
      _AddServicePageState();
}

class _AddServicePageState extends State<AddServicePage> {
  final TextEditingController _nameController =
      TextEditingController();
  final TextEditingController _descriptionController =
      TextEditingController();
  final TextEditingController _priceController =
      TextEditingController();
  final TextEditingController _costController =
      TextEditingController();
  final TextEditingController _unitNameController =
      TextEditingController();

  ServicePricingMethod _pricingMethod =
      ServicePricingMethod.fixed;
  ServiceStatus _catalogStatus = ServiceStatus.available;

  final List<ServiceStatusDefinition> _selectedStatuses =
      [];
  bool _isLoading = false;
  String _loadingMessage = 'Saving Service...';
  bool _isUnitSheetOpen = false;
  bool _isCategorySheetOpen = false;
  late final String _serviceUuid;

  // The form as it was once set up (first frame); null before that.
  // Leaving with a different form asks first.
  String? _initialSnapshot;
  bool _wasDirty = false;

  // "Add Multiple" (adding only): one card per service, as on Add
  // Room. The single form's fields are kept meanwhile, so switching
  // back restores them.
  bool _addMultiple = false;
  List<ServiceDraft> _drafts = [];
  final ScrollController _draftsScroll = ScrollController();

  bool get _isEditing => widget.service != null;

  static const List<int> _customColorOptions = [
    0xFF2E7D32,
    0xFF1565C0,
    0xFFEF6C00,
    0xFF7B1FA2,
    0xFF00796B,
    0xFFD32F2F,
    0xFF757575,
    0xFF8D6E63,
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.service;
    _serviceUuid = existing?.uuid ?? uuidGen();
    if (existing != null) {
      _nameController.text = existing.name;
      _descriptionController.text =
          existing.description ?? '';
      _catalogStatus = existing.serviceStatusEnum;

      final config = existing.pricingConfig;
      _pricingMethod =
          config.method == ServicePricingMethod.custom
              ? ServicePricingMethod.fixed
              : config.method;
      if (existing.effectivePrice > 0) {
        _priceController.text =
            existing.effectivePrice.toString();
      }
      if (existing.cost > 0) {
        _costController.text = existing.cost.toString();
      }
      if (config.unitName != null) {
        _unitNameController.text = config.unitName!;
      }

      _selectedStatuses.addAll(existing.allowedStatuses);
    } else {
      _selectedStatuses.addAll(defaultNewServiceStatuses());
    }
    for (final controller in _formControllers) {
      controller.addListener(_onFormChanged);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final data = returnData();
      data.setCustomPrice =
          existing?.setCustomPrice ??
          (existing?.pricingConfig.method ==
              ServicePricingMethod.custom);
      data.initPricesList(
        pricesListNew: existing?.pricesList ?? [],
        productUuid: _serviceUuid,
      );
      data.setUseMultiplePrices(
        existing?.useMultiplePrices ?? false,
      );
      if (existing?.categories != null &&
          existing!.categories!.isNotEmpty) {
        returnData().initCategories(
          categories: List<String>.from(
            existing.categories!,
          ),
        );
      } else {
        returnData().initCategories(categories: []);
      }

      if (existing != null &&
          existing.effectiveDepartmentUuids.isNotEmpty) {
        returnData().initDepartments(
          departments: List<String>.from(
            existing.effectiveDepartmentUuids,
          ),
        );
      } else {
        final currentDept =
            returnDepartmentProvider()
                .currentDepartment()
                ?.uuid;
        if (currentDept != null) {
          returnData().initDepartments(
            departments: [currentDept],
          );
        } else {
          returnData().initDepartments(departments: []);
        }
      }
      _initialSnapshot = _snapshot();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _costController.dispose();
    _unitNameController.dispose();
    _draftsScroll.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  List<TextEditingController> get _formControllers => [
    _nameController,
    _descriptionController,
    _priceController,
    _costController,
    _unitNameController,
  ];

  //
  // Unsaved changes
  //

  // Everything the form saves, as one comparable string. Prices are
  // compared as numbers, so formatting alone isn't a change.
  String _snapshot() {
    final data = returnData();
    return jsonEncode({
      'name': _nameController.text.trim(),
      'description': _descriptionController.text.trim(),
      'price': _parseMoney(_priceController),
      'cost': _parseMoney(_costController),
      'unit': _unitNameController.text.trim(),
      'method': _pricingMethod.value,
      'status': _catalogStatus.value,
      'statuses':
          _selectedStatuses.map((s) => s.key).toList(),
      'customPrice': data.setCustomPrice,
      'multiplePrices': data.useMultiplePrices,
      'prices':
          data.useMultiplePrices
              ? data.tempPricesList
                  .map(
                    (p) => [
                      p.name,
                      p.priceValue,
                      p.isPrimary,
                    ],
                  )
                  .toList()
              : const [],
      'categories': [...data.selectedCategories]..sort(),
      'departments': [...data.selectedDepartments]..sort(),
    });
  }

  bool get _isDirty {
    if (_drafts.any((d) => d.hasContent)) return true;
    final initial = _initialSnapshot;
    return initial != null && _snapshot() != initial;
  }

  // Typing doesn't rebuild the page by itself: rebuild when the
  // answer to "changed?" flips, so PopScope's canPop follows it.
  void _onFormChanged() {
    if (!mounted) return;
    final dirty = _isDirty;
    if (dirty != _wasDirty)
      setState(() => _wasDirty = dirty);
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    String? actionButtonText,
    String? cancelButtonText,
  }) async {
    final theme = returnTheme(context, listen: false);
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (confirmContext) => ConfirmationAlert(
            theme: theme,
            title: title,
            message: message,
            actionButtonText: actionButtonText,
            cancelButtonText: cancelButtonText,
            action:
                () =>
                    Navigator.of(confirmContext).pop(true),
          ),
    );
    return ok == true;
  }

  // Back (app bar, system back, any pop): always confirms before exiting.
  Future<void> _handleExit() async {
    if (_isLoading) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final leave = await _confirm(
      title: _isDirty ? 'Discard changes?' : 'Leave Page?',
      message:
          _isDirty
              ? 'Your changes will not be saved. Are you sure you want to exit?'
              : 'Are you sure you want to exit this page?',
      actionButtonText: _isDirty ? 'Discard' : 'Exit',
      cancelButtonText: 'Stay',
    );
    if (!leave || !mounted) return;
    Navigator.of(context).pop();
  }

  //
  // Add Multiple
  //

  String _servicesCount(int n) =>
      '$n ${n == 1 ? 'service' : 'services'}';

  ServiceDraft _newDraft() {
    final draft = ServiceDraft();
    for (final controller in [
      draft.nameController,
      draft.priceController,
      draft.costController,
    ]) {
      controller.addListener(_onFormChanged);
    }
    return draft;
  }

  // Cards leave the tree this frame; their controllers go after it.
  void _disposeDraftsLater(Iterable<ServiceDraft> removed) {
    final list = removed.toList();
    if (list.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final draft in list) {
        draft.dispose();
      }
    });
  }

  Future<void> _toggleAddMultiple() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_isLoading) return;
    if (!_addMultiple) {
      setState(() {
        _addMultiple = true;
        if (_drafts.isEmpty) _drafts = [_newDraft()];
      });
      return;
    }
    final filled =
        _drafts.where((d) => d.hasContent).length;
    if (filled > 0) {
      final ok = await _confirm(
        title: 'Add a Single Service?',
        message:
            'The ${_servicesCount(filled)} you\'ve entered will be cleared. Are you sure you want to switch to adding a single service?',
      );
      if (!ok || !mounted || !_addMultiple) return;
    }
    final removed = _drafts;
    setState(() {
      _addMultiple = false;
      _drafts = [];
    });
    _disposeDraftsLater(removed);
    _onFormChanged();
  }

  // The "+" under the last card: collapses previous cards, adds an
  // empty expanded card, scrolls to it and puts the cursor in its name.
  void _addDraft() {
    for (final d in _drafts) {
      d.isExpanded = false;
    }
    final draft = _newDraft();
    setState(() => _drafts = [..._drafts, draft]);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !_draftsScroll.hasClients) return;
      await _draftsScroll.animateTo(
        _draftsScroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      if (mounted && _drafts.contains(draft))
        draft.nameFocus.requestFocus();
    });
  }

  Future<void> _removeDraft(ServiceDraft draft) async {
    if (_drafts.length <= 1 || _isLoading) return;
    if (draft.hasContent) {
      final number = _drafts.indexOf(draft) + 1;
      final ok = await _confirm(
        title: 'Remove Entry $number?',
        message:
            'Are you sure you want to remove Entry $number? What you entered for it will be lost.',
      );
      if (!ok || !mounted || !_drafts.contains(draft))
        return;
    }
    if (draft.nameFocus.hasFocus) draft.nameFocus.unfocus();
    setState(
      () =>
          _drafts =
              _drafts.where((d) => d != draft).toList(),
    );
    _disposeDraftsLater([draft]);
    _onFormChanged();
  }

  // Checks Add Services, validates every card, confirms, then creates
  // the filled ones (blank cards are skipped) one by one, each as a
  // single add would. New services start available, in the current
  // department, with no categories.
  Future<void> _createServices() async {
    if (_isLoading) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final theme = returnTheme(context, listen: false);
    void info(String title, String message) {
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

    if (!authorization(
      authorized: Authorizations().addServices,
    )) {
      info(
        'Not Allowed',
        'You need the Add Services permission to add a service.',
      );
      return;
    }
    final provider = returnServicesProvider();
    final error = validateServiceBatch(
      entries: _drafts.map((d) => d.toEntry()).toList(),
      existingNames: provider.services.map((s) => s.name),
    );
    if (error != null) {
      info('Check the Services', error);
      return;
    }
    final filled =
        _drafts.where((d) => d.hasContent).toList();
    final ok = await _confirm(
      title: 'Create Services?',
      message:
          'Are you sure you want to create ${_servicesCount(filled.length)}?',
    );
    if (!ok || !mounted || _isLoading) return;
    setState(() {
      _loadingMessage = 'Creating Services...';
      _isLoading = true;
    });
    final dept =
        returnDepartmentProvider()
            .currentDepartment()
            ?.uuid;
    final now = DateTime.now();
    final services = [
      for (final draft in filled)
        draft.toService(
          shopId: shopId(),
          departments: dept == null ? [] : [dept],
          now: now,
        ),
    ];
    final failed = await provider.createServices(services);
    if (!mounted) return;
    if (failed.isEmpty) {
      setState(() => _isLoading = false);
      Navigator.of(context).pop(true);
      return;
    }
    // Keep only the services that failed, so trying again doesn't
    // create the others twice.
    final split = splitFailedDrafts(_drafts, failed);
    setState(() {
      _isLoading = false;
      _drafts = split.keep;
    });
    _disposeDraftsLater(split.drop);
    info(
      'An Error Occurred',
      '${_servicesCount(failed.length)} of ${services.length} could not be created. They are still on this page so you can try again.',
    );
  }

  double _parseMoney(TextEditingController c) {
    final cleaned = c.text.replaceAll(',', '').trim();
    return double.tryParse(cleaned) ?? 0.0;
  }

  Future<void> _showAddCustomStatusDialog() async {
    final labelController = TextEditingController();
    int pickedColor = _customColorOptions.first;
    final theme = returnTheme(context, listen: false);

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return DialogTemplate(
              theme: theme,
              title: 'Add Custom Status',
              message:
                  'Create a custom status and choose its color.',
              actionButtonText: 'Add Status',
              cancelText: 'Cancel',
              cancelAction:
                  () => Navigator.of(dialogContext).pop(),
              action: () {
                final label = labelController.text.trim();
                if (label.isEmpty) return;
                final custom =
                    ServiceStatusDefinition.custom(
                      label: label,
                      colorValue: pickedColor,
                    );
                setState(() {
                  if (!_selectedStatuses.any(
                    (s) => s.key == custom.key,
                  )) {
                    _selectedStatuses.add(custom);
                  }
                });
                Navigator.of(dialogContext).pop();
              },
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  GeneralTextField(
                    theme: theme,
                    title: 'Status Name',
                    hint: 'Status Name (e.g. At Hub)',
                    lines: 1,
                    controller: labelController,
                  ),
                  Text(
                    'Select Status Color',
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b3.fontSize,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children:
                        _customColorOptions.map((colorVal) {
                          final isPicked =
                              pickedColor == colorVal;
                          return GestureDetector(
                            onTap: () {
                              setDialogState(() {
                                pickedColor = colorVal;
                              });
                            },
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Color(colorVal),
                                shape: BoxShape.circle,
                                border:
                                    isPicked
                                        ? Border.all(
                                          color:
                                              Colors.black,
                                          width: 2.5,
                                        )
                                        : null,
                              ),
                              child:
                                  isPicked
                                      ? const Icon(
                                        Icons.check,
                                        color: Colors.white,
                                        size: 16,
                                      )
                                      : null,
                            ),
                          );
                        }).toList(),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    labelController.dispose();
  }

  Future<void> _saveService() async {
    final theme = returnTheme(context, listen: false);
    final isEditing = widget.service != null;
    if (!authorization(
      authorized:
          isEditing
              ? Authorizations().updateServices
              : Authorizations().addServices,
    )) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Not Allowed',
              message:
                  isEditing
                      ? 'You need the Update Services permission to change a service.'
                      : 'You need the Add Services permission to add a service.',
            ),
      );
      return;
    }
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Empty Input',
              message:
                  'Service Name must be set before saving.',
            ),
      );
      return;
    }

    final data = returnData();
    final bool useMultiplePrices = data.useMultiplePrices;
    final bool setCustomPrice = data.setCustomPrice;
    final finalPrices = data.getFinalPriceList(
      productUuid: _serviceUuid,
      sellingText: _priceController.text,
    );
    final double enteredPrice =
        useMultiplePrices
            ? (finalPrices
                            .where((p) => p.isPrimary)
                            .firstOrNull ??
                        finalPrices.firstOrNull)
                    ?.priceValue ??
                0.0
            : _parseMoney(_priceController);
    final double enteredCost = _parseMoney(_costController);
    final String unitName = _unitNameController.text.trim();

    if (_pricingMethod == ServicePricingMethod.unitBased &&
        unitName.isEmpty) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Unit Required',
              message:
                  'Please enter or select a Unit Name (e.g., Hour, KM, Day).',
            ),
      );
      return;
    }

    if (!setCustomPrice) {
      final hasValidPrice =
          useMultiplePrices
              ? finalPrices.any((p) => p.priceValue > 0)
              : enteredPrice > 0;
      if (!hasValidPrice) {
        showDialog(
          context: context,
          builder:
              (_) => InfoAlert(
                theme: theme,
                title: 'Price Required',
                message:
                    'Please enter a selling price greater than 0, or turn on "Allow Custom Price" to set the price when booking.',
              ),
        );
        return;
      }
    }

    final ServicePricingConfig pricingConfig;
    switch (_pricingMethod) {
      case ServicePricingMethod.fixed:
      case ServicePricingMethod.custom:
        pricingConfig = ServicePricingConfig.fixed(
          price: enteredPrice,
        );
        break;
      case ServicePricingMethod.unitBased:
        pricingConfig = ServicePricingConfig.unitBased(
          unitName: unitName,
          unitPrice: enteredPrice,
        );
        break;
    }

    final servicesProvider = returnServicesProvider();
    final isEdit = widget.service != null;

    final confirmed = await _confirm(
      title: isEdit ? 'Save Changes?' : 'Create Service?',
      message:
          isEdit
              ? 'Are you sure you want to save changes to "$name"?'
              : 'Are you sure you want to create the service "$name"?',
      actionButtonText: isEdit ? 'Save' : 'Create',
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _loadingMessage = 'Saving Service...';
      _isLoading = true;
    });

    final now = DateTime.now();
    final ServiceModel model =
        isEdit
            ? widget.service!.copyWith(
              name: name,
              description:
                  _descriptionController.text.trim().isEmpty
                      ? null
                      : _descriptionController.text.trim(),
              categories: List<String>.from(
                data.selectedCategories,
              ),
              departmentUuids: List<String>.from(
                data.selectedDepartments,
              ),
              cost: enteredCost,
              setCustomPrice: setCustomPrice,
              useMultiplePrices: useMultiplePrices,
              pricesList: finalPrices,
              enableScheduling: true,
              requiresScheduling: true,
              status: _catalogStatus.value,
              isActive:
                  _catalogStatus == ServiceStatus.available,
              updatedAt: now,
            )
            : ServiceModel(
              uuid: _serviceUuid,
              shopId: shopId(),
              name: name,
              description:
                  _descriptionController.text.trim().isEmpty
                      ? null
                      : _descriptionController.text.trim(),
              categories: List<String>.from(
                data.selectedCategories,
              ),
              departmentUuids: List<String>.from(
                data.selectedDepartments,
              ),
              cost: enteredCost,
              setCustomPrice: setCustomPrice,
              useMultiplePrices: useMultiplePrices,
              pricesList: finalPrices,
              enableScheduling: true,
              status: _catalogStatus.value,
              createdAt: now,
              updatedAt: now,
            );

    model.applyPricingConfig(pricingConfig);
    model.allowedStatuses =
        List<ServiceStatusDefinition>.from(
          _selectedStatuses,
        );

    final ok =
        isEdit
            ? await servicesProvider.updateService(model)
            : await servicesProvider.createService(model);

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });

    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Save Failed',
              message:
                  'Could not save the service. Please try again.',
            ),
      );
    }
  }

  // Widget _buildStaffPopupSelector({
  //   required String label,
  //   required String displayText,
  //   required List<({String id, String name})> items,
  //   required String? selectedId,
  //   required void Function(String id, String name) onSelected,
  // }) {
  //   final theme = returnTheme(context, listen: false);
  //   return Column(
  //     crossAxisAlignment: CrossAxisAlignment.start,
  //     spacing: 5,
  //     children: [
  //       Text(
  //         label,
  //         style: TextStyle(
  //           fontSize: theme.mobileTexts.b4.fontSize,
  //           fontWeight: FontWeight.bold,
  //         ),
  //       ),
  //       PopupMenuButton<String>(
  //         color: Colors.white,
  //         onSelected: (id) {
  //           final match = items.firstWhere((e) => e.id == id);
  //           onSelected(match.id, match.name);
  //         },
  //         itemBuilder: (context) => items.map((item) {
  //           final isSelected = item.id == selectedId;
  //           return PopupMenuItem<String>(
  //             value: item.id,
  //             child: Padding(
  //               padding: const EdgeInsets.symmetric(horizontal: 10.0),
  //               child: Row(
  //                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //                 children: [
  //                   Text(
  //                     item.name,
  //                     style: TextStyle(
  //                       fontSize: theme.mobileTexts.b3.fontSize,
  //                       fontWeight: isSelected ? FontWeight.bold : null,
  //                     ),
  //                   ),
  //                   Visibility(
  //                     visible: isSelected,
  //                     child: Icon(
  //                       size: 17,
  //                       color: Colors.grey.shade700,
  //                       Icons.check,
  //                     ),
  //                   ),
  //                 ],
  //               ),
  //             ),
  //           );
  //         }).toList(),
  //         child: Container(
  //           padding: const EdgeInsets.fromLTRB(10, 5, 5, 5),
  //           decoration: BoxDecoration(
  //             border: Border.all(color: Colors.grey.shade200),
  //             borderRadius: BorderRadius.circular(3),
  //           ),
  //           child: Row(
  //             mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //             children: [
  //               Text(
  //                 displayText,
  //                 style: TextStyle(
  //                   fontSize: theme.mobileTexts.b3.fontSize,
  //                   fontWeight: FontWeight.bold,
  //                 ),
  //               ),
  //               const Icon(Icons.keyboard_arrow_down),
  //             ],
  //           ),
  //         ),
  //       ),
  //       const SizedBox(height: 10),
  //     ],
  //   );
  // }

  Widget _buildSectionTitle(String title) {
    final theme = returnTheme(context, listen: false);
    return Padding(
      padding: const EdgeInsets.only(
        top: 14.0,
        bottom: 6.0,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(
            fontSize: theme.mobileTexts.b2.fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildFormContent() {
    final theme = returnTheme(context);
    final departments =
        returnDepartmentProvider(
          context: context,
        ).departments;
    final manageDepts =
        shop(context)?.manageDepartments ?? false;

    final allStatusOptions = <ServiceStatusDefinition>[
      ...ServiceStatusCatalog.defaults,
      ..._selectedStatuses.where(
        (s) =>
            !ServiceStatusCatalog.defaults.any(
              (d) => d.key == s.key,
            ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      // spacing: 1,
      children: [
        GeneralTextField(
          theme: theme,
          title: 'Service Name',
          hint: 'Enter Service Name',
          lines: 1,
          controller: _nameController,
        ),
        const SizedBox(height: 12),
        GeneralTextField(
          theme: theme,
          title: 'Description',
          hint: 'Description (Optional)',
          lines: 3,
          controller: _descriptionController,
        ),
        const SizedBox(height: 12),
        MainDropdown(
          valueSet:
              returnData(
                context: context,
              ).selectedCategories.isNotEmpty,
          onTap: () async {
            setState(() => _isCategorySheetOpen = true);
            final picked = await showRoomMultiSelectSheet(
              context: context,
              title: 'Service Categories',
              subtitle: 'Select Service Category(s)',
              options:
                  () =>
                      returnServiceCategoriesProvider()
                          .categories()
                          .map(
                            (c) => RoomSelectOption(
                              uuid: c.uuid,
                              name: c.name,
                            ),
                          )
                          .toList(),
              selected: List<String>.from(
                returnData().selectedCategories,
              ),
              emptyTitle: 'No Service Categories',
              emptyText:
                  'Tap "Manage Categories" to add one, e.g. Hair Care.',
              manageText: 'Manage Categories',
              onManage:
                  (sheetContext) => Navigator.of(
                    sheetContext,
                  ).push(
                    MaterialPageRoute(
                      builder:
                          (_) =>
                              const ServiceCategoriesPage(),
                    ),
                  ),
            );
            if (!mounted) return;
            setState(() {
              _isCategorySheetOpen = false;
              if (picked != null) {
                returnData().initCategories(
                  categories: picked,
                );
              }
            });
            _onFormChanged();
          },
          isOpen: _isCategorySheetOpen,
          title: 'Service Categories (Optional)',
          hint:
              returnData(
                    context: context,
                  ).selectedCategories.isNotEmpty
                  ? '(${returnData(context: context).selectedCategories.length}) ${returnData(context: context).selectedCategories.length == 1 ? 'Category' : 'Categories'} Selected'
                  : 'Select Service Categories',
          theme: theme,
        ),
        const SizedBox(height: 12),
        if (manageDepts && departments.isNotEmpty) ...[
          InkWell(
            mouseCursor: SystemMouseCursors.click,
            onTap: () {
              GeneralSettingsAuthAction()
                  .manageDeparmtmentsAction(
                    context: context,
                    action: () {
                      departmentsBottomSheet(context, () {
                        if (mounted) {
                          setState(() {});
                        }
                      });
                    },
                  );
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.start,
              spacing: 5,
              children: [
                Row(
                  children: [
                    Text(
                      textAlign: TextAlign.start,
                      style:
                          theme
                              .mobileTexts
                              .b3
                              .textStyleBold,
                      'Set Department(s)',
                    ),
                  ],
                ),
                SubWrapper(
                  isVisible:
                      !GeneralSettingsAuthAction()
                          .manageDeparmtmentsAction(
                            context: context,
                          ),
                  mainWidget: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 0,
                      horizontal: 5,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color:
                            returnData(context: context)
                                    .selectedDepartments
                                    .isNotEmpty
                                ? theme
                                    .lightModeColor
                                    .prColor300
                                : Colors.grey,
                        width:
                            returnData(context: context)
                                    .selectedDepartments
                                    .isNotEmpty
                                ? 1.3
                                : 1,
                      ),
                      borderRadius: BorderRadius.circular(
                        5,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const SizedBox(width: 10),
                            Text(
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b2
                                        .fontSize,
                                fontWeight:
                                    returnData(
                                              context:
                                                  context,
                                            )
                                            .selectedDepartments
                                            .isNotEmpty
                                        ? FontWeight.bold
                                        : null,
                                color:
                                    returnData(
                                              context:
                                                  context,
                                            )
                                            .selectedDepartments
                                            .isNotEmpty
                                        ? null
                                        : Colors
                                            .grey
                                            .shade500,
                              ),
                              returnData(context: context)
                                      .selectedDepartments
                                      .isEmpty
                                  ? 'Select Department(s)'
                                  : returnData(
                                            context:
                                                context,
                                          )
                                          .selectedDepartments
                                          .length ==
                                      1
                                  ? (departments
                                          .where(
                                            (dept) =>
                                                dept.uuid ==
                                                returnData(
                                                  context:
                                                      context,
                                                ).selectedDepartments.first,
                                          )
                                          .firstOrNull
                                          ?.name ??
                                      '(1) Department Selected')
                                  : '(${returnData(context: context).selectedDepartments.length}) Departments Selected',
                            ),
                          ],
                        ),
                        Ink(
                          child: InkWell(
                            mouseCursor:
                                SystemMouseCursors.click,
                            borderRadius:
                                BorderRadius.circular(20),
                            onTap: () {
                              returnData()
                                  .selectedDepartments
                                  .clear();
                              returnData()
                                  .clearDepartment();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(
                                7,
                              ),
                              decoration:
                                  const BoxDecoration(
                                    shape: BoxShape.circle,
                                  ),
                              child: const Icon(
                                Icons.clear,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Service Status (Catalogue availability)
        _buildSectionTitle('Service Availability Status'),
        Wrap(
          spacing: 8,
          children:
              ServiceStatus.catalogStatuses.map((status) {
                final def =
                    status == ServiceStatus.available
                        ? ServiceStatusCatalog.available
                        : ServiceStatusCatalog.unavailable;
                final isSelected = _catalogStatus == status;
                return ChoiceChip(
                  mouseCursor: SystemMouseCursors.click,
                  label: Text(def.label),
                  selected: isSelected,
                  selectedColor: def.color.withValues(
                    alpha: 0.2,
                  ),
                  labelStyle: TextStyle(
                    color:
                        isSelected
                            ? def.color
                            : Colors.grey.shade700,
                    fontWeight:
                        isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                    fontSize: theme.mobileTexts.b3.fontSize,
                  ),
                  onSelected: (_) {
                    setState(() {
                      _catalogStatus = status;
                    });
                  },
                );
              }).toList(),
        ),
        const SizedBox(height: 5),
        // Pricing Configuration
        _buildSectionTitle('Pricing Method'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              [
                ServicePricingMethod.fixed,
                ServicePricingMethod.unitBased,
              ].map((method) {
                final isSelected = _pricingMethod == method;
                return ChoiceChip(
                  mouseCursor: SystemMouseCursors.click,
                  label: Text(method.label),
                  selected: isSelected,
                  selectedColor: theme
                      .lightModeColor
                      .prColor300
                      .withValues(alpha: 0.18),
                  labelStyle: TextStyle(
                    color:
                        isSelected
                            ? theme
                                .lightModeColor
                                .prColor300
                            : Colors.grey.shade700,
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight:
                        isSelected
                            ? FontWeight.bold
                            : FontWeight.normal,
                  ),
                  onSelected: (_) {
                    setState(() {
                      _pricingMethod = method;
                    });
                  },
                );
              }).toList(),
        ),

        const SizedBox(height: 12),
        if (_pricingMethod ==
            ServicePricingMethod.unitBased) ...[
          MainDropdown(
            valueSet:
                _unitNameController.text.trim().isNotEmpty,
            onTap: () {
              setState(() {
                _isUnitSheetOpen = true;
              });
              unitsBottomSheet(
                context,
                () {
                  if (mounted) {
                    setState(() {
                      _isUnitSheetOpen = false;
                    });
                  }
                },
                initialSelectedUnit:
                    _unitNameController.text.trim().isEmpty
                        ? null
                        : _unitNameController.text.trim(),
                onUnitChanged: (val) {
                  if (mounted) {
                    setState(() {
                      _unitNameController.text = val ?? '';
                    });
                  }
                },
              );
            },
            isOpen: _isUnitSheetOpen,
            title: 'Service Unit',
            hint:
                _unitNameController.text.trim().isNotEmpty
                    ? _unitNameController.text.trim()
                    : 'Select Service Unit (e.g. Hour, KM, Day)',
            theme: theme,
          ),
          const SizedBox(height: 12),
        ],
        MoneyTextfield(
          theme: theme,
          title: 'Cost (Optional)',
          hint:
              'Cost (Optional, ${currencySymbol(context: context)})',
          controller: _costController,
        ),
        const SizedBox(height: 10),
        UseMultipleToggleAddItemPage(
          theme: theme,
          title: 'Manage Multiple Prices',
          description:
              'Turn on to set more than one selling price for this service.',
          value:
              returnData(
                context: context,
              ).useMultiplePrices,
          onTap: () {
            toggleMultiplePricesAction(
              context: context,
              sellingController: _priceController,
              productUuid: _serviceUuid,
            );
          },
        ),
        const SizedBox(height: 10),
        if (!returnData(
          context: context,
        ).useMultiplePrices) ...[
          MoneyTextfield(
            theme: theme,
            title:
                _pricingMethod ==
                        ServicePricingMethod.unitBased
                    ? 'Unit Price'
                    : 'Fixed Price',
            hint:
                '${_pricingMethod == ServicePricingMethod.unitBased ? 'Unit Price' : 'Fixed Price'} (${currencySymbol(context: context)})',
            controller: _priceController,
          ),
          MarkupMarginFields(
            sellingPriceController: _priceController,
            costPriceController: _costController,
            theme: theme,
          ),
        ] else ...[
          MainDropdown(
            valueSet:
                returnData(
                  context: context,
                ).tempPricesList.isNotEmpty,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder:
                      (context) => ProductPricesPage(
                        productUuid: _serviceUuid,
                        costPrice: double.tryParse(
                          _costController.text
                              .replaceAll(',', '')
                              .trim(),
                        ),
                      ),
                ),
              );
            },
            isOpen: false,
            title:
                _pricingMethod ==
                        ServicePricingMethod.unitBased
                    ? 'Unit Prices'
                    : 'Fixed Prices',
            hint:
                returnData(
                      context: context,
                    ).tempPricesList.isEmpty
                    ? 'Tap to Set Multiple Prices'
                    : "${formatMoneyBig(amount: (returnData(context: context).tempPricesList.where((item) => item.isPrimary).firstOrNull ?? returnData(context: context).tempPricesList.first).priceValue, context: context)} and (${returnData(context: context).tempPricesList.length - 1}) More",
            theme: theme,
          ),
        ],
        const SizedBox(height: 10),
        AllowToSetCustomPriceAddItemPage(theme: theme),

        /*
        // Staff Assignment (deferred to service record creation on Make Sales Page)
        const SizedBox(height: 6),
        _buildSectionTitle('Staff Assignment'),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              mouseCursor: SystemMouseCursors.click,
              label: const Text('Default (Current User)'),
              selected: _staffAssignmentMode == null,
              labelStyle: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
              ),
              onSelected: (_) {
                setState(() {
                  _staffAssignmentMode = null;
                  _selectedUserId = null;
                  _selectedSubStaffUuid = null;
                  _selectedStaffName = null;
                });
              },
            ),
            ChoiceChip(
              mouseCursor: SystemMouseCursors.click,
              label: const Text('Real User'),
              selected:
                  _staffAssignmentMode ==
                  ServiceStaffType.realUser,
              onSelected: (_) {
                setState(() {
                  _staffAssignmentMode =
                      ServiceStaffType.realUser;
                  _selectedSubStaffUuid = null;
                });
              },
              labelStyle: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
              ),
            ),
            ChoiceChip(
              mouseCursor: SystemMouseCursors.click,
              label: const Text('Sub-Staff'),
              labelStyle: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
              ),
              selected:
                  _staffAssignmentMode ==
                  ServiceStaffType.subStaff,
              onSelected: (_) {
                setState(() {
                  _staffAssignmentMode =
                      ServiceStaffType.subStaff;
                  _selectedUserId = null;
                });
              },
            ),
          ],
        ),
        if (_staffAssignmentMode ==
            ServiceStaffType.realUser) ...[
          const SizedBox(height: 10),
          _buildStaffPopupSelector(
            label: 'Select Real User:',
            displayText:
                users
                        .where((u) => u.userId == _selectedUserId)
                        .map(
                          (u) =>
                              '${u.name}${u.lastName != null && u.lastName!.isNotEmpty ? ' ${u.lastName}' : ''}',
                        )
                        .firstOrNull ??
                    'Select Real User',
            items:
                users
                    .where((u) => u.userId != null)
                    .map(
                      (u) => (
                        id: u.userId!,
                        name:
                            '${u.name}${u.lastName != null && u.lastName!.isNotEmpty ? ' ${u.lastName}' : ''}',
                      ),
                    )
                    .toList(),
            selectedId: _selectedUserId,
            onSelected: (id, name) {
              setState(() {
                _selectedUserId = id;
                _selectedStaffName = name;
              });
            },
          ),
        ] else if (_staffAssignmentMode ==
            ServiceStaffType.subStaff) ...[
          const SizedBox(height: 10),
          _buildStaffPopupSelector(
            label: 'Select Sub-Staff:',
            displayText:
                subStaffs
                        .where(
                          (s) => s.uuid == _selectedSubStaffUuid,
                        )
                        .map((s) => s.staffName ?? 'Sub-Staff')
                        .firstOrNull ??
                    'Select Sub-Staff',
            items:
                subStaffs
                    .where((s) => s.uuid != null)
                    .map(
                      (s) => (
                        id: s.uuid!,
                        name: s.staffName ?? 'Sub-Staff',
                      ),
                    )
                    .toList(),
            selectedId: _selectedSubStaffUuid,
            onSelected: (id, name) {
              setState(() {
                _selectedSubStaffUuid = id;
                _selectedStaffName = name;
              });
            },
          ),
        ],
        */

        // Per-service allowed statuses
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionTitle('Service Statuses'),
            Material(
              color: Colors.transparent,
              child: InkWell(
                mouseCursor: SystemMouseCursors.click,
                onTap: _showAddCustomStatusDialog,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8.0,
                    horizontal: 12,
                  ),
                  child: Row(
                    spacing: 5,
                    children: [
                      const Icon(Icons.add, size: 16),
                      Text(
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b3.fontSize,
                        ),
                        'Custom Status',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children:
              allStatusOptions.map((def) {
                final isSelected = _selectedStatuses.any(
                  (s) => s.key == def.key,
                );
                return FilterChip(
                  label: Text(def.label),
                  selected: isSelected,
                  // avatar: CircleAvatar(
                  //   backgroundColor: def.color,
                  //   radius: 6,
                  // ),
                  // selectedColor: def.color.withValues(
                  //   alpha: 0.15,
                  // ),
                  labelStyle: TextStyle(
                    color:
                        isSelected
                            ? def.color
                            : Colors.grey.shade700,
                    fontWeight:
                        isSelected
                            ? FontWeight.w600
                            : FontWeight.normal,
                    fontSize: theme.mobileTexts.b3.fontSize,
                  ),
                  mouseCursor: SystemMouseCursors.click,
                  onSelected: (checked) {
                    setState(() {
                      if (checked) {
                        if (!_selectedStatuses.any(
                          (s) => s.key == def.key,
                        )) {
                          _selectedStatuses.add(def);
                        }
                      } else {
                        _selectedStatuses.removeWhere(
                          (s) => s.key == def.key,
                        );
                      }
                    });
                  },
                );
              }).toList(),
        ),
        const SizedBox(height: 24),
        MainButtonP(
          themeProvider: theme,
          action: _saveService,
          text:
              widget.service != null
                  ? 'Update Service'
                  : 'Create Service',
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final isDesktop = screenWidth(context) >= mobileScreen;

    final formBody =
        _addMultiple
            ? MultiServiceList(
              theme: theme,
              drafts: _drafts,
              controller: _draftsScroll,
              padding: const EdgeInsets.fromLTRB(
                20,
                10,
                20,
                30,
              ),
              isSaving: _isLoading,
              onAdd: _addDraft,
              onRemove: _removeDraft,
              onCreate: _createServices,
            )
            : Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 20.0,
                vertical: 10.0,
              ),
              child: SingleChildScrollView(
                child: _buildFormContent(),
              ),
            );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_isEditing)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20,
            ),
            child: AddMultipleServicesSwitch(
              theme: theme,
              value: _addMultiple,
              onToggle: _toggleAddMultiple,
            ),
          ),
        Expanded(child: formBody),
      ],
    );

    return GestureDetector(
      onTap:
          () =>
              FocusManager.instance.primaryFocus?.unfocus(),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _handleExit();
        },
        child: Stack(
          children: [
            Builder(
              builder: (context) {
                final scaffold = Scaffold(
                  appBar: AppBar(
                    scrolledUnderElevation: 0,
                    centerTitle: true,
                    title: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _isEditing
                              ? 'Edit Service'
                              : _addMultiple
                              ? 'New Services'
                              : 'New Service',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .h4
                                    .fontSize,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _isEditing
                              ? 'Edit service details'
                              : _addMultiple
                              ? 'Add new services to your store.'
                              : 'Add a new service to your store.',
                          style: TextStyle(
                            fontSize:
                                theme
                                    .mobileTexts
                                    .b2
                                    .fontSize,
                          ),
                        ),
                      ],
                    ),
                  ),
                  body: SafeArea(child: body),
                );
                return isDesktop
                    ? DesktopCenterContainer(
                      mainWidget: scaffold,
                    )
                    : scaffold;
              },
            ),
            if (_isLoading)
              returnCompProvider(
                context,
                listen: false,
              ).showLoader(message: _loadingMessage),
          ],
        ),
      ),
    );
  }
}
