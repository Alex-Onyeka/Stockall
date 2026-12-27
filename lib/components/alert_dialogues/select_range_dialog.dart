import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Prompts the user to pick a 1-based inclusive range [from..to] from a list
/// of [itemNames] (length > 0), and returns 0-based inclusive `(start, end)`.
Future<({int start, int end})?> showSelectRangeDialog({
  required BuildContext context,
  required ThemeProvider theme,
  required List<String> itemNames,
  String itemLabel = 'items',
  int? initialStart,
  int? initialEnd,
}) async {
  if (itemNames.isEmpty) {
    await showDialog(
      context: context,
      builder:
          (_) => InfoAlert(
            theme: theme,
            title: 'Nothing to Select',
            message: 'There are no $itemLabel in the current list.',
          ),
    );
    return null;
  }

  final total = itemNames.length;
  final fromController = TextEditingController(
    text: ((initialStart ?? 0) + 1).clamp(1, total).toString(),
  );
  final toController = TextEditingController(
    text: ((initialEnd ?? (total - 1)) + 1).clamp(1, total).toString(),
  );

  final result = await showDialog<({int start, int end})>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final parsedFrom = int.tryParse(fromController.text.trim());
          final parsedTo = int.tryParse(toController.text.trim());
          final valid =
              parsedFrom != null &&
              parsedTo != null &&
              parsedFrom >= 1 &&
              parsedTo >= parsedFrom &&
              parsedTo <= total;

          final count = valid ? (parsedTo - parsedFrom + 1) : 0;

          return DialogTemplate(
            theme: theme,
            title: 'Select Range',
            message:
                'Enter the start and end positions (1 to $total) to select all $itemLabel in that range.',
            actionButtonText: 'Select',
            cancelText: 'Cancel',
            cancelAction: () => Navigator.of(dialogContext).pop(),
            action: () {
              final f = int.tryParse(fromController.text.trim());
              final t = int.tryParse(toController.text.trim());
              if (f == null || t == null || f < 1 || t > total || t < f) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Invalid Range',
                        message:
                            'Enter valid numbers between 1 and $total where "From" is less than or equal to "To".',
                      ),
                );
                return;
              }
              Navigator.of(dialogContext).pop((start: f - 1, end: t - 1));
            },
            widget: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: fromController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: (_) => setDialogState(() {}),
                          decoration: const InputDecoration(
                            labelText: 'From (#)',
                            hintText: '1',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          controller: toController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          onChanged: (_) => setDialogState(() {}),
                          decoration: InputDecoration(
                            labelText: 'To (#)',
                            hintText: '$total',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      valid
                          ? 'Will select $count ${count == 1 ? 'item' : 'items'}: '
                              '#$parsedFrom "${itemNames[parsedFrom - 1]}" '
                              '→ #$parsedTo "${itemNames[parsedTo - 1]}"'
                          : 'Enter a range between 1 and $total.',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        fontWeight: FontWeight.w600,
                        color:
                            valid
                                ? theme.lightModeColor.prColor300
                                : Colors.red.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  fromController.dispose();
  toController.dispose();
  return result;
}
