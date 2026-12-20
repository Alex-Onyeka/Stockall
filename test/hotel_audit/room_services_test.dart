import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stockall/classes/temp_booking_records/booking_logic.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_booking_records/booking_room_service.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_history.dart';
import 'package:stockall/classes/temp_room_service_records/room_service_record.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/booking_records/booking_records_func.dart';
import 'package:stockall/local_database/main_database.dart';
import 'package:stockall/local_database/room_service_records/room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/created/created_room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/deleted/deleted_room_service_records_func.dart';
import 'package:stockall/local_database/room_service_records/unsync_funcs/updated/updated_room_service_records_func.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/main.dart';
import 'package:stockall/pages/report/hotel_report_/rooms_report_main/class/rooms_report_logic.dart';
import 'package:stockall/providers/connectivity_provider.dart';
import 'package:stockall/providers/room_service_records_provider.dart';
import 'package:stockall/providers/rooms_provider.dart';

import 'hotel_audit_harness.dart';

// Room services recorded on Room Details: on the guest's booking when one
// is in the room (no charge), otherwise on the room; the merged history;
// who may change what; the sync; and the Rooms report's count. Each test
// uses its own room. Offline, except the sync tests, which talk to a fake
// server.

final requests = <http.Request>[];

// What the fake server returns for room_service_records.
List<Map<String, dynamic>> serverRecords = [];

RoomServiceRecordsProvider get provider => RoomServiceRecordsProvider();

var _roomNo = 0;

Future<String> newRoom() async {
  final uuid = 'room-s${++_roomNo}';
  final room = auditRoom(uuid, 'Room S$_roomNo', 50000);
  await RoomsFunc().put(room);
  RoomsProvider().roomsMain.add(room);
  return uuid;
}

BookingRoomService service(
  String note, {
  String? uuid,
  DateTime? time,
  String? attendant,
}) => BookingRoomService(
  uuid: uuid ?? nextUuid('svc'),
  time: time ?? DateTime.now(),
  note: note,
  subStaffUuid: attendant,
  subStaffName: attendant == null ? null : 'Chi',
  createdAt: DateTime.now(),
  staffId: 'user-owner',
  staffName: 'Owner',
);

Future<BookingRecord> stayIn(
  String room, {
  Duration startIn = const Duration(hours: -3),
  int nights = 2,
  int status = BookingStatus.active,
  String? customerName = 'Ngozi Saved',
}) async {
  final booking = auditBooking(
    roomUuid: room,
    startIn: startIn,
    nights: nights,
    status: status,
    customerName: customerName,
    customerUuid: customerName == null ? null : savedCustomerUuid,
  );
  await BookingRecordsFunc().put(booking);
  await bookingsProvider.getBookingsOffline();
  return storedBooking(booking.uuid);
}

Future<void> add(String room, BookingRoomService s) async {
  final error = await provider.saveService(roomUuid: room, service: s);
  expect(error, isNull);
}

List<RoomServiceRecord> roomRecords(String room) =>
    RoomServiceRecordsFunc().getAll().where((r) => r.roomUuid == room).toList();

void withoutPermission() {
  final permission = Authorizations().manageBookingRoomServices;
  currentUser().access.remove(permission);
  addTearDown(() => currentUser().access.add(permission));
}

const _connectivity = MethodChannel('dev.fluttercommunity.plus/connectivity');

Future<void> waitUntil(bool Function() done) async {
  for (var i = 0; i < 200 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  expect(done(), isTrue);
}

// Every save starts the app's own sync, which may still be running: wait
// for it, then go online, run [sync] and wait until all is uploaded.
Future<void> uploadWith(Future<void> Function() sync) async {
  await waitUntil(() => !returnData().isSyncing);
  requests.clear();
  goOnline();
  // Flush any in-flight offline connectivity check started by the previous
  // save/delete so [sync] sees the mocked online state.
  await ConnectivityProvider().isOnline();
  await ConnectivityProvider().isOnline();
  await sync();
  await waitUntil(
    () =>
        !RoomServiceRecordsFunc().hasPendingChanges() &&
        !returnData().isSyncing,
  );
}

void goOnline() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_connectivity, (_) async => ['wifi']);
  addTearDown(goOffline);
}

void goOffline() {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_connectivity, null);
  ConnectivityProvider().isConnected = false;
}

Future<void> emptyQueues() async {
  await CreatedRoomServiceRecordsFunc().clear();
  await UpdatedRoomServiceRecordsFunc().clear();
  await DeletedRoomServiceRecordsFunc().clear();
}

