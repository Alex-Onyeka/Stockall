import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/helpers/item_department.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/add_product_one/platforms/add_product_desktop.dart';
import 'package:stockall/pages/products/add_product_one/platforms/add_product_mobile.dart';
import 'package:stockall/pages/products/add_product_one/platforms/components/multi_product_form.dart';
import 'package:stockall/pages/products/add_product_one/platforms/components/product_draft.dart';

class AddProduct extends StatefulWidget {
  final TempProductClass? product;
  const AddProduct({super.key, this.product});

  @override
  State<AddProduct> createState() => _AddProductState();
}

class _AddProductState extends State<AddProduct> {
  TextEditingController nameController = TextEditingController();
  TextEditingController descriptionController = TextEditingController();

  TextEditingController costController = TextEditingController();
  TextEditingController sellingController = TextEditingController();
  TextEditingController lowQttyController = TextEditingController(text: '10');
  // TextEditingController quantityController =
  //     TextEditingController();
  TextEditingController discountController = TextEditingController();
  // TextEditingController storageQuantityController =
  //     TextEditingController();
  TextEditingController qttyPerGroupController = TextEditingController();
  TextEditingController wholeSaleController = TextEditingController();
  TextEditingController heightController = TextEditingController();
  TextEditingController widthController = TextEditingController();

  // "Add Multiple" mode (adding only): one card per item, matching
  // Add Service. Single-item fields are preserved while toggled on.
  bool _addMultiple = false;
  bool _isMultiSaving = false;
  List<ProductDraft> _drafts = [];
  final ScrollController _draftsScroll = ScrollController();

