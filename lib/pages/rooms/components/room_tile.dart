import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/components/major/item_image_widget.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';
import 'package:stockall/providers/theme_provider.dart';

// A room in the Rooms list, laid out like ProductTileMain: select dot,
// icon, name and categories, main price (with discount) and status chip.
class RoomTile extends StatelessWidget {
  final RoomClass room;
  final RoomStatus status;
  final ThemeProvider theme;
  final bool isSelectMode;
  final bool isSelected;
  final Function() action;
  final Function()? longPress;

  const RoomTile({
    super.key,
    required this.room,
    required this.status,
    required this.theme,
    required this.action,
    this.isSelectMode = false,
    this.isSelected = false,
    this.longPress,
  });

  String _categoriesText(BuildContext context) {
    final provider = returnRoomCategoriesProvider(context: context);
    final names =
        (room.categories ?? [])
            .map((uuid) => provider.categoryByUuid(uuid)?.name)
            .whereType<String>()
            .toList();
    return names.isEmpty ? 'No Category' : names.join('  |  ');
  }

  @override
  Widget build(BuildContext context) {
    final price = mainRoomPrice(room);
    final hasDiscount = price != null && (room.discount ?? 0) > 0;
    return Padding(
      padding: const EdgeInsets.all(5.0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(5),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: const Color.fromARGB(24, 158, 158, 158),
              blurRadius: 5,
            ),
          ],
        ),
        child: Material(
          borderRadius: BorderRadius.circular(5),
          color: Colors.white,
          child: InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: BorderRadius.circular(5),
            onTap: action,
            onLongPress: longPress,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              child: Row(
                children: [
                  if (isSelectMode) ...[
                    Container(
                      padding: const EdgeInsets.all(1),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.grey.shade600),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color:
                              isSelected
                                  ? theme.lightModeColor.prColor250
                                  : Colors.transparent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (room.effectiveImageUrls.isNotEmpty)
                    ItemImageWidget(
                      itemUuid: room.uuid,
                      imageUrl: room.effectiveImageUrls.first,
                      allImageUrls: room.effectiveImageUrls,
                      itemName: room.name,
                      width: 45,
                      height: 50,
                      borderRadius: 5,
                      fallbackIcon: Icons.hotel_rounded,
                      iconSize: 18,
                    )
                  else
                    Container(
                      height: 50,
                      width: 30,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(5),
                        color: Colors.grey.shade200,
                      ),
                      child: const Icon(Icons.hotel_rounded, size: 18),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    room.name,
                                    style: TextStyle(
                                      fontSize:
                                          theme.mobileTexts.b2.fontSize,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    _categoriesText(context),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize:
                                          theme.mobileTexts.b4.fontSize,
                                      fontWeight: FontWeight.w600,
                                      color:
                                          theme.lightModeColor.secColor200,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!isSelectMode)
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 18,
                                color: Colors.grey.shade400,
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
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
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 6,
                              children: [
                                if (room.ordersRestricted)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade50,
                                      border: Border.all(
                                        color: Colors.red.shade300,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      'Restricted',
                                      style: TextStyle(
                                        fontSize:
                                            theme.mobileTexts.b4.fontSize,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.red.shade800,
                                      ),
                                    ),
                                  ),
                                if (room.housekeeping !=
                                    RoomHousekeepingStatus.clean)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          room.housekeeping ==
                                                  RoomHousekeepingStatus.dirty
                                              ? Colors.orange.shade50
                                              : Colors.blue.shade50,
                                      border: Border.all(
                                        color:
                                            room.housekeeping ==
                                                    RoomHousekeepingStatus.dirty
                                                ? Colors.orange.shade400
                                                : Colors.blue.shade300,
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      RoomHousekeepingStatus.label(
                                        room.housekeeping,
                                      ),
                                      style: TextStyle(
                                        fontSize:
                                            theme.mobileTexts.b4.fontSize,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            room.housekeeping ==
                                                    RoomHousekeepingStatus.dirty
                                                ? Colors.orange.shade900
                                                : Colors.blue.shade800,
                                      ),
                                    ),
                                  ),
                                RoomStatusChip(status: status, theme: theme),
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
        ),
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
      return Text('No Price Set', style: style);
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
            const TextSpan(text: ' / '),
            TextSpan(
              text: formatMoneyMid(amount: full, context: context),
              style: const TextStyle(
                decoration: TextDecoration.lineThrough,
                color: Colors.grey,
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
// unavailable grey.
class RoomStatusChip extends StatelessWidget {
  final RoomStatus status;
  final ThemeProvider theme;

  const RoomStatusChip({
    super.key,
    required this.status,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    late final Color fill;
    late final Color border;
    late final Color text;
    late final String label;
    switch (status) {
      case RoomStatus.booked:
        fill = Colors.green.shade600;
        border = Colors.green.shade600;
        text = Colors.white;
        label = 'Booked';
      case RoomStatus.available:
        fill = Colors.white;
        border = Colors.grey.shade700;
        text = Colors.grey.shade800;
        label = 'Available';
      case RoomStatus.unavailable:
        fill = Colors.grey.shade300;
        border = Colors.grey.shade500;
        text = Colors.grey.shade800;
        label = 'Unavailable';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fill,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: theme.mobileTexts.b4.fontSize,
          fontWeight: FontWeight.bold,
          color: text,
        ),
      ),
    );
  }
}
