import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stockall/classes/temp_booking_records/booking_record.dart';
import 'package:stockall/classes/temp_rooms/room_class.dart';
import 'package:stockall/classes/temp_rooms/room_status.dart';
import 'package:stockall/constants/functions.dart';
import 'package:stockall/local_database/rooms/rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/created/created_rooms_func.dart';
import 'package:stockall/local_database/rooms/unsync_funcs/updated/updated_rooms_func.dart';
import 'package:stockall/providers/rooms_provider.dart';
import 'package:stockall/providers/shop_provider.dart';

import 'hotel_audit_harness.dart';

// Room cleaning: what check-out, a room change and a cancelled stay do to
// the room, becoming ready by itself, the order of the manual steps and
// their permission, and what is uploaded. Offline, except the upload
// tests at the end, which talk to a fake server. Each test uses its own
// room.

const clean = RoomHousekeepingStatus.clean;
const dirty = RoomHousekeepingStatus.dirty;
const cleaning = RoomHousekeepingStatus.cleaning;

// Requests the fake server got, newest last.
final requests = <http.Request>[];

RoomClass roomOf(String uuid) => RoomsProvider().roomByUuid(uuid)!;

var _roomNo = 0;

Future<String> newRoom() async {
  final uuid = 'room-h${++_roomNo}';
  final room = auditRoom(uuid, 'Room H$_roomNo', 50000);
  await RoomsFunc().put(room);
  RoomsProvider().roomsMain.add(room);
  return uuid;
}

// Minutes until a room is ready by itself; null turns that off.
void cleaningMinutes(int? minutes) {
  final shop = ShopProvider().userShops.first;
  final before = shop.roomCleaningMinutes;
  shop.roomCleaningMinutes = minutes;
  addTearDown(() => shop.roomCleaningMinutes = before);
}

Future<BookingRecord> stayIn(
  String room, {
  Duration startIn = const Duration(days: -1, hours: -1),
  int status = BookingStatus.active,
}) async {
  final res = await bookingsProvider.createBookingWithPayment(
    booking: auditBooking(
      roomUuid: room,
      startIn: startIn,
      status: status,
      department: reception,
    ),
    entries: const [],
  );
  expect(res.isOk, isTrue, reason: res.error);
  return res.booking!;
}

Future<void> checkOutOf(String room) async {
  final b = await stayIn(room);
  final res = await bookingsProvider.checkOut(storedBooking(b.uuid));
  expect(res.isOk, isTrue, reason: res.error);
}

