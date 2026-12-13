import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/payment_entry/payment_method.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/subscription/general_settings_auth.dart';
import 'package:stockall/main.dart';

/// Scales [entries] proportionally so their total equals [targetTotal] without
/// losing payment method proportions or introducing rounding drift.
List<PaymentEntry> scalePaymentsToTotal(
  List<PaymentEntry> entries,
  double targetTotal,
) {
  final positive = entries.where((e) => e.amount > 0).toList();
  if (positive.isEmpty || targetTotal <= 0) return const [];
  final currentSum = positive.fold<double>(0.0, (s, e) => s + e.amount);
  if (currentSum <= 0) return const [];
  if ((currentSum - targetTotal).abs() <= PaymentBreakdown.tolerance) {
    return positive;
  }
  final ratio = targetTotal / currentSum;
  final scaled = <PaymentEntry>[];
  double running = 0;
  for (int i = 0; i < positive.length; i++) {
    final entry = positive[i];
    final amount =
        i == positive.length - 1
            ? (targetTotal - running).clamp(0.0, double.infinity)
            : double.parse((entry.amount * ratio).toStringAsFixed(2));
    running += amount;
    if (amount > 0) {
      scaled.add(
        PaymentEntry(
          method: entry.method,
          amount: amount,
          createdAt: entry.createdAt,
        ),
      );
    }
  }
  return scaled;
}

