import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_item.dart';
import 'package:stockall/classes/temp_product_class/group_product/group_product_logic.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/components/buttons/small_button_main.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/main_dropdown.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/items_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/products/add_group_product/components/group_product_item_picker.dart';
import 'package:stockall/pages/products/add_group_product/components/group_product_item_row.dart';
import 'package:stockall/pages/products/add_product_one/platforms/components/use_multiple_toggle_add_item_page.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/item_image_service.dart';

// What the Add Group Product page is editing. Held by the page
// (not by the mobile or desktop layout), so it survives the
// window being resized from one layout to the other.
class GroupProductDraft {
  List<GroupProductItem> items = [];
  bool useSumPrice = true;
  bool showItems = false;
  List<ItemImageDraft> imageDrafts = [];
}

// The fields of the Add Group Product page. Mobile and desktop
// show the same form inside their own page frame.
class GroupProductForm extends StatelessWidget {
  final ThemeProvider theme;
  final TempProductClass? product;
  final String? groupUuid;
  final TextEditingController nameController;
  final TextEditingController priceController;
  final GroupProductDraft draft;

  // Called after any change to [draft], to rebuild the page.
  final Function() onChanged;

  const GroupProductForm({
    super.key,
    required this.theme,
    required this.product,
    required this.groupUuid,
    required this.nameController,
    required this.priceController,
    required this.draft,
    required this.onChanged,
  });

  TempProductClass? lookup(String productUuid) {
    return returnSalesProvider().groupProductLookup(
      productUuid,
    );
  }

  double sumPrice() {
    return groupProductSumPrice(
      items: draft.items,
      lookup: lookup,
    );
  }

  double cost() {
    return groupProductCost(
      items: draft.items,
      lookup: lookup,
    );
  }

  double price() {
    if (draft.useSumPrice) {
      return sumPrice();
    }
    return double.tryParse(
          priceController.text.replaceAll(',', '').trim(),
        ) ??
        0;
  }

  void addItem(TempProductClass item) {
    if (!canBeGroupProductItem(item) ||
        draft.items.any(
          (entry) => entry.productUuid == item.uuid,
        )) {
      return;
    }
    draft.items = [
      ...draft.items,
      newGroupProductItem(item),
    ];
    onChanged();
  }

