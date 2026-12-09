import 'package:flutter_test/flutter_test.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_list_filter.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';
import 'package:stockall/providers/department_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';

RoomClass room(
  String uuid,
  String name, {
  List<String>? categories,
  List<String>? departments,
  List<RoomPriceClass>? prices,
  bool manageAvailability = true,
  List<RoomUnavailablePeriod>? periods,
}) {
  return RoomClass(
    uuid: uuid,
    shopId: 1,
    name: name,
    categories: categories,
    departmentUuids: departments,
    pricesList: prices,
    manageAvailability: manageAvailability,
    unavailablePeriods: periods,
    createdAt: DateTime(2026),
  );
}

RoomPriceClass price(int unit, double value, {String? name}) {
  return RoomPriceClass(
    uuid: 'p-$unit-$value',
    roomUuid: 'r',
    unit: unit,
    name: name,
    priceValue: value,
    createdAt: DateTime(2026),
  );
}

BookingRecord booking(
  String roomUuid,
  DateTime start,
  DateTime end, {
  int status = BookingStatus.active,
}) {
  return BookingRecord(
    uuid: 'b-$roomUuid-$start',
    shopId: 1,
    roomUuid: roomUuid,
    roomName: roomUuid,
    start: start,
    end: end,
    bookingType: BookingType.fullTime,
    billedHours: 0,
    subtotal: 0,
    amount: 0,
    status: status,
    createdAt: DateTime(2026),
  );
}

