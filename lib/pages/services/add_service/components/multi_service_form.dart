import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/main_dropdown.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/bottom_sheet_widgets.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/pages/rooms/components/room_price_list_editor.dart'
    show RoomCheckboxRow;
import 'package:stockall/pages/services/add_service/components/service_draft.dart';
import 'package:stockall/providers/theme_provider.dart';

// The "Add Multiple" switch at the top of Add Service, as on Add Room.
class AddMultipleServicesSwitch extends StatelessWidget {
  final ThemeProvider theme;
  final bool value;
  final VoidCallback onToggle;

  const AddMultipleServicesSwitch({
    super.key,
    required this.theme,
    required this.value,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const ValueKey('addMultipleServicesSwitch'),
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
                    'Add several services at once. Description, categories, departments, multiple prices, scheduling and statuses can be edited per service afterwards.',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            MyToggleButton(theme: theme, boolValue: value, toggle: onToggle),
          ],
        ),
      ),
    );
  }
}

// The cards of "Add Multiple", built lazily. The "+" and Create
// Services buttons are the list's last item.
class MultiServiceList extends StatelessWidget {
  final ThemeProvider theme;
  final List<ServiceDraft> drafts;
  final ScrollController controller;
  final EdgeInsets padding;
  final bool isSaving;
  final VoidCallback onAdd;
  final void Function(ServiceDraft draft) onRemove;
  final VoidCallback onCreate;

  const MultiServiceList({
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
          child: ServiceDraftCard(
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
          key: const ValueKey('addAnotherService'),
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
            'Add Another Service',
            style: TextStyle(
              fontSize: theme.mobileTexts.b2.fontSize,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 30),
        MainButtonP(
          key: const ValueKey('createServices'),
          themeProvider: theme,
          text: isSaving ? 'Creating...' : 'Create Services',
          action: onCreate,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}

// One service of "Add Multiple": name, pricing method, unit, price,
// cost and Allow Custom Price. Its own setState, so editing one card
// doesn't rebuild the others.
class ServiceDraftCard extends StatefulWidget {
  final ThemeProvider theme;
  final ServiceDraft draft;
  final int number;
  final bool canRemove;
  final VoidCallback onRemove;

  const ServiceDraftCard({
    super.key,
    required this.theme,
    required this.draft,
    required this.number,
    required this.canRemove,
    required this.onRemove,
  });

  @override
  State<ServiceDraftCard> createState() => _ServiceDraftCardState();
}

class _ServiceDraftCardState extends State<ServiceDraftCard> {
  bool isUnitSheetOpen = false;

  void pickUnit() {
    final draft = widget.draft;
    setState(() => isUnitSheetOpen = true);
    unitsBottomSheet(
      context,
      () {
        if (mounted) setState(() => isUnitSheetOpen = false);
      },
      initialSelectedUnit:
          draft.unitName.trim().isEmpty ? null : draft.unitName.trim(),
      firstUnits: ServicePricingConfig.timeUnits,
      onUnitChanged: (val) {
        if (mounted) setState(() => draft.unitName = val ?? '');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final draft = widget.draft;
    final serviceName = draft.nameController.text.trim();
    return Container(
      padding: EdgeInsets.fromLTRB(15, 8, 15, draft.isExpanded ? 15 : 8),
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
            onTap: () => setState(() => draft.isExpanded = !draft.isExpanded),
            child: SizedBox(
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      !draft.isExpanded && serviceName.isNotEmpty
                          ? 'Entry ${widget.number} · $serviceName'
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
                      key: ValueKey('removeServiceDraft-${widget.number}'),
                      tooltip: 'Remove Service',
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
              key: ValueKey('serviceDraftName-${widget.number}'),
              title: 'Service Name',
              hint: 'Enter Service Name',
              controller: draft.nameController,
              focusNode: draft.nameFocus,
              lines: 1,
              theme: theme,
            ),
            const SizedBox(height: 15),
            Text(
              'Pricing Method',
              style: TextStyle(
                fontSize: theme.mobileTexts.b2.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final method in const [
                  ServicePricingMethod.fixed,
                  ServicePricingMethod.unitBased,
                ])
                  ChoiceChip(
                    key: ValueKey(
                      'serviceDraftMethod-${widget.number}-${method.value}',
                    ),
                    mouseCursor: SystemMouseCursors.click,
                    label: Text(method.label),
                    selected: draft.method == method,
                    selectedColor: theme.lightModeColor.prColor300.withValues(
                      alpha: 0.18,
                    ),
                    labelStyle: TextStyle(
                      color:
                          draft.method == method
                              ? theme.lightModeColor.prColor300
                              : Colors.grey.shade700,
                      fontSize: theme.mobileTexts.b3.fontSize,
                      fontWeight:
                          draft.method == method
                              ? FontWeight.bold
                              : FontWeight.normal,
                    ),
                    onSelected: (_) => setState(() => draft.method = method),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (draft.isUnitBased) ...[
              MainDropdown(
                key: ValueKey('serviceDraftUnit-${widget.number}'),
                valueSet: draft.unitName.trim().isNotEmpty,
                onTap: pickUnit,
                isOpen: isUnitSheetOpen,
                title: 'Service Unit',
                hint:
                    draft.unitName.trim().isNotEmpty
                        ? draft.unitName.trim()
                        : 'Select Service Unit (e.g. Hour, KM, Day)',
                theme: theme,
              ),
              const SizedBox(height: 12),
            ],
            MoneyTextfield(
              key: ValueKey('serviceDraftPrice-${widget.number}'),
              theme: theme,
              title: draft.isUnitBased ? 'Unit Price' : 'Fixed Price',
              hint:
                  '${draft.isUnitBased ? 'Unit Price' : 'Fixed Price'} (${currencySymbol(context: context)})',
              controller: draft.priceController,
            ),
            const SizedBox(height: 12),
            MoneyTextfield(
              key: ValueKey('serviceDraftCost-${widget.number}'),
              theme: theme,
              title: 'Cost (Optional)',
              hint: 'Cost (Optional, ${currencySymbol(context: context)})',
              controller: draft.costController,
            ),
            RoomCheckboxRow(
              key: ValueKey('serviceDraftCustomPrice-${widget.number}'),
              theme: theme,
              title: 'Allow Custom Price?',
              value: draft.allowCustomPrice,
              onChanged: (v) => setState(() => draft.allowCustomPrice = v),
              topPadding: 15,
            ),
          ],
        ],
      ),
    );
  }
}
