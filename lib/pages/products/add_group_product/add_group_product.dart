import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_item_history/item_history.dart';
import 'package:stockall/classes/temp_item_history/item_history_event_class.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/add_group_product/components/group_product_form.dart';
import 'package:stockall/pages/products/add_group_product/platforms/add_group_product_desktop.dart';
import 'package:stockall/pages/products/add_group_product/platforms/add_group_product_mobile.dart';
import 'package:stockall/pages/products/add_product_one/add_product.dart';
import 'package:stockall/services/item_image_service.dart';

// Creates or edits a Group Product: a bundle of existing items
// sold as one line ("Food Basket"). Pass [product] to edit one.
class AddGroupProduct extends StatefulWidget {
  final TempProductClass? product;
  const AddGroupProduct({super.key, this.product});

  @override
  State<AddGroupProduct> createState() =>
      _AddGroupProductState();
}

class _AddGroupProductState extends State<AddGroupProduct> {
  final nameController = TextEditingController();
  final priceController = TextEditingController();
  final draft = GroupProductDraft();
  late final String groupUuid;
  bool isLoading = false;
  bool showSuccess = false;

  bool get isEdit => widget.product != null;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    groupUuid = product?.uuid ?? uuidGen();
    if (product != null) {
      nameController.text = product.name;
      draft.items =
          (product.groupProductItems ?? [])
              .map((item) => item.copyWith())
              .toList();
      draft.useSumPrice =
          product.groupProductUseSumPrice == true;
      draft.showItems = product.groupProductShowItems == true;
      if (!draft.useSumPrice) {
        priceController.text =
            product.getPrimaryPrice().priceValue.toString();
      }
      final existingUrls = product.effectiveImageUrls;
      draft.imageDrafts = [
        for (var i = 0; i < existingUrls.length; i++)
          ItemImageDraft(
            id: 'existing_$i',
            existingUrl: existingUrls[i],
            isPrimary: i == 0,
          ),
      ];
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      initDepartmentsAndCategories();
    });
  }

  // Department and category choices are kept on DataProvider,
  // as they are for an item, so the same pickers are used.
  void initDepartmentsAndCategories() {
    final data = returnData();
    data.clearFields(setIsManaged: false);
    final product = widget.product;
    if (product != null) {
      data.departmentUuid = product.departmentUuid;
      data.initDepartments(
        departments: product.effectiveDepartmentUuids,
      );
      data.initCategories(
        categories: List<String>.from(
          product.categories ?? [],
        ),
      );
    } else {
      final currentDept =
          returnDepartmentProvider().currentDepartment()?.uuid;
      if (currentDept != null) {
        data.departmentUuid = currentDept;
        data.initDepartments(departments: [currentDept]);
      }
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    priceController.dispose();
    super.dispose();
  }

  TempProductClass? lookup(String productUuid) {
    return returnSalesProvider().groupProductLookup(
      productUuid,
    );
  }

  double? customPrice() {
    return double.tryParse(
      priceController.text.replaceAll(',', '').trim(),
    );
  }

  void save() {
    FocusManager.instance.primaryFocus?.unfocus();
    // A new group is checked again here (plan, item limit, app
    // version), whichever button opened this page.
    if (!isEdit &&
        !ItemsAuthAction().createGroupProductAction(
          context: context,
          action: () {},
        )) {
      return;
    }
    final problem = groupProductSaveProblem(
      name: nameController.text,
      items: draft.items,
      useSumPrice: draft.useSumPrice,
      customPrice: customPrice(),
      lookup: lookup,
    );
    if (problem != null) {
      showDialog(
        context: context,
        builder: (context) {
          return InfoAlert(
            theme: returnTheme(context),
            message: problem,
            title: 'Group Not Ready',
          );
        },
      );
      return;
    }
    final sameName = returnData().productList().where(
      (item) =>
          item.uuid != groupUuid &&
          item.name.toLowerCase() ==
              nameController.text.trim().toLowerCase(),
    );
    showDialog(
      context: context,
      builder: (confirmDialog) {
        return ConfirmationAlert(
          theme: returnTheme(context),
          title:
              sameName.isNotEmpty
                  ? 'Name Already Used'
                  : isEdit
                  ? 'Proceed?'
                  : 'Are you sure?',
          message:
              sameName.isNotEmpty
                  ? '${nameController.text.trim().toUpperCase()} is already the name of an item in your Inventory. Are you sure you want to use the same name?'
                  : isEdit
                  ? 'Are you sure you want to proceed with update?'
                  : 'You are about to create a new group, are you sure you want to proceed?',
          action: () async {
            Navigator.of(confirmDialog).pop();
            await saveConfirmed();
          },
        );
      },
    );
  }

  Future<void> saveConfirmed() async {
    setState(() {
      isLoading = true;
    });
    final data = returnData();
    final existing = widget.product;
    final imageResult = await ItemImageService()
        .syncItemImagesForSave(
          itemUuid: groupUuid,
          shopId: existing?.shopId ?? shopId(),
          isStorage: false,
          drafts: draft.imageDrafts,
          originalUrls:
              existing?.effectiveImageUrls ?? const [],
        );

    final group = groupProductToSave(
      existing: existing,
      uuid: groupUuid,
      shopId: shopId(),
      name: nameController.text,
      items: draft.items,
      useSumPrice: draft.useSumPrice,
      showItems: draft.showItems,
      customPrice: customPrice(),
      lookup: lookup,
      newPrice: () => data.newPrimaryPrice(groupUuid),
    );
    group.imageUrl = imageResult.primaryImageUrl;
    group.imageUrls = imageResult.imageUrls;
    group.categories = data.selectedCategories.toList();
    group.departmentUuids = data.selectedDepartments.toList();
    group.departmentUuid =
        data.selectedDepartments.isNotEmpty
            ? data.selectedDepartments.first
            : null;
    group.departmentName =
        data.selectedDepartments.isNotEmpty
            ? returnDepartmentProvider().departments
                .where(
                  (dept) =>
                      dept.uuid ==
                      data.selectedDepartments.first,
                )
                .firstOrNull
                ?.name
            : null;

    if (existing == null) {
      group.globalProductId = uuidGen();
      group.globalDepartmentProductId = uuidGen();
      await data.createProduct(
        isMultiple: false,
        product: group,
        itemHistory: ItemHistory(
          source: ItemHistoryEventClass.manualSource,
          destination:
              ItemHistoryEventClass.productDestination,
          event: ItemHistoryEventClass.itemCreated,
          isManaged: false,
          unit: 'Not Set',
          shopId: shopId(),
          title: 'Item Created',
          quantityChange: 0,
          newValue: '0',
          desc: 'Group Product Created Now',
          isIncreased: true,
          oldValue: '0',
        ),
      );
    } else {
      await data.updateProduct(
        product: group,
        itemHistory: null,
        includeQuantity: false,
        isIncrement: null,
        isQuantityUpdate: false,
        quantityChange: null,
      );
    }

    if (!mounted) {
      return;
    }
    setState(() {
      isLoading = false;
      showSuccess = true;
    });
    Future.delayed(Duration(seconds: 2), () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  bool hasChanges() {
    return nameController.text.isNotEmpty ||
        priceController.text.isNotEmpty ||
        draft.items.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final form = GroupProductForm(
      theme: theme,
      product: widget.product,
      groupUuid: groupUuid,
      nameController: nameController,
      priceController: priceController,
      draft: draft,
      onChanged: () {
        if (mounted) {
          setState(() {});
        }
      },
    );
    return GestureDetector(
      onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          checkPop(
            context: context,
            conditionX: hasChanges(),
            didPop: didPop,
          );
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < mobileScreen) {
              return AddGroupProductMobile(
                theme: theme,
                isEdit: isEdit,
                form: form,
                onSave: save,
                isLoading: isLoading,
                showSuccess: showSuccess,
              );
            } else {
              return AddGroupProductDesktop(
                theme: theme,
                isEdit: isEdit,
                form: form,
                onSave: save,
                isLoading: isLoading,
                showSuccess: showSuccess,
              );
            }
          },
        ),
      ),
    );
  }
}
