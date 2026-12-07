import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';

// General Settings toggle for rooms and bookings. Shown with the Manage
// Shop permission to non-store-keepers (like Services); available from
// the Basic plan up.
class ToggleManageHotel extends StatelessWidget {
  const ToggleManageHotel({super.key});

  void _onToggle(BuildContext context) {
    GeneralSettingsAuthAction().manageHotel(
      context: context,
      action: () => _showConfirmDialog(context),
    );
  }

  void _showConfirmDialog(BuildContext context) {
    final theme = returnTheme(context, listen: false);
    final shopProvider = returnShopProvider();
    final isOn = shopProvider.userShop()?.manageHotel ?? false;

    showDialog(
      context: context,
      builder: (dialogContext) {
        return ConfirmationAlert(
          theme: theme,
          message:
              isOn
                  ? 'You can no longer manage rooms and bookings, are you sure you want to proceed?'
                  : 'You can now manage rooms and bookings, are you sure you want to proceed?',
          title: isOn ? 'Turn Off Hotel' : 'Turn On Hotel',
          action: () async {
            Navigator.of(dialogContext).pop();
            final result = await shopProvider.toggleManageHotel();
            if (result != 1 && context.mounted) {
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                SnackBar(
                  backgroundColor: Colors.red.shade700,
                  content: Text(
                    'Manage Hotel could not be turned ${isOn ? 'off' : 'on'}. Please check your connection and try again.',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b3.fontSize,
                    ),
                  ),
                ),
              );
            }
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
          authorization(authorized: Authorizations().manageShop) &&
          authorization(authorized: Authorizations().toggleManageHotel) &&
          !isStoreKeeper(),
      child: SubWrapper(
        isVisible:
            !GeneralSettingsAuthAction().manageHotel(context: context),
        mainWidget: NavListTileDesktopAlt(
          height: 18,
          action: () => _onToggle(context),
          endWidget: Builder(
            builder: (context) {
              if (shopProvider.manageHotelLoading) {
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
                boolValue: shopProvider.userShop()?.manageHotel ?? false,
                toggle: () => _onToggle(context),
                theme: theme,
              );
            },
          ),
          title: 'Manage Hotel',
          icon: Icons.hotel_rounded,
        ),
      ),
    );
  }
}