void main() {
  setUpAll(() async {
    await setUpHotelAudit(
      httpClient: MockClient((request) async {
        requests.add(request);
        final isFetch =
            request.method == 'GET' &&
            request.url.path.endsWith('/room_service_records');
        return http.Response(
          isFetch ? jsonEncode(serverRecords) : '[]',
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
  });
  tearDownAll(tearDownHotelAudit);

  test('highestHiveClassIndex covers the new types', () {
    expect(highestHiveClassIndex, greaterThanOrEqualTo(206));
    expect(RoomServiceRecordAdapter().typeId, 203);
  });

  group('where a new service goes', () {
    test('nobody in the room: on the room, in Hive and queued', () async {
      final room = await newRoom();
      await add(room, service('Deep clean', attendant: 'att-1'));
      final saved = roomRecords(room).single;
      expect(saved.note, 'Deep clean');
      expect(saved.shopId, auditShopId);
      expect(saved.roomName, RoomsProvider().roomByUuid(room)!.name);
      expect(saved.subStaffUuid, 'att-1');
      expect(CreatedRoomServiceRecordsFunc().contains(saved.uuid), isTrue);
      expect(provider.historyForRoom(room).single.guestText, 'No booking');
    });

    test('a guest in the room: on their booking, the bill the same', () async {
      final room = await newRoom();
      final b = await stayIn(room);
      final before = bookingsProvider.bookingMoneyFor(b);
      await add(room, service('Fresh towels'));
      final after = storedBooking(b.uuid);
      expect(after.getRoomServices().single.note, 'Fresh towels');
      expect(roomRecords(room), isEmpty);
      expect(after.amount, b.amount);
      final money = bookingsProvider.bookingMoneyFor(after);
      expect(money.total, before.total);
      expect(money.balance, before.balance);
    });

    test('a guest past check-out is still in the room', () async {
      final room = await newRoom();
      final b = await stayIn(room, startIn: const Duration(days: -2, hours: -3));
      expect(b.end.isBefore(DateTime.now()), isTrue);
      await add(room, service('Late clean'));
      expect(storedBooking(b.uuid).getRoomServices(), hasLength(1));
      expect(roomRecords(room), isEmpty);
    });

    test('a reserved booking isn\'t a guest in the room yet', () async {
      final room = await newRoom();
      final b = await stayIn(room, status: BookingStatus.reserved);
      await add(room, service('Before arrival'));
      expect(storedBooking(b.uuid).getRoomServices(), isEmpty);
      expect(roomRecords(room), hasLength(1));
    });
  });

  group('services until check out (Booking Details too)', () {
    BookingRecord ended(int status) {
      final b = auditBooking(
        startIn: const Duration(days: -3),
        nights: 2,
        status: status,
      );
      return b;
    }

    test('allowed for an overstaying guest; not after check out, nor for '
        'a reservation whose dates passed', () {
      expect(roomServiceBlockedReason(ended(BookingStatus.active)), isNull);
      expect(
        roomServiceBlockedReason(ended(BookingStatus.checkedOut)),
        contains('checked out'),
      );
      expect(
        roomServiceBlockedReason(ended(BookingStatus.cancelled)),
        contains('cancelled'),
      );
      expect(
        roomServiceBlockedReason(ended(BookingStatus.reserved)),
        contains('has ended'),
      );
    });

    test('a restricted room still blocks an overstaying guest\'s', () {
      expect(
        roomServiceBlockedReason(
          ended(BookingStatus.active),
          isRoomRestricted: true,
          restrictedReason: 'Unpaid',
        ),
        'This room is restricted, so no service can be entered (Unpaid).',
      );
    });
  });

  group('history', () {
    test('both kinds merged, newest first, with the guest\'s name; paid '
        'extras left out', () async {
      final room = await newRoom();
      final now = DateTime.now();
      final past = await stayIn(
        room,
        startIn: const Duration(days: -9),
        status: BookingStatus.checkedOut,
        customerName: null,
      );
      past.roomServices = [
        service('Old stay', time: now.subtract(const Duration(days: 8))),
      ];
      await add(
        room,
        service('Between stays', time: now.subtract(const Duration(days: 4))),
      );
      final current = await stayIn(room);
      current.roomServices = [
        service('This stay', time: now.subtract(const Duration(hours: 1))),
        BookingRoomService(
          uuid: nextUuid('extra'),
          time: now,
          note: 'Laundry',
          createdAt: now,
          amount: 3000,
          isExtra: true,
        ),
      ];
      final history = provider.historyForRoom(room);
      expect(
        [for (final e in history) '${e.service.note}: ${e.guestText}'],
        [
          'This stay: Ngozi Saved',
          'Between stays: No booking',
          'Old stay: No customer',
        ],
      );
      // A past guest's is read-only; the others aren't.
      expect(
        [for (final e in history) roomServiceEntryBlockedReason(e) == null],
        [true, true, false],
      );
    });

    test('another room\'s services aren\'t listed', () async {
      final room = await newRoom();
      final other = await newRoom();
      await add(other, service('Elsewhere'));
      expect(provider.historyForRoom(room), isEmpty);
    });
  });

  group('edit and remove', () {
    test('the room\'s own stays on the room, even with a guest in it '
        'now', () async {
      final room = await newRoom();
      await add(room, service('Cleaning', attendant: 'att-1'));
      final entry = provider.historyForRoom(room).single;
      final b = await stayIn(room);
      final error = await provider.saveService(
        roomUuid: room,
        editing: entry,
        service: service('Cleaning done', uuid: entry.service.uuid),
      );
      expect(error, isNull);
      expect(roomRecords(room).single.note, 'Cleaning done');
      expect(roomRecords(room).single.subStaffUuid, isNull);
      expect(storedBooking(b.uuid).getRoomServices(), isEmpty);
      // Not uploaded yet: still one create, no update.
      expect(UpdatedRoomServiceRecordsFunc().contains(entry.service.uuid), isFalse);

      expect(
        await provider.removeService(provider.historyForRoom(room).single),
        isNull,
      );
      expect(roomRecords(room), isEmpty);
      // Never uploaded, so nothing to delete on the server.
      expect(CreatedRoomServiceRecordsFunc().contains(entry.service.uuid), isFalse);
      expect(DeletedRoomServiceRecordsFunc().contains(entry.service.uuid), isFalse);
    });

    test('a guest\'s is changed on their booking; not once checked '
        'out', () async {
      final room = await newRoom();
      final b = await stayIn(room);
      await add(room, service('Towels'));
      final entry = provider.historyForRoom(room).single;
      expect(
        await provider.saveService(
          roomUuid: room,
          editing: entry,
          service: service('Towels x2', uuid: entry.service.uuid),
        ),
        isNull,
      );
      expect(storedBooking(b.uuid).getRoomServices().single.note, 'Towels x2');

      await BookingRecordsFunc().put(
        storedBooking(b.uuid).copyWith(status: BookingStatus.checkedOut),
      );
      await bookingsProvider.getBookingsOffline();
      expect(
        await provider.removeService(entry),
        contains('checked out'),
      );
      expect(storedBooking(b.uuid).getRoomServices(), hasLength(1));
    });

    test('a record deleted meanwhile isn\'t brought back by an edit', () async {
      final room = await newRoom();
      await add(room, service('Cleaning'));
      final entry = provider.historyForRoom(room).single;
      await provider.removeService(entry);
      expect(
        await provider.saveService(
          roomUuid: room,
          editing: entry,
          service: service('Again', uuid: entry.service.uuid),
        ),
        contains('no longer exists'),
      );
      expect(roomRecords(room), isEmpty);
    });
  });

  group('not allowed', () {
    test('without Manage Booking Room Services', () async {
      final room = await newRoom();
      await add(room, service('Cleaning'));
      final entry = provider.historyForRoom(room).single;
      withoutPermission();
      expect(
        await provider.saveService(roomUuid: room, service: service('No')),
        contains('permission'),
      );
      expect(await provider.removeService(entry), contains('permission'));
      expect(roomRecords(room).single.note, 'Cleaning');
    });

    test('in a restricted room, with or without a guest', () async {
      final room = await newRoom();
      RoomsProvider().roomByUuid(room)!
        ..ordersRestricted = true
        ..restrictedReason = 'Unpaid';
      for (final withGuest in [false, true]) {
        if (withGuest) await stayIn(room);
        expect(
          await provider.saveService(roomUuid: room, service: service('No')),
          contains('restricted'),
        );
      }
      expect(provider.historyForRoom(room), isEmpty);
    });
  });

  group('sync', () {
    Iterable<http.Request> sent(String method) => requests.where(
      (r) =>
          r.method == method && r.url.path.endsWith('/room_service_records'),
    );

    test('JSON round trip keeps every field', () {
      final record = RoomServiceRecord(
        uuid: 'r1',
        shopId: 1,
        roomUuid: 'room',
        roomName: 'Room',
        serviceTime: DateTime(2026, 12, 3, 9, 30),
        note: 'Cleaning',
        subStaffUuid: 'att',
        subStaffName: 'Chi',
        staffId: 'u1',
        staffName: 'Owner',
        departmentUuid: 'd1',
        departmentName: 'Reception',
        createdAt: DateTime(2026, 12, 3, 10),
        updatedAt: DateTime(2026, 12, 3, 11),
      );
      final json = record.toJson();
      // The migration's columns, no more and no less.
      expect(json.keys.toSet(), {
        'uuid',
        'shop_id',
        'room_uuid',
        'room_name',
        'service_time',
        'note',
        'sub_staff_uuid',
        'sub_staff_name',
        'staff_id',
        'staff_name',
        'department_uuid',
        'department_name',
        'created_at',
        'updated_at',
      });
      expect(RoomServiceRecord.fromJson(json).toJson(), json);
    });

    test('made, edited and deleted offline, then uploaded and off the '
        'queues', () async {
      await emptyQueues();
      final room = await newRoom();
      await add(room, service('First', uuid: 'sync-1'));
      expect(RoomServiceRecordsFunc().hasPendingChanges(), isTrue);

      await uploadWith(provider.createRoomServiceRecordsSync);
      final created =
          jsonDecode(sent('POST').last.body) as Map<String, dynamic>;
      expect(created['uuid'], 'sync-1');
      expect(created['room_uuid'], room);
      expect(created['note'], 'First');
      expect(RoomServiceRecordsFunc().hasPendingChanges(), isFalse);

      // Uploaded now, so an edit is queued as an update.
      goOffline();
      final entry = provider.historyForRoom(room).single;
      await provider.saveService(
        roomUuid: room,
        editing: entry,
        service: service('Second', uuid: 'sync-1'),
      );
      expect(UpdatedRoomServiceRecordsFunc().contains('sync-1'), isTrue);
      await uploadWith(provider.updateRoomServiceRecordsSync);
      expect(
        (jsonDecode(sent('POST').last.body) as Map)['note'],
        'Second',
      );
      expect(RoomServiceRecordsFunc().hasPendingChanges(), isFalse);

      goOffline();
      await provider.removeService(provider.historyForRoom(room).single);
      expect(DeletedRoomServiceRecordsFunc().contains('sync-1'), isTrue);
      await uploadWith(provider.deleteRoomServiceRecordsSync);
      expect(
        sent('DELETE').last.url.queryParameters['uuid'],
        contains('sync-1'),
      );
      expect(RoomServiceRecordsFunc().hasPendingChanges(), isFalse);
      expect(roomRecords(room), isEmpty);
    });

    test('a save while online is uploaded by the app\'s own sync', () async {
      await emptyQueues();
      final room = await newRoom();
      await uploadWith(
        () => add(room, service('Online', uuid: 'sync-online')),
      );
      expect(
        (jsonDecode(sent('POST').last.body) as Map)['uuid'],
        'sync-online',
      );
    });

    test('fetching one room replaces only that room\'s records', () async {
      await emptyQueues();
      final room = await newRoom();
      final other = await newRoom();
      RoomServiceRecord record(String uuid, String roomUuid) =>
          RoomServiceRecord(
            uuid: uuid,
            shopId: auditShopId,
            roomUuid: roomUuid,
            serviceTime: DateTime(2026, 12, 1),
            note: uuid,
            createdAt: DateTime(2026, 12, 1),
          );
      // Deleted on another device.
      await RoomServiceRecordsFunc().put(record('gone', room));
      await RoomServiceRecordsFunc().put(record('other', other));
      serverRecords = [record('from-server', room).toJson()];
      addTearDown(() => serverRecords = []);
      goOnline();
      requests.clear();
      // A fetch is skipped while the app is syncing, so try until it ran.
      for (
        var i = 0;
        i < 100 && roomRecords(room).single.uuid != 'from-server';
        i++
      ) {
        await waitUntil(() => !returnData().isSyncing);
        await provider.getRecords(roomUuid: room);
      }
      expect(sent('GET').last.url.queryParameters['room_uuid'], 'eq.$room');
      expect(roomRecords(room).map((r) => r.uuid), ['from-server']);
      expect(roomRecords(other).map((r) => r.uuid), ['other']);
    });

    test('nothing is fetched over changes not uploaded yet', () async {
      await emptyQueues();
      final room = await newRoom();
      await add(room, service('Unsent'));
      await waitUntil(() => !returnData().isSyncing);
      goOnline();
      requests.clear();
      await provider.getRecords(roomUuid: room);
      expect(sent('GET'), isEmpty);
      expect(roomRecords(room).single.note, 'Unsent');
    });
  });

  test('the Rooms report counts both kinds by the day they were done', () async {
    final room = await newRoom();
    final today = DateTime.now();
    final day = DateTime(today.year, today.month, today.day);
    await add(
      room,
      service('Yesterday', time: day.subtract(const Duration(hours: 2))),
    );
    await add(room, service('Today, no guest', time: day));
    await stayIn(room);
    await add(room, service('Today, guest', time: day));

    RoomsReportRow row(DateTimeRange? range) =>
        RoomsReportBuilder.buildRows(
          rooms: [RoomsProvider().roomByUuid(room)!],
          bookings: bookingsProvider.bookingsForRoom(room),
          services: provider.history(),
          statusOf: RoomsProvider().statusOf,
          moneyOf: bookingsProvider.bookingMoneyFor,
          categoryNames: const {},
          departmentNames: const {},
          attendantNames: const {},
          range: range,
        ).single;
    expect(row(null).roomServices, 3);
    expect(row(DateTimeRange(start: day, end: day)).roomServices, 2);
    expect(RoomsReportBuilder.computeTotals([row(null)]).roomServices, 3);
    // Services are free: no revenue from them.
    expect(row(null).totalRevenue, 100000);
  });

  group('recentRoomServiceEntries & filterRoomServiceEntriesByRange', () {
    RoomServiceEntry entryAt(String id, DateTime time) =>
        RoomServiceEntry.onRoom(
          RoomServiceRecord(
            uuid: id,
            shopId: 1,
            roomUuid: 'room-filter-test',
            roomName: 'Room Filter',
            serviceTime: time,
            note: id,
            createdAt: time,
          ),
        );

    final ref = DateTime(2026, 12, 20, 15, 0);

    test('shows all entries from today when today has >= 5', () {
      final entries = [
        for (var i = 0; i < 10; i++)
          entryAt('t$i', DateTime(2026, 12, 20, 14 - (i ~/ 2), 30 - i)),
        entryAt('old1', DateTime(2026, 12, 19, 10, 0)),
      ];
      final shown = recentRoomServiceEntries(entries, now: ref, minCount: 5);
      expect(shown.length, 10);
      expect(shown.every((e) => e.service.note!.startsWith('t')), isTrue);
    });

    test('pads today entries with previous dates up to 5 when today has < 5', () {
      final entries = [
        entryAt('today1', DateTime(2026, 12, 20, 9, 0)),
        for (var i = 1; i <= 6; i++)
          entryAt('old$i', DateTime(2026, 12, 20 - i, 12, 0)),
      ];
      final shown = recentRoomServiceEntries(entries, now: ref, minCount: 5);
      expect(shown.map((e) => e.service.note).toList(), [
        'today1',
        'old1',
        'old2',
        'old3',
        'old4',
      ]);
    });

    test('shows last 5 entries when today has none', () {
      final entries = [
        for (var i = 1; i <= 7; i++)
          entryAt('old$i', DateTime(2026, 12, 20 - i, 12, 0)),
      ];
      final shown = recentRoomServiceEntries(entries, now: ref, minCount: 5);
      expect(shown.length, 5);
      expect(shown.first.service.note, 'old1');
      expect(shown.last.service.note, 'old5');
    });

    test('filters entries strictly within [start, end)', () {
      final entries = [
        entryAt('dec20', DateTime(2026, 12, 20, 0, 0)),
        entryAt('dec19_late', DateTime(2026, 12, 19, 23, 59)),
        entryAt('dec19_early', DateTime(2026, 12, 19, 0, 0)),
        entryAt('dec18', DateTime(2026, 12, 18, 23, 59)),
      ];
      final dec19 = filterRoomServiceEntriesByRange(
        entries,
        start: DateTime(2026, 12, 19),
        end: DateTime(2026, 12, 20),
      );
      expect(dec19.map((e) => e.service.note).toList(), [
        'dec19_late',
        'dec19_early',
      ]);
    });
  });
}
