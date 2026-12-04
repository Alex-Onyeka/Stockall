import 'package:flutter/material.dart';
import 'package:stockall/classes/temp_rooms/room_form_logic.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/pages/rooms/components/room_price_dialog.dart';
import 'package:stockall/providers/theme_provider.dart';

// A room's price list (hourly, daily, weekly, monthly and custom named
// prices), used by Add/Edit Room and each card of its "Add Multiple"
// mode. Adding or editing opens showRoomPriceDialog; [onChanged] gets
// the new list.
class RoomPriceListEditor extends StatelessWidget {
  final ThemeProvider theme;
  final String roomUuid;
  final List<RoomPriceClass> prices;
  final ValueChanged<List<RoomPriceClass>> onChanged;

  const RoomPriceListEditor({
    super.key,
    required this.theme,
    required this.roomUuid,
    required this.prices,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Prices',
              style: TextStyle(
                fontSize: theme.mobileTexts.b2.fontSize,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextButton.icon(
              onPressed: () => _editPrice(context),
              icon: const Icon(Icons.add, size: 18),
              label: Text(
                'Add Price',
                style: TextStyle(fontSize: theme.mobileTexts.b3.fontSize),
              ),
            ),
          ],
        ),
        Text(
          'Hourly, daily, weekly and monthly prices, each optional, plus custom named prices (e.g. a promo).',
          style: TextStyle(
            fontSize: theme.mobileTexts.b4.fontSize,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        if (prices.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Text(
              'No prices yet. Add at least one so bookings can be priced automatically.',
              style: TextStyle(
                fontSize: theme.mobileTexts.b3.fontSize,
                color: Colors.grey.shade600,
              ),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              children: [
                for (var i = 0; i < prices.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, color: Colors.grey.shade300),
                  _priceRow(context, prices[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _priceRow(BuildContext context, RoomPriceClass price) {
    final subtitle =
        price.isCustom
            ? 'Custom price, one amount per booking'
            : (price.name ?? RoomPriceUnit.label(price.unit));
    return ListTile(
      dense: true,
      title: Text(
        price.isCustom
            ? price.displayName()
            : RoomPriceUnit.label(price.unit),
        style: TextStyle(
          fontSize: theme.mobileTexts.b2.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: theme.mobileTexts.b4.fontSize),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${formatMoneyMid(amount: price.priceValue, context: context)}${price.isCustom ? '' : roomPriceSuffix(price)}',
            style: TextStyle(
              fontSize: theme.mobileTexts.b3.fontSize,
              fontWeight: FontWeight.bold,
              color: theme.lightModeColor.prColor300,
            ),
          ),
          IconButton(
            tooltip: 'Edit Price',
            mouseCursor: SystemMouseCursors.click,
            onPressed: () => _editPrice(context, price: price),
            icon: const Icon(Icons.edit_outlined, size: 18),
          ),
          IconButton(
            tooltip: 'Remove Price',
            mouseCursor: SystemMouseCursors.click,
            onPressed: () => onChanged(removeRoomPrice(prices, price.uuid)),
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: Colors.red.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _editPrice(
    BuildContext context, {
    RoomPriceClass? price,
  }) async {
    final result = await showRoomPriceDialog(
      context: context,
      roomUuid: roomUuid,
      currentPrices: prices,
      price: price,
    );
    if (result != null && context.mounted) {
      onChanged(upsertRoomPrice(prices, result));
    }
  }
}

// A bold title, optional help lines and a checkbox; tapping the row
// toggles it. Used for Add Room's "Allow…" settings.
class RoomCheckboxRow extends StatelessWidget {
  final ThemeProvider theme;
  final String title;
  final List<String> lines;
  final bool value;
  final ValueChanged<bool> onChanged;
  final double topPadding;

  const RoomCheckboxRow({
    super.key,
    required this.theme,
    required this.title,
    this.lines = const [],
    required this.value,
    required this.onChanged,
    this.topPadding = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: topPadding),
      child: InkWell(
        mouseCursor: SystemMouseCursors.click,
        onTap: () {
          onChanged(!value);
          FocusManager.instance.primaryFocus?.unfocus();
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: theme.mobileTexts.b1.fontSize,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  for (final line in lines)
                    Text(
                      line,
                      style: TextStyle(
                        fontSize: theme.mobileTexts.b4.fontSize,
                      ),
                    ),
                ],
              ),
            ),
            Checkbox(
              activeColor: theme.lightModeColor.secColor100,
              value: value,
              onChanged: (v) {
                onChanged(v ?? false);
                FocusManager.instance.primaryFocus?.unfocus();
              },
            ),
          ],
        ),
      ),
    );
  }
}