void main() {
  final r101 = room('r101', 'Room 101', categories: ['top']);
  final r102 = room('r102', 'Room 102', categories: ['top', 'left']);
  final suite = room('suite', 'Royal Suite', categories: ['left']);
  final statuses = {
    'r101': RoomStatus.booked,
    'r102': RoomStatus.available,
    'suite': RoomStatus.unavailable,
  };
  RoomStatus statusOf(RoomClass r) => statuses[r.uuid]!;
  final all = [r101, r102, suite];

  List<String> names(List<RoomClass> rooms) =>
      rooms.map((r) => r.name).toList();

  group('filterRooms', () {
    test('tabs: All Rooms, Booked, Available, Unavailable', () {
      expect(
        names(filterRooms(rooms: all, statusOf: statusOf, tab: RoomsTab.all)),
        ['Room 101', 'Room 102', 'Royal Suite'],
      );
      expect(
        names(
          filterRooms(rooms: all, statusOf: statusOf, tab: RoomsTab.booked),
        ),
        ['Room 101'],
      );
      expect(
        names(
          filterRooms(
            rooms: all,
            statusOf: statusOf,
            tab: RoomsTab.available,
          ),
        ),
        ['Room 102'],
      );
      expect(
        names(
          filterRooms(
            rooms: all,
            statusOf: statusOf,
            tab: RoomsTab.unavailable,
          ),
        ),
        ['Royal Suite'],
      );
    });

    test('search matches the name, ignoring case and spaces around', () {
      expect(
        names(
          filterRooms(
            rooms: all,
            statusOf: statusOf,
            tab: RoomsTab.all,
            search: '  ROOM 10 ',
          ),
        ),
        ['Room 101', 'Room 102'],
      );
    });

    test('room category filter', () {
      expect(
        names(
          filterRooms(
            rooms: all,
            statusOf: statusOf,
            tab: RoomsTab.all,
            categoryUuid: 'left',
          ),
        ),
        ['Room 102', 'Royal Suite'],
      );
    });

    test('tab, search and category combine', () {
      expect(
        names(
          filterRooms(
            rooms: all,
            statusOf: statusOf,
            tab: RoomsTab.available,
            search: 'room',
            categoryUuid: 'top',
          ),
        ),
        ['Room 102'],
      );
    });

    test('tab labels', () {
      expect(RoomsTab.values.map((t) => t.label), [
        'All Rooms',
        'Booked',
        'Available',
        'Unavailable',
      ]);
    });
  });

  group('mainRoomPrice', () {
    test('daily first, then hourly, weekly, monthly', () {
      expect(
        mainRoomPrice(
          room(
            'r',
            'R',
            prices: [
              price(RoomPriceUnit.weekly, 65000),
              price(RoomPriceUnit.hourly, 2000),
              price(RoomPriceUnit.daily, 10000),
            ],
          ),
        )!.unit,
        RoomPriceUnit.daily,
      );
      expect(
        mainRoomPrice(
          room(
            'r',
            'R',
            prices: [
              price(RoomPriceUnit.monthly, 240000),
              price(RoomPriceUnit.hourly, 2000),
            ],
          ),
        )!.unit,
        RoomPriceUnit.hourly,
      );
    });

    test('a custom price only when no unit is priced', () {
      final p = mainRoomPrice(
        room(
          'r',
          'R',
          prices: [
            price(RoomPriceUnit.custom, 50000, name: 'Promo'),
            price(RoomPriceUnit.daily, 0),
          ],
        ),
      );
      expect(p!.unit, RoomPriceUnit.custom);
      expect(roomPriceSuffix(p), ' (Promo)');
    });

    test('no price set', () {
      expect(mainRoomPrice(room('r', 'R')), isNull);
    });

    test('suffixes', () {
      expect(roomPriceSuffix(price(RoomPriceUnit.hourly, 1)), '/hour');
      expect(roomPriceSuffix(price(RoomPriceUnit.daily, 1)), '/day');
      expect(roomPriceSuffix(price(RoomPriceUnit.weekly, 1)), '/week');
      expect(roomPriceSuffix(price(RoomPriceUnit.monthly, 1)), '/month');
    });
  });

  group('nextStatusChange (tiles refresh when a booking starts or ends)',
      () {
    final now = DateTime(2026, 12, 10, 15);

    test('the next booking start or end after now', () {
      final next = nextStatusChange(
        rooms: [r101, r102],
        bookings: [
          booking('r101', DateTime(2026, 12, 5, 12), DateTime(2026, 12, 12, 12)),
          booking('r102', DateTime(2026, 12, 11, 12), DateTime(2026, 12, 13, 12)),
        ],
        now: now,
      );
      expect(next, DateTime(2026, 12, 11, 12));
    });

    test('unavailable period edges count too', () {
      final next = nextStatusChange(
        rooms: [
          room(
            'r',
            'R',
            periods: [
              RoomUnavailablePeriod(
                uuid: 'u',
                start: DateTime(2026, 12, 1),
                end: DateTime(2026, 12, 10, 18),
                createdAt: DateTime(2026),
              ),
            ],
          ),
        ],
        bookings: [],
        now: now,
      );
      expect(next, DateTime(2026, 12, 10, 18));
    });

    test('cancelled bookings and unmanaged rooms are ignored', () {
      final next = nextStatusChange(
        rooms: [room('manual', 'Manual', manageAvailability: false), r101],
        bookings: [
          booking('manual', DateTime(2026, 12, 11), DateTime(2026, 12, 12)),
          booking(
            'r101',
            DateTime(2026, 12, 11),
            DateTime(2026, 12, 12),
            status: BookingStatus.cancelled,
          ),
        ],
        now: now,
      );
      expect(next, isNull);
    });

    test('nothing in the future: null', () {
      expect(
        nextStatusChange(
          rooms: [r101],
          bookings: [
            booking('r101', DateTime(2026, 12, 1), DateTime(2026, 12, 2)),
          ],
          now: now,
        ),
        isNull,
      );
    });
  });

  group('department rule (same as items)', () {
    bool visible(
      RoomClass r, {
      bool canViewAll = false,
      bool isUnassignedUser = false,
      String? currentDept = 'dept-1',
    }) {
      return DepartmentProvider.departmentRecordVisible(
        manageDepartments: true,
        canViewAll: canViewAll,
        isUnassignedUser: isUnassignedUser,
        currentDeptUuid: currentDept,
        departmentUuids: r.departmentUuids,
        includeUnassignedWhenDeptSelected:
            RoomsProvider.includeRoomsWithNoDepartment,
      );
    }

    final inDept1 = room('a', 'A', departments: ['dept-1']);
    final inDept2 = room('b', 'B', departments: ['dept-2']);
    final noDept = room('c', 'C');

    test('a selected department shows its rooms and rooms in none', () {
      expect(visible(inDept1), isTrue);
      expect(visible(inDept2), isFalse);
      expect(visible(noDept), isTrue);
    });

    test('staff in no department see only rooms in no department', () {
      expect(visible(inDept1, isUnassignedUser: true), isFalse);
      expect(visible(noDept, isUnassignedUser: true), isTrue);
    });

    test('no current department: only "view all" staff see rooms', () {
      expect(visible(inDept1, currentDept: null), isFalse);
      expect(visible(inDept1, currentDept: null, canViewAll: true), isTrue);
    });
  });
}
