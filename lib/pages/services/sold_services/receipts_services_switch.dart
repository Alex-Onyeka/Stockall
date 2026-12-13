import 'package:flutter/material.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/local_database/services_view_prefs/services_view_prefs.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// Receipts/Services switch for the Sales page. It uses the remembered
// sales choice (ServicesViewPrefs), and is shown only when Services
// is on (shop switch and plan).
class ReceiptsServicesSwitch extends StatelessWidget {
  final ThemeProvider theme;
  final String firstLabel;
  final bool? showsServicesOverride;
  // Called after the choice is saved, so the page can follow.
  final void Function(bool showServices)? onChanged;

  const ReceiptsServicesSwitch({
    super.key,
    required this.theme,
    this.firstLabel = 'Receipts',
    this.showsServicesOverride,
    this.onChanged,
  });

  static bool showsServicesNow() =>
      ServicesViewPrefs().salesShowsServicesNow();

  @override
  Widget build(BuildContext context) {
    if (!returnShopProvider().isServicesOn()) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: ServicesViewPrefs(),
      builder: (context, _) {
        final selected = (showsServicesOverride ?? showsServicesNow()) ? 1 : 0;
        Future<void> choose(bool showServices) async {
          if (showsServicesOverride == null) {
            await ServicesViewPrefs().setSalesShowsServices(
              shopId(),
              showServices,
            );
          }
          onChanged?.call(showServices);
        }

        return Row(
          children: [
            Expanded(
              child: DiscountSelectionTab(
                key: const ValueKey('salesSwitchReceipts'),
                genNum: selected,
                myNum: 0,
                title: firstLabel,
                theme: theme,
                action: () => choose(false),
              ),
            ),
            Expanded(
              child: DiscountSelectionTab(
                key: const ValueKey('salesSwitchServices'),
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
