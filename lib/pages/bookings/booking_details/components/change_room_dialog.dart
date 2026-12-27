import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_pricing.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/components/alert_dialogues/dialog_template.dart';
import 'package:stockall/components/alert_dialogues/info_alert.dart';
import 'package:stockall/components/text_fields/general_textfield_only.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

enum RoomChangeBillingMode {
  /// Replace the room and recalculate the full stay at the new room's rate
  /// (or keep the current booking price).
  simpleSwap,

  /// Charge the old room for time already spent + the new room for the
  /// remaining stay, combined into one booking total.
  splitBilling,
}

class ChangeRoomChoice {
  final RoomClass newRoom;
  final RoomChangeBillingMode mode;
  final double newSubtotal;
  final double newAmount;
  final int? rateUnit;
  final String? ratePriceUuid;
  final String? rateName;
  final double? rateValue;
  final bool isCustomRate;
  final bool isCustomAmount;
  final double? discount;
  final int? discountType;
  final String transferNote;

  const ChangeRoomChoice({
    required this.newRoom,
    required this.mode,
    required this.newSubtotal,
    required this.newAmount,
    this.rateUnit,
    this.ratePriceUuid,
    this.rateName,
    this.rateValue,
    this.isCustomRate = false,
    this.isCustomAmount = false,
    this.discount,
    this.discountType,
    required this.transferNote,
  });
}

