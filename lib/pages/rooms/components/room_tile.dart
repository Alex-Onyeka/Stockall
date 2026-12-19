import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

/// Polished hospitality card representing a room in the Rooms list.
class RoomTile extends StatelessWidget {
  final RoomClass room;
  final RoomStatus status;
  final ThemeProvider theme;
  final bool isSelectMode;
  final bool isSelected;
  final Function() action;
  final Function()? longPress;
  // Booked by a guest past check-out: "Due for Check-Out".
  final bool overdue;
  // Booked by a reservation not checked in yet: "Booked · Awaiting
  // Check-In".
  final bool awaitingCheckIn;

  const RoomTile({
    super.key,
    required this.room,
    required this.status,
    required this.theme,
    required this.action,
    this.isSelectMode = false,
    this.isSelected = false,
    this.longPress,
    this.overdue = false,
    this.awaitingCheckIn = false,
  });

  String _categoriesText(BuildContext context) {
    final provider = returnRoomCategoriesProvider(context: context);
    final names =
        (room.categories ?? [])
            .map((uuid) => provider.categoryByUuid(uuid)?.name)
            .whereType<String>()
            .toList();
    return names.isEmpty ? 'Uncategorized' : names.join(' · ');
  }

  Color _statusAccentColor() {
    switch (status) {
      case RoomStatus.booked:
        return Colors.green.shade600;
      case RoomStatus.available:
        return theme.lightModeColor.prColor300;
      case RoomStatus.unavailable:
        return Colors.grey.shade400;
    }
  }

