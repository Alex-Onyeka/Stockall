import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/components/discount_setter.dart/discount_setter_widget.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/components/text_fields/number_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/providers/theme_provider.dart';

// The booking's discount on Book Room (create and edit): Percentage or
// Fixed Amount with Make Sales' tabs, and the room's saved discount as a
// ready option, like Make Sales' "Apply General Discount". A fixed
// amount can't be more than the total (checked on save).
//
// Each type has its own controller, so switching keeps what was typed.
class BookingDiscountSection extends StatelessWidget {
  final ThemeProvider theme;
  final int discountType;
  final TextEditingController percentController;
  final TextEditingController fixedController;
  // The room's saved discount (a percentage), if any.
  final double? roomDiscount;
  // The amount before discount, for the fixed amount's hint.
  final double? subtotal;
  final ValueChanged<int> onType;
  final VoidCallback onChanged;

  const BookingDiscountSection({
    super.key,
    required this.theme,
    required this.discountType,
    required this.percentController,
    required this.fixedController,
    required this.roomDiscount,
    required this.subtotal,
    required this.onType,
    required this.onChanged,
  });

  bool get _isFixed => BookingDiscountType.isFixed(discountType);

  void _applyRoomDiscount() {
    percentController.text = formatLargeNumberDouble(roomDiscount!);
    onType(BookingDiscountType.percentage);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final room = roomDiscount ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Discount (Optional)', style: theme.mobileTexts.b3.textStyleBold),
        const SizedBox(height: 8),
        if (room > 0) ...[
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Text(
                  'Apply Room Discount',
                  style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
                ),
              ),
              Material(
                type: MaterialType.transparency,
                child: Ink(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    color: theme.lightModeColor.prColor300,
                  ),
                  child: InkWell(
                    mouseCursor: SystemMouseCursors.click,
                    borderRadius: BorderRadius.circular(2),
                    onTap: _applyRoomDiscount,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        '${formatLargeNumberDouble(room)}%',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: DiscountSelectionTab(
                theme: theme,
                title: 'Percentage',
                myNum: BookingDiscountType.percentage,
                genNum: discountType,
                action: () => onType(BookingDiscountType.percentage),
              ),
            ),
            Expanded(
              child: DiscountSelectionTab(
                theme: theme,
                title: 'Fixed Amount',
                myNum: BookingDiscountType.fixed,
                genNum: discountType,
                action: () => onType(BookingDiscountType.fixed),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isFixed)
          MoneyTextfield(
            key: const ValueKey('booking-discount-fixed'),
            title: 'Discount Amount',
            hint:
                subtotal == null
                    ? 'e.g. 5,000'
                    : 'Up to ${formatMoneyMid(amount: subtotal!, context: context)}',
            controller: fixedController,
            theme: theme,
            autoFocus: false,
            onChanged: (_) => onChanged(),
          )
        else
          NumberTextField(
            key: const ValueKey('booking-discount-percent'),
            title: 'Discount (%)',
            hint: 'e.g. 10',
            controller: percentController,
            theme: theme,
            autoFocus: false,
            onChanged: (_) => onChanged(),
          ),
      ],
    );
  }
}
