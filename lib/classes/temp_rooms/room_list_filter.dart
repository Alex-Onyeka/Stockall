import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';

// Pure helpers behind the Rooms page (tabs, search, category filter,
// tile price). Tested in test/hotel_rooms_page_logic_test.dart.

enum RoomsTab { all, booked, available, unavailable, needsCleaning }

extension RoomsTabLabel on RoomsTab {
  String get label {
    switch (this) {
      case RoomsTab.all:
        return 'All Rooms';
      case RoomsTab.booked:
        return 'Booked';
      case RoomsTab.available:
        return 'Available';
      case RoomsTab.unavailable:
        return 'Unavailable';
      case RoomsTab.needsCleaning:
        return 'Needs Cleaning';
    }
  }
}

bool roomInTab(RoomsTab tab, RoomStatus status) {
  switch (tab) {
    case RoomsTab.all:
    case RoomsTab.needsCleaning:
      return true;
    case RoomsTab.booked:
      return status == RoomStatus.booked;
    case RoomsTab.available:
      return status == RoomStatus.available;
    case RoomsTab.unavailable:
      return status == RoomStatus.unavailable;
  }
}

// Name contains the search text (case-insensitive), in the tab, and in
// the room category when one is picked.
List<RoomClass> filterRooms({
  required List<RoomClass> rooms,
  required RoomStatus Function(RoomClass room) statusOf,
  required RoomsTab tab,
  String search = '',
  String? categoryUuid,
}) {
  final query = search.trim().toLowerCase();
  return rooms.where((room) {
    if (query.isNotEmpty && !room.name.toLowerCase().contains(query)) {
      return false;
    }
    if (categoryUuid != null &&
        !(room.categories?.contains(categoryUuid) ?? false)) {
      return false;
    }
    if (tab == RoomsTab.needsCleaning) {
      return room.housekeeping != RoomHousekeepingStatus.clean;
    }
    return roomInTab(tab, statusOf(room));
  }).toList();
}

// Price shown on the tile: daily first (the usual stay), then hourly,
// weekly, monthly, then the first custom price; null if nothing priced.
const List<int> _tilePriceOrder = [
  RoomPriceUnit.daily,
  RoomPriceUnit.hourly,
  RoomPriceUnit.weekly,
  RoomPriceUnit.monthly,
];

RoomPriceClass? mainRoomPrice(RoomClass room) {
  final prices = room.getPrices().where((p) => p.priceValue > 0);
  for (final unit in _tilePriceOrder) {
    for (final price in prices) {
      if (price.unit == unit) return price;
    }
  }
  for (final price in prices) {
    if (price.isCustom) return price;
  }
  return null;
}

// "/day", "/hour"…; custom prices show their name instead.
String roomPriceSuffix(RoomPriceClass price) {
  switch (price.unit) {
    case RoomPriceUnit.hourly:
      return '/hour';
    case RoomPriceUnit.daily:
      return '/day';
    case RoomPriceUnit.weekly:
      return '/week';
    case RoomPriceUnit.monthly:
      return '/month';
    default:
      return ' (${price.displayName()})';
  }
}
