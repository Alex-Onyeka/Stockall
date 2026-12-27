import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Shared PopupMenuButton selector for Early Check-In or Late Check-Out billing
/// behavior, styled like the Rooms List Page top-right PopupMenuButton with
/// compact typography.
///
/// Used in Room Settings (defaults), Book Room (per-booking Early Check-In and
/// Late Check-Out), and Overstay Check-Out Dialog (Late Check-Out override).
class EarlyCheckInBillingMenu extends StatelessWidget {
  final ThemeProvider theme;
  final int selectedMode;
  final ValueChanged<int> onSelected;
  final TextEditingController customAmountController;
  final VoidCallback? onCustomAmountChanged;
  final bool enabled;
  final String customAmountTitle;
  final String customAmountHint;

  /// Optional map of FullTimeBillingMode -> calculated extra cost for the
  /// current room & stay (shown inline next to each menu option).
  final Map<int, double>? optionCosts;

  const EarlyCheckInBillingMenu({
    super.key,
    required this.theme,
    required this.selectedMode,
    required this.onSelected,
    required this.customAmountController,
    this.onCustomAmountChanged,
    this.enabled = true,
    this.optionCosts,
    this.customAmountTitle = 'Custom Amount',
    this.customAmountHint = 'Enter custom amount',
  });

  String? _costTag(BuildContext context, int mode) {
    final costs = optionCosts;
    if (costs == null) {
      switch (mode) {
        case FullTimeBillingMode.roundUp:
          return '100%';
        case FullTimeBillingMode.halfDay:
          return '50%';
        case FullTimeBillingMode.quarterDay:
          return '25%';
        case FullTimeBillingMode.addExtraHours:
          return 'Hourly';
        case FullTimeBillingMode.waiveExtraHours:
          return 'Free';
        case FullTimeBillingMode.customAmount:
          return 'Custom';
        default:
          return null;
      }
    }
    switch (mode) {
      case FullTimeBillingMode.waiveExtraHours:
        final v = costs[mode] ?? 0;
        return v > 0
            ? formatMoneyMid(amount: v, context: context)
            : null;
      case FullTimeBillingMode.customAmount:
        final v = costs[mode] ?? 0;
        return v > 0
            ? formatMoneyMid(amount: v, context: context)
            : null;
      default:
        final v = costs[mode];
        if (v == null) return null;
        return formatMoneyMid(amount: v, context: context);
    }
  }

  TextStyle _menuStyle(bool checked) => TextStyle(
    fontSize: theme.mobileTexts.b4.fontSize,
    fontWeight:
        checked ? FontWeight.bold : FontWeight.normal,
    color: Colors.grey.shade800,
  );

  Widget _menuRow(
    BuildContext context,
    int mode, {
    required bool checked,
  }) {
    final tag = _costTag(context, mode);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  FullTimeBillingMode.label(mode),
                  style: _menuStyle(checked),
                ),
                if (tag != null)
                  Text(
                    tag,
                    style: TextStyle(
                      fontSize:
                          theme.mobileTexts.b4.fontSize - 1,
                      fontWeight: FontWeight.w600,
                      color:
                          theme.lightModeColor.prColor300,
                    ),
                  ),
              ],
            ),
          ),
          if (checked)
            Icon(
              Icons.check,
              size: 15,
              color: Colors.grey.shade700,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedTag = _costTag(context, selectedMode);
    final labelFontSize = theme.mobileTexts.b4.fontSize;
    final subFontSize = (labelFontSize - 1).clamp(
      9.5,
      11.5,
    );

    final triggerCard = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color:
            enabled ? Colors.white : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(
          color:
              enabled
                  ? theme.lightModeColor.prColor300
                      .withValues(alpha: 0.45)
                  : Colors.grey.shade300,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 6,
        children: [
          Expanded(
            child: Row(
              spacing: 6,
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: 15,
                  color:
                      enabled
                          ? theme.lightModeColor.prColor300
                          : Colors.grey.shade600,
                ),
                Expanded(
                  child: Text(
                    selectedTag != null
                        ? '${FullTimeBillingMode.label(selectedMode)} ($selectedTag)'
                        : FullTimeBillingMode.label(
                          selectedMode,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: labelFontSize,
                      fontWeight: FontWeight.bold,
                      color:
                          enabled
                              ? Colors.grey.shade900
                              : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            enabled
                ? Icons.keyboard_arrow_down_rounded
                : Icons.lock_outline,
            size: enabled ? 18 : 14,
            color: Colors.grey.shade600,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (enabled)
          PopupMenuButton<int>(
            offset: const Offset(0, 38),
            color: Colors.white,
            onSelected: onSelected,
            itemBuilder: (context) {
              return [
                for (final mode
                    in FullTimeBillingMode.orderedModes)
                  PopupMenuItem<int>(
                    height: 40,
                    value: mode,
                    child: _menuRow(
                      context,
                      mode,
                      checked: selectedMode == mode,
                    ),
                  ),
              ];
            },
            child: triggerCard,
          )
        else
          triggerCard,
        if (selectedMode ==
            FullTimeBillingMode.customAmount) ...[
          const SizedBox(height: 8),
          if (enabled)
            MoneyTextfield(
              title: customAmountTitle,
              hint: customAmountHint,
              controller: customAmountController,
              theme: theme,
              autoFocus: false,
              onChanged:
                  (_) => onCustomAmountChanged?.call(),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: Colors.grey.shade300,
                ),
              ),
              child: Text(
                customAmountController.text
                        .trim()
                        .isNotEmpty
                    ? '$customAmountTitle: ${customAmountController.text.trim()}'
                    : '$customAmountTitle: 0',
                style: TextStyle(
                  fontSize: labelFontSize,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
        ],
        const SizedBox(height: 4),
        Text(
          FullTimeBillingMode.description(selectedMode),
          style: TextStyle(
            fontSize: subFontSize,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }
}
