import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_cart/temp_cart.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/pin_code_widget/my_pin_code_widget.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/online_carts_provider.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Prompts the user to close/remove [cartItem] from the queue.
/// When Online Carts is enabled, lets the user choose between removing the
/// cart from this device's queue only (keeping it in the cloud) or deleting
/// it from both this device and the cloud.
void showCloseCartDialog({
  required BuildContext context,
  required TempCart cartItem,
  required ThemeProvider theme,
}) {
  if (cartItem.id == null) return;

  if (!OnlineCartsProvider().isFeatureEnabled) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          message:
              'You are about to Delete Entire Cart from the Queue, This action can not be reversed are you sure you want to proceed?',
          title: 'Are you sure?',
          action: () async {
            if (cartItem.cartItems.isNotEmpty &&
                returnShopProvider().userShop()?.trackCart == true) {
              final res = await pinCodeActionWithComment(
                isMain: true,
                context: dialogContext,
              );
              if (!res.verified || !dialogContext.mounted) return;
            }
            if (!dialogContext.mounted) return;
            await returnSalesProvider().deleteCart(
              cartId: cartItem.id!,
              context: dialogContext,
            );
            if (dialogContext.mounted) {
              Navigator.of(dialogContext).pop();
            }
          },
        );
      },
    );
    return;
  }

  bool deleteFromCloud = false;
  showDialog(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (stCtx, setDialogState) {
          return DialogTemplate(
            theme: theme,
            title: 'Close Cart',
            message:
                'Choose whether to remove this cart from your device only or delete it from the cloud.',
            actionButtonText: 'Proceed',
            action: () {
              final shouldDeleteCloud = deleteFromCloud;
              showDialog(
                context: context,
                builder: (confirmContext) {
                  return ConfirmationAlert(
                    theme: theme,
                    title:
                        shouldDeleteCloud
                            ? 'Delete From Cloud?'
                            : 'Remove From Queue?',
                    message:
                        shouldDeleteCloud
                            ? 'This will permanently delete this cart from your device and from the cloud for all staff. Are you sure you want to proceed?'
                            : 'This will remove the cart from your device only. Other staff can still view and continue it from the cloud.',
                    action: () async {
                      Navigator.of(confirmContext).pop();
                      if (shouldDeleteCloud &&
                          cartItem.cartItems.isNotEmpty &&
                          returnShopProvider().userShop()?.trackCart == true) {
                        final res = await pinCodeActionWithComment(
                          isMain: true,
                          context: dialogContext,
                        );
                        if (!res.verified || !dialogContext.mounted) return;
                      }
                      if (!dialogContext.mounted) return;
                      await returnSalesProvider().deleteCart(
                        cartId: cartItem.id!,
                        context: dialogContext,
                        deleteFromCloud: shouldDeleteCloud,
                      );
                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                    },
                  );
                },
              );
            },
            widget: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: [
                  _CloseCartOptionCard(
                    theme: theme,
                    selected: !deleteFromCloud,
                    icon: Icons.phonelink_erase_rounded,
                    title: 'Remove from My Queue Only',
                    subtitle:
                        'Close this cart on your device while keeping it in the cloud for other staff.',
                    onTap: () => setDialogState(() => deleteFromCloud = false),
                  ),
                  _CloseCartOptionCard(
                    theme: theme,
                    selected: deleteFromCloud,
                    icon: Icons.cloud_off_rounded,
                    title: 'Delete from Cloud & Queue',
                    subtitle:
                        'Permanently delete this cart from your device and from the cloud.',
                    isDestructive: true,
                    onTap: () => setDialogState(() => deleteFromCloud = true),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

class _CloseCartOptionCard extends StatelessWidget {
  final ThemeProvider theme;
  final bool selected;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDestructive;
  final VoidCallback onTap;

  const _CloseCartOptionCard({
    required this.theme,
    required this.selected,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.isDestructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent =
        isDestructive ? Colors.red.shade600 : theme.lightModeColor.prColor300;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:
                selected
                    ? accent.withValues(alpha: 0.08)
                    : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  selected
                      ? accent.withValues(alpha: 0.6)
                      : Colors.grey.shade200,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: selected ? accent : Colors.grey.shade400,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 3,
                  children: [
                    Row(
                      spacing: 6,
                      children: [
                        Icon(icon, size: 16, color: accent),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              fontWeight: FontWeight.bold,
                              color:
                                  isDestructive && selected
                                      ? Colors.red.shade700
                                      : Colors.grey.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
