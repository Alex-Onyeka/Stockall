import 'package:flutter/material.dart';
import 'package:stockall/classes/payment_entry/payment_entry.dart';
import 'package:stockall/classes/temp_invoices/temp_invoices.dart';
import 'package:stockall/classes/temp_main_receipt/temp_main_receipt.dart';
import 'package:stockall/components/alert_dialogues/confirmation_alert.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/local_database/invoices/invoices_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/sales/make_sales/page2/components/set_custom_receipt_created_date_widget.dart';

Future<void> editInvoicePartPaymentDialog({
  required BuildContext context,
  required TempMainReceipt receipt,
  required VoidCallback onUpdated,
}) async {
  final theme = returnTheme(context, listen: false);
  final invoicesProvider = returnInvoicesProvider();
  final TempInvoice? invoice =
      invoicesProvider.invoicesMain
          .where((inv) => inv.uuid == receipt.invoiceUuid)
          .firstOrNull ??
      InvoicesFunc()
          .getInvoices()
          .where((inv) => inv.uuid == receipt.invoiceUuid)
          .firstOrNull;

  final currentPaid =
      receipt.bank + receipt.cashAlt + (receipt.customerAccount ?? 0);
  final remainingBalance = invoice?.getBalance() ?? 0.0;
  final maxAllowedAmount = remainingBalance + currentPaid;

  final localCreated = receipt.createdAt.toLocal();
  DateTime? selectedDate = DateTime(
    localCreated.year,
    localCreated.month,
    localCreated.day,
  );
  TimeOfDay? selectedTime = TimeOfDay.fromDateTime(localCreated);
  final amountController = TextEditingController(
    text: currentPaid.toString(),
  );

  await showDialog(
    context: context,
    builder: (dialogContext) {
      bool isSaving = false;
      return StatefulBuilder(
        builder: (builderContext, setDialogState) {
          return DialogTemplate(
            theme: theme,
            title: 'Edit Part Payment',
            message:
                'Update the payment amount (max: ${formatMoney(maxAllowedAmount, builderContext)}) and custom date & time.',
            cancelText: 'Cancel',
            actionButtonText: isSaving ? 'Saving...' : 'Save',
            action: () async {
              if (isSaving) return;

              final parsedAmount = double.tryParse(
                amountController.text.replaceAll(',', '').trim(),
              );
              if (parsedAmount == null || parsedAmount <= 0) {
                showDialog(
                  context: builderContext,
                  builder: (_) {
                    return InfoAlert(
                      theme: theme,
                      title: 'Invalid Amount',
                      message:
                          'Please enter a valid payment amount greater than 0.',
                    );
                  },
                );
                return;
              }

              if (parsedAmount > maxAllowedAmount + 0.001) {
                showDialog(
                  context: builderContext,
                  builder: (_) {
                    return InfoAlert(
                      theme: theme,
                      title: 'Amount Exceeds Balance',
                      message:
                          'The entered amount (${formatMoney(parsedAmount, builderContext)}) cannot be more than the available invoice balance (${formatMoney(maxAllowedAmount, builderContext)}).',
                    );
                  },
                );
                return;
              }

              showDialog(
                context: builderContext,
                builder: (confirmContext) {
                  return ConfirmationAlert(
                    theme: theme,
                    title: 'Update Part Payment',
                    message:
                        'Are you sure you want to update this part payment?',
                    action: () async {
                      if (confirmContext.mounted) {
                        Navigator.of(confirmContext).pop();
                      }
                      setDialogState(() {
                        isSaving = true;
                      });

                      final datePart = selectedDate ?? localCreated;
                      final timePart =
                          selectedTime ?? TimeOfDay.fromDateTime(localCreated);
                      final updatedCreatedAt = DateTime(
                        datePart.year,
                        datePart.month,
                        datePart.day,
                        timePart.hour,
                        timePart.minute,
                      );

                      // Validate Customer Account balance if increasing account debit
                      if (currentPaid > 0 &&
                          (receipt.customerAccount ?? 0) > 0 &&
                          receipt.customerUuid != null) {
                        final ratio = parsedAmount / currentPaid;
                        final newAccountAmount =
                            receipt.customerAccount! * ratio;
                        final extraNeeded =
                            newAccountAmount - receipt.customerAccount!;
                        if (extraNeeded > 0.01) {
                          final cust =
                              returnCustomersSingle().customers
                                  .where((c) => c.uuid == receipt.customerUuid)
                                  .firstOrNull;
                          final avail = cust?.balance ?? 0.0;
                          if (extraNeeded > avail + 0.01) {
                            showDialog(
                              context: builderContext,
                              builder:
                                  (_) => InfoAlert(
                                    theme: theme,
                                    title: 'Insufficient Balance',
                                    message:
                                        'Insufficient customer account balance for this increase.',
                                  ),
                            );
                            return;
                          }
                        }
                      }

                      // Update payment amounts proportionally (or directly for single-method receipts)
                      if (currentPaid > 0) {
                        final ratio = parsedAmount / currentPaid;
                        receipt.bank = receipt.bank * ratio;
                        receipt.cashAlt = receipt.cashAlt * ratio;
                        if (receipt.customerAccount != null) {
                          receipt.customerAccount =
                              receipt.customerAccount! * ratio;
                        }
                        if (receipt.paymentEntries != null &&
                            receipt.paymentEntries!.isNotEmpty) {
                          receipt.paymentEntries =
                              receipt.paymentEntries!
                                  .map(
                                    (entry) => PaymentEntry(
                                      method: entry.method,
                                      amount: entry.amount * ratio,
                                    ),
                                  )
                                  .toList();
                        }
                      } else {
                        receipt.cashAlt = parsedAmount;
                        receipt.paymentEntries = [
                          PaymentEntry(
                            method: PaymentMethods.cash,
                            amount: parsedAmount,
                          ),
                        ];
                      }

                      receipt.createdAt = updatedCreatedAt;
                      receipt.balance =
                          (maxAllowedAmount - parsedAmount).clamp(
                            0.0,
                            double.infinity,
                          );

                      if (receipt.items != null && receipt.items!.isNotEmpty) {
                        final ratio =
                            currentPaid > 0 ? parsedAmount / currentPaid : 1.0;
                        for (final item in receipt.items!) {
                          item.createdAt = updatedCreatedAt;
                          if (currentPaid > 0) {
                            item.revenue = item.revenue * ratio;
                            if (item.costPrice != null) {
                              item.costPrice = item.costPrice! * ratio;
                            }
                            if (item.discountedAmount != null) {
                              item.discountedAmount =
                                  item.discountedAmount! * ratio;
                            }
                            if (item.originalCost != null) {
                              item.originalCost = item.originalCost! * ratio;
                            }
                          }
                        }
                      }

                      final receiptProvider = returnReceiptProvider(
                        builderContext,
                        listen: false,
                      );
                      await receiptProvider.updateReceipt(receipt);
                      await receiptProvider.loadReceiptsOffline(shopId());

                      if (invoice != null) {
                        await returnInvoicesProvider().updateInvoice(
                          invoice: invoice,
                        );
                      }

                      returnData().syncData();
                      onUpdated();

                      if (dialogContext.mounted) {
                        Navigator.of(dialogContext).pop();
                      }
                      if (context.mounted) {
                        showDialog(
                          context: context,
                          builder: (_) {
                            return InfoAlert(
                              theme: theme,
                              title: 'Updated',
                              message: 'Part payment updated successfully',
                            );
                          },
                        );
                      }
                    },
                  );
                },
              );
            },
            widget: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  MoneyTextfield(
                    hint: 'Enter Amount Paid',
                    title: 'Amount Paid',
                    controller: amountController,
                    theme: theme,
                  ),
                  Text(
                    'Max allowed: ${formatMoney(maxAllowedAmount, builderContext)}',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SetCustomReceiptCreatedDateWidget(
                    customDate: selectedDate,
                    timeOfDay: selectedTime,
                    onDateChanged: (date) {
                      setDialogState(() {
                        selectedDate = date;
                      });
                    },
                    onTimeChanged: (time) {
                      setDialogState(() {
                        selectedTime = time;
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
  );
}
