import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/constants/constants_main.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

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
  // String? _dirPath;
  // String? _filePath;
  String _logContent = 'Loading logs...';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() => _isLoading = true);
    // final dir = await getMainLogDirectoryPath();
    // final file = await getMainLogFilePath();
    final content = await readMainLogContent();
    if (mounted) {
      setState(() {
        // _dirPath = dir;
        // _filePath = file;
        _logContent = content;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final isMobile = screenWidth(context) < mobileScreen;
    // final isDesktopPlatform =
    //     !kIsWeb &&
    //     (Platform.isWindows || Platform.isMacOS || Platform.isLinux);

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
      showBottomActionButtons: true,
      showMainBottomActionButton: false,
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
                              // fontFamily: 'Courier',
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
