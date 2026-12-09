import 'package:flutter/material.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/local_database/services_view_prefs/services_view_prefs.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// Items/Services switch for the Add Item picker and the desktop
// item pane. It uses the remembered choice the Items page uses,
// and is shown only when Services is on (shop switch and plan).
class ItemsServicesSwitch extends StatelessWidget {
  final ThemeProvider theme;
  // Called after the choice is saved, so the list can follow.
  final void Function(bool showServices)? onChanged;

  const ItemsServicesSwitch({
    super.key,
    required this.theme,
    this.onChanged,
  });

  static bool showsServicesNow() =>
      ServicesViewPrefs().itemsShowsServicesNow();

  @override
  Widget build(BuildContext context) {
    if (!returnShopProvider().isServicesOn()) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: ServicesViewPrefs(),
      builder: (context, _) {
        final selected = showsServicesNow() ? 1 : 0;
        Future<void> choose(bool showServices) async {
          await ServicesViewPrefs().setItemsShowsServices(
            shopId(),
            showServices,
          );
          onChanged?.call(showServices);
        }

        return Row(
          children: [
            Expanded(
              child: DiscountSelectionTab(
                key: const ValueKey('itemsSwitchItems'),
                genNum: selected,
                myNum: 0,
                title: 'Items',
                theme: theme,
                action: () => choose(false),
              ),
            ),
            Expanded(
              child: DiscountSelectionTab(
                key: const ValueKey('itemsSwitchServices'),
                genNum: selected,
                myNum: 1,
                title: 'Services',
                theme: theme,
                action: () => choose(true),
              ),
            ),
          ],
        );
      },
    );
  }
}
