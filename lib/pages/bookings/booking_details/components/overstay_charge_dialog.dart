import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

// Check Out past the booked end: how long over, how the charge is worked
// out, and the amount, which staff can change. Returns the amount to add
// to the bill, 0 for Skip Charge, or null for Cancel (no check out).
Future<double?> showOverstayChargeDialog({
  required BuildContext context,
  required BookingRecord booking,
  required OverstayCharge charge,
}) {
  final theme = returnTheme(context, listen: false);
  final controller = TextEditingController(
    text: charge.amount == null ? '' : formatLargeNumberDouble(charge.amount!),
  );

  return showDialog<double>(
    context: context,
    builder: (dialogContext) {
      String money(double v) =>
          formatMoneyMid(amount: v, context: dialogContext);
      String count(int n, String unit) => '$n $unit${n == 1 ? '' : 's'}';
      final rows = <(String, String)>[
        ('Due out', formatDateWithTime(booking.end)),
        ('Time over', overstayTimeText(charge.minutes)),
        if (charge.amount == null)
          ('Price', 'No price for this room')
        else ...[
          if (charge.nights > 0)
            (
              '${count(charge.nights, 'night')} × ${money(charge.nightPrice!)}',
              money(roundMoney(charge.nights * charge.nightPrice!)),
            ),
          if (charge.hours > 0)
            (
              '${count(charge.hours, 'hour')} × ${money(charge.hourPrice!)}',
              money(roundMoney(charge.hours * charge.hourPrice!)),
            ),
        ],
      ];
      return DialogTemplate(
        theme: theme,
        title: 'Overstay Charge',
        message:
            'Stayed ${overstayTimeText(charge.minutes)} past check-out. Add a charge to the bill?',
        actionButtonText: 'Add to Bill',
        action: () {
          final amount = parseRoomAmount(controller.text) ?? 0;
          if (amount <= 0) {
            showDialog(
              context: dialogContext,
              builder:
                  (_) => InfoAlert(
                    theme: theme,
                    title: 'Amount Required',
                    message:
                        'Enter an amount greater than 0, or choose Skip Charge.',
                  ),
            );
            return;
          }
          Navigator.of(dialogContext).pop(roundMoney(amount));
        },
        widget: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 15,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: Colors.grey.shade100,
                ),
                child: Column(
                  spacing: 6,
                  children: [
                    for (final (label, value) in rows)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ),
                          Flexible(
                            child: Text(
                              value,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: theme.mobileTexts.b3.fontSize,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade800,
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              MoneyTextfield(
                title: 'Charge',
                hint: 'e.g. 5,000',
                controller: controller,
                theme: theme,
              ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(0.0),
                  child: Text(
                    'Skip Charge',
                    style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
