import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Quick choices for the sales items linked to a storage item.
/// Tapping a chip selects it; tapping the selected one clears it
/// ([onSelected] gets null). Shows nothing when [items] is empty.
class LinkedSalesItemsChips extends StatefulWidget {
  /// Chips shown before "+N more".
  static const int collapsedCount = 6;

  final List<TempProductClass> items;
  final String? selectedUuid;
  final ValueChanged<TempProductClass?> onSelected;
  final ThemeProvider theme;

  const LinkedSalesItemsChips({
    super.key,
    required this.items,
    required this.selectedUuid,
    required this.onSelected,
    required this.theme,
  });

  @override
  State<LinkedSalesItemsChips> createState() =>
      _LinkedSalesItemsChipsState();
}

class _LinkedSalesItemsChipsState
    extends State<LinkedSalesItemsChips> {
  bool _showAll = false;

  String _label(TempProductClass item) {
    final department = item.departmentName?.trim() ?? '';
    return department.isEmpty
        ? item.name
        : '${item.name} · $department';
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const SizedBox.shrink();

    final theme = widget.theme;
    final primary = theme.lightModeColor.prColor250;
    final visible =
        _showAll
            ? items
            : items
                .take(LinkedSalesItemsChips.collapsedCount)
                .toList();
    final hiddenCount = items.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Text(
          'Linked Sales Items:',
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            fontWeight: FontWeight.bold,
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final item in visible)
              _chip(
                item,
                selected: item.uuid == widget.selectedUuid,
                primary: primary,
              ),
            if (hiddenCount > 0)
              ActionChip(
                label: Text('+$hiddenCount more'),
                backgroundColor: Colors.grey.shade100,
                labelStyle: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  color: Colors.black87,
                ),
                onPressed:
                    () => setState(() => _showAll = true),
              ),
          ],
        ),
      ],
    );
  }

  Widget _chip(
    TempProductClass item, {
    required bool selected,
    required Color primary,
  }) {
    return ChoiceChip(
      label: Text(
        _label(item),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      selected: selected,
      showCheckmark: false,
      selectedColor: primary,
      backgroundColor: Colors.white,
      labelStyle: TextStyle(
        fontSize: widget.theme.mobileTexts.b4.fontSize,
        fontWeight: selected ? FontWeight.bold : null,
        color: selected ? Colors.white : Colors.black87,
      ),
      onSelected:
          (_) => widget.onSelected(selected ? null : item),
    );
  }
}
