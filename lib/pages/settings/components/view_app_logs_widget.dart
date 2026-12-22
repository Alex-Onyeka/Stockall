import 'dart:convert';
import 'dart:typed_data';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/app_logs/app_logs_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

enum _LogDownloadMode { lines, byDate }

enum _LogDateOption {
  today('Today', 0),
  yesterday('Yesterday', 1),
  twoDaysAgo('2 Days Ago', 2);

  final String label;
  final int daysAgo;
  const _LogDateOption(this.label, this.daysAgo);
}

final RegExp _logDateRegex = RegExp(r'\[(\d{4}-\d{2}-\d{2})');

/// Returns the last [count] log entries (from [count] back to the latest).
List<String> filterLogsByLastCount(List<String> logs, int count) {
  if (logs.isEmpty || count <= 0) return const [];
  if (logs.length <= count) return List<String>.from(logs);
  return logs.sublist(logs.length - count);
}

/// Returns log entries whose timestamp matches the date [daysAgo] days before [now].
List<String> filterLogsByDaysAgo(
  List<String> logs,
  int daysAgo, {
  DateTime? now,
}) {
  final ref = now ?? DateTime.now();
  final target = DateTime(ref.year, ref.month, ref.day - daysAgo);
  final yyyy = target.year.toString().padLeft(4, '0');
  final mm = target.month.toString().padLeft(2, '0');
  final dd = target.day.toString().padLeft(2, '0');
  final dateKey = '$yyyy-$mm-$dd';
  return logs.where((entry) {
    final match = _logDateRegex.firstMatch(entry);
    return match != null && match.group(1) == dateKey;
  }).toList();
}

class ViewAppLogsWidget extends StatelessWidget {
  const ViewAppLogsWidget({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => const _AppLogsDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NavListTileDesktopAlt(
      height: 18,
      action: () => show(context),
      title: 'App Logs & Diagnostics',
      icon: Icons.terminal_rounded,
    );
  }
}

class _AppLogsDialog extends StatefulWidget {
  const _AppLogsDialog();