  Widget summaryRow({
    required String title,
    required String value,
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight:
                  isBold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = returnData(context: context);
    final canSeeCost = authorization(
      authorized: Authorizations().manageCostPrice,
    );
    final showDepartments =
        returnShopProvider().userShop()?.manageDepartments ==
            true &&
        returnDepartmentProvider().canUserViewAllDepartments();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ItemImagePickerSection(
          itemUuid: product?.uuid,
          itemName:
              nameController.text.isNotEmpty
                  ? nameController.text
                  : product?.name,
          drafts: draft.imageDrafts,
          onDraftsChanged: (updated) {
            draft.imageDrafts = updated;
            onChanged();
          },
        ),
        GeneralTextField(
          theme: theme,
          hint: 'e.g. Food Basket',
          lines: 1,
          title: 'Group Name',
          controller: nameController,
        ),
        SizedBox(height: 15),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Items in one group',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b1.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Selling one group takes these out of stock.',
                    style: TextStyle(fontSize: 10),
                  ),
                ],
              ),
            ),
            SmallButtonMain(
              theme: theme,
              buttonText: 'Add Items',
              action: () {
                FocusManager.instance.primaryFocus?.unfocus();
                groupProductItemPickerSheet(
                  context: context,
                  groupUuid: groupUuid,
                  pickedUuids:
                      () =>
                          draft.items
                              .map((item) => item.productUuid)
                              .toSet(),
                  onPick: addItem,
                );
              },
            ),
          ],
        ),
        SizedBox(height: 10),
        if (draft.items.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              color: Colors.grey.shade100,
            ),
            child: Text(
              'No items yet. Tap "Add Items" to choose what goes in this group.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.grey.shade700,
              ),
            ),
          ),
        for (final item in draft.items)
          GroupProductItemRow(
            key: ValueKey('group-item-${item.productUuid}'),
            theme: theme,
            item: item,
            product: lookup(item.productUuid),
            lookup: lookup,
            onChanged: (changed) {
              draft.items =
                  draft.items
                      .map(
                        (entry) =>
                            entry.productUuid ==
                                    changed.productUuid
                                ? changed
                                : entry,
                      )
                      .toList();
              onChanged();
            },
            onRemove: () {
              draft.items =
                  draft.items
                      .where(
                        (entry) =>
                            entry.productUuid !=
                            item.productUuid,
                      )
                      .toList();
              onChanged();
            },
          ),
        SizedBox(height: 10),
        Visibility(
          visible: authorization(
            authorized: Authorizations().editSellingPrice,
          ),
          child: Column(
            children: [
              UseMultipleToggleAddItemPage(
                theme: theme,
                title: 'Price is the sum of its items',
                description:
                    'Follows the items\' current prices. Turn off to set your own price.',
                value: draft.useSumPrice,
                onTap: () {
                  draft.useSumPrice = !draft.useSumPrice;
                  onChanged();
                },
              ),
              Visibility(
                visible: !draft.useSumPrice,
                child: Padding(
                  padding: const EdgeInsets.only(top: 5.0),
                  child: MoneyTextfield(
                    theme: theme,
                    hint: 'Enter the price of one group',
                    title: 'Group Price',
                    controller: priceController,
                    onChanged: (value) {
                      onChanged();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            color: Colors.grey.shade100,
          ),
          child: Column(
            children: [
              summaryRow(
                title: 'Sum of items',
                value: formatMoneyMid(
                  amount: sumPrice(),
                  context: context,
                ),
              ),
              summaryRow(
                title: 'Price of one group',
                value: formatMoneyMid(
                  amount: price(),
                  context: context,
                ),
                isBold: true,
              ),
              if (canSeeCost) ...[
                summaryRow(
                  title: 'Cost of one group',
                  value: formatMoneyMid(
                    amount: cost(),
                    context: context,
                  ),
                ),
                summaryRow(
                  title: 'Profit on one group',
                  value: formatMoneyMid(
                    amount: price() - cost(),
                    context: context,
                  ),
                ),
              ],
            ],
          ),
        ),
        SizedBox(height: 10),
        UseMultipleToggleAddItemPage(
          theme: theme,
          title: 'Show items on receipt',
          description:
              'Lists what is in the group under its line on receipts and invoices.',
          value: draft.showItems,
          onTap: () {
            draft.showItems = !draft.showItems;
            onChanged();
          },
        ),
        SizedBox(height: 10),
        Visibility(
          visible: showDepartments,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10.0),
            child: SubWrapper(
              isVisible:
                  !GeneralSettingsAuthAction()
                      .manageDeparmtmentsAction(
                        context: context,
                      ),
              mainWidget: MainDropdown(
                valueSet: data.selectedDepartments.isNotEmpty,
                isOpen: false,
                title: 'Set Department(s)',
                hint:
                    data.selectedDepartments.isEmpty
                        ? 'Select Department(s)'
                        : data.selectedDepartments.length == 1
                        ? (returnDepartmentProvider()
                                .departments
                                .where(
                                  (dept) =>
                                      dept.uuid ==
                                      data
                                          .selectedDepartments
                                          .first,
                                )
                                .firstOrNull
                                ?.name ??
                            '(1) Department Selected')
                        : '(${data.selectedDepartments.length}) Departments Selected',
                theme: theme,
                onTap: () {
                  GeneralSettingsAuthAction()
                      .manageDeparmtmentsAction(
                        context: context,
                        action: () {
                          departmentsBottomSheet(
                            context,
                            onChanged,
                          );
                        },
                      );
                },
              ),
            ),
          ),
        ),
        SubWrapper(
          isVisible:
              !ItemsAuthAction().applyVariationsAction(
                context: context,
              ),
          mainWidget: MainDropdown(
            valueSet: data.selectedCategories.isNotEmpty,
            isOpen: false,
            title: 'Categories (Optional)',
            hint:
                data.selectedCategories.isNotEmpty
                    ? "(${data.selectedCategories.length}) Categories Selected"
                    : 'Select Group Categories',
            theme: theme,
            onTap: () {
              ItemsAuthAction().applyVariationsAction(
                context: context,
                action: () {
                  categoriesBottomSheet(context, onChanged);
                },
              );
            },
          ),
        ),
        SizedBox(height: 20),
      ],
    );
  }
}
