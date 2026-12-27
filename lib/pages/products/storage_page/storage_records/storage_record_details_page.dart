import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_storage_records/storage_record.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/printer_settings_dialog.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/buttons/main_button_transparent.dart';
import 'package:stockall/constants/app_bar.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/storage_record_print_and_download.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

class StorageRecordDetailsPage extends StatelessWidget {
  final StorageRecord record;
  const StorageRecordDetailsPage({super.key, required this.record});

  Color _typeColor(int type) {
    switch (type) {
      case StorageRecordType.stockIn:
        return Colors.green.shade700;
      case StorageRecordType.returnItem:
        return Colors.orange.shade800;
      default:
        return Colors.blue.shade700;
    }
  }

  IconData _typeIcon(int type) {
    switch (type) {
      case StorageRecordType.stockIn:
        return Icons.add_box_outlined;
      case StorageRecordType.returnItem:
        return Icons.assignment_return_outlined;
      default:
        return Icons.outbox_outlined;
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    ThemeProvider theme,
    StorageRecord liveRecord,
  ) async {
    bool reverseItems = false;
    bool isDeleting = false;
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return DialogTemplate(
              theme: theme,
              title: 'Delete Storage Record?',
              message:
                  'Remove ${StorageRecordType.label(liveRecord.recordType)} receipt #${liveRecord.shortRef} from Storage Records.',
              actionButtonText: isDeleting ? 'Deleting...' : 'Delete',
              cancelText: 'Cancel',
              cancelAction:
                  isDeleting ? () {} : () => Navigator.of(dialogCtx).pop(false),
              action: () async {
                if (isDeleting) return;
                setDialogState(() => isDeleting = true);
                final res = await returnStorageRecordsProvider()
                    .deleteStorageRecord(
                      liveRecord,
                      reverseItems: reverseItems,
                    );
                if (!dialogCtx.mounted) return;
                Navigator.of(dialogCtx).pop(res == 1);
              },
              widget: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Container(
                  decoration: BoxDecoration(
                    color:
                        reverseItems
                            ? theme.lightModeColor.prColor300.withValues(
                              alpha: 0.06,
                            )
                            : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          reverseItems
                              ? theme.lightModeColor.prColor300.withValues(
                                alpha: 0.35,
                              )
                              : Colors.grey.shade300,
                    ),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: SwitchListTile(
                      dense: true,
                      activeThumbColor: theme.lightModeColor.prColor300,
                      title: Text(
                        'Reverse item quantities',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        reverseItems
                            ? 'Reverses stock changes for all ${liveRecord.items.length} ${liveRecord.items.length == 1 ? 'item' : 'items'} (and linked sales items) and logs reversal item histories.'
                            : 'Deletes the receipt only. Stock levels and item histories will remain unchanged.',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b4.fontSize,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      value: reverseItems,
                      onChanged:
                          isDeleting
                              ? null
                              : (val) =>
                                  setDialogState(() => reverseItems = val),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (deleted == true && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final provider = returnStorageRecordsProvider(context: context);
    final liveRecord = provider.recordByUuid(record.uuid) ?? record;
    final accent = _typeColor(liveRecord.recordType);
    final typeLabel = StorageRecordType.label(liveRecord.recordType);
    final isDesktop = screenWidth(context) > mobileScreen;

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: appBar(
        context: context,
        title: 'Storage Record #${liveRecord.shortRef}',
        backAction: () => Navigator.of(context).pop(),
        widget: Padding(
          padding: const EdgeInsets.only(right: 12),
          child: PopupMenuButton<String>(
            color: Colors.white,
            icon: Icon(
              Icons.more_vert,
              color: theme.lightModeColor.shadesColorBlack,
            ),
            onSelected: (value) async {
              if (value == 'printer') {
                await showPrinterSettingsDialog(context);
              } else if (value == 'print') {
                await printStorageRecord(
                  context: context,
                  theme: theme,
                  record: liveRecord,
                );
              } else if (value == 'download') {
                await downloadStorageRecordPdf(
                  context: context,
                  theme: theme,
                  record: liveRecord,
                );
              } else if (value == 'delete') {
                await _confirmDelete(context, theme, liveRecord);
              }
            },
            itemBuilder:
                (_) => [
                  PopupMenuItem(
                    value: 'print',
                    child: Row(
                      spacing: 8,
                      children: [
                        const Icon(Icons.print_outlined, size: 16),
                        Text(
                          'Print Receipt',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'download',
                    child: Row(
                      spacing: 8,
                      children: [
                        const Icon(Icons.download_outlined, size: 16),
                        Text(
                          'Download PDF',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'printer',
                    child: Row(
                      spacing: 8,
                      children: [
                        const Icon(Icons.settings_outlined, size: 16),
                        Text(
                          'Printer Settings',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (authorization(
                    authorized: Authorizations().deleteStorageProduct,
                  ))
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        spacing: 8,
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: Colors.red.shade700,
                          ),
                          Text(
                            'Delete Record',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? 24 : 14,
                vertical: 16,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header banner
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                _typeIcon(liveRecord.recordType),
                                color: accent,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Storage $typeLabel Receipt',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b1.fontSize,
                                      fontWeight: FontWeight.bold,
                                      color:
                                          theme.lightModeColor.shadesColorBlack,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Ref #${liveRecord.shortRef} · ${formatDateWithTime(liveRecord.createdAt)}',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                typeLabel,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b4.fontSize,
                                  fontWeight: FontWeight.w700,
                                  color: accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Divider(color: Colors.grey.shade200),
                        const SizedBox(height: 10),
                        // Metadata rows
                        _MetaRow(
                          label: 'Storekeeper',
                          value:
                              liveRecord.staffName?.trim().isNotEmpty == true
                                  ? liveRecord.staffName!.trim()
                                  : '-',
                        ),
                        if (liveRecord.collectorName?.trim().isNotEmpty == true)
                          _MetaRow(
                            label:
                                liveRecord.recordType ==
                                        StorageRecordType.returnItem
                                    ? 'Returned By'
                                    : liveRecord.recordType ==
                                        StorageRecordType.stockIn
                                    ? 'Received From / Staff'
                                    : 'Collected By',
                            value: liveRecord.collectorName!.trim(),
                          ),
                        if (liveRecord.departmentName?.trim().isNotEmpty ==
                            true)
                          _MetaRow(
                            label: 'Department',
                            value: liveRecord.departmentName!.trim(),
                          ),
                        _MetaRow(
                          label: 'Total Line Items',
                          value: '${liveRecord.items.length}',
                        ),
                        _MetaRow(
                          label:
                              'Total Qty (${StorageRecordType.verb(liveRecord.recordType)})',
                          value: formatLargeNumberDouble(
                            liveRecord.totalQuantity,
                          ),
                          emphasize: true,
                        ),
                        if (liveRecord.comment?.trim().isNotEmpty == true) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.notes_outlined,
                                  size: 16,
                                  color: Colors.grey.shade600,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    liveRecord.comment!.trim(),
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      color: Colors.grey.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        Text(
                          'ITEMS (${liveRecord.items.length})',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...List.generate(liveRecord.items.length, (index) {
                          final item = liveRecord.items[index];
                          final primaryUnit =
                              item.primaryUnit?.trim().isNotEmpty == true
                                  ? ' ${item.primaryUnit!.trim()}'
                                  : '';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade200),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.bold,
                                      color: accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.storageProductName,
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b3.fontSize,
                                          fontWeight: FontWeight.w600,
                                          color:
                                              theme
                                                  .lightModeColor
                                                  .shadesColorBlack,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Stock: ${formatLargeNumberDouble(item.oldQuantity)} -> ${formatLargeNumberDouble(item.newQuantity)}$primaryUnit'
                                        '${(item.primaryUnit?.trim().isNotEmpty == true && item.primaryUnit!.trim().toLowerCase() != item.unitName.trim().toLowerCase() && item.actualQuantity > 0) ? '  (= ${formatLargeNumberDouble(item.actualQuantity)} ${item.primaryUnit!.trim()})' : ''}',
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b4.fontSize,
                                          color: Colors.grey.shade600,
                                        ),
                                      ),
                                      if (item
                                              .destinationProductName
                                              ?.trim()
                                              .isNotEmpty ==
                                          true) ...[
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.arrow_forward,
                                              size: 12,
                                              color: Colors.teal.shade700,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                'Sales Item: ${item.destinationProductName!.trim()}'
                                                '${item.destinationDepartmentName?.trim().isNotEmpty == true ? ' (${item.destinationDepartmentName!.trim()})' : ''}',
                                                style: TextStyle(
                                                  fontSize:
                                                      theme
                                                          .mobileTexts
                                                          .b4
                                                          .fontSize,
                                                  color: Colors.teal.shade800,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: accent.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    '${formatLargeNumberDouble(item.quantity)} ${item.unitName}',
                                    style: TextStyle(
                                      fontSize: theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.bold,
                                      color: accent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Bottom sticky action bar (Print & Download PDF)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: MainButtonTransparent(
                        themeProvider: theme,
                        constraints: const BoxConstraints(),
                        text: 'Download PDF',
                        action: () {
                          downloadStorageRecordPdf(
                            context: context,
                            theme: theme,
                            record: liveRecord,
                          );
                        },
                      ),
                    ),
                    Expanded(
                      child: MainButtonP(
                        themeProvider: theme,
                        action: () {
                          printStorageRecord(
                            context: context,
                            theme: theme,
                            record: liveRecord,
                          );
                        },
                        text: 'Print Receipt',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  final bool emphasize;

  const _MetaRow({
    required this.label,
    required this.value,
    this.emphasize = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize:
                    emphasize
                        ? theme.mobileTexts.b3.fontSize
                        : theme.mobileTexts.b4.fontSize,
                fontWeight: emphasize ? FontWeight.bold : FontWeight.w600,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