  @override
  Widget build(BuildContext context) {
    final price = mainRoomPrice(room);
    final hasDiscount = price != null && (room.discount ?? 0) > 0;
    final primary = theme.lightModeColor.prColor300;
    final activeBorder = theme.lightModeColor.prColor250;
    final accentColor = _statusAccentColor();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color:
              isSelected
                  ? activeBorder.withValues(alpha: 0.06)
                  : Colors.white,
          border: Border.all(
            color: isSelected ? activeBorder : Colors.grey.shade200,
            width: isSelected ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(12),
            onTap: action,
            onLongPress: longPress,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Row(
                        children: [
                          if (isSelectMode) ...[
                            Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color:
                                    isSelected
                                        ? activeBorder
                                        : Colors.transparent,
                                border: Border.all(
                                  color:
                                      isSelected
                                          ? activeBorder
                                          : Colors.grey.shade500,
                                  width: 1.5,
                                ),
                              ),
                              child:
                                  isSelected
                                      ? const Icon(
                                        Icons.check,
                                        size: 13,
                                        color: Colors.white,
                                      )
                                      : null,
                            ),
                            const SizedBox(width: 10),
                          ],
                          if (room.effectiveImageUrls.isNotEmpty)
                            ItemImageWidget(
                              itemUuid: room.uuid,
                              imageUrl: room.effectiveImageUrls.first,
                              allImageUrls: room.effectiveImageUrls,
                              itemName: room.name,
                              width: 60,
                              height: 60,
                              borderRadius: 10,
                              fallbackIcon: Icons.hotel_rounded,
                              iconSize: 24,
                            )
                          else
                            Container(
                              height: 60,
                              width: 60,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    primary.withValues(alpha: 0.12),
                                    primary.withValues(alpha: 0.04),
                                  ],
                                ),
                                border: Border.all(
                                  color: primary.withValues(alpha: 0.16),
                                ),
                              ),
                              child: Icon(
                                Icons.king_bed_rounded,
                                size: 26,
                                color: primary,
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            room.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize:
                                                  theme
                                                      .mobileTexts
                                                      .b2
                                                      .fontSize,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.black87,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.label_outline_rounded,
                                                size: 12,
                                                color:
                                                    theme
                                                        .lightModeColor
                                                        .secColor200,
                                              ),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  _categoriesText(context),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize:
                                                        theme
                                                            .mobileTexts
                                                            .b4
                                                            .fontSize,
                                                    fontWeight: FontWeight.w500,
                                                    color:
                                                        theme
                                                            .lightModeColor
                                                            .secColor200,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    RoomStatusChip(
                                      status: status,
                                      theme: theme,
                                      overdue: overdue,
                                      awaitingCheckIn: awaitingCheckIn,
                                    ),
                                    if (!isSelectMode) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 20,
                                        color: Colors.grey.shade400,
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Divider(
                                  height: 1,
                                  thickness: 0.7,
                                  color: Colors.grey.shade200,
                                ),
                                const SizedBox(height: 7),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: _PriceText(
                                        room: room,
                                        theme: theme,
                                        hasDiscount: hasDiscount,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      children: [
                                        if (hasDiscount)
                                          _MiniBadge(
                                            label:
                                                '-${formatLargeNumberDouble(room.discount ?? 0)}%',
                                            background: Colors.teal.shade50,
                                            borderColor: Colors.teal.shade200,
                                            textColor: Colors.teal.shade800,
                                          ),
                                        if (room.ordersRestricted)
                                          _MiniBadge(
                                            icon: Icons.block_rounded,
                                            label: 'Restricted',
                                            background: Colors.red.shade50,
                                            borderColor: Colors.red.shade200,
                                            textColor: Colors.red.shade800,
                                          ),
                                        if (room.housekeeping !=
                                            RoomHousekeepingStatus.clean)
                                          _MiniBadge(
                                            icon:
                                                Icons
                                                    .cleaning_services_outlined,
                                            label:
                                                RoomHousekeepingStatus.label(
                                                  room.housekeeping,
                                                ),
                                            background:
                                                room.housekeeping ==
                                                        RoomHousekeepingStatus
                                                            .dirty
                                                    ? Colors.orange.shade50
                                                    : Colors.blue.shade50,
                                            borderColor:
                                                room.housekeeping ==
                                                        RoomHousekeepingStatus
                                                            .dirty
                                                    ? Colors.orange.shade300
                                                    : Colors.blue.shade200,
                                            textColor:
                                                room.housekeeping ==
                                                        RoomHousekeepingStatus
                                                            .dirty
                                                    ? Colors.orange.shade900
                                                    : Colors.blue.shade800,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final IconData? icon;
  final String label;
  final Color background;
  final Color borderColor;
  final Color textColor;

  const _MiniBadge({
    this.icon,
    required this.label,
    required this.background,
    required this.borderColor,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = returnTheme(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: borderColor),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: theme.mobileTexts.b5.fontSize,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceText extends StatelessWidget {
  final RoomClass room;
  final ThemeProvider theme;
  final bool hasDiscount;

  const _PriceText({
    required this.room,
    required this.theme,
    required this.hasDiscount,
  });

  @override
  Widget build(BuildContext context) {
    final price = mainRoomPrice(room);
    final style = TextStyle(
      fontSize: theme.mobileTexts.b3.fontSize,
      fontWeight: FontWeight.bold,
      color: theme.lightModeColor.prColor300,
    );
    if (price == null) {
      return Text(
        'No Price Set',
        style: style.copyWith(color: Colors.grey.shade600),
      );
    }
    final full = price.priceValue;
    final discounted = full - full * ((room.discount ?? 0) / 100);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: formatMoneyMid(
              amount: hasDiscount ? discounted : full,
              context: context,
            ),
          ),
          if (hasDiscount) ...[
            const TextSpan(text: '  '),
            TextSpan(
              text: formatMoneyMid(amount: full, context: context),
              style: TextStyle(
                fontSize: theme.mobileTexts.b4.fontSize,
                fontWeight: FontWeight.normal,
                decoration: TextDecoration.lineThrough,
                color: Colors.grey.shade500,
              ),
            ),
          ],
          TextSpan(
            text: roomPriceSuffix(price),
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              fontWeight: FontWeight.w600,
              color: theme.lightModeColor.secColor200,
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

// Colours match the room calendar: booked green, available white,
// unavailable grey. [overdue]: booked by a guest past check-out who
// hasn't been checked out, shown as "Due for Check-Out" (orange).
// [awaitingCheckIn]: booked by a reservation whose guest hasn't been
// checked in, shown as "Booked · Awaiting Check-In" (amber).
class RoomStatusChip extends StatelessWidget {
  final RoomStatus status;
  final ThemeProvider theme;
  final bool overdue;
  final bool awaitingCheckIn;

  const RoomStatusChip({
    super.key,
    required this.status,
    required this.theme,
    this.overdue = false,
    this.awaitingCheckIn = false,
  });

  @override
  Widget build(BuildContext context) {
    late final Color fill;
    late final Color border;
    late final Color text;
    late final Color dot;
    late final String label;
    switch (status) {
      case RoomStatus.booked:
        final waiting = awaitingCheckIn && !overdue;
        fill =
            overdue
                ? Colors.orange.shade700
                : waiting
                ? Colors.amber.shade700
                : Colors.green.shade600;
        border = fill;
        text = Colors.white;
        dot = Colors.white;
        label =
            overdue
                ? 'Due for Check-Out'
                : waiting
                ? 'Booked · Awaiting Check-In'
                : 'Booked';
      case RoomStatus.available:
        fill = Colors.white;
        border = Colors.grey.shade400;
        text = Colors.grey.shade800;
        dot = theme.lightModeColor.prColor300;
        label = 'Available';
      case RoomStatus.unavailable:
        fill = Colors.grey.shade200;
        border = Colors.grey.shade400;
        text = Colors.grey.shade700;
        dot = Colors.grey.shade600;
        label = 'Unavailable';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: theme.mobileTexts.b4.fontSize,
              fontWeight: FontWeight.bold,
              color: text,
            ),
          ),
        ],
      ),
    );
  }
}
