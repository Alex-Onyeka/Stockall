import 'package:flutter/material.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/major/drawer_widget/platforms/my_drawer_widget_desktop.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/components/toggle_button/my_toggle_button.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';

class ManageServiceCharge extends StatelessWidget {
  const ManageServiceCharge({super.key});

  void _openDialog(BuildContext context) {
    final shop = returnShopProvider().userShop();
    bool useServiceCharge = shop?.useServiceCharge ?? false;
    final controller = TextEditingController(
      text:
          (shop?.serviceChargePercent != null &&
                  shop!.serviceChargePercent! > 0)
              ? (shop.serviceChargePercent! ==
                      shop.serviceChargePercent!
                          .truncateToDouble()
                  ? shop.serviceChargePercent!
                      .toInt()
                      .toString()
                  : shop.serviceChargePercent!.toString())
              : '',
    );
    String? errorText;

    showDialog(
      context: context,
      builder: (dialogContext) {
        final theme = returnTheme(dialogContext);
        return StatefulBuilder(
          builder: (stateContext, setDialogState) {
            return DialogTemplate(
              theme: theme,
              title: 'Manage Service Charge',
              message:
                  'Enable or disable a percentage service charge added to every receipt.',
              actionButtonText: 'Save',
              action: () async {
                showDialog(
                  context: context,
                  builder: (confirmContext) {
                    return ConfirmationAlert(
                      theme: theme,
                      message:
                          'You are about to update your service charge. Are you sure you want to Proceed?',
                      title: 'Update Service Charge',
                      action: () async {
                        double? parsedPct;
                        if (useServiceCharge) {
                          parsedPct = double.tryParse(
                            controller.text.trim(),
                          );
                          if (parsedPct == null ||
                              parsedPct <= 0 ||
                              parsedPct > 100) {
                            setDialogState(() {
                              errorText =
                                  'Enter a valid percentage between 0 and 100';
                            });
                            return;
                          }
                        } else {
                          parsedPct = double.tryParse(
                            controller.text.trim(),
                          );
                        }

                        Navigator.of(dialogContext).pop();
                        await returnShopProvider()
                            .updateServiceCharge(
                              useServiceCharge:
                                  useServiceCharge,
                              serviceChargePercent:
                                  parsedPct,
                            );
                      },
                    );
                  },
                );
              },
              widget: Container(
                padding: EdgeInsets.symmetric(
                  vertical: useServiceCharge ? 20 : 15,
                  horizontal: useServiceCharge ? 15 : 15,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(5),
                  color: Colors.grey.shade100,
                ),
                child: Column(
                  // spacing: 10,
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Use Service Charge',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        MyToggleButton(
                          isSmall: true,
                          theme: theme,
                          boolValue: useServiceCharge,
                          toggle: () {
                            setDialogState(() {
                              useServiceCharge =
                                  !useServiceCharge;
                              errorText = null;
                            });
                          },
                        ),
                      ],
                    ),
                    if (useServiceCharge) ...[
                      const SizedBox(height: 20),
                      EditCartTextField(
                        title: 'title',
                        hint: '5%',
                        controller: controller,
                        theme: theme,
                        autoFocus: true,
                        discount: true,
                        showTitle: false,
                        onChanged: (_) {
                          if (errorText != null) {
                            setDialogState(
                              () => errorText = null,
                            );
                          }
                        },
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
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final shopProvider = returnShopProvider(
      context: context,
    );
    return Visibility(
      visible: authorization(
        authorized: Authorizations().manageServiceCharge,
      ),
      child: NavListTileDesktopAlt(
        height: 18,
        action: () => _openDialog(context),
        endWidget:
            shopProvider.isServiceChargeLoading
                ? SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(
                    color: theme.lightModeColor.secColor200,
                    strokeWidth: 2,
                  ),
                )
                : null,
        title: 'Manage Service Charge',
        icon: Icons.percent_rounded,
      ),
    );
  }
}
