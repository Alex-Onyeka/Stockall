import 'package:flutter/material.dart';
import 'package:stockall/classes/business_session/business_session.dart';
import 'package:stockall/helpers/business_session_helper.dart';
import 'package:stockall/classes/temp_purchase/temp_purchase.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/buttons/main_button_p.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/purchases/components/purchase_payment_channel_selector.dart';

class PurchaseBottomTotalSection extends StatefulWidget {
  final TextEditingController priceController;
  final TextEditingController quantityController;
  final TempPurchase? purchase;
  final Function(bool value) toggleIsLoading;
  final Function(bool value) showSuccess;
  const PurchaseBottomTotalSection({
    super.key,
    required this.priceController,
    required this.quantityController,
    required this.purchase,
    required this.toggleIsLoading,
    required this.showSuccess,
  });

  @override
  State<PurchaseBottomTotalSection> createState() =>
      _PurchaseBottomTotalSectionState();
}

class _PurchaseBottomTotalSectionState
    extends State<PurchaseBottomTotalSection> {
  bool updateInventory = true;
  int paymentSelected = 2;
  int paymentChannelOption = 0; // 0 = Cash, 1 = Bank
  String? selectedBankName;

  void checkFields() async {
    if (returnPurchaseActionProvider()
        .purchaseListItems
        .isEmpty) {
      showDialog(
        context: context,
        builder: (context) {
          var theme = returnTheme(context);
          return InfoAlert(
            theme: theme,
            message:
                'No Item has been added to the List. Please add items to the list before proceeding',
            title: 'Empty List',
          );
        },
      );
    } else {
      showDialog(
        context: context,
        builder: (firstDialog) {
          paymentSelected = 2;
          paymentChannelOption = 0;
          selectedBankName = null;
          widget.priceController.text =
              returnPurchaseActionProvider()
                  .totalPurchaseAmount()
                  .toString();
          return StatefulBuilder(
            builder: (newContext, setStatee) {
              final theme = returnTheme(context, listen: false);
              final prColor = theme.lightModeColor.prColor300;
              return DialogTemplate(
                theme: theme,
                message:
                    widget.purchase != null
                        ? "Click on the button below to confirm and update this purchase."
                        : 'Set the payment amount and channel below.',
                title:
                    widget.purchase != null
                        ? "Confirm Purchase Update"
                        : 'Purchase Payment',
                action: () async {
                  showDialog(
                    context: context,
                    builder: (confirmDialog) {
                      return ConfirmationAlert(
                        theme: returnTheme(
                          context,
                          listen: false,
                        ),
                        message:
                            'You are about to record a purchase and update the items, are you sure you want to proceed?',
                        title: 'Proceed With Action',
                        action: () async {
                          final rawPaymentText =
                              widget.priceController.text
                                  .replaceAll(',', '')
                                  .trim();
                          final parsedPayment =
                              rawPaymentText.isEmpty
                                  ? null
                                  : double.tryParse(
                                    rawPaymentText,
                                  );
                          final capturedPaymentAmount =
                              (parsedPayment != null &&
                                      parsedPayment > 0)
                                  ? parsedPayment
                                  : null;
                          final capturedPaymentMethod =
                              PurchasePaymentChannelSelector.resolvePaymentMethod(
                                paymentOption:
                                    paymentChannelOption,
                                selectedBankName:
                                    selectedBankName,
                              );

                          Navigator.of(firstDialog).pop();
                          Navigator.of(confirmDialog).pop();

                          {
                            String? deptUuid;
                            String? deptName;
                            if (returnShopProvider()
                                    .userShop()
                                    ?.manageDepartments ==
                                true) {
                              try {
                                final d =
                                    returnDepartmentProvider()
                                        .currentDepartment();
                                deptUuid =
                                    widget
                                        .purchase
                                        ?.departmentUuid ??
                                    d?.uuid;
                                deptName =
                                    widget
                                        .purchase
                                        ?.departmentName ??
                                    d?.name;
                              } catch (_) {}
                            }
                            final canProceed =
                                await ensureBusinessOpenForRecord(
                                  context,
                                  recordType:
                                      BusinessSessionRecordTypes
                                          .purchases,
                                  departmentUuid: deptUuid,
                                  departmentName: deptName,
                                );
                            if (!canProceed) return;
                          }

                          widget.toggleIsLoading(true);

                          final purchaseProvider =
                              returnPurchaseActionProvider();
                          var res = await purchaseProvider
                              .createPurchaseAction(
                                purchase: widget.purchase,
                                updateInventory: true,
                                paymentMethod:
                                    capturedPaymentMethod,
                                paymentAmount:
                                    capturedPaymentAmount,
                              );
                          widget.toggleIsLoading(false);
                          if (res == 0) {
                            showDialog(
                              context: context,
                              builder: (context) {
                                return InfoAlert(
                                  theme: returnTheme(
                                    context,
                                    listen: false,
                                  ),
                                  message:
                                      'An Error Occoured while Creating this purchase. Please try again later.',
                                  title: 'An Error Occoured',
                                );
                              },
                            );
                            return;
                          }
                          widget.showSuccess(true);

                          Future.delayed(
                            const Duration(seconds: 2),
                            () {
                              if (context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                          );
                        },
                      );
                    },
                  );
                },
                widget: Visibility(
                  visible: widget.purchase == null,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Payment Type',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius:
                                  BorderRadius.circular(8),
                              border: Border.all(
                                color: Colors.grey.shade200,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _buildPayPill(
                                  label: 'Part',
                                  selected: paymentSelected == 1,
                                  color: prColor,
                                  onTap: () {
                                    setStatee(() {
                                      paymentSelected = 1;
                                      widget.priceController
                                          .clear();
                                    });
                                  },
                                ),
                                _buildPayPill(
                                  label: 'Full',
                                  selected: paymentSelected == 2,
                                  color: prColor,
                                  onTap: () {
                                    setStatee(() {
                                      paymentSelected = 2;
                                      widget
                                              .priceController
                                              .text =
                                          returnPurchaseActionProvider()
                                              .totalPurchaseAmount()
                                              .toString();
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      MoneyTextfield(
                        onChanged: (value) {
                          final parsed =
                              double.tryParse(
                                value.replaceAll(',', ''),
                              ) ??
                              0;
                          final total =
                              returnPurchaseActionProvider()
                                  .totalPurchaseAmount();
                          if (parsed < total) {
                            setStatee(() {
                              paymentSelected = 1;
                            });
                          }
                          if (parsed >= total) {
                            widget.priceController.text = total
                                .toStringAsFixed(0);
                            setStatee(() {
                              paymentSelected = 2;
                            });
                          }
                        },
                        showTitle: false,
                        title: 'Amount',
                        hint: 'Enter Amount',
                        controller: widget.priceController,
                        theme: theme,
                      ),
                      PurchasePaymentChannelSelector(
                        paymentOption: paymentChannelOption,
                        selectedBankName: selectedBankName,
                        onOptionChanged: (val) {
                          setStatee(() {
                            paymentChannelOption = val;
                            if (val == 0) {
                              selectedBankName = null;
                            }
                          });
                        },
                        onBankSelected: (bank) {
                          setStatee(() {
                            selectedBankName = bank;
                          });
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ).then((_) {
        widget.priceController.clear();
      });
    }
  }

  Widget _buildPayPill({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: selected ? color : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color:
                selected ? Colors.white : Colors.grey.shade700,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final prColor = theme.lightModeColor.prColor300;
    final purchaseAction = returnPurchaseActionProvider(
      context: context,
    );
    final itemCount = purchaseAction.purchaseListItems.length;
    final isCustomTotal =
        purchaseAction.customTotalAmount != null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey.shade200),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Amount',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    Text(
                      '$itemCount ${itemCount == 1 ? 'item' : 'items'} selected',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Material(
                      color:
                          isCustomTotal
                              ? Colors.purple.shade50
                              : const Color(0xFFF5F6F8),
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        mouseCursor: SystemMouseCursors.click,
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          widget.priceController.text =
                              returnPurchaseActionProvider()
                                  .totalPurchaseAmount()
                                  .toString();
                          showDialog(
                            context: context,
                            builder: (dialogContext) {
                              return DialogTemplate(
                                theme: theme,
                                message:
                                    'Enter a custom total value to override the calculated total.',
                                title: 'Set Custom Total',
                                action: () {
                                  if (widget
                                      .priceController
                                      .text
                                      .isNotEmpty) {
                                    returnPurchaseActionProvider()
                                        .setCustomTotalAmount(
                                          double.tryParse(
                                                widget
                                                    .priceController
                                                    .text
                                                    .replaceAll(
                                                      ',',
                                                      '',
                                                    ),
                                              ) ??
                                              0,
                                        );
                                    Navigator.of(
                                      dialogContext,
                                    ).pop();
                                  }
                                },
                                widget: MoneyTextfield(
                                  title: 'Total',
                                  hint: 'Enter Total',
                                  controller:
                                      widget.priceController,
                                  theme: theme,
                                ),
                              );
                            },
                          ).then((_) {
                            widget.priceController.clear();
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 6,
                            children: [
                              if (isCustomTotal)
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1.5,
                                      ),
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.purple.shade100,
                                    borderRadius:
                                        BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'Custom',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight:
                                          FontWeight.w700,
                                      color:
                                          Colors.purple.shade800,
                                    ),
                                  ),
                                ),
                              Text(
                                formatMoneyBig(
                                  amount:
                                      purchaseAction
                                          .totalPurchaseAmount(),
                                  context: context,
                                ),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: prColor,
                                ),
                              ),
                              Icon(
                                Icons.mode_edit_outlined,
                                size: 15,
                                color: Colors.grey.shade600,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (isCustomTotal)
                      Material(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          mouseCursor: SystemMouseCursors.click,
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (confirmContext) {
                                return ConfirmationAlert(
                                  theme: theme,
                                  message:
                                      'You are about to cancel the custom total price, and return to the original total price. Are you sure you want to proceed?',
                                  title: 'Reset Total Price',
                                  action: () {
                                    returnPurchaseActionProvider()
                                        .setCustomTotalAmount(
                                          null,
                                        );
                                    Navigator.of(
                                      confirmContext,
                                    ).pop();
                                  },
                                );
                              },
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(6.5),
                            child: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: Colors.red.shade600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            MainButtonP(
              themeProvider: theme,
              action: () {
                checkFields();
              },
              text:
                  widget.purchase != null
                      ? 'Update Purchase'
                      : 'Create Purchase',
            ),
          ],
        ),
      ),
    );
  }
}