/// Guided dialog for changing a booking's room.
/// Presents both billing options (Simple Room Swap vs. Split Billing) with a
/// short explanation of each, lets staff pick an available room, previews the
/// financial impact against payments already made, and returns the selection.
Future<ChangeRoomChoice?> showChangeRoomDialog({
  required BuildContext context,
  required ThemeProvider theme,
  required BookingRecord booking,
}) async {
  final bookingsProvider = returnBookingRecordsProvider();
  final roomsProvider = returnRoomsProvider();
  final now = DateTime.now();

  final oldRoom = roomsProvider.roomByUuid(booking.roomUuid);
  final allOtherRooms =
      roomsProvider.rooms().where((r) => r.uuid != booking.roomUuid).toList();

  // Check availability and conflicts for each candidate room.
  final roomBlockedReason = <String, String>{};
  for (final r in allOtherRooms) {
    if (!r.isAvailable) {
      roomBlockedReason[r.uuid] = 'Unavailable';
      continue;
    }
    final conflicts = bookingConflicts(
      room: r,
      bookings: bookingsProvider.bookingsForRoom(r.uuid),
      start: booking.start,
      end: booking.end,
      ignoreBookingUuid: booking.uuid,
    );
    if (!conflicts.isEmpty) {
      roomBlockedReason[r.uuid] = 'Booked / Clashes';
    }
  }

  // Sort available rooms first, then by name.
  allOtherRooms.sort((a, b) {
    final aBlocked = roomBlockedReason.containsKey(a.uuid) ? 1 : 0;
    final bBlocked = roomBlockedReason.containsKey(b.uuid) ? 1 : 0;
    if (aBlocked != bBlocked) return aBlocked.compareTo(bBlocked);
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });

  // Compute elapsed time in old room for Split Billing defaults.
  final effectiveStart = booking.checkedInAt ?? booking.start;
  final hasStarted = now.isAfter(effectiveStart) && now.isBefore(booking.end);
  final splitPoint = hasStarted ? now : booking.start;

  double suggestedOldRoomCharge() {
    if (!hasStarted || oldRoom == null) return 0;
    final p = priceBooking(
      prices: oldRoom.getPrices(),
      start: effectiveStart,
      end: splitPoint,
      bookingType: booking.bookingType,
      billingMode: booking.billingMode ?? FullTimeBillingMode.roundUp,
    );
    return roundMoney(p.total);
  }

  double suggestedNewRoomRemainingCharge(
    RoomClass room, {
    String? selectedPriceUuid,
  }) {
    final p = priceBooking(
      prices: room.getPrices(),
      start: splitPoint,
      end: booking.end,
      bookingType: booking.bookingType,
      billingMode: booking.billingMode ?? FullTimeBillingMode.roundUp,
      selectedPriceUuid: selectedPriceUuid,
    );
    return roundMoney(p.total);
  }

  BookingPrice fullStayPriceFor(
    RoomClass room, {
    String? selectedPriceUuid,
  }) {
    return priceBooking(
      prices: room.getPrices(),
      start: booking.start,
      end: booking.end,
      bookingType: booking.bookingType,
      billingMode: booking.billingMode ?? FullTimeBillingMode.roundUp,
      selectedPriceUuid: selectedPriceUuid,
      discount: booking.discount,
      discountType: booking.discountType ?? BookingDiscountType.percentage,
    );
  }

  String durationSummary(DateTime from, DateTime to) {
    final mins = to.difference(from).inMinutes;
    if (mins <= 0) return '0 min';
    final hours = mins ~/ 60;
    final remMins = mins % 60;
    if (hours >= 24) {
      final days = hours ~/ 24;
      final remHours = hours % 24;
      return remHours > 0
          ? '$days ${days == 1 ? 'day' : 'days'}, ${remHours}h'
          : '$days ${days == 1 ? 'day' : 'days'}';
    }
    if (hours > 0) {
      return remMins > 0 ? '${hours}h ${remMins}m' : '${hours}h';
    }
    return '${remMins}m';
  }

  String rateUnitLabel(RoomPriceClass p) {
    switch (p.unit) {
      case RoomPriceUnit.hourly:
        return '/ hr';
      case RoomPriceUnit.daily:
        return '/ day';
      case RoomPriceUnit.weekly:
        return '/ wk';
      case RoomPriceUnit.monthly:
        return '/ mo';
      default:
        return p.name?.trim().isNotEmpty == true ? '(${p.name!.trim()})' : '';
    }
  }

  final policy =
      returnShopProvider().userShop()?.effectiveRoomChangeBillingPolicy ??
      RoomChangeBillingPolicy.chooseDuringChange;
  final showModePicker =
      policy == RoomChangeBillingPolicy.chooseDuringChange;

  RoomChangeBillingMode mode =
      policy == RoomChangeBillingPolicy.alwaysSplitBilling
          ? RoomChangeBillingMode.splitBilling
          : RoomChangeBillingMode.simpleSwap;
  RoomClass? selectedRoom;
  String? selectedPriceUuid;
  bool keepCurrentPrice = false;

  final searchController = TextEditingController();
  final oldChargeController = TextEditingController(
    text: formatLargeNumberDouble(suggestedOldRoomCharge()),
  );
  final newChargeController = TextEditingController(text: '0');
  final reasonController = TextEditingController();

  void syncNewRoomDefaults(RoomClass room) {
    selectedRoom = room;
    selectedPriceUuid = null;
    final rem = suggestedNewRoomRemainingCharge(room);
    newChargeController.text = formatLargeNumberDouble(rem);
  }

  final result = await showDialog<ChangeRoomChoice>(
    context: context,
    builder: (dialogContext) {
      String money(double v) =>
          formatMoneyMid(amount: v, context: dialogContext);

      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final query = searchController.text.trim().toLowerCase();
          final filteredRooms =
              allOtherRooms.where((r) {
                if (query.isEmpty) return true;
                return r.name.toLowerCase().contains(query);
              }).toList();

          // Compute live totals for the summary card.
          final room = selectedRoom;
          final fullPrice =
              room == null
                  ? null
                  : fullStayPriceFor(
                    room,
                    selectedPriceUuid: selectedPriceUuid,
                  );
          final oldChargeInput =
              parseRoomAmount(oldChargeController.text) ?? 0.0;
          final newChargeInput =
              parseRoomAmount(newChargeController.text) ?? 0.0;

          final double computedSubtotal;
          final double computedAmount;
          if (room == null) {
            computedSubtotal = booking.subtotal;
            computedAmount = booking.amount;
          } else if (mode == RoomChangeBillingMode.simpleSwap) {
            if (keepCurrentPrice) {
              computedSubtotal = booking.subtotal;
              computedAmount = booking.amount;
            } else {
              computedSubtotal = fullPrice!.subtotal;
              computedAmount = fullPrice.total;
            }
          } else {
            computedSubtotal = roundMoney(oldChargeInput + newChargeInput);
            computedAmount = computedSubtotal;
          }

          final paid = booking.paid;
          final newTotalWithOverstay = roundMoney(
            computedAmount + booking.overstayCharge,
          );
          final diff = roundMoney(newTotalWithOverstay - paid);

          Widget optionCard({
            required RoomChangeBillingMode value,
            required String title,
            required String badge,
            required String description,
            required IconData icon,
          }) {
            final selected = mode == value;
            final primary = theme.lightModeColor.prColor300;
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              mouseCursor: SystemMouseCursors.click,
              onTap: () {
                setDialogState(() {
                  mode = value;
                  if (mode == RoomChangeBillingMode.splitBilling &&
                      selectedRoom != null &&
                      (parseRoomAmount(newChargeController.text) ?? 0) <= 0) {
                    newChargeController.text = formatLargeNumberDouble(
                      suggestedNewRoomRemainingCharge(
                        selectedRoom!,
                        selectedPriceUuid: selectedPriceUuid,
                      ),
                    );
                  }
                });
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color:
                      selected
                          ? primary.withValues(alpha: 0.06)
                          : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? primary : Colors.grey.shade300,
                    width: selected ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 10,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(
                        selected
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        size: 20,
                        color: selected ? primary : Colors.grey.shade500,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Row(
                            spacing: 6,
                            children: [
                              Icon(
                                icon,
                                size: 15,
                                color:
                                    selected ? primary : Colors.grey.shade700,
                              ),
                              Expanded(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b3.fontSize,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade900,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      selected
                                          ? primary.withValues(alpha: 0.14)
                                          : Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  badge,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        selected
                                            ? primary
                                            : Colors.grey.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            description,
                            style: TextStyle(
                              fontSize: theme.mobileTexts.b4.fontSize,
                              color: Colors.grey.shade700,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final dialogMessage =
              showModePicker
                  ? 'Currently in ${booking.roomName}. Choose how to handle the billing, then select the new room.'
                  : mode == RoomChangeBillingMode.simpleSwap
                  ? 'Currently in ${booking.roomName}. Select the new room to swap this stay to.'
                  : 'Currently in ${booking.roomName}. Select the new room and review the old and new room charges.';

          return DialogTemplate(
            theme: theme,
            title: 'Change Room',
            message: dialogMessage,
            actionButtonText: 'Confirm Change',
            cancelText: 'Cancel',
            cancelAction: () => Navigator.of(dialogContext).pop(),
            action: () {
              if (room == null) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Select a Room',
                        message: 'Please select an available room to move to.',
                      ),
                );
                return;
              }
              if (mode == RoomChangeBillingMode.splitBilling &&
                  computedAmount < 0) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'Invalid Amount',
                        message: 'Room charges cannot be negative.',
                      ),
                );
                return;
              }
              if (mode == RoomChangeBillingMode.simpleSwap &&
                  !keepCurrentPrice &&
                  (fullPrice == null || !fullPrice.hasRate)) {
                showDialog(
                  context: dialogContext,
                  builder:
                      (_) => InfoAlert(
                        theme: theme,
                        title: 'No Rate Set',
                        message:
                            '${room.name} has no matching rate. Keep the current price or use Split Billing to enter a custom amount.',
                      ),
                );
                return;
              }

              final staff = currentUser();
              final staffName =
                  '${staff.name} ${staff.lastName ?? ''}'.trim();
              final reason = reasonController.text.trim();
              final modeText =
                  mode == RoomChangeBillingMode.simpleSwap
                      ? (keepCurrentPrice
                          ? 'Simple Swap (kept price ${money(computedAmount)})'
                          : 'Simple Swap (${money(computedAmount)})')
                      : 'Split Billing (${booking.roomName}: ${money(oldChargeInput)} + ${room.name}: ${money(newChargeInput)} = ${money(computedAmount)})';
              final note =
                  'Room changed: ${booking.roomName} → ${room.name} '
                  'on ${formatDateWithTime(now)}'
                  '${staffName.isNotEmpty ? ' by $staffName' : ''}'
                  ' · $modeText'
                  '${reason.isNotEmpty ? ' · Reason: $reason' : ''}';

              if (mode == RoomChangeBillingMode.simpleSwap) {
                if (keepCurrentPrice) {
                  Navigator.of(dialogContext).pop(
                    ChangeRoomChoice(
                      newRoom: room,
                      mode: mode,
                      newSubtotal: booking.subtotal,
                      newAmount: booking.amount,
                      rateUnit: booking.rateUnit,
                      ratePriceUuid: booking.ratePriceUuid,
                      rateName: booking.rateName,
                      rateValue: booking.rateValue,
                      isCustomRate: booking.isCustomRate,
                      isCustomAmount: true,
                      discount: booking.discount,
                      discountType: booking.discountType,
                      transferNote: note,
                    ),
                  );
                } else {
                  Navigator.of(dialogContext).pop(
                    ChangeRoomChoice(
                      newRoom: room,
                      mode: mode,
                      newSubtotal: fullPrice!.subtotal,
                      newAmount: fullPrice.total,
                      rateUnit: fullPrice.rateUnit,
                      ratePriceUuid: fullPrice.ratePriceUuid,
                      rateName: fullPrice.rateName,
                      rateValue: fullPrice.rateValue,
                      isCustomRate: fullPrice.isCustomRate,
                      isCustomAmount: false,
                      discount: booking.discount,
                      discountType: booking.discountType,
                      transferNote: note,
                    ),
                  );
                }
              } else {
                Navigator.of(dialogContext).pop(
                  ChangeRoomChoice(
                    newRoom: room,
                    mode: mode,
                    newSubtotal: computedSubtotal,
                    newAmount: computedAmount,
                    rateUnit: fullPrice?.rateUnit,
                    ratePriceUuid: fullPrice?.ratePriceUuid,
                    rateName: fullPrice?.rateName,
                    rateValue: fullPrice?.rateValue,
                    isCustomRate: true,
                    isCustomAmount: true,
                    discount: null,
                    discountType: null,
                    transferNote: note,
                  ),
                );
              }
            },
            widget: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 12,
                  children: [
                    if (showModePicker) ...[
                      Text(
                        '1. Choose Billing Method',
                        style: TextStyle(
                          fontSize: theme.mobileTexts.b3.fontSize,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      optionCard(
                        value: RoomChangeBillingMode.simpleSwap,
                        title: 'Simple Room Swap',
                        badge: 'Full Stay',
                        icon: Icons.swap_horiz_rounded,
                        description:
                            'Replace the room and recalculate the entire stay at the new room\'s rate (or keep the current price). Payments already made stay on this booking — any extra cost becomes Balance Due, and any overpayment can be refunded or kept as credit.',
                      ),
                      optionCard(
                        value: RoomChangeBillingMode.splitBilling,
                        title: 'Split Billing (Old Room + New Room)',
                        badge: 'Time Split',
                        icon: Icons.call_split_rounded,
                        description:
                            'Charge the old room for the time already spent in it (or a custom usage fee), and charge the new room for the remaining stay. Both amounts combine into the new total while keeping all existing payments intact.',
                      ),
                      const Divider(height: 8),
                    ],
                    Text(
                      showModePicker ? '2. Select New Room' : 'Select New Room',
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b3.fontSize,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade800,
                      ),
                    ),
                    if (allOtherRooms.length > 4)
                      GeneralTextfieldOnly(
                        hint: 'Search room by name...',
                        controller: searchController,
                        lines: 1,
                        theme: theme,
                        onChanged: (_) => setDialogState(() {}),
                      ),
                    if (filteredRooms.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No other rooms available.',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 175),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: filteredRooms.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 6),
                          itemBuilder: (_, i) {
                            final r = filteredRooms[i];
                            final blocked = roomBlockedReason[r.uuid];
                            final isSelected = selectedRoom?.uuid == r.uuid;
                            final price = mainRoomPrice(r);
                            final priceText =
                                price != null
                                    ? '${money(price.priceValue)} ${rateUnitLabel(price)}'
                                    : 'No rate set';
                            return InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap:
                                  blocked != null
                                      ? null
                                      : () => setDialogState(
                                        () => syncNewRoomDefaults(r),
                                      ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      blocked != null
                                          ? Colors.grey.shade100
                                          : isSelected
                                          ? theme.lightModeColor.prColor300
                                              .withValues(alpha: 0.08)
                                          : Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color:
                                        isSelected
                                            ? theme.lightModeColor.prColor300
                                            : Colors.grey.shade300,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isSelected
                                          ? Icons.check_circle_rounded
                                          : blocked != null
                                          ? Icons.block_rounded
                                          : Icons.meeting_room_outlined,
                                      size: 18,
                                      color:
                                          isSelected
                                              ? theme.lightModeColor.prColor300
                                              : blocked != null
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade600,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        r.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize:
                                              theme.mobileTexts.b3.fontSize,
                                          fontWeight: FontWeight.w600,
                                          color:
                                              blocked != null
                                                  ? Colors.grey.shade500
                                                  : Colors.grey.shade900,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      blocked ?? priceText,
                                      style: TextStyle(
                                        fontSize: theme.mobileTexts.b4.fontSize,
                                        fontWeight: FontWeight.w600,
                                        color:
                                            blocked != null
                                                ? Colors.red.shade400
                                                : theme
                                                    .lightModeColor
                                                    .prColor300,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    if (room != null && room.getPrices().length > 1) ...[
                      DropdownButtonFormField<String?>(
                        initialValue: selectedPriceUuid,
                        decoration: const InputDecoration(
                          labelText: 'New Room Rate',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Default Rate (Auto)'),
                          ),
                          for (final p in room.getPrices())
                            DropdownMenuItem<String?>(
                              value: p.uuid,
                              child: Text(
                                '${money(p.priceValue)} ${rateUnitLabel(p)}',
                              ),
                            ),
                        ],
                        onChanged: (val) {
                          setDialogState(() {
                            selectedPriceUuid = val;
                            if (mode == RoomChangeBillingMode.splitBilling) {
                              newChargeController.text =
                                  formatLargeNumberDouble(
                                    suggestedNewRoomRemainingCharge(
                                      room,
                                      selectedPriceUuid: val,
                                    ),
                                  );
                            }
                          });
                        },
                      ),
                    ],
                    if (room != null &&
                        mode == RoomChangeBillingMode.simpleSwap)
                      CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        value: keepCurrentPrice,
                        onChanged:
                            (v) => setDialogState(
                              () => keepCurrentPrice = v ?? false,
                            ),
                        title: Text(
                          'Keep current booking price (${money(booking.amount)})',
                          style: TextStyle(
                            fontSize: theme.mobileTexts.b4.fontSize,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          'Useful for complimentary upgrades or maintenance room moves.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    if (room != null &&
                        mode == RoomChangeBillingMode.splitBilling) ...[
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: oldChargeController,
                              onChanged: (_) => setDialogState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: '${booking.roomName} (Old)',
                                helperText:
                                    hasStarted
                                        ? 'Used: ${durationSummary(effectiveStart, splitPoint)}'
                                        : 'Not started yet',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              controller: newChargeController,
                              onChanged: (_) => setDialogState(() {}),
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: '${room.name} (New)',
                                helperText:
                                    'Left: ${durationSummary(splitPoint, booking.end)}',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    TextField(
                      controller: reasonController,
                      decoration: const InputDecoration(
                        labelText: 'Reason / Note (Optional)',
                        hintText: 'e.g. Guest requested upgrade, AC issue',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                    if (room != null)
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          spacing: 6,
                          children: [
                            _summaryRow(
                              theme,
                              'Room Switch',
                              '${booking.roomName} → ${room.name}',
                            ),
                            _summaryRow(
                              theme,
                              'Previous Room Charge',
                              money(booking.amount),
                            ),
                            _summaryRow(
                              theme,
                              'New Room Charge',
                              money(computedAmount),
                            ),
                            _summaryRow(
                              theme,
                              'Already Paid',
                              money(paid),
                            ),
                            const Divider(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  diff > bookingMoneyTolerance
                                      ? 'Balance Due After Switch'
                                      : diff < -bookingMoneyTolerance
                                      ? 'Overpaid After Switch'
                                      : 'Payment Status',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b4.fontSize,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        diff > bookingMoneyTolerance
                                            ? Colors.orange.shade900
                                            : Colors.green.shade800,
                                  ),
                                ),
                                Text(
                                  diff > bookingMoneyTolerance
                                      ? money(diff)
                                      : diff < -bookingMoneyTolerance
                                      ? money(-diff)
                                      : 'Fully Paid',
                                  style: TextStyle(
                                    fontSize: theme.mobileTexts.b3.fontSize,
                                    fontWeight: FontWeight.bold,
                                    color:
                                        diff > bookingMoneyTolerance
                                            ? Colors.orange.shade900
                                            : Colors.green.shade800,
                                  ),
                                ),
                              ],
                            ),
                            if (diff < -bookingMoneyTolerance)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'You can refund the overpayment or leave it as credit on this booking.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade700,
                                  ),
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
        },
      );
    },
  );

  searchController.dispose();
  oldChargeController.dispose();
  newChargeController.dispose();
  reasonController.dispose();

  return result;
}

Widget _summaryRow(ThemeProvider theme, String label, String value) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    spacing: 12,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          color: Colors.grey.shade700,
        ),
      ),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade900,
          ),
        ),
      ),
    ],
  );
}
