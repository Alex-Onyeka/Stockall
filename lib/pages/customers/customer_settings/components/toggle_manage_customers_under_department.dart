import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

class ToggleManageCustomersUnderDepartment extends StatelessWidget {
  const ToggleManageCustomersUnderDepartment({super.key});

  void _confirmToggle(BuildContext context) {
    final theme = returnTheme(context, listen: false);
    final shopProvider = returnShopProvider();
    final isCurrentlyOn =
        shopProvider.userShop()?.manageCustomersUnderDepartment ?? true;
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return ConfirmationAlert(
          theme: theme,
          title:
              isCurrentlyOn
                  ? 'Turn Off Customers Under Department'
                  : 'Turn On Customers Under Department',
          message:
              isCurrentlyOn
                  ? 'Customers will be shared across all departments, and Customer Details will show all their records regardless of department. Are you sure you want to proceed?'
                  : 'Customers will be separated by department based on your department rules. Are you sure you want to proceed?',
          action: () async {
            Navigator.of(dialogCtx).pop();
            await shopProvider.toggleManageCustomersUnderDepartment();
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shopProvider = returnShopProvider(context: context);
    final shop = shopProvider.userShop();
    final departmentsOn = shop?.manageDepartments == true;
    if (!departmentsOn) return const SizedBox.shrink();

    final isAllowed =
        authorization(
          authorized: Authorizations().toggleManageCustomersAccount,
        ) ||
        authorization(authorized: Authorizations().viewAllDepartments);

    return Visibility(
      visible: isAllowed,
      child: NavListTileDesktopAlt(
        height: 18,
        action: () => _confirmToggle(context),
        endWidget: Builder(
          builder: (context) {
            if (shopProvider.manageCustomersUnderDepartmentLoading) {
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
              boolValue: shop?.manageCustomersUnderDepartment ?? true,
              toggle: () => _confirmToggle(context),
              theme: theme,
            );
          },
        ),
        title: 'Manage Customers Under Department',
        icon: Icons.apartment_rounded,
      ),
    );
  }
}
