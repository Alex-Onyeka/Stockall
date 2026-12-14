import 'package:flutter/material.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield.dart';
import 'package:stockall/components/text_fields/money_textfield.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/constants/date_picker_function.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/bookings/components/booking_payment_selector.dart';
import 'package:stockall/pages/room_attendants/components/room_attendant_picker.dart';
import 'package:stockall/pages/rooms/components/hotel_confirm.dart';
import 'package:stockall/providers/theme_provider.dart';
import 'package:stockall/services/auth_service.dart';

class ExtraServiceDialogResult {
  final BookingRoomService service;
  final bool payNow;
  final BookingPaymentChoice? paymentChoice;

  const ExtraServiceDialogResult({
    required this.service,
    required this.payNow,
    this.paymentChoice,
  });
}

Future<ExtraServiceDialogResult?> showExtraServiceDialog({
  required BuildContext context,
  required BookingRecord booking,
  BookingRoomService? editing,
}) {
  final theme = returnTheme(context, listen: false);
  final noteController = TextEditingController(
    text: editing?.note ?? '',
  );
  final amountController = TextEditingController(
    text:
        editing?.amount != null && editing!.amount! > 0
            ? formatLargeNumberDouble(editing.amount!)
            : '',
  );
  final initial = editing?.time ?? DateTime.now();
  var date = DateTime(
    initial.year,
    initial.month,
    initial.day,
  );
  var time = TimeOfDay(
    hour: initial.hour,
    minute: initial.minute,
  );
  String? subStaffUuid = editing?.subStaffUuid;
  String? subStaffName = editing?.subStaffName;
  var payNow = false;
  var paymentChoice = const BookingPaymentChoice();
  String? error;

  return showDialog<ExtraServiceDialogResult>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final parsedAmount =
              parseRoomAmount(amountController.text) ?? 0;

          Future<void> changeAttendant() async {
            final picked = await showRoomAttendantPicker(
              context: context,
              title: 'Choose Room Attendant',
              excludeUuids: {
                if (subStaffUuid != null) subStaffUuid!,
              },
            );
            if (picked.isEmpty) return;
            setState(() {
              subStaffUuid = picked.first.uuid;
              subStaffName = picked.first.name;
            });
          }

          return DialogTemplate(
            theme: theme,
            title:
                editing == null
                    ? 'Add Extra Service'
                    : 'Edit Extra Service',
            message:
                'Record a paid service (e.g. Drycleaning, Hair Cut).',
            actionButtonText: 'Save',
            action: () async {
              final note = noteController.text.trim();
              if (note.isEmpty) {
                showDialog(
                  context: context,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Service Required',
                        message:
                            'Enter the extra service name or description.',
                      ),
                );
                return;
              }
              final amount =
                  parseRoomAmount(amountController.text) ??
                  0;
              if (amount <= 0) {
                showDialog(
                  context: context,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Amount Required',
                        message:
                            'Enter an amount greater than 0.',
                      ),
                );
                return;
              }
              if (editing == null && payNow) {
                final entries = paymentChoice.entriesFor(
                  amount,
                );
                final check = validateBookingPayment(
                  amount: amount,
                  balance: amount,
                  entries: entries,
                  accountBalance:
                      returnBookingRecordsProvider()
                          .accountBalanceFor(
                            booking.customerUuid,
                          ),
                );
                if (check != null) {
                  setState(() => error = check);
                  return;
                }
              }

              final ok = await confirmHotelAction(
                context: context,
                theme: theme,
                title:
                    editing == null
                        ? 'Save Extra Service?'
                        : 'Update Extra Service?',
                message:
                    editing == null
                        ? '$note (${formatMoneyMid(amount: amount, context: context)}) will be ${payNow ? 'recorded and paid now' : 'added to this booking\'s bill'}.'
                        : 'Save the changes to this extra service?',
              );
              if (!ok || !dialogContext.mounted) return;
              final staff = currentUser();
              final when = DateTime(
                date.year,
                date.month,
                date.day,
                time.hour,
                time.minute,
              );
              Navigator.of(dialogContext).pop(
                ExtraServiceDialogResult(
                  service: BookingRoomService(
                    uuid: editing?.uuid ?? uuidGen(),
                    time: when,
                    note: note,
                    subStaffUuid: subStaffUuid,
                    subStaffName:
                        subStaffUuid == null
                            ? null
                            : subStaffName,
                    createdAt:
                        editing?.createdAt ??
                        DateTime.now(),
                    staffId:
                        editing?.staffId ??
                        AuthService().currentUser ??
                        staff.userId,
                    staffName:
                        editing?.staffName ??
                        serviceStaffFullName(staff.name, staff.lastName),
                    amount: roundMoney(amount),
                    isExtra: true,
                  ),
                  payNow: editing == null && payNow,
                  paymentChoice:
                      editing == null && payNow
                          ? paymentChoice
                          : null,
                ),
              );
            },
            widget: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    MediaQuery.of(context).size.height * 0.65,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 15.0),
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  spacing: 15,
                  children: [
                  GeneralTextField(
                    title: 'Service',
                    hint:
                        'e.g. Drycleaning, Hair Cut, Laundry',
                    controller: noteController,
                    lines: 1,
                    theme: theme,
                  ),
                  MoneyTextfield(
                    title: 'Amount',
                    hint: 'e.g. 5,000',
                    controller: amountController,
                    theme: theme,
                    onChanged:
                        (_) => setState(() => error = null),
                  ),
                  Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    spacing: 5,
                    children: [
                      Text(
                        'Time',
                        style:
                            theme
                                .mobileTexts
                                .b3
                                .textStyleBold,
                      ),
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: _PickerChip(
                              theme: theme,
                              icon:
                                  Icons
                                      .calendar_month_outlined,
                              text: formatDateWithDay(date),
                              onTap: () async {
                                final picked =
                                    await myDatePickerAction(
                                      theme,
                                      context,
                                    );
                                if (picked != null) {
                                  setState(
                                    () => date = picked,
                                  );
                                }
                              },
                            ),
                          ),
                          Expanded(
                            child: _PickerChip(
                              theme: theme,
                              icon:
                                  Icons.access_time_rounded,
                              text: time.format(context),
                              onTap: () async {
                                final picked =
                                    await myTimePickerAction(
                                      theme,
                                      context,
                                      initialTime: time,
                                    );
                                if (picked != null)
                                  setState(
                                    () => time = picked,
                                  );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    spacing: 5,
                    children: [
                      Text(
                        'Attendant (Optional)',
                        style:
                            theme
                                .mobileTexts
                                .b3
                                .textStyleBold,
                      ),
                      Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: _PickerChip(
                              theme: theme,
                              icon: Icons.person_outline,
                              text:
                                  subStaffName ??
                                  'None assigned',
                              onTap: changeAttendant,
                            ),
                          ),
                          if (subStaffUuid != null)
                            IconButton(
                              tooltip: 'Remove attendant',
                              onPressed:
                                  () => setState(() {
                                    subStaffUuid = null;
                                    subStaffName = null;
                                  }),
                              icon: const Icon(
                                Icons.clear,
                                size: 18,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  if (editing == null) ...[
                    Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          'Payment',
                          style:
                              theme
                                  .mobileTexts
                                  .b3
                                  .textStyleBold,
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text(
                                'Add to Bill (Credit)',
                              ),
                              selected: !payNow,
                              onSelected:
                                  (_) => setState(() {
                                    payNow = false;
                                    error = null;
                                  }),
                            ),
                            ChoiceChip(
                              label: const Text('Pay Now'),
                              selected: payNow,
                              onSelected:
                                  (_) => setState(() {
                                    payNow = true;
                                    error = null;
                                  }),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (payNow)
                      BookingPaymentSelector(
                        amount: parsedAmount,
                        initial: paymentChoice,
                        accountBalance:
                            returnBookingRecordsProvider()
                                .accountBalanceFor(
                                  booking.customerUuid,
                                ),
                        onChanged:
                            (c) => setState(() {
                              paymentChoice = c;
                              error = null;
                            }),
                      ),
                  ],
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        fontSize:
                            theme.mobileTexts.b3.fontSize,
                        color: Colors.red.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

class _PickerChip extends StatelessWidget {
  final ThemeProvider theme;
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  const _PickerChip({
    required this.theme,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      mouseCursor: SystemMouseCursors.click,
      borderRadius: BorderRadius.circular(5),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: Colors.grey.shade400),
        ),
        child: Row(
          spacing: 6,
          children: [
            Icon(
              icon,
              size: 16,
              color: Colors.grey.shade700,
            ),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: theme.mobileTexts.b3.fontSize,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
