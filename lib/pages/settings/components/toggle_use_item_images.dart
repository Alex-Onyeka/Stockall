import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';

class ToggleUseItemImages extends StatelessWidget {
  const ToggleUseItemImages({super.key});

  @override
  Widget build(BuildContext context) {
    var theme = returnTheme(context);
    return Visibility(
      visible:
          authorization(
            authorized: Authorizations().manageShop,
          ) &&
          !isStoreKeeper(),
      child: SubWrapper(
        isVisible:
            !GeneralSettingsAuthAction().useItemImagesAction(
              context: context,
            ),
        mainWidget: NavListTileDesktopAlt(
          height: 18,
          action: () => _handleToggle(context, theme),
          endWidget: Builder(
            builder: (context) {
              if (returnShopProvider(
                context: context,
              ).isUseItemImagesLoading) {
                return SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(
                    color: theme.lightModeColor.secColor200,
                    strokeWidth: 2,
                  ),
                );
              } else {
                return MyToggleButton(
                  isSmall: true,
                  boolValue:
                      returnShopProvider(
                        context: context,
                      ).userShop()?.useItemImages ??
                      false,
                  toggle: () => _handleToggle(context, theme),
                  theme: theme,
                );
              }
            },
          ),
          title: 'Use Item Images',
          icon: Icons.image_outlined,
        ),
      ),
    );
  }

  void _handleToggle(BuildContext context, dynamic theme) {
    GeneralSettingsAuthAction().useItemImagesAction(
      context: context,
      action: () {
        var shopProvider = returnShopProvider();
        final isEnabled =
            shopProvider.userShop()?.useItemImages ?? false;
        showDialog(
          context: context,
          builder: (context) {
            return ConfirmationAlert(
              theme: theme,
              message:
                  isEnabled
                      ? 'Item images will be hidden across product tiles, cart items, and details pages (existing images will be preserved). Are you sure you want to proceed?'
                      : 'You can now upload and display images for products and storage items. Are you sure you want to proceed?',
              title:
                  isEnabled
                      ? 'Turn Off Item Images'
                      : 'Turn On Item Images',
              action: () async {
                Navigator.of(context).pop();
                shopProvider.toggleUseItemImages();
              },
            );
          },
        );
      },
    );
  }
}