/// Shared checkout handler for Drafts (or continued Drafts with recorded
/// installment payments): validates stock/expiry, prompts to pay remaining
/// balance or record as Invoice when underpaid, and prompts to refund excess
/// or credit the customer's account when overpaid.
Future<void> handleDraftCheckoutAction({
  required BuildContext context,
  required Future<bool> Function({
    required List<PaymentEntry> payments,
    required double? partPayment,
    List<PaymentEntry>? partPaymentEntries,
    required bool allowOverpayment,
    double? creditExcessToCustomerAmount,
  })
  onProceed,
}) async {
  final theme = returnTheme(context, listen: false);
  final salesProvider = returnSalesProvider();
  final cart = salesProvider.currentCart();

  if (cart.cartItemTypeIndex == 4) {
    final conflict = salesProvider.getStockConflictForCartSwitch();
    if (conflict != null) {
      await showDialog(
        context: context,
        builder: (_) {
          if (conflict.isExpiredReal()) {
            return InfoAlert(
              theme: theme,
              title: 'Item Expired',
              message:
                  'Product: [ ${conflict.name} ] is Expired. Please remove this item or turn off Is-Managed before checking out.',
            );
          }
          return InfoAlert(
            theme: theme,
            title: 'Insufficient Stock',
            message:
                'Product: [ ${conflict.name} ] has a quantity that exceeds the available stock. Please reduce the quantity or restock before checking out.',
          );
        },
      );
      return;
    }
  }

  final stockConflict = salesProvider.checkoutStockConflict();
  if (stockConflict != null) {
    await showDialog(
      context: context,
      builder: (_) => InfoAlert(
        theme: theme,
        title: 'Not Enough Stock',
        message: stockConflict,
      ),
    );
    return;
  }

  final double total = salesProvider.calcFinalTotal();
  final double paid = cart.totalDraftPayments;
  final List<PaymentEntry> rawPayments = List<PaymentEntry>.from(
    cart.draftPayments ?? const <PaymentEntry>[],
  );
  List<PaymentEntry> compactFor(List<PaymentEntry> entries) {
    if (entries.isEmpty) return const [];
    return PaymentBreakdown(entries).compact
        .where((e) => e.amount > 0)
        .toList();
  }

  final List<PaymentEntry> compactPayments = compactFor(rawPayments);

  Future<void> runCheckoutWithRollback({
    required int targetCartType,
    required List<PaymentEntry> modeEntries,
    required List<PaymentEntry> checkoutPayments,
    double? partPayment,
    List<PaymentEntry>? partPaymentEntries,
    bool allowOverpayment = false,
    double? creditExcessToCustomerAmount,
  }) async {
    final prevType = cart.cartItemTypeIndex;
    final prevPaymentMethod = cart.paymentMethod;
    final prevSplitPayments = cart.splitPayments;
    final prevSelectedBankName = cart.selectedBankName;
    final prevSelectedBank = cart.selectedBank;

    if (modeEntries.length == 1) {
      final singleMethod = modeEntries.first.method;
      cart.splitPayments = null;
      if (singleMethod == PaymentMethods.cash) {
        cart.paymentMethod = 0;
        cart.selectedBankName = null;
        cart.selectedBank = null;
      } else if (singleMethod == PaymentMethods.account) {
        cart.paymentMethod = 3;
        cart.selectedBankName = null;
        cart.selectedBank = null;
      } else {
        cart.paymentMethod = 1;
        cart.selectedBankName = singleMethod;
        cart.selectedBank = returnShopProvider()
            .getCustomPaymentMethods()
            .where((b) => b.displayName == singleMethod)
            .firstOrNull;
      }
    } else if (modeEntries.length > 1) {
      cart.paymentMethod = 2;
      cart.selectedBankName = null;
      cart.selectedBank = null;
      cart.splitPayments = modeEntries;
    } else {
      cart.paymentMethod = 0;
      cart.selectedBankName = null;
      cart.selectedBank = null;
      cart.splitPayments = null;
    }

    cart.cartItemTypeIndex = targetCartType;
    final success = await onProceed(
      payments: checkoutPayments,
      partPayment: partPayment,
      partPaymentEntries: partPaymentEntries,
      allowOverpayment: allowOverpayment,
      creditExcessToCustomerAmount: creditExcessToCustomerAmount,
    );
    if (!success) {
      cart.cartItemTypeIndex = prevType;
      cart.paymentMethod = prevPaymentMethod;
      cart.splitPayments = prevSplitPayments;
      cart.selectedBankName = prevSelectedBankName;
      cart.selectedBank = prevSelectedBank;
    }
  }

  final bool hasCustomer =
      cart.selectedCustomerName != null && cart.selectedCustomer != null;
  final bool canUseAccount = salesProvider.canUseAccount(allowDraft: true);

  if (paid < total - PaymentBreakdown.tolerance) {
    final double balance = total - paid;
    bool payBalance = true;
    String primaryMethod = PaymentMethods.cash;
    final customBanks = returnShopProvider().getCustomPaymentMethods();
    String? selectedCustomBankName =
        customBanks.isNotEmpty ? customBanks.first.displayName : null;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            String resolvedBalanceMethod() {
              if (primaryMethod == PaymentMethods.bank) {
                if (customBanks.isNotEmpty) {
                  return selectedCustomBankName ??
                      customBanks.first.displayName;
                }
                return PaymentMethods.bank;
              }
              return primaryMethod;
            }

            return DialogTemplate(
              theme: theme,
              title: 'Balance Remaining',
              message:
                  'Payments entered (${formatMoneyBig(amount: paid, context: context)}) are less than the total (${formatMoneyBig(amount: total, context: context)}).',
              actionButtonText: 'Proceed',
              cancelText: 'Cancel',
              action: () async {
                if (!payBalance) {
                  if (!hasCustomer) {
                    await showDialog(
                      context: dialogContext,
                      builder: (_) => InfoAlert(
                        theme: theme,
                        title: 'Customer Required',
                        message:
                            'To record this sale as an Invoice, you must select a Customer first.',
                      ),
                    );
                    return;
                  }
                  Navigator.of(dialogContext).pop();
                  await runCheckoutWithRollback(
                    targetCartType: 2,
                    modeEntries: compactPayments,
                    checkoutPayments: [
                      PaymentEntry(method: PaymentMethods.cash, amount: total),
                    ],
                    partPayment: paid,
                    partPaymentEntries:
                        compactPayments.isNotEmpty ? compactPayments : null,
                    allowOverpayment: false,
                  );
                  return;
                }

                final balanceMethod = resolvedBalanceMethod();
                if (balanceMethod == PaymentMethods.account) {
                  final double rawBalance =
                      salesProvider.availableAccountBalance() ?? 0;
                  final double totalBalance =
                      rawBalance < 0 ? 0 : rawBalance;
                  final double usedAcc = rawPayments
                      .where((p) => p.method == PaymentMethods.account)
                      .fold<double>(0.0, (s, p) => s + p.amount);
                  final double avail =
                      (totalBalance - usedAcc).clamp(0.0, double.infinity);
                  if (balance > avail + PaymentBreakdown.tolerance) {
                    await showDialog(
                      context: dialogContext,
                      builder: (_) => InfoAlert(
                        theme: theme,
                        title: 'Insufficient Balance',
                        message:
                            'Customer Account balance (${formatMoneyBig(amount: avail, context: context)}) is not enough to pay the remaining balance of ${formatMoneyBig(amount: balance, context: context)}.',
                      ),
                    );
                    return;
                  }
                }
                final updatedPayments = [
                  ...rawPayments,
                  PaymentEntry(
                    method: balanceMethod,
                    amount: balance,
                    createdAt: DateTime.now(),
                  ),
                ];
                final fullCompact = compactFor(updatedPayments);
                Navigator.of(dialogContext).pop();
                await runCheckoutWithRollback(
                  targetCartType: 1,
                  modeEntries: fullCompact,
                  checkoutPayments: fullCompact,
                  allowOverpayment: false,
                );
              },
              widget: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DialogOptionTile(
                    title:
                        'Pay Balance (${formatMoneyBig(amount: balance, context: context)})',
                    subtitle: 'Customer is paying the remaining balance now',
                    isSelected: payBalance,
                    onTap: () {
                      setDialogState(() {
                        payBalance = true;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  _DialogOptionTile(
                    title: 'Record As Invoice',
                    subtitle:
                        hasCustomer
                            ? 'Save remaining balance as customer debt'
                            : 'Requires selecting a customer first',
                    isSelected: !payBalance,
                    onTap: () {
                      setDialogState(() {
                        payBalance = false;
                      });
                    },
                  ),
                  if (payBalance) ...[
                    const SizedBox(height: 12),
                    _DraftPaymentMethodPicker(
                      primaryMethod: primaryMethod,
                      selectedCustomBankName: selectedCustomBankName,
                      canUseAccount: canUseAccount,
                      existingDraftPayments: rawPayments,
                      onPrimaryChanged: (val) {
                        setDialogState(() {
                          primaryMethod = val;
                        });
                      },
                      onCustomBankChanged: (val) {
                        setDialogState(() {
                          selectedCustomBankName = val;
                        });
                      },
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
    return;
  }

  final double excess = paid - total;
  final bool isOverpaid = excess > PaymentBreakdown.tolerance;
  final List<PaymentEntry> receiptPayments =
      isOverpaid
          ? scalePaymentsToTotal(compactPayments, total)
          : compactPayments;
  // Only actual cash/bank excess (not un-deducted Customer Account draft
  // entries) can be credited back to the customer's account.
  final double externalPaid = compactPayments
      .where((p) => p.method != PaymentMethods.account)
      .fold(0.0, (s, p) => s + p.amount);
  final double externalApplied = receiptPayments
      .where((p) => p.method != PaymentMethods.account)
      .fold(0.0, (s, p) => s + p.amount);
  final double creditableExcess =
      (externalPaid - externalApplied).clamp(0.0, excess);
  final bool canCreditCustomerAccount =
      hasCustomer &&
      creditableExcess > PaymentBreakdown.tolerance &&
      returnShopProvider().userShop()?.manageCustomerAccount == true &&
      GeneralSettingsAuthAction().manageCustomersAccountAndPoints(
            context: null,
          ) ==
          true;

  if (isOverpaid && canCreditCustomerAccount) {
    bool creditAccount = false;
    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return DialogTemplate(
              theme: theme,
              title: 'Excess Payment',
              message:
                  'Payments entered (${formatMoneyBig(amount: paid, context: context)}) exceed the cart total (${formatMoneyBig(amount: total, context: context)}).',
              actionButtonText: 'Proceed',
              cancelText: 'Cancel',
              action: () async {
                Navigator.of(dialogContext).pop();
                await runCheckoutWithRollback(
                  targetCartType: 1,
                  modeEntries: receiptPayments,
                  checkoutPayments: receiptPayments,
                  allowOverpayment: false,
                  creditExcessToCustomerAmount:
                      creditAccount ? creditableExcess : null,
                );
              },
              widget: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DialogOptionTile(
                    title:
                        'Refund Excess (${formatMoneyBig(amount: excess, context: context)})',
                    subtitle: 'Return the excess amount to the customer',
                    isSelected: !creditAccount,
                    onTap: () {
                      setDialogState(() {
                        creditAccount = false;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                  _DialogOptionTile(
                    title:
                        'Credit Customer Account (${formatMoneyBig(amount: excess, context: context)})',
                    subtitle: 'Add the excess to the customer\'s account balance',
                    isSelected: creditAccount,
                    onTap: () {
                      setDialogState(() {
                        creditAccount = true;
                      });
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    return;
  }

  await showDialog(
    context: context,
    builder: (dialogContext) {
      return ConfirmationAlert(
        theme: theme,
        title: 'Complete Sale?',
        message:
            isOverpaid
                ? 'Payments entered (${formatMoneyBig(amount: paid, context: context)}) exceed the cart total (${formatMoneyBig(amount: total, context: context)}). Excess (${formatMoneyBig(amount: excess, context: context)}) will be treated as change. Proceed to record this Sale?'
                : 'You are about to record a Sale, are you sure you want to proceed?',
        action: () async {
          Navigator.of(dialogContext).pop();
          await runCheckoutWithRollback(
            targetCartType: 1,
            modeEntries: receiptPayments,
            checkoutPayments: receiptPayments,
            allowOverpayment: false,
          );
        },
      );
    },
  );
}

class _DialogOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  const _DialogOptionTile({
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final activeColor = theme.lightModeColor.prColor250;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color:
                isSelected
                    ? activeColor.withValues(alpha: 0.08)
                    : Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? activeColor : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                size: 18,
                color: isSelected ? activeColor : Colors.grey.shade500,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                        color: isSelected ? activeColor : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DraftPaymentMethodPicker extends StatelessWidget {
  final String primaryMethod;
  final String? selectedCustomBankName;
  final bool canUseAccount;
  final List<PaymentEntry> existingDraftPayments;
  final ValueChanged<String> onPrimaryChanged;
  final ValueChanged<String> onCustomBankChanged;

  const _DraftPaymentMethodPicker({
    required this.primaryMethod,
    required this.selectedCustomBankName,
    required this.canUseAccount,
    required this.existingDraftPayments,
    required this.onPrimaryChanged,
    required this.onCustomBankChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final salesProvider = returnSalesProviderContext(context);
    final customBanks =
        returnShopProvider(context: context).getCustomPaymentMethods();

    final primaryOptions = <({String key, String label, IconData icon})>[
      (
        key: PaymentMethods.cash,
        label: 'Cash',
        icon: Icons.payments_outlined,
      ),
      (
        key: PaymentMethods.bank,
        label: 'Bank',
        icon: Icons.account_balance_outlined,
      ),
      if (canUseAccount)
        (
          key: PaymentMethods.account,
          label: 'Account',
          icon: Icons.account_balance_wallet_outlined,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (int i = 0; i < primaryOptions.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _buildPrimaryMethodButton(
                  context,
                  option: primaryOptions[i],
                  isSelected: primaryMethod == primaryOptions[i].key,
                  onTap: () => onPrimaryChanged(primaryOptions[i].key),
                ),
              ),
            ],
          ],
        ),
        if (primaryMethod == PaymentMethods.account && canUseAccount) ...[
          const SizedBox(height: 6),
          Builder(
            builder: (context) {
              final rawBalance =
                  salesProvider.availableAccountBalance() ?? 0;
              final totalBal = rawBalance < 0 ? 0.0 : rawBalance;
              final usedAcc = existingDraftPayments
                  .where((p) => p.method == PaymentMethods.account)
                  .fold<double>(0.0, (s, p) => s + p.amount);
              final avail = (totalBal - usedAcc).clamp(0.0, double.infinity);
              return Text(
                'Available Account Balance: ${formatMoneyBig(amount: avail, context: context)}',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b4.fontSize,
                  fontWeight: FontWeight.w600,
                  color: theme.lightModeColor.prColor300,
                ),
              );
            },
          ),
        ],
        if (primaryMethod == PaymentMethods.bank && customBanks.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Select Bank Account:',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children:
                      customBanks.map((bMethod) {
                        final isSelected =
                            selectedCustomBankName == bMethod.displayName;
                        return ChoiceChip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(
                            bMethod.icon,
                            size: 15,
                            color:
                                isSelected
                                    ? Colors.white
                                    : theme.lightModeColor.prColor250,
                          ),
                          label: Text(
                            bMethod.displayName,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b3.fontSize,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? Colors.white : Colors.black87,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: theme.lightModeColor.prColor250,
                          backgroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                            side: BorderSide(
                              color:
                                  isSelected
                                      ? theme.lightModeColor.prColor250
                                      : Colors.grey.shade300,
                            ),
                          ),
                          onSelected: (_) =>
                              onCustomBankChanged(bMethod.displayName),
                        );
                      }).toList(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPrimaryMethodButton(
    BuildContext context, {
    required ({String key, String label, IconData icon}) option,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = returnTheme(context);
    final activeColor = theme.lightModeColor.prColor250;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: isSelected ? activeColor : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? activeColor : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1,
            ),
            boxShadow:
                isSelected
                    ? [
                      BoxShadow(
                        color: activeColor.withValues(alpha: 0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ]
                    : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                option.icon,
                size: 16,
                color: isSelected ? Colors.white : activeColor,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b3.fontSize,
                    fontWeight: FontWeight.bold,
                    color: isSelected ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DraftPaymentsSection extends StatefulWidget {
  const DraftPaymentsSection({super.key});

  @override
  State<DraftPaymentsSection> createState() =>
      _DraftPaymentsSectionState();
}

class _DraftPaymentsSectionState
    extends State<DraftPaymentsSection> {
  final TextEditingController _amountController =
      TextEditingController();
  String _primaryMethod = PaymentMethods.cash;
  String? _selectedCustomBankName;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  String _resolvedPaymentMethod(List<PaymentMethod> customBanks) {
    if (_primaryMethod == PaymentMethods.bank) {
      if (customBanks.isNotEmpty) {
        final hasSelected =
            _selectedCustomBankName != null &&
            customBanks.any((b) => b.displayName == _selectedCustomBankName);
        return hasSelected
            ? _selectedCustomBankName!
            : customBanks.first.displayName;
      }
      return PaymentMethods.bank;
    }
    return _primaryMethod;
  }

  Future<void> _addPayment() async {
    final theme = returnTheme(context, listen: false);
    final amount =
        double.tryParse(
          _amountController.text.replaceAll(',', '').trim(),
        ) ??
        0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Enter a payment amount greater than 0.'),
            duration: Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final customBanks = returnShopProvider().getCustomPaymentMethods();
    final methodToSave = _resolvedPaymentMethod(customBanks);

    if (methodToSave == PaymentMethods.account) {
      if (!returnSalesProvider().canUseAccount(allowDraft: true)) {
        await showDialog(
          context: context,
          builder: (_) => InfoAlert(
            theme: theme,
            title: 'Account Unavailable',
            message:
                'Customer Account payments are not enabled or authorized for this sale.',
          ),
        );
        return;
      }
      final double rawBalance =
          returnSalesProvider().availableAccountBalance() ?? 0;
      final double totalBalance = rawBalance < 0 ? 0 : rawBalance;
      final double alreadyUsedAccount =
          (returnSalesProvider().currentCart().draftPayments ?? const [])
              .where((p) => p.method == PaymentMethods.account)
              .fold<double>(0.0, (sum, p) => sum + p.amount);
      final double availableForDraft =
          (totalBalance - alreadyUsedAccount).clamp(0.0, double.infinity);

      if (amount > availableForDraft + PaymentBreakdown.tolerance) {
        await showDialog(
          context: context,
          builder: (_) => InfoAlert(
            theme: theme,
            title: 'Insufficient Balance',
            message:
                'Customer Account payment cannot exceed the customer\'s available balance of ${formatMoneyBig(amount: availableForDraft, context: context)}.',
          ),
        );
        return;
      }
    }

    await returnSalesProvider().addDraftPayment(
      PaymentEntry(
        method: methodToSave,
        amount: amount,
        createdAt: DateTime.now(),
      ),
    );
    _amountController.clear();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    final salesProvider = returnSalesProviderContext(context);
    final cart = salesProvider.currentCart();
    final payments = cart.draftPayments ?? const <PaymentEntry>[];
    final total = salesProvider.calcFinalTotal();
    final paid = cart.totalDraftPayments;
    final diff = total - paid;
    final customBanks =
        returnShopProvider(context: context).getCustomPaymentMethods();
    final bool canUseAccount = salesProvider.canUseAccount(allowDraft: true);

    if (_primaryMethod == PaymentMethods.account && !canUseAccount) {
      _primaryMethod = PaymentMethods.cash;
    }
    if (_primaryMethod == PaymentMethods.bank &&
        customBanks.isNotEmpty &&
        (_selectedCustomBankName == null ||
            !customBanks.any(
              (b) => b.displayName == _selectedCustomBankName,
            ))) {
      _selectedCustomBankName = customBanks.first.displayName;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.payments_outlined,
                size: 18,
                color: theme.lightModeColor.prColor300,
              ),
              const SizedBox(width: 8),
              Text(
                'Installment / Part Payments',
                style: TextStyle(
                  fontSize: theme.mobileTexts.b2.fontSize,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                _summaryRow(
                  context,
                  label: 'Cart Total',
                  value: formatMoneyBig(
                    amount: total,
                    context: context,
                  ),
                ),
                const SizedBox(height: 4),
                _summaryRow(
                  context,
                  label: 'Total Paid',
                  value: formatMoneyBig(
                    amount: paid,
                    context: context,
                  ),
                  valueColor: Colors.green.shade700,
                ),
                const SizedBox(height: 4),
                if (diff > 0.01)
                  _summaryRow(
                    context,
                    label: 'Balance Remaining',
                    value: formatMoneyBig(
                      amount: diff,
                      context: context,
                    ),
                    valueColor: Colors.orange.shade800,
                  )
                else if (diff < -0.01)
                  _summaryRow(
                    context,
                    label: 'Overpayment / Excess',
                    value: formatMoneyBig(
                      amount: diff.abs(),
                      context: context,
                    ),
                    valueColor: Colors.teal.shade700,
                  )
                else
                  _summaryRow(
                    context,
                    label: 'Status',
                    value: 'Fully Paid',
                    valueColor: Colors.green.shade700,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _DraftPaymentMethodPicker(
            primaryMethod: _primaryMethod,
            selectedCustomBankName: _selectedCustomBankName,
            canUseAccount: canUseAccount,
            existingDraftPayments: payments,
            onPrimaryChanged: (val) {
              setState(() {
                _primaryMethod = val;
              });
            },
            onCustomBankChanged: (val) {
              setState(() {
                _selectedCustomBankName = val;
              });
            },
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: MoneyTextfield(
                  title: 'Installment Amount',
                  hint: 'Enter amount received',
                  showTitle: false,
                  controller: _amountController,
                  theme: theme,
                  onSubmitted: (_) => _addPayment(),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.lightModeColor.prColor300,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: _addPayment,
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  'Add Payment',
                  style: TextStyle(
                    fontSize: theme.mobileTexts.b4.fontSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (payments.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Recorded Payments (${payments.length})',
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 6),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: payments.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final entry = payments[index];
                final dateStr =
                    entry.createdAt != null
                        ? DateFormat('MMM d, h:mm a').format(entry.createdAt!)
                        : null;
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.method,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (dateStr != null)
                              Text(
                                dateStr,
                                style: TextStyle(
                                  fontSize: theme.mobileTexts.b4.fontSize,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        formatMoneyBig(
                          amount: entry.amount,
                          context: context,
                        ),
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        tooltip: 'Remove payment',
                        icon: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: Colors.red.shade400,
                        ),
                        onPressed: () {
                          returnSalesProvider().removeDraftPayment(index);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryRow(
    BuildContext context, {
    required String label,
    required String value,
    Color? valueColor,
  }) {
    final theme = returnTheme(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            color: Colors.grey.shade700,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: theme.mobileTexts.b3.fontSize,
            fontWeight: FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
