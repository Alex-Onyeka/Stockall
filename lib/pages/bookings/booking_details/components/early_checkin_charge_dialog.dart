import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/early_checkin_billing_menu.dart';
import 'package:stockall/pages/rooms/room_details/components/room_booking_text.dart';

class EarlyCheckInChoice {
  final int billingMode;
  final double? customAmount;

  const EarlyCheckInChoice({
    required this.billingMode,
    this.customAmount,
  });
}

// Early Check-In before the booked start: shows the booked start vs now,
// current vs new total, and the Early Check-In PopupMenu (editable when
// authorized with Manage Early Booking Extra Hours Cost).
// Returns the chosen EarlyCheckInChoice, or null if cancelled.
Future<EarlyCheckInChoice?> showEarlyCheckInChargeDialog({
  required BuildContext context,
  required BookingRecord booking,
  required RoomClass room,
  required DateTime checkInTime,
  String? housekeepingWarning,
}) async {
  final theme = returnTheme(context, listen: false);
  final shop = returnShopProvider().userShop();
  final canEdit = authorization(
    authorized: Authorizations().manageEarlyBookingExtraHoursCost,
  );

  int selectedMode =
      booking.billingMode ??
      shop?.effectiveDefaultEarlyCheckInBillingMode ??
      FullTimeBillingMode.roundUp;

  final initialCustom =
      booking.extraHoursCustomAmount ?? shop?.defaultEarlyCheckInCustomAmount;
  final customController = TextEditingController(
    text:
        initialCustom != null && initialCustom > 0
            ? formatLargeNumberDouble(initialCustom)
            : '',
  );

  final prices = room.getPrices();
  final selectedPriceUuid =
      booking.isCustomRate ? booking.ratePriceUuid : null;

  final result = await showDialog<EarlyCheckInChoice>(
    context: context,
    builder: (dialogContext) {
      String money(double v) =>
          formatMoneyMid(amount: v, context: dialogContext);

      return StatefulBuilder(
        builder: (context, setDialogState) {
          final parsedCustom = parseRoomAmount(customController.text);
          final costs = earlyCheckInOptionCosts(
            prices: prices,
            start: checkInTime,
            end: booking.end,
            selectedPriceUuid: selectedPriceUuid,
            extraHoursCustomAmount: parsedCustom,
          );
          final priced = priceBooking(
            prices: prices,
            start: checkInTime,
            end: booking.end,
            bookingType: booking.bookingType,
            billingMode: selectedMode,
            selectedPriceUuid: selectedPriceUuid,
            discount: booking.discount,
            discountType:
                booking.discountType ?? BookingDiscountType.percentage,
            extraHoursCustomAmount: parsedCustom,
            allowCustomAmount: false,
          );
          final newTotal = priced.hasRate ? priced.total : booking.amount;
          final extraCharge = roundMoney(
            (newTotal - booking.amount).clamp(0, double.infinity).toDouble(),
          );

          final rows = <(String, String)>[
            ('Booked Start', formatDateWithTime(booking.start)),
            ('Checking In', formatDateWithTime(checkInTime)),
            ('Current Total', money(booking.amount)),
            ('New Total', money(newTotal)),
          ];

          final baseMessage =
              '${bookingCustomerText(booking)} is checking in before ${formatDateWithTime(booking.start)}. Checking in now will immediately make ${booking.roomName} Active, update the stay start to Now, and recalculate the bill to include the early check-in.';
          final message =
              housekeepingWarning != null && housekeepingWarning.isNotEmpty
                  ? '$housekeepingWarning $baseMessage'
                  : baseMessage;

          return DialogTemplate(
            theme: theme,
            title: 'Early Check-In',
            message: message,
            actionButtonText:
                housekeepingWarning != null && housekeepingWarning.isNotEmpty
                    ? 'Check In Anyway'
                    : 'Check In',
            action: () {
              if (selectedMode == FullTimeBillingMode.customAmount) {
                final amount = parseRoomAmount(customController.text);
                if (amount == null || amount < 0) {
                  showDialog(
                    context: dialogContext,
                    builder:
                        (_) => InfoAlert(
                          theme: theme,
                          title: 'Valid Amount Required',
                          message:
                              'Enter a valid custom amount (0 or more), or select Waive Extra Hours.',
                        ),
                  );
                  return;
                }
                Navigator.of(dialogContext).pop(
                  EarlyCheckInChoice(
                    billingMode: selectedMode,
                    customAmount: roundMoney(amount),
                  ),
                );
                return;
              }
              Navigator.of(dialogContext).pop(
                EarlyCheckInChoice(
                  billingMode: selectedMode,
                  customAmount: null,
                ),
              );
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
                    'Early Check-In Option',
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
                    customAmountTitle: 'Custom Early Check-In Amount',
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
                          'Extra Charge',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        Text(
                          extraCharge > 0
                              ? '+${money(extraCharge)}'
                              : '${money(0)} (No Extra Charge)',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b3.fontSize,
                            fontWeight: FontWeight.bold,
                            color: theme.lightModeColor.prColor300,
                          ),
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

  customController.dispose();
  return result;
}
