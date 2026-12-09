import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';

// General Settings toggle for Services. Shown with the Manage Shop
// permission to non-store-keepers; available on every paid plan.
class ToggleManageServices extends StatelessWidget {
  const ToggleManageServices({super.key});

  void _onToggle(BuildContext context) {
    GeneralSettingsAuthAction().manageServices(
      context: context,
      action: () => _showConfirmDialog(context),
    );
  }

  void _showConfirmDialog(BuildContext context) {
    final theme = returnTheme(context, listen: false);
    final shopProvider = returnShopProvider();
    final isCurrentlyOn =
        shopProvider.userShop()?.manageServices ?? false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          message:
              isCurrentlyOn
                  ? 'You can no longer manage your services, are you sure you want to proceed?'
                  : 'You can now manage your services, are you sure you want to proceed?',
          title:
              isCurrentlyOn
                  ? 'Turn Off Services'
                  : 'Turn On Services',
          action: () async {
            Navigator.of(dialogContext).pop();
            await shopProvider.toggleManageServices();
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shopProvider = returnShopProvider(context: context);
    return Visibility(
      visible:
          authorization(
            authorized: Authorizations().manageShop,
          ) &&
          !isStoreKeeper(),
      child: SubWrapper(
        isVisible:
            !GeneralSettingsAuthAction().manageServices(
              context: context,
            ),
        mainWidget: NavListTileDesktopAlt(
          height: 18,
          action: () => _onToggle(context),
          endWidget: Builder(
            builder: (context) {
              if (shopProvider.manageServices) {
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
                boolValue:
                    shopProvider.userShop()?.manageServices ??
                    false,
                toggle: () => _onToggle(context),
                theme: theme,
              );
            },
          ),
          title: 'Manage Services',
          icon: Icons.miscellaneous_services_outlined,
        ),
      ),
    );
  }
}