  @override
  State<_AppLogsDialog> createState() =>
      _AppLogsDialogState();
}

class _AppLogsDialogState extends State<_AppLogsDialog> {
  String _logContent = 'Loading logs...';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() => _isLoading = true);
    final content = await readMainLogContent();
    if (mounted) {
      setState(() {
        _logContent = content;
        _isLoading = false;
      });
    }
  }

  Future<void> _openDownloadDialog(ThemeProvider theme) async {
    var mode = _LogDownloadMode.lines;
    var selectedDate = _LogDateOption.today;
    final linesController = TextEditingController();
    bool isDownloading = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            Widget modeChip(_LogDownloadMode value, String label) {
              final selected = mode == value;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setDialogState(() => mode = value),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      vertical: 10,
                      horizontal: 12,
                    ),
                    decoration: BoxDecoration(
                      color:
                          selected
                              ? theme.lightModeColor.prColor300
                              : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color:
                            selected
                                ? theme.lightModeColor.prColor300
                                : Colors.grey.shade300,
                      ),
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : Colors.grey.shade800,
                      ),
                    ),
                  ),
                ),
              );
            }

            return DialogTemplate(
              theme: theme,
              title: 'Download Logs',
              message:
                  'Choose whether to download by number of recent lines or by date.',
              actionButtonText: isDownloading ? 'Downloading...' : 'Download',
              cancelText: 'Close',
              action: () async {
                if (isDownloading) return;
                final allLogs = AppLogsFunc().getLogs();
                List<String> selectedLogs;
                String suffix;

                if (mode == _LogDownloadMode.lines) {
                  final raw =
                      linesController.text.replaceAll(',', '').trim();
                  final count =
                      raw.isEmpty ? 100 : double.tryParse(raw)?.round();
                  if (count == null || count <= 0) {
                    showDialog(
                      context: dialogContext,
                      builder:
                          (_) => InfoAlert(
                            theme: theme,
                            title: 'Invalid Number',
                            message:
                                'Enter a valid number of lines greater than 0, or leave blank for the last 100 lines.',
                          ),
                    );
                    return;
                  }
                  selectedLogs = filterLogsByLastCount(allLogs, count);
                  suffix = 'last_${count}_lines';
                } else {
                  selectedLogs = filterLogsByDaysAgo(
                    allLogs,
                    selectedDate.daysAgo,
                  );
                  suffix = selectedDate.name;
                }

                if (selectedLogs.isEmpty) {
                  showDialog(
                    context: dialogContext,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'No Logs Found',
                          message:
                              mode == _LogDownloadMode.lines
                                  ? 'There are no logs recorded yet.'
                                  : 'No logs found for ${selectedDate.label}.',
                        ),
                  );
                  return;
                }

                setDialogState(() => isDownloading = true);
                try {
                  final now = DateTime.now();
                  final orderedLogs = selectedLogs.reversed.toList();
                  final content = orderedLogs.join('\n\n');
                  final bytes = Uint8List.fromList(utf8.encode(content));
                  final fileName =
                      'stockall_logs_${suffix}_${now.millisecondsSinceEpoch}';
                  await FileSaver.instance.saveFile(
                    name: fileName,
                    fileExtension: 'log',
                    bytes: bytes,
                    mimeType: MimeType.text,
                  );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop();
                  }
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Downloaded ${selectedLogs.length} log ${selectedLogs.length == 1 ? 'entry' : 'entries'}.',
                        ),
                      ),
                    );
                  }
                } catch (e, s) {
                  await mainLocalLog('Error downloading app logs: $e\n$s');
                  if (dialogContext.mounted) {
                    setDialogState(() => isDownloading = false);
                    showDialog(
                      context: dialogContext,
                      builder:
                          (_) => InfoAlert(
                            theme: theme,
                            title: 'Download Failed',
                            message: 'Could not save the log file. Please try again.',
                          ),
                    );
                  }
                }
              },
              widget: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      modeChip(_LogDownloadMode.lines, 'Lines'),
                      modeChip(_LogDownloadMode.byDate, 'By Date'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (mode == _LogDownloadMode.lines) ...[
                    EditCartTextField(
                      title: 'Number of lines back',
                      hint: '100 (default)',
                      controller: linesController,
                      theme: theme,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Leave empty to download the last 100 lines.',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ] else ...[
                    Text(
                      'Select date',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final option in _LogDateOption.values) ...[
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap:
                            () => setDialogState(() => selectedDate = option),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color:
                                selectedDate == option
                                    ? theme.lightModeColor.prColor300
                                        .withValues(alpha: 0.08)
                                    : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  selectedDate == option
                                      ? theme.lightModeColor.prColor300
                                      : Colors.grey.shade300,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                selectedDate == option
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                size: 18,
                                color:
                                    selectedDate == option
                                        ? theme.lightModeColor.prColor300
                                        : Colors.grey.shade500,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                option.label,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            );
          },
        );
      },
    );

    linesController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final isMobile = screenWidth(context) < mobileScreen;

    final contentHeight =
        isMobile
            ? (screenHeight(context) * 0.7).clamp(
              320.0,
              480.0,
            )
            : (screenHeight(context) * 0.8).clamp(
              320.0,
              480.0,
            );

    return DialogTemplate(
      theme: theme,
      title: 'App Logs & Diagnostics',
      message:
          'Inspect or share diagnostic logs recorded on this device for troubleshooting.',
      actionButtonText: 'Close',
      cancelText: 'Close',
      showBottomActionButtons: true,
      showMainBottomActionButton: false,
      topRightWidget: IconButton(
        tooltip: 'Download Logs',
        mouseCursor: SystemMouseCursors.click,
        onPressed: _isLoading ? null : () => _openDownloadDialog(theme),
        icon: Icon(
          Icons.download_outlined,
          size: 24 * 0.8,
          color: theme.lightModeColor.prColor300,
        ),
      ),
      action: () => Navigator.of(context).pop(),
      widget: SizedBox(
        width: 500,
        height: contentHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Log Console Preview Box
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.grey.shade400,
                  ),
                ),
                child:
                    _isLoading
                        ? const Center(
                          child:
                              CircularProgressIndicator(),
                        )
                        : SingleChildScrollView(
                          reverse: true,
                          child: SelectableText(
                            _logContent,
                            style: TextStyle(
                              color: Colors.grey.shade900,
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
