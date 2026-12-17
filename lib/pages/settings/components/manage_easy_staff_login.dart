import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/authentication/components/email_text_field.dart';
import 'package:stockall/services/easy_staff_login_service.dart';

/// Settings tile for linking this device to a shop for Easy Staff PIN Login.
class ManageEasyStaffLoginTile extends StatefulWidget {
  const ManageEasyStaffLoginTile({super.key});

  @override
  State<ManageEasyStaffLoginTile> createState() =>
      _ManageEasyStaffLoginTileState();
}

class _ManageEasyStaffLoginTileState
    extends State<ManageEasyStaffLoginTile> {
  EasyStaffLoginConfig? _config;

  @override
  void initState() {
    super.initState();
    _loadConfig();
  }

  Future<void> _loadConfig() async {
    final cfg = await EasyStaffLoginService().getConfig();
    if (mounted) {
      setState(() => _config = cfg);
    }
  }

  Future<void> _openDialog() async {
    await showManageEasyStaffLoginDialog(
      context: context,
      initialConfig: _config,
    );
    await _loadConfig();
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final isLinked = _config != null;

    return NavListTileDesktopAlt(
      height: 18,
      action: _openDialog,
      title: 'Manage Easy Staff Login',
      icon: Icons.badge_outlined,
      endWidget:
          isLinked
              ? Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(
                    alpha: 0.14,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Linked',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b5.fontSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade800,
                  ),
                ),
              )
              : null,
    );
  }
}

Future<void> showManageEasyStaffLoginDialog({
  required BuildContext context,
  EasyStaffLoginConfig? initialConfig,
}) async {
  final existing =
      initialConfig ??
      await EasyStaffLoginService().getConfig();
  if (!context.mounted) return;

  final theme = returnTheme(context, listen: false);
  final emailController = TextEditingController(
    text: existing?.ownerEmail ?? '',
  );
  final shopCodeController = TextEditingController(
    text: existing != null ? '${existing.shopId}' : '',
  );

  bool isSaving = false;
  String? errorMessage;
  EasyStaffLoginConfig? currentConfig = existing;

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> handleSave() async {
            if (isSaving) return;
            final email = emailController.text.trim();
            final rawCode = shopCodeController.text.trim();

            if (email.isEmpty || rawCode.isEmpty) {
              setDialogState(() {
                errorMessage =
                    'Please enter both the Shop Owner Email and Shop Code.';
              });
              return;
            }
            if (!isValidEmail(email)) {
              setDialogState(() {
                errorMessage =
                    'Please enter a valid email address.';
              });
              return;
            }
            if (EasyStaffLoginService.parseShopCode(
                  rawCode,
                ) ==
                null) {
              setDialogState(() {
                errorMessage =
                    'Please enter a valid numeric Shop Code without leading zeros (e.g. 232).';
              });
              return;
            }

            setDialogState(() {
              isSaving = true;
              errorMessage = null;
            });

            final result = await EasyStaffLoginService()
                .linkShop(
                  ownerEmail: email,
                  rawShopCode: rawCode,
                );

            if (!dialogContext.mounted) return;

            if (result.ok) {
              Navigator.of(dialogContext).pop();
              if (context.mounted) {
                showDialog(
                  context: context,
                  builder:
                      (infoCtx) => InfoAlert(
                        theme: theme,
                        title: 'Shop Linked',
                        message:
                            '${result.message} Staff members using PIN login can now pick their name on the login screen.',
                      ),
                );
              }
            } else {
              setDialogState(() {
                isSaving = false;
                errorMessage = result.message;
              });
            }
          }

          Future<void> handleUnlink() async {
            if (isSaving) return;
            await showDialog(
              context: dialogContext,
              builder:
                  (confirmCtx) => ConfirmationAlert(
                    theme: theme,
                    title: 'Unlink Easy Staff Login?',
                    message:
                        'Staff names will no longer be listed on this device\'s PIN login screen. You can link a shop again anytime.',
                    actionButtonText: 'Unlink',
                    action: () async {
                      Navigator.of(confirmCtx).pop();
                      await EasyStaffLoginService()
                          .clearConfig();
                      if (dialogContext.mounted) {
                        setDialogState(() {
                          currentConfig = null;
                          emailController.clear();
                          shopCodeController.clear();
                          errorMessage = null;
                        });
                      }
                    },
                  ),
            );
          }

          return DialogTemplate(
            theme: theme,
            title: 'Manage Easy Staff Login',
            message:
                'Link this device to a shop so PIN staff can tap their name on the login screen and enter their 4-digit PIN.',
            actionButtonText:
                isSaving ? 'Saving...' : 'Save',
            cancelText: 'Close',
            action: handleSave,
            widget: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  if (isSaving) ...[
                    LinearProgressIndicator(
                      color:
                          theme.lightModeColor.prColor200,
                      backgroundColor: Colors.grey.shade200,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (currentConfig != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(
                          6,
                        ),
                        border: Border.all(
                          color: Colors.green.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons
                                .check_circle_outline_rounded,
                            size: 18,
                            color: Colors.green.shade700,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                                  CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Currently Linked: ${currentConfig!.shopName ?? 'Shop #${currentConfig!.shopId}'}',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b4
                                            .fontSize,
                                    fontWeight:
                                        FontWeight.bold,
                                    color:
                                        Colors
                                            .green
                                            .shade900,
                                  ),
                                ),
                                Text(
                                  'Code: ${currentConfig!.shopId} • ${currentConfig!.ownerEmail}',
                                  style: TextStyle(
                                    fontSize:
                                        theme
                                            .mobileTexts
                                            .b5
                                            .fontSize,
                                    color:
                                        Colors
                                            .green
                                            .shade800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed:
                                isSaving
                                    ? null
                                    : handleUnlink,
                            style: TextButton.styleFrom(
                              foregroundColor:
                                  Colors.red.shade700,
                              padding:
                                  const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                              minimumSize: Size.zero,
                              tapTargetSize:
                                  MaterialTapTargetSize
                                      .shrinkWrap,
                            ),
                            child: Text(
                              'Unlink',
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  EmailTextField(
                    controller: emailController,
                    theme: theme,
                    isEmail: true,
                    hint: 'Enter Shop Owner Email',
                    title: 'Official Shop Owner Email',
                  ),
                  const SizedBox(height: 14),
                  EditCartTextField(
                    title: 'Shop Id',
                    hint: 'Enter Shop Id',
                    controller: shopCodeController,
                    theme: theme,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(
                        6,
                      ),
                      border: Border.all(
                        color: Colors.amber.shade200,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 15,
                          color: Colors.amber.shade900,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Find your Shop Code on the Shop Details page. Remove any zeros at the beginning — for example, if your Shop Code is shown as 00232, enter only 232.',
                            style: TextStyle(
                              fontSize:
                                  theme
                                      .mobileTexts
                                      .b5
                                      .fontSize,
                              color: Colors.amber.shade900,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(
                          6,
                        ),
                        border: Border.all(
                          color: Colors.red.shade200,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 16,
                            color: Colors.red.shade700,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              errorMessage!,
                              style: TextStyle(
                                fontSize:
                                    theme
                                        .mobileTexts
                                        .b4
                                        .fontSize,
                                color: Colors.red.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    },
  );

  emailController.dispose();
  shopCodeController.dispose();
}
