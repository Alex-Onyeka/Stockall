import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

// Adds or edits one entry of a room's price list: a unit price (hourly,
// daily, weekly, monthly) or a custom named price. Returns the entry, or
// null when cancelled.
Future<RoomPriceClass?> showRoomPriceDialog({
  required BuildContext context,
  required String roomUuid,
  required List<RoomPriceClass> currentPrices,
  RoomPriceClass? price,
}) {
  final theme = returnTheme(context, listen: false);
  final free = unitsWithoutPrice(currentPrices);
  var unit =
      price?.unit ??
      (free.isNotEmpty ? free.first : RoomPriceUnit.custom);
  final nameController = TextEditingController(text: price?.name ?? '');
  final amountController = TextEditingController(
    text:
        price == null
            ? ''
            : formatLargeNumberDouble(price.priceValue),
  );

  return showDialog<RoomPriceClass>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final takenByOther = currentPrices.any(
            (p) =>
                !p.isCustom &&
                p.unit == unit &&
                p.uuid != price?.uuid &&
                unit != RoomPriceUnit.custom,
          );
          return DialogTemplate(
            theme: theme,
            title: price == null ? 'Add Price' : 'Edit Price',
            message:
                'Choose how this price is charged. Custom prices (e.g. a promo) are one amount for the whole booking.',
            actionButtonText: 'Save',
            topRightWidget: IconButton(
              mouseCursor: SystemMouseCursors.click,
              onPressed: () => Navigator.of(dialogContext).pop(),
              icon: const Icon(Icons.clear, size: 20),
            ),
            action: () {
              final error = validateRoomPrice(
                unit: unit,
                name: nameController.text,
                amountText: amountController.text,
              );
              if (error != null) {
                showDialog(
                  context: context,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Check the Price',
                        message: error,
                      ),
                );
                return;
              }
              final staff = currentUser();
              final name = nameController.text.trim();
              Navigator.of(dialogContext).pop(
                RoomPriceClass(
                  uuid: price?.uuid ?? uuidGen(),
                  roomUuid: roomUuid,
                  unit: unit,
                  name: name.isEmpty ? null : name,
                  priceValue: parseRoomAmount(amountController.text)!,
                  createdAt: price?.createdAt ?? DateTime.now(),
                  staffUuid: price?.staffUuid ?? staff.userId,
                  staffName: price?.staffName ?? staff.name,
                ),
              );
            },
            widget: Padding(
              padding: const EdgeInsets.only(top: 15.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children:
                        [
                              RoomPriceUnit.hourly,
                              RoomPriceUnit.daily,
                              RoomPriceUnit.weekly,
                              RoomPriceUnit.monthly,
                              RoomPriceUnit.custom,
                            ]
                            .map(
                              (u) => ChoiceChip(
                                label: Text(RoomPriceUnit.label(u)),
                                selected: unit == u,
                                selectedColor:
                                    theme.lightModeColor.prColor250,
                                labelStyle: TextStyle(
                                  fontSize: theme.mobileTexts.b3.fontSize,
                                  color: unit == u ? Colors.white : null,
                                ),
                                showCheckmark: false,
                                onSelected:
                                    (_) => setState(() => unit = u),
                              ),
                            )
                            .toList(),
                  ),
                  if (takenByOther)
                    Text(
                      'This room already has a ${RoomPriceUnit.label(unit).toLowerCase()} price. Saving replaces it.',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                        color: Colors.orange.shade800,
                      ),
                    ),
                  GeneralTextField(
                    title:
                        unit == RoomPriceUnit.custom
                            ? 'Price Name'
                            : 'Price Name (Optional)',
                    hint: 'e.g. Weekend promo',
                    controller: nameController,
                    lines: 1,
                    theme: theme,
                  ),
                  MoneyTextfield(
                    title: 'Price',
                    hint: 'Enter price',
                    controller: amountController,
                    theme: theme,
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
