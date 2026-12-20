import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/early_checkin_billing_menu.dart';

// Check Out past the booked end: how long over, how the late check-out charge
// is worked out, and the Late Check-Out PopupMenu (editable when authorized).
// Returns the amount to add to the bill, 0 for Waive / Skip Charge, or null
// for Cancel (no check out).
Future<double?> showOverstayChargeDialog({
  required BuildContext context,
  required BookingRecord booking,
  required OverstayCharge charge,
}) async {
  final theme = returnTheme(context, listen: false);
  final shop = returnShopProvider().userShop();
  final canEdit = authorization(
    authorized: Authorizations().manageEarlyBookingExtraHoursCost,
  );

  int selectedMode =
      booking.lateCheckOutBillingMode ??
      shop?.effectiveDefaultLateCheckOutBillingMode ??
      FullTimeBillingMode.roundUp;

  final initialCustom =
      booking.lateCheckOutCustomAmount ??
      shop?.defaultLateCheckOutCustomAmount ??
      charge.amount;
  final customController = TextEditingController(
    text:
        initialCustom != null && initialCustom > 0
            ? formatLargeNumberDouble(initialCustom)
            : '',
  );

  final result = await showDialog<double>(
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

      return StatefulBuilder(
        builder: (context, setDialogState) {
          final parsedCustom = parseRoomAmount(customController.text);
          final costs = lateCheckOutOptionCosts(
            charge: charge,
            customAmount: parsedCustom,
          );
          final computedCharge = costs[selectedMode] ?? 0.0;

          return DialogTemplate(
            theme: theme,
            title: 'Late Check-Out Charge',
            message:
                'Stayed ${overstayTimeText(charge.minutes)} past check-out. Review the late check-out charge below.',
            actionButtonText:
                computedCharge > 0 ? 'Add to Bill' : 'Continue (No Charge)',
            action: () {
              if (selectedMode == FullTimeBillingMode.customAmount) {
                final amount = parseRoomAmount(customController.text) ?? 0;
                if (amount <= 0) {
                  showDialog(
                    context: dialogContext,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'Amount Required',
                          message:
                              'Enter a custom amount greater than 0, or select Waive Extra Hours.',
                        ),
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(roundMoney(amount));
                return;
              }
              Navigator.of(dialogContext).pop(roundMoney(computedCharge));
            },
            widget: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: Colors.grey.shade100,
                    ),
                    child: Column(
                      spacing: 5,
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
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                    color: Colors.grey.shade800,
                                  ),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  value,
                                  textAlign: TextAlign.end,
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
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
                  Text(
                    'Late Check-Out Option',
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b4.fontSize,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade800,
                    ),
                  ),
                  EarlyCheckInBillingMenu(
                    theme: theme,
                    selectedMode: selectedMode,
                    enabled: canEdit,
                    customAmountController: customController,
                    customAmountTitle: 'Custom Late Check-Out Amount',
                    customAmountHint: 'e.g. 5,000',
                    optionCosts: costs,
                    onSelected: (mode) {
                      setDialogState(() {
                        selectedMode = mode;
                      });
                    },
                    onCustomAmountChanged: () => setDialogState(() {}),
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: theme.lightModeColor.prColor300.withValues(
                        alpha: 0.08,
                      ),
                      border: Border.all(
                        color: theme.lightModeColor.prColor300.withValues(
                          alpha: 0.25,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Charge to Add',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        Text(
                          computedCharge > 0
                              ? money(computedCharge)
                              : '${money(0)} (Waived)',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            fontWeight: FontWeight.bold,
                            color: theme.lightModeColor.prColor300,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (canEdit)
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(dialogContext).pop(0.0),
                        child: Text(
                          'Skip Charge',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                          ),
                        ),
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

  customController.dispose();
  return result;
}
