import 'package:flutter/material.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/main_dropdown.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/pages/products/add_product_one/platforms/components/product_draft.dart';
import 'package:stockall/pages/rooms/components/room_price_list_editor.dart'
    show RoomCheckboxRow;
import 'package:stockall/providers/theme_provider.dart';

/// The "Add Multiple" switch at the top of Add Product, matching
/// [AddMultipleServicesSwitch] on Add Service.
class AddMultipleProductsSwitch extends StatelessWidget {
  final ThemeProvider theme;
  final bool value;
  final VoidCallback onToggle;

  const AddMultipleProductsSwitch({
    super.key,
    required this.theme,
    required this.value,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('addMultipleProductsSwitch'),
      mouseCursor: SystemMouseCursors.click,
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    'Add Multiple',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b1.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Add several items at once. Images, categories, variations, barcode, multiple prices/units and other details can be edited per item afterwards.',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            MyToggleButton(
              theme: theme,
              boolValue: value,
              toggle: onToggle,
            ),
          ],
        ),
      ),
    );
  }
}

/// The cards of "Add Multiple" for products, built lazily.
/// The "Add Another Item" and "Create Items" buttons are the list's last item.
class MultiProductList extends StatelessWidget {
  final ThemeProvider theme;
  final List<ProductDraft> drafts;
  final ScrollController controller;
  final EdgeInsets padding;
  final bool isSaving;
  final VoidCallback onAdd;
  final void Function(ProductDraft draft) onRemove;
  final VoidCallback onCreate;

