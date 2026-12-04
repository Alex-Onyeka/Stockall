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

// One card of Add Room's "Add Multiple" mode, as the batch rules see it.
class RoomBatchEntry {
  final String name;
  final bool hasPrices;

  const RoomBatchEntry({required this.name, required this.hasPrices});

  // No name and no prices: skipped on create, and removed or cleared
  // without asking.
  bool get isBlank => name.trim().isEmpty && !hasPrices;
}

// Error for the whole batch, or null when valid. Cards are numbered from
// 1 in list order (blank ones included, as on screen). Blank cards are
// skipped. Names are compared trimmed and ignoring case, within the batch
// and against [existingNames] (every room in the shop).
String? validateRoomBatch({
  required List<RoomBatchEntry> entries,
  required Iterable<String> existingNames,
}) {
  String key(String name) => name.trim().toLowerCase();

  final filled = <int>[
    for (var i = 0; i < entries.length; i++)
      if (!entries[i].isBlank) i,
  ];
  if (filled.isEmpty) {
    return 'Add at least one room. Enter a name for each room you want to create.';
  }

  for (final i in filled) {
    if (entries[i].name.trim().isEmpty) {
      return 'Room ${i + 1} has no name. Enter a name, or remove the room.';
    }
  }

  final byName = <String, List<int>>{};
  for (final i in filled) {
    byName.putIfAbsent(key(entries[i].name), () => []).add(i);
  }
  for (final cards in byName.values) {
    if (cards.length > 1) {
      final numbers = cards.map((i) => '${i + 1}').toList();
      final list =
          '${numbers.sublist(0, numbers.length - 1).join(', ')} and ${numbers.last}';
      return 'Rooms $list are ${cards.length == 2 ? 'both' : 'all'} named "${entries[cards.first].name.trim()}". Each room needs its own name.';
    }
  }

  final existing = existingNames.map(key).toSet();
  for (final i in filled) {
    if (existing.contains(key(entries[i].name))) {
      return 'Room ${i + 1}: a room named "${entries[i].name.trim()}" already exists. Use another name.';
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