void main() {
  setUpAll(() async {
    await setUpHotelAudit(
      httpClient: MockClient((request) async {
        requests.add(request);
        return http.Response('[]', 200, request: request);
      }),
    );
  });
  tearDownAll(tearDownHotelAudit);

  group('leaving the room', () {
    test('check-out with auto-ready on: Needs Cleaning, ready by itself '
        'after the set minutes', () async {
      cleaningMinutes(15);
      final uuid = await newRoom();
      final before = DateTime.now();
      await checkOutOf(uuid);
      final room = roomOf(uuid);
      expect(room.housekeeping, dirty);
      final readyAt = room.housekeepingReadyAt!;
      final due = before.add(const Duration(minutes: 15));
      expect(readyAt.isBefore(due), isFalse);
      expect(readyAt.difference(due).inSeconds, lessThan(30));
      expect(
        room.housekeepingAt(readyAt.subtract(const Duration(seconds: 1))),
        dirty,
      );
      expect(room.housekeepingAt(readyAt), clean);
    });

    test('check-out with auto-ready off: Needs Cleaning until staff change '
        'it', () async {
      cleaningMinutes(null);
      final uuid = await newRoom();
      await checkOutOf(uuid);
      final room = roomOf(uuid);
      expect(room.housekeeping, dirty);
      expect(room.housekeepingReadyAt, isNull);
      expect(
        room.housekeepingAt(DateTime.now().add(const Duration(days: 30))),
        dirty,
      );
    });

    test('a receptionist without Update Room Housekeeping still causes it '
        'by checking a guest out', () async {
      await loginAs(AuditRole.receptionist, department: reception);
      addTearDown(() => loginAs(AuditRole.owner));
      expect(
        authorization(authorized: Authorizations().updateRoomHousekeeping),
        isFalse,
      );
      final uuid = await newRoom();
      await checkOutOf(uuid);
      expect(roomOf(uuid).housekeeping, dirty);
    });

    test('moving a checked-in guest: the room they left needs cleaning, the '
        'new one is unchanged', () async {
      final left = await newRoom();
      final to = await newRoom();
      final b = await stayIn(left, startIn: const Duration(minutes: -30));
      final res = await bookingsProvider.editBooking(
        storedBooking(b.uuid).copyWith(roomUuid: to, roomName: 'New'),
      );
      expect(res.isOk, isTrue, reason: res.error);
      expect(roomOf(left).housekeeping, dirty);
      expect(roomOf(to).housekeeping, clean);
    });

    test('moving a reservation, or editing without a move, changes '
        'nothing', () async {
      final from = await newRoom();
      final to = await newRoom();
      final reserved = await stayIn(
        from,
        startIn: const Duration(days: 3),
        status: BookingStatus.reserved,
      );
      var res = await bookingsProvider.editBooking(
        storedBooking(reserved.uuid).copyWith(roomUuid: to, roomName: 'New'),
      );
      expect(res.isOk, isTrue, reason: res.error);
      expect(roomOf(from).housekeeping, clean);

      final active = await stayIn(from, startIn: const Duration(minutes: -5));
      res = await bookingsProvider.editBooking(
        storedBooking(active.uuid).copyWith(amount: 90000),
      );
      expect(res.isOk, isTrue, reason: res.error);
      expect(roomOf(from).housekeeping, clean);
    });

    test('cancelling an active stay: needs cleaning; cancelling a '
        'reservation: unchanged', () async {
      final used = await newRoom();
      final unused = await newRoom();
      final active = await stayIn(used, startIn: const Duration(minutes: -30));
      final reserved = await stayIn(
        unused,
        startIn: const Duration(days: 3),
        status: BookingStatus.reserved,
      );
      for (final b in [active, reserved]) {
        final res = await bookingsProvider.cancelWithRefund(
          booking: storedBooking(b.uuid),
        );
        expect(res.isOk, isTrue, reason: res.error);
      }
      expect(roomOf(used).housekeeping, dirty);
      expect(roomOf(unused).housekeeping, clean);
    });

    test('an overstaying guest still holds the room; it needs cleaning only '
        'after check-out', () async {
      final uuid = await newRoom();
      final b = await stayIn(uuid, startIn: const Duration(days: -2, hours: -5));
      expect(roomOf(uuid).housekeeping, clean);
      expect(
        RoomsProvider().statusOf(roomOf(uuid)).isOverdue,
        isTrue,
      );
      await bookingsProvider.checkOut(storedBooking(b.uuid));
      expect(roomOf(uuid).housekeeping, dirty);
    });
  });

  group('ready by itself', () {
    test('survives a restart: the time is read back from the device', () async {
      cleaningMinutes(15);
      final uuid = await newRoom();
      await checkOutOf(uuid);
      final readyAt = roomOf(uuid).housekeepingReadyAt!;
      await RoomsFunc().box.close();
      await RoomsFunc().init();
      await RoomsProvider().getRoomsOffline();
      final room = roomOf(uuid);
      expect(room.housekeeping, dirty);
      expect(room.housekeepingAt(readyAt), clean);
      expect(room.pricesList!.single.priceValue, 50000);
    });

    test('once the time has passed the room reads as Ready with nothing '
        'written', () async {
      final uuid = await newRoom();
      final room =
          roomOf(uuid)
            ..housekeepingStatus = dirty
            ..housekeepingReadyAt = DateTime.now().subtract(
              const Duration(seconds: 1),
            );
      expect(room.housekeeping, clean);
      expect(room.housekeepingStatus, dirty);
    });

    test('tiles refresh when a room is due ready', () {
      final now = DateTime(2026, 12, 10, 15);
      final room = auditRoom('r', 'R', 1)
        ..housekeepingStatus = dirty
        ..housekeepingReadyAt = now.add(const Duration(minutes: 9));
      expect(
        nextStatusChange(rooms: [room], bookings: const [], now: now),
        now.add(const Duration(minutes: 9)),
      );
    });
  });

  group('manual steps', () {
    test('go in order: Start Cleaning, Mark Ready, Mark Needs Cleaning', () async {
      cleaningMinutes(null);
      final uuid = await newRoom();
      final rooms = RoomsProvider();
      await checkOutOf(uuid);
      // No skipping from Needs Cleaning to Ready.
      expect(await rooms.setHousekeepingStatus(roomOf(uuid), clean), 0);
      expect(roomOf(uuid).housekeeping, dirty);
      expect(await rooms.setHousekeepingStatus(roomOf(uuid), cleaning), 1);
      expect(roomOf(uuid).housekeeping, cleaning);
      expect(await rooms.setHousekeepingStatus(roomOf(uuid), dirty), 0);
      expect(await rooms.setHousekeepingStatus(roomOf(uuid), clean), 1);
      expect(roomOf(uuid).housekeeping, clean);
      expect(await rooms.setHousekeepingStatus(roomOf(uuid), cleaning), 0);
      expect(await rooms.setHousekeepingStatus(roomOf(uuid), dirty), 1);
      expect(roomOf(uuid).housekeeping, dirty);
      // Marked by hand: it waits for staff.
      expect(roomOf(uuid).housekeepingReadyAt, isNull);
    });

    test('auto-ready still fires after Start Cleaning; Mark Ready ends '
        'it', () async {
      cleaningMinutes(15);
      final uuid = await newRoom();
      await checkOutOf(uuid);
      final readyAt = roomOf(uuid).housekeepingReadyAt!;
      await RoomsProvider().setHousekeepingStatus(roomOf(uuid), cleaning);
      expect(roomOf(uuid).housekeepingReadyAt, readyAt);
      expect(roomOf(uuid).housekeepingAt(readyAt), clean);
      await RoomsProvider().setHousekeepingStatus(roomOf(uuid), clean);
      expect(roomOf(uuid).housekeeping, clean);
      expect(roomOf(uuid).housekeepingReadyAt, isNull);
    });

    test('need Update Room Housekeeping', () async {
      final uuid = await newRoom();
      await loginAs(AuditRole.receptionist, department: reception);
      addTearDown(() => loginAs(AuditRole.owner));
      expect(await RoomsProvider().setHousekeepingStatus(roomOf(uuid), dirty), 0);
      expect(roomOf(uuid).housekeeping, clean);
    });

    test('the button names', () {
      expect(RoomHousekeepingStatus.nextLabel(dirty), 'Start Cleaning');
      expect(RoomHousekeepingStatus.nextLabel(cleaning), 'Mark Ready');
      expect(RoomHousekeepingStatus.nextLabel(clean), 'Mark Needs Cleaning');
    });
  });

  group('sync', () {
    test('housekeeping uploads only its own columns; a full room upload '
        'leaves them out', () {
      final at = DateTime.utc(2026, 12, 15, 10);
      final room = auditRoom('r', 'R', 50000)
        ..housekeepingStatus = dirty
        ..housekeepingUpdatedAt = at
        ..housekeepingReadyAt = at.add(const Duration(minutes: 15));
      expect(room.housekeepingJson(), {
        'housekeeping_status': dirty,
        'housekeeping_updated_at': '2026-12-15T10:00:00.000Z',
        'housekeeping_ready_at': '2026-12-15T10:15:00.000Z',
      });
      expect(
        room.toJson().keys.where((k) => k.startsWith('housekeeping')),
        isEmpty,
      );
      final back = RoomClass.fromJson({
        ...room.toJson(),
        ...room.housekeepingJson(),
      });
      expect(back.housekeepingStatus, dirty);
      expect(back.housekeepingUpdatedAt!.isAtSameMomentAs(at), isTrue);
      expect(
        back.housekeepingReadyAt!.difference(at),
        const Duration(minutes: 15),
      );
    });

    test('no status on the server: the device keeps its own; a status on '
        'the server wins', () {
      final own = auditRoom('r', 'R', 1)..housekeepingStatus = cleaning;
      final unset = auditRoom('r', 'R', 2);
      final set = auditRoom('r', 'R', 2)..housekeepingStatus = clean;
      RoomsProvider.keepLocalHousekeeping(fetched: [unset], local: [own]);
      RoomsProvider.keepLocalHousekeeping(fetched: [set], local: [own]);
      expect(unset.housekeeping, cleaning);
      expect(unset.pricesList!.single.priceValue, 2);
      expect(set.housekeeping, clean);
    });

    test('a price edit and a housekeeping change queue side by side, '
        'and a price edit from an older page keeps the new status', () async {
      final uuid = await newRoom();
      final opened = roomOf(uuid).copyWith();
      await RoomsProvider().setHousekeepingStatus(roomOf(uuid), dirty);
      await RoomsProvider().updateRoom(
        opened.copyWith(pricesList: [dailyPrice(uuid, 65000)]),
      );
      expect(roomOf(uuid).housekeeping, dirty);
      expect(roomOf(uuid).pricesList!.single.priceValue, 65000);
      final queued =
          UpdatedRoomsFunc().getAll().where((u) => u.room.uuid == uuid);
      expect(queued.map((u) => u.isHousekeepingOnly).toSet(), {true, false});
      // Another housekeeping change leaves the price edit queued.
      await RoomsProvider().setHousekeepingStatus(roomOf(uuid), cleaning);
      expect(UpdatedRoomsFunc().contains(uuid), isTrue);
      expect(
        UpdatedRoomsFunc().housekeepingOf(uuid)!.room.housekeeping,
        cleaning,
      );
    });

    test('a room not uploaded yet takes its status along with the '
        'create', () async {
      final room = auditRoom('room-new', 'Room New', 50000);
      expect(await RoomsProvider().createRoom(room, sync: false), 1);
      await RoomsProvider().setHousekeepingStatus(roomOf('room-new'), dirty);
      expect(UpdatedRoomsFunc().housekeepingOf('room-new'), isNull);
      expect(
        CreatedRoomsFunc()
            .getAll()
            .singleWhere((c) => c.room.uuid == 'room-new')
            .room
            .housekeeping,
        dirty,
      );
    });

    test('the upload: PATCH of only the housekeeping columns, only over an '
        'older change, then off the queue', () async {
      const channel = MethodChannel('dev.fluttercommunity.plus/connectivity');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final uuid = await newRoom();
      await RoomsProvider().setHousekeepingStatus(roomOf(uuid), dirty);
      messenger.setMockMethodCallHandler(channel, (_) async => ['wifi']);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      requests.clear();
      await RoomsProvider().updateRoomsSync();

      final sent =
          requests
              .where(
                (r) =>
                    r.url.path.endsWith('/rooms') &&
                    r.url.queryParameters['uuid'] == 'eq.$uuid',
              )
              .toList();
      expect(sent, hasLength(1));
      expect(sent.single.method, 'PATCH');
      final body = jsonDecode(sent.single.body) as Map<String, dynamic>;
      expect(body.keys.toSet(), {
        'housekeeping_status',
        'housekeeping_updated_at',
        'housekeeping_ready_at',
      });
      expect(body['housekeeping_status'], dirty);
      expect(
        sent.single.url.queryParameters['or'],
        '(housekeeping_updated_at.is.null,'
        'housekeeping_updated_at.lt."${body['housekeeping_updated_at']}")',
      );
      expect(UpdatedRoomsFunc().housekeepingOf(uuid), isNull);
    });
  });
}
