import 'package:stockall/classes/temp_rooms/room_price_class.dart';

// Pure rules behind the Add/Edit Room form. Tested in
// test/hotel_room_form_test.dart.

// Adds or replaces a price in the list.
// - A unit price (hourly/daily/weekly/monthly) is unique per unit:
//   saving one for a unit that already has a price replaces it.
// - Custom prices are matched by uuid, so several can exist.
// Order: units by size (hourly → monthly), then custom prices in the
// order they were added.
List<RoomPriceClass> upsertRoomPrice(
  List<RoomPriceClass> prices,
  RoomPriceClass price,
) {
  final result =
      prices.where((p) {
        if (p.uuid == price.uuid) return false;
        if (!price.isCustom && !p.isCustom && p.unit == price.unit) {
          return false;
        }
        return true;
      }).toList();
  result.add(price);
  return sortRoomPrices(result);
}

List<RoomPriceClass> removeRoomPrice(
  List<RoomPriceClass> prices,
  String uuid,
) {
  return prices.where((p) => p.uuid != uuid).toList();
}

List<RoomPriceClass> sortRoomPrices(List<RoomPriceClass> prices) {
  final units =
      prices.where((p) => !p.isCustom).toList()
        ..sort((a, b) => a.unit.compareTo(b.unit));
  final custom = prices.where((p) => p.isCustom).toList();
  return [...units, ...custom];
}

// Units that don't have a price yet (offered first when adding).
List<int> unitsWithoutPrice(List<RoomPriceClass> prices) {
  return RoomPriceUnit.timeUnitsDescending.reversed
      .where((u) => !prices.any((p) => p.unit == u))
      .toList();
}

// Error for a price entry, or null when valid.
String? validateRoomPrice({
  required int unit,
  required String name,
  required String amountText,
}) {
  if (unit == RoomPriceUnit.custom && name.trim().isEmpty) {
    return 'Enter a name for the custom price (e.g. Weekend promo).';
  }
  final amount = parseRoomAmount(amountText);
  if (amount == null || amount <= 0) {
    return 'Enter a price above zero.';
  }
  return null;
}

// Error for the whole room, or null when valid. Prices are optional:
// a room with none can still use a custom amount on its bookings.
String? validateRoomForm({
  required String name,
  required String discountText,
}) {
  if (name.trim().isEmpty) {
    return 'Room name cannot be empty. Please enter a name and try again.';
  }
  if (discountText.trim().isNotEmpty) {
    final discount = parseRoomAmount(discountText);
    if (discount == null || discount < 0 || discount > 100) {
      return 'Discount must be a percentage between 0 and 100.';
    }
  }
  return null;
}

// Reads "10,000" or "10000.5"; null when not a number.
double? parseRoomAmount(String text) {
  final cleaned = text.replaceAll(',', '').trim();
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}
