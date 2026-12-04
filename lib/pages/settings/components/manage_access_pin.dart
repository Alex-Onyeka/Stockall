import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

class ManagePinWidget extends StatefulWidget {
  const ManagePinWidget({super.key});

  @override
  State<ManagePinWidget> createState() =>
      _ManagePinWidgetState();
}

class _ManagePinWidgetState extends State<ManagePinWidget> {
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _refreshLatestPin();
    _countdownTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        if (mounted) {
          setState(() {});
        }
      },
    );
  }

  Future<void> _refreshLatestPin() async {
    await returnShopProvider().refreshShopAccessPin();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  String _formatRemaining(Duration remaining) {
    final totalSeconds = remaining.inSeconds;
    if (totalSeconds <= 0) return '00:00';
    final minutes = (totalSeconds ~/ 60).toString().padLeft(
      2,
      '0',
    );
    final seconds = (totalSeconds % 60).toString().padLeft(
      2,
      '0',
    );
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shopProvider = returnShopProvider(
      context: context,
    );
    final shop = shopProvider.userShop();
    final currentPin = shop?.accessPin;
    final expiresAt = shop?.accessPinExpiresAt;
    final hasPin =
        currentPin != null && currentPin.isNotEmpty;
    final now = DateTime.now();
    final isValid =
        hasPin &&
        expiresAt != null &&
        now.isBefore(expiresAt);
    final remaining =
        expiresAt != null
            ? expiresAt.difference(now)
            : Duration.zero;

    final validityText =
        expiresAt != null
            ? DateFormat(
              'MMM d, yyyy • hh:mm:ss a',
            ).format(expiresAt)
            : 'No validity time set';

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (shopProvider.isUpdatePin) ...[
            LinearProgressIndicator(
              color: theme.lightModeColor.prColor200,
              backgroundColor: Colors.grey.shade200,
            ),
            const SizedBox(height: 12),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Colors.grey.shade300,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Current Access PIN',
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isValid
                                ? Colors.green.withValues(
                                  alpha: 0.14,
                                )
                                : Colors.red.withValues(
                                  alpha: 0.12,
                                ),
                        borderRadius: BorderRadius.circular(
                          12,
                        ),
                      ),
                      child: Text(
                        isValid
                            ? 'Active (${_formatRemaining(remaining)})'
                            : (expiresAt == null
                                ? 'Expired / Unset'
                                : 'Expired'),
                        style: TextStyle(
                          fontSize:
                              theme.mobileTexts.b4.fontSize,
                          fontWeight: FontWeight.bold,
                          color:
                              isValid
                                  ? Colors.green.shade800
                                  : Colors.red.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    SelectableText(
                      hasPin ? currentPin : '----',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 8,
                        color:
                            hasPin
                                ? Colors.black87
                                : Colors.grey.shade500,
                      ),
                    ),
                    Row(
                      spacing: 10,
                      children: [
                        if (authorization(
                          authorized:
                              Authorizations()
                                  .generateAccessPin,
                        ))
                          IconButton(
                            mouseCursor:
                                SystemMouseCursors.click,
                            tooltip: 'Refresh PIN',
                            onPressed:
                                shopProvider.isUpdatePin
                                    ? null
                                    : () =>
                                        _generateNewAccessPin(
                                          context,
                                        ),
                            icon: Icon(
                              Icons.refresh,
                              size: 28,
                              color:
                                  shopProvider.isUpdatePin
                                      ? Colors.grey.shade400
                                      : theme
                                          .lightModeColor
                                          .tertColor200,
                            ),
                          ),
                        IconButton(
                          mouseCursor:
                              SystemMouseCursors.click,
                          tooltip: 'Copy PIN',
                          onPressed:
                              hasPin
                                  ? () {
                                    copyToClipboard(
                                      context: context,
                                      text: currentPin,
                                      message:
                                          'Access PIN copied to clipboard',
                                    );
                                  }
                                  : null,
                          icon: Icon(
                            Icons.copy_rounded,
                            color:
                                hasPin
                                    ? theme
                                        .lightModeColor
                                        .prColor200
                                    : Colors.grey.shade400,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Last Validity Date & Time',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b4
                                      .fontSize,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            validityText,
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b3
                                      .fontSize,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _generateNewAccessPin(
  BuildContext context,
) async {
  final shopProvider = returnShopProvider();
  if (shopProvider.isUpdatePin) return;
  final theme = returnTheme(context, listen: false);
  final res = await shopProvider.generateNewShopPin();
  if (res != 1 && context.mounted) {
    showDialog(
      context: context,
      builder: (errorContext) {
        return InfoAlert(
          theme: theme,
          title: 'Update Failed',
          message:
              'Could not generate a new Access PIN. Please try again.',
        );
      },
    );
  }
}

void manageAccessPinAction({
  required BuildContext context,
}) {
  var theme = returnTheme(context, listen: false);
  final canGeneratePin = authorization(
    authorized: Authorizations().generateAccessPin,
  );
  showDialog(
    context: context,
    builder: (accessContext) {
      return DialogTemplate(
        theme: theme,
        title:
            canGeneratePin
                ? 'Manage Access PIN'
                : 'View Access PIN',
        message:
            canGeneratePin
                ? 'Generate a one-time 4-digit PIN valid for 4 minutes for restricted staff actions.'
                : 'View the current 4-digit Access PIN and its validity date & time.',
        cancelText: 'Close',
        showMainBottomActionButton: canGeneratePin,
        actionButtonText: 'Generate New PIN',
        action:
            canGeneratePin
                ? () => _generateNewAccessPin(accessContext)
                : () {},
        widget: const ManagePinWidget(),
      );
    },
  );
}
