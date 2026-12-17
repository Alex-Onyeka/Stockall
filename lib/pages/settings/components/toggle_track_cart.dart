import 'package:flutter/material.dart';
import 'package:stockall/classes/cart_pin_settings/cart_pin_settings.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/constants/subscription/subscription_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

class ToggleTrackCart extends StatelessWidget {
  const ToggleTrackCart({super.key});

  void _openManageCartOperationsDialog(BuildContext context) {
    GeneralSettingsAuthAction().trackCart(
      context: context,
      action: () {
        showDialog(
          context: context,
          builder: (_) => const ManageCartOperationsDialog(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Visibility(
      visible: authorization(
        authorized: Authorizations().toggleTrackCart,
      ),
      child: SubWrapper(
        isVisible:
            !GeneralSettingsAuthAction().trackCart(
              context: context,
            ),
        mainWidget: NavListTileDesktopAlt(
          height: 18,
          action: () => _openManageCartOperationsDialog(context),
          endWidget: Builder(
            builder: (context) {
              if (returnShopProvider(
                context: context,
              ).isTrackCartLoading) {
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
                      ).userShop()?.trackCart ??
                      false,
                  toggle: () => _openManageCartOperationsDialog(context),
                  theme: theme,
                );
              }
            },
          ),
          title: 'Manage Cart Operations',
          icon: Icons.shopping_cart_checkout_sharp,
        ),
      ),
    );
  }
}

class ManageCartOperationsDialog extends StatefulWidget {
  const ManageCartOperationsDialog({super.key});

  @override
  State<ManageCartOperationsDialog> createState() =>
      _ManageCartOperationsDialogState();
}

class _ManageCartOperationsDialogState
    extends State<ManageCartOperationsDialog> {
  late bool _trackCartEnabled;
  late Map<CartPinActivity, CartPinRequirement> _rules;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final shop = returnShopProvider().userShop();
    _trackCartEnabled = shop?.trackCart == true;
    _rules = {
      for (final activity in CartPinActivity.values)
        activity: configuredCartPinRequirement(shop, activity),
    };
  }

  Future<void> _save(ThemeProvider theme) async {
    if (_saving) return;
    setState(() => _saving = true);
    final res = await returnShopProvider().updateTrackCartSettings(
      trackCart: _trackCartEnabled,
      cartPinRules: serializeCartPinRules(_rules),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res != 1) {
      showDialog(
        context: context,
        builder:
            (_) => InfoAlert(
              theme: theme,
              title: 'Save Failed',
              message:
                  'Could not update Manage Cart Operations settings. Please try again.',
            ),
      );
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shop = returnShopProvider(context: context).userShop();
    final activities = visibleCartPinActivities(shop);

    return DialogTemplate(
      theme: theme,
      title: 'Manage Cart Operations',
      message:
          'Track cart changes and choose which cart operations require a PIN.',
      actionButtonText: _saving ? 'Saving...' : 'Save',
      action: () => _save(theme),
      widget: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            'Manage Cart Operations',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey.shade900,
                            ),
                          ),
                          Text(
                            _trackCartEnabled
                                ? 'Cart tracking is enabled'
                                : 'Turn on to track cart operations and configure PIN rules',
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    MyToggleButton(
                      isSmall: true,
                      boolValue: _trackCartEnabled,
                      theme: theme,
                      toggle: () {
                        setState(() {
                          _trackCartEnabled = !_trackCartEnabled;
                        });
                      },
                    ),
                  ],
                ),
              ),
              if (_trackCartEnabled) ...[
                const SizedBox(height: 16),
                Text(
                  'Cart PIN Management',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b2.fontSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade900,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < activities.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: Colors.grey.shade200,
                          ),
                        _CartPinRuleRow(
                          theme: theme,
                          activity: activities[i],
                          selected:
                              _rules[activities[i]] ??
                              activities[i].defaultRequirement,
                          onSelected: (value) {
                            setState(() {
                              _rules[activities[i]] = value;
                            });
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CartPinRuleRow extends StatelessWidget {
  final ThemeProvider theme;
  final CartPinActivity activity;
  final CartPinRequirement selected;
  final ValueChanged<CartPinRequirement> onSelected;

  const _CartPinRuleRow({
    required this.theme,
    required this.activity,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Text(
              activity.label,
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade800,
              ),
            ),
          ),
          PopupMenuButton<CartPinRequirement>(
            offset: const Offset(-20, 30),
            color: Colors.white,
            onSelected: onSelected,
            itemBuilder: (context) {
              return [
                for (final option in CartPinRequirement.values)
                  PopupMenuItem<CartPinRequirement>(
                    value: option,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        spacing: 12,
                        children: [
                          Text(
                            option.label,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              fontWeight:
                                  selected == option ? FontWeight.bold : null,
                            ),
                          ),
                          Visibility(
                            visible: selected == option,
                            child: Icon(
                              Icons.check,
                              size: 17,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ];
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Text(
                    selected.label,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.w600,
                      color:
                          selected == CartPinRequirement.none
                              ? Colors.grey.shade600
                              : theme.lightModeColor.prColor300,
                    ),
                  ),
                  Icon(
                    Icons.more_vert_rounded,
                    size: 16,
                    color: Colors.grey.shade700,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