  @override
  void dispose() {
    nameController.dispose();
    descriptionController.dispose();
    costController.dispose();
    sellingController.dispose();
    discountController.dispose();
    lowQttyController.dispose();
    qttyPerGroupController.dispose();
    wholeSaleController.dispose();
    widthController.dispose();
    heightController.dispose();
    _draftsScroll.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  String _itemsCount(int n) => '$n ${n == 1 ? 'item' : 'items'}';

  void _disposeDraftsLater(Iterable<ProductDraft> removed) {
    final list = removed.toList();
    if (list.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final draft in list) {
        draft.dispose();
      }
    });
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
            action: () => Navigator.of(confirmContext).pop(true),
          ),
    );
    return ok == true;
  }

  void _info(String title, String message) {
    final theme = returnTheme(context, listen: false);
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

  Future<void> _toggleAddMultiple() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_isMultiSaving || widget.product != null) return;
    if (!_addMultiple) {
      setState(() {
        _addMultiple = true;
        if (_drafts.isEmpty) _drafts = [ProductDraft()];
      });
      return;
    }
    final filled = _drafts.where((d) => d.hasContent).length;
    if (filled > 0) {
      final ok = await _confirm(
        title: 'Add a Single Item?',
        message:
            'The ${_itemsCount(filled)} you\'ve entered will be cleared. Are you sure you want to switch to adding a single item?',
      );
      if (!ok || !mounted || !_addMultiple) return;
    }
    final removed = _drafts;
    setState(() {
      _addMultiple = false;
      _drafts = [];
    });
    _disposeDraftsLater(removed);
  }

  void _addDraft() {
    for (final d in _drafts) {
      d.isExpanded = false;
    }
    final draft = ProductDraft();
    setState(() => _drafts = [..._drafts, draft]);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !_draftsScroll.hasClients) return;
      await _draftsScroll.animateTo(
        _draftsScroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      if (mounted && _drafts.contains(draft)) {
        draft.nameFocus.requestFocus();
      }
    });
  }

  Future<void> _removeDraft(ProductDraft draft) async {
    if (_drafts.length <= 1 || _isMultiSaving) return;
    if (draft.hasContent) {
      final number = _drafts.indexOf(draft) + 1;
      final ok = await _confirm(
        title: 'Remove Entry $number?',
        message:
            'Are you sure you want to remove Entry $number? What you entered for it will be lost.',
      );
      if (!ok || !mounted || !_drafts.contains(draft)) return;
    }
    if (draft.nameFocus.hasFocus) draft.nameFocus.unfocus();
    setState(
      () => _drafts = _drafts.where((d) => d != draft).toList(),
    );
    _disposeDraftsLater([draft]);
  }

  Future<void> _createProducts() async {
    if (_isMultiSaving) return;
    FocusManager.instance.primaryFocus?.unfocus();

    if (!authorization(authorized: Authorizations().addProduct)) {
      _info(
        'Not Allowed',
        'You need the Add Items permission to add products.',
      );
      return;
    }

    final entries = _drafts.map((d) => d.toEntry()).toList();
    final error = validateProductBatch(entries: entries);
    if (error != null) {
      _info('Check the Items', error);
      return;
    }

    final filled = _drafts.where((d) => d.hasContent).toList();

    final allowed = ItemsAuthAction().itemsAllowedToAdd(context);
    if (allowed != null && filled.length > allowed) {
      showDialog(
        context: context,
        builder:
            (_) => SubscribeAlertDialog(
              message:
                  'You are trying to add ${_itemsCount(filled.length)}, but your current plan only allows $allowed more. Remove some entries or upgrade your plan.',
            ),
      );
      return;
    }

    final existingNames =
        returnData().productList().map((p) => p.name);
    final duplicates = findDuplicateExistingProductNames(
      entries: entries,
      existingNames: existingNames,
    );

    final ok = await _confirm(
      title:
          duplicates.isNotEmpty
              ? 'Duplicate Item Names Found'
              : 'Create Items?',
      message:
          duplicates.isNotEmpty
              ? '${duplicates.length == 1 ? '"${duplicates.first}" already exists' : '${duplicates.length} items (${duplicates.take(3).join(', ')}${duplicates.length > 3 ? '...' : ''}) already exist'} in your inventory. Are you sure you want to create ${_itemsCount(filled.length)}?'
              : 'Are you sure you want to create ${_itemsCount(filled.length)}?',
    );
    if (!ok || !mounted || _isMultiSaving) return;

    setState(() => _isMultiSaving = true);

    final department = ItemDepartment.current();
    final now = DateTime.now();
    final products = [
      for (final draft in filled)
        draft.toProduct(
          shopId: shopId(),
          departmentUuid: department.uuid,
          departmentName: department.name,
          now: now,
        ),
    ];

    final failed = await returnData().bulkCreateProducts(products);
    if (!mounted) return;
    if (failed.isEmpty) {
      setState(() => _isMultiSaving = false);
      Navigator.of(context).pop(true);
      return;
    }

    final split = splitFailedProductDrafts(_drafts, failed);
    setState(() {
      _isMultiSaving = false;
      _drafts = split.keep;
    });
    _disposeDraftsLater(split.drop);
    _info(
      'An Error Occurred',
      '${_itemsCount(failed.length)} of ${products.length} could not be created. They are still on this page so you can try again.',
    );
  }

  Widget _buildMultiProductList(BuildContext context, EdgeInsets padding) {
    final theme = returnTheme(context);
    return MultiProductList(
      theme: theme,
      drafts: _drafts,
      controller: _draftsScroll,
      padding: padding,
      isSaving: _isMultiSaving,
      onAdd: _addDraft,
      onRemove: _removeDraft,
      onCreate: _createProducts,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (_isMultiSaving) return;
          checkPop(
            context: context,
            conditionX:
                costController.text.isNotEmpty ||
                nameController.text.isNotEmpty ||
                sellingController.text.isNotEmpty ||
                descriptionController.text.isNotEmpty ||
                _drafts.any((d) => d.hasContent),
            didPop: didPop,
          );
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < mobileScreen) {
              return AddProductMobile(
                product: widget.product,
                discountController: discountController,
                lowQttyController: lowQttyController,
                costController: costController,
                sellingController: sellingController,
                nameController: nameController,
                descriptionController: descriptionController,
                qttyPerGroupController: qttyPerGroupController,
                wholeSaleController: wholeSaleController,
                heightController: heightController,
                widthController: widthController,
                addMultiple: _addMultiple,
                isMultiSaving: _isMultiSaving,
                onToggleAddMultiple: _toggleAddMultiple,
                multiProductBody:
                    _addMultiple
                        ? _buildMultiProductList(
                          context,
                          const EdgeInsets.fromLTRB(
                            20,
                            10,
                            20,
                            30,
                          ),
                        )
                        : null,
              );
            } else {
              return AddProductDesktop(
                product: widget.product,
                discountController: discountController,
                lowQttyController: lowQttyController,
                costController: costController,
                sellingController: sellingController,
                nameController: nameController,
                descriptionController: descriptionController,
                qttyPerGroupController: qttyPerGroupController,
                wholeSaleController: wholeSaleController,
                heightController: heightController,
                widthController: widthController,
                addMultiple: _addMultiple,
                isMultiSaving: _isMultiSaving,
                onToggleAddMultiple: _toggleAddMultiple,
                multiProductBody:
                    _addMultiple
                        ? _buildMultiProductList(
                          context,
                          const EdgeInsets.fromLTRB(
                            10,
                            10,
                            10,
                            30,
                          ),
                        )
                        : null,
              );
            }
          },
        ),
      ),
    );
  }
}

void checkPop({required BuildContext context, bool? conditionX, bool? didPop}) {
  if (didPop != null && didPop) {
    return;
  }
  if ((conditionX != null && conditionX == true) || conditionX == null) {
    showDialog(
      context: context,
      builder: (confirmDialog) {
        return ConfirmationAlert(
          theme: returnTheme(context, listen: false),
          message:
              'Your changes might not be saved when you exit this page. Are you sure you want to exit?',
          title: 'Discard Changes',
          action: () {
            Navigator.of(context).pop();
            Navigator.of(context).pop();
          },
        );
      },
    );
  } else {
    Navigator.of(context).pop();
  }
}
