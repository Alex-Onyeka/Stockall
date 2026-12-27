import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/edit_cart_text_field.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Opens a DialogTemplate pre-filled with the booking's remaining balance
/// using EditCartTextField. Validates that 0 < amount <= maxBalance, asks for
/// confirmation, and returns the waived amount (or null if cancelled).
Future<double?> showWaiveBalanceDialog({
  required BuildContext context,
  required ThemeProvider theme,
  required BookingRecord booking,
  required double maxBalance,
}) async {
  final controller = TextEditingController(
    text: formatLargeNumberDouble(roundMoney(maxBalance)),
  );

  final result = await showDialog<double>(
    context: context,
    builder: (dialogContext) {
      String money(double v) =>
          formatMoneyMid(amount: v, context: dialogContext);

      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final entered = parseRoomAmount(controller.text) ?? 0.0;
          final remainingAfter = roundMoney(
            (maxBalance - entered).clamp(0.0, double.infinity).toDouble(),
          );

          return DialogTemplate(
            theme: theme,
            title: 'Waive Balance',
            message:
                'Enter the amount to waive from ${booking.roomName}\'s balance (up to ${money(maxBalance)}).',
            actionButtonText: 'Waive',
            cancelText: 'Cancel',
            cancelAction: () => Navigator.of(dialogContext).pop(),
            action: () async {
              final amt = parseRoomAmount(controller.text) ?? 0.0;
              if (amt <= bookingMoneyTolerance) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Invalid Amount',
                        message: 'Please enter an amount greater than 0.',
                      ),
                );
                return;
              }
              if (amt > maxBalance + bookingMoneyTolerance) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Amount Too High',
                        message:
                            'The waive amount cannot be more than the existing balance (${money(maxBalance)}).',
                      ),
                );
                return;
              }

              final rounded = roundMoney(amt);
              final left = roundMoney(
                (maxBalance - rounded).clamp(0.0, double.infinity).toDouble(),
              );
              final confirmed = await confirmHotelAction(
                context: dialogContext,
                theme: theme,
                title: 'Confirm Waive Balance?',
                message:
                    'Are you sure you want to waive ${money(rounded)} from ${booking.roomName}? '
                    '${left <= bookingMoneyTolerance ? 'This will clear the remaining balance.' : 'Remaining balance after waiving will be ${money(left)}.'}',
                actionButtonText: 'Confirm Waive',
              );
              if (confirmed && dialogContext.mounted) {
                Navigator.of(dialogContext).pop(rounded);
              }
            },
            widget: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  EditCartTextField(
                    title: 'Amount to Waive',
                    hint: 'Enter amount to waive',
                    controller: controller,
                    theme: theme,
                    showTitle: true,
                    autoFocus: true,
                    onChanged: (_) => setDialogState(() {}),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      spacing: 5,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Current Balance',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            Text(
                              money(maxBalance),
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade900,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Balance After Waive',
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            Text(
                              entered > maxBalance + bookingMoneyTolerance
                                  ? 'Exceeds balance'
                                  : money(remainingAfter),
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b4.fontSize,
                                fontWeight: FontWeight.bold,
                                color:
                                    entered > maxBalance + bookingMoneyTolerance
                                        ? Colors.red.shade700
                                        : Colors.green.shade700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  controller.dispose();
  return result;
}
