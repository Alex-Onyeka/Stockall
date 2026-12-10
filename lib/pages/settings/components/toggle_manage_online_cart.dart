import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';

class ToggleManageOnlineCart extends StatelessWidget {
  const ToggleManageOnlineCart({super.key});

  void _confirmToggle(BuildContext context) {
    final theme = returnTheme(context, listen: false);
    GeneralSettingsAuthAction().manageOnlineCartAction(
      context: context,
      action: () {
        final shopProvider = returnShopProvider();
        final isEnabled = shopProvider.userShop()?.manageOnlineCart ?? false;
        showDialog(
          context: context,
          builder: (dialogContext) {
            return ConfirmationAlert(
              theme: theme,
              title:
                  isEnabled
                      ? 'Turn Off Manage Online Cart'
                      : 'Turn On Manage Online Cart',
              message:
                  isEnabled
                      ? 'Carts will no longer sync online across devices. Are you sure you want to proceed?'
                      : 'Carts will sync offline-first and online across devices so permitted managers can view and check out staff carts. Are you sure you want to proceed?',
              action: () async {
                Navigator.of(dialogContext).pop();
                await shopProvider.toggleManageOnlineCart();
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Visibility(
      visible: authorization(
        authorized: Authorizations().toggleManageOnlineCart,
      ),
      child: SubWrapper(
        isVisible:
            !GeneralSettingsAuthAction().manageOnlineCartAction(
              context: context,
            ),
        mainWidget: NavListTileDesktopAlt(
          height: 18,
          action: () => _confirmToggle(context),
          endWidget: Builder(
            builder: (context) {
              final shopProvider = returnShopProvider(context: context);
              if (shopProvider.isManageOnlineCartLoading) {
                return SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(
                    color: theme.lightModeColor.secColor200,
                    strokeWidth: 2,
                  ),
                );
              }
              return MyToggleButton(
                isSmall: true,
                boolValue: shopProvider.userShop()?.manageOnlineCart ?? false,
                toggle: () => _confirmToggle(context),
                theme: theme,
              );
            },
          ),
          title: 'Manage Online Cart',
          icon: Icons.cloud_sync_outlined,
        ),
      ),
    );
  }
}