  const MultiProductList({
    super.key,
    required this.theme,
    required this.drafts,
    required this.controller,
    required this.padding,
    required this.isSaving,
    required this.onAdd,
    required this.onRemove,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      controller: controller,
      padding: padding,
      itemCount: drafts.length + 1,
      itemBuilder: (context, index) {
        if (index == drafts.length) return _footer();
        final draft = drafts[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 15),
          child: ProductDraftCard(
            key: ValueKey(draft.uuid),
            theme: theme,
            draft: draft,
            number: index + 1,
            canRemove: drafts.length > 1,
            onRemove: () => onRemove(draft),
          ),
        );
      },
    );
  }

  Widget _footer() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          key: const ValueKey('addAnotherProduct'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            foregroundColor: theme.lightModeColor.prColor300,
            side: BorderSide(color: theme.lightModeColor.prColor300),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: onAdd,
          icon: const Icon(Icons.add),
          label: Text(
            'Add Another Item',
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 30),
        MainButtonP(
          key: const ValueKey('createProducts'),
          themeProvider: theme,
          text: isSaving ? 'Creating...' : 'Create Items',
          action: onCreate,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

/// One product card of "Add Multiple": name, cost price, selling price,
/// unit, manage quantity (+ optional initial quantity) and Allow Custom Price.
/// Maintains its own setState so editing one card doesn't rebuild the others.
class ProductDraftCard extends StatefulWidget {
  final ThemeProvider theme;
  final ProductDraft draft;
  final int number;
  final bool canRemove;
  final VoidCallback onRemove;

  const ProductDraftCard({
    super.key,
    required this.theme,
    required this.draft,
    required this.number,
    required this.canRemove,
    required this.onRemove,
  });

  @override
  State<ProductDraftCard> createState() =>
      _ProductDraftCardState();
}

class _ProductDraftCardState extends State<ProductDraftCard> {
  bool isUnitSheetOpen = false;

  void _pickUnit() {
    final draft = widget.draft;
    setState(() => isUnitSheetOpen = true);
    unitsBottomSheet(
      context,
      () {
        if (mounted) setState(() => isUnitSheetOpen = false);
      },
      initialSelectedUnit:
          draft.unitName.trim().isEmpty
              ? null
              : draft.unitName.trim(),
      onUnitChanged: (val) {
        if (mounted) {
          setState(() => draft.unitName = val ?? '');
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final draft = widget.draft;
    final itemName = draft.nameController.text.trim();
    final canManageCost = authorization(
      authorized: Authorizations().manageCostPrice,
    );
    final canEditSelling = authorization(
      authorized: Authorizations().editSellingPrice,
    );
    final canUpdateQty = authorization(
      authorized: Authorizations().updateItemQuantity,
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        15,
        8,
        15,
        draft.isExpanded ? 15 : 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            mouseCursor: SystemMouseCursors.click,
            onTap:
                () => setState(
                  () => draft.isExpanded = !draft.isExpanded,
                ),
            child: SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      !draft.isExpanded && itemName.isNotEmpty
                          ? 'Entry ${widget.number} · $itemName'
                          : 'Entry ${widget.number}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b1.fontSize,
                        fontWeight: FontWeight.bold,
                        color: theme.lightModeColor.prColor300,
                      ),
                    ),
                  ),
                  if (widget.canRemove)
                    IconButton(
                      key: ValueKey(
                        'removeProductDraft-${widget.number}',
                      ),
                      tooltip: 'Remove Item',
                      mouseCursor: SystemMouseCursors.click,
                      onPressed: widget.onRemove,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: Colors.red.shade600,
                      ),
                    ),
                  Icon(
                    draft.isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: Colors.grey.shade700,
                  ),
                ],
              ),
            ),
          ),
          if (draft.isExpanded) ...[
            const SizedBox(height: 5),
            GeneralTextField(
              key: ValueKey('productDraftName-${widget.number}'),
              title: 'Item Name',
              hint: 'Enter Item Name',
              controller: draft.nameController,
              focusNode: draft.nameFocus,
              lines: 1,
              theme: theme,
            ),
            if (canManageCost) ...[
              const SizedBox(height: 12),
              MoneyTextfield(
                key: ValueKey('productDraftCost-${widget.number}'),
                theme: theme,
                title: 'Cost Price (Optional)',
                hint:
                    'Enter Real Cost (${currencySymbol(context: context)})',
                controller: draft.costController,
              ),
            ],
            if (canEditSelling) ...[
              const SizedBox(height: 12),
              MoneyTextfield(
                key: ValueKey(
                  'productDraftSelling-${widget.number}',
                ),
                theme: theme,
                title: 'Selling Price',
                hint:
                    'Enter Selling Price (${currencySymbol(context: context)})',
                controller: draft.sellingController,
              ),
            ],
            const SizedBox(height: 12),
            MainDropdown(
              key: ValueKey('productDraftUnit-${widget.number}'),
              valueSet: draft.unitName.trim().isNotEmpty,
              onTap: _pickUnit,
              isOpen: isUnitSheetOpen,
              title: 'Item Unit (Optional)',
              hint:
                  draft.unitName.trim().isNotEmpty
                      ? draft.unitName.trim()
                      : 'Unit(s)',
              theme: theme,
            ),
            if (canUpdateQty) ...[
              RoomCheckboxRow(
                key: ValueKey(
                  'productDraftManaged-${widget.number}',
                ),
                theme: theme,
                title: 'Manage Item Quantity?',
                value: draft.isManaged,
                onChanged:
                    (v) => setState(() => draft.isManaged = v),
                topPadding: 15,
              ),
              if (draft.isManaged) ...[
                const SizedBox(height: 12),
                MoneyTextfield(
                  key: ValueKey(
                    'productDraftQuantity-${widget.number}',
                  ),
                  theme: theme,
                  title: 'Initial Quantity (Optional)',
                  hint: 'Enter Initial Quantity (defaults to 0)',
                  controller: draft.quantityController,
                ),
              ],
            ],
            if (canEditSelling)
              RoomCheckboxRow(
                key: ValueKey(
                  'productDraftCustomPrice-${widget.number}',
                ),
                theme: theme,
                title: 'Allow Custom Price?',
                value: draft.allowCustomPrice,
                onChanged:
                    (v) => setState(
                      () => draft.allowCustomPrice = v,
                    ),
                topPadding: 15,
              ),
          ],
        ],
      ),
    );
  }
}
