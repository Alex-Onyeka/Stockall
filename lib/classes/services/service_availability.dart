import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';
import 'package:stockall/classes/services/temp_service.dart';

// Who is free, and when. Pure functions over the bookings and attendants
// given. What a booking takes is in service_record_logic.dart.

/// A booking being made: a service from [start] to [end] (null: no end),
/// with the service's gap after it. [ignoreUuid] is the one being edited.
class ServiceSlot {
  final String serviceUuid;
  final DateTime start;
  final DateTime? end;
  final int? bufferMinutes;
  final String? ignoreUuid;

  const ServiceSlot({
    required this.serviceUuid,
    required this.start,
    this.end,
    this.bufferMinutes,
    this.ignoreUuid,
  });

  /// This slot as a booking with one or more attendants (or none).
  ServiceRecord bookingFor({
    String? attendantUuid,
    Iterable<String>? attendantUuids,
    String? userId,
    DateTime? from,
  }) {
    final encoded =
        attendantUuids != null
            ? ServiceRecord.encodeAttendantUuids(attendantUuids)
            : attendantUuid;
    return ServiceRecord(
      uuid: ignoreUuid ?? '',
      shopId: 0,
      serviceUuid: serviceUuid,
      serviceName: '',
      start: from ?? start,
      end: from == null ? end : end?.add(from.difference(start)),
      subtotal: 0,
      amount: 0,
      createdAt: start,
      attendantUuid: encoded,
      attendantUserId: userId,
      bufferMinutes: bufferMinutes,
    );
  }
}

/// One choice for a booking: an attendant or "Myself" (both null: the
/// service itself), and whether they are free for it.
class AttendantOption {
  final String? attendantUuid;
  final String? userId;
  final String name;

  /// The booking that takes their time, or null when they are free.
  final ServiceRecord? busyWith;

  /// When they can first do it: the slot's start when free, or null when
  /// blocked by an open-ended booking that must be manually ended.
  final DateTime? nextFree;

  /// Their bookings on that day.
  final int bookingsThatDay;

  /// A booking of theirs that should have ended, and hasn't been.
  final ServiceRecord? stillRunning;

  const AttendantOption({
    required this.attendantUuid,
    required this.userId,
    required this.name,
    required this.busyWith,
    required this.nextFree,
    required this.bookingsThatDay,
    required this.stillRunning,
  });

  bool get isFree => busyWith == null;

  bool isSame(AttendantOption other) =>
      attendantUuid == other.attendantUuid && userId == other.userId;
}

/// The first time from the slot's start that it fits, with that attendant
/// (or attendants / none), as a whole minute. Returns null when blocked by
/// an open-ended booking that has no end time set.
DateTime? nextFreeStart({
  required ServiceSlot slot,
  required Iterable<ServiceRecord> records,
  String? attendantUuid,
  Iterable<String>? attendantUuids,
  String? userId,
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final competing = records.toList();
  var from = slot.start;
  // Each step moves past the booking in the way that ends last, so this
  // ends once the bookings do.
  for (var i = 0; i <= competing.length; i++) {
    final clashes = serviceRecordClashes(
      slot.bookingFor(
        attendantUuid: attendantUuid,
        attendantUuids: attendantUuids,
        userId: userId,
        from: from,
      ),
      competing,
      now: current,
    );
    if (clashes.isEmpty) return from;
    var end = from;
    for (final clash in clashes) {
      final hold = serviceRecordHold(clash, now: current);
      if (hold == null) continue;
      // An open-ended booking stays occupied until manually ended.
      if (hold.end == null) return null;
      if (hold.end!.isAfter(end)) end = hold.end!;
    }
    final whole = DateTime(
      end.year,
      end.month,
      end.day,
      end.hour,
      end.minute,
    );
    final next =
        whole.isBefore(end) ? whole.add(const Duration(minutes: 1)) : whole;
    if (!next.isAfter(from)) return from;
    from = next;
  }
  return from;
}

/// The bookings that should have ended and would share their attendant (or
/// service) with [record]: past their scheduled end and not yet ended.
List<ServiceRecord> stillRunningFor(
  ServiceRecord record,
  Iterable<ServiceRecord> records, {
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  return records.where((r) {
    if (r.uuid == record.uuid || !serviceRecordsCompete(record, r)) {
      return false;
    }
    return isServiceRecordRunningOver(r, now: current);
  }).toList();
}

AttendantOption _option({
  required ServiceSlot slot,
  required Iterable<ServiceRecord> records,
  required DateTime now,
  required String name,
  String? attendantUuid,
  String? userId,
}) {
  final wanted = slot.bookingFor(
    attendantUuid: attendantUuid,
    userId: userId,
  );
  final clashes = serviceRecordClashes(wanted, records, now: now);
  final day = serviceDayStart(slot.start);
  final dayEnd = serviceDayEnd(slot.start);
  // A reminder to end it, so only for a booking made for today.
  final running =
      slot.start.isBefore(serviceDayEnd(now))
          ? stillRunningFor(wanted, records, now: now)
          : const <ServiceRecord>[];
  return AttendantOption(
    attendantUuid: attendantUuid,
    userId: userId,
    name: name,
    busyWith: clashes.firstOrNull,
    nextFree:
        clashes.isEmpty
            ? slot.start
            : nextFreeStart(
              slot: slot,
              records: records,
              attendantUuid: attendantUuid,
              userId: userId,
              now: now,
            ),
    bookingsThatDay:
        records
            .where(
              (r) =>
                  r.uuid != slot.ignoreUuid &&
                  !r.isCalledOff &&
                  (attendantUuid != null
                      ? r.hasAttendantUuid(attendantUuid)
                      : userId != null && r.attendantUserId == userId) &&
                  !r.start.isBefore(day) &&
                  r.start.isBefore(dayEnd),
            )
            .length,
    stillRunning: running.firstOrNull,
  );
}

/// The active [attendants] for [slot], by name, then "Myself" when
/// [myUserId] is given.
List<AttendantOption> attendantOptions({
  required ServiceSlot slot,
  required Iterable<ServiceAttendant> attendants,
  required Iterable<ServiceRecord> records,
  String? myUserId,
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final active =
      attendants.where((a) => a.isActive).toList()..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
  return [
    for (final a in active)
      _option(
        slot: slot,
        records: records,
        now: current,
        name: a.name,
        attendantUuid: a.uuid,
      ),
    if (myUserId != null)
      _option(
        slot: slot,
        records: records,
        now: current,
        name: 'Myself',
        userId: myUserId,
      ),
  ];
}

/// [slot] for a service without attendants: the service itself.
AttendantOption serviceOnlyOption({
  required ServiceSlot slot,
  required Iterable<ServiceRecord> records,
  DateTime? now,
}) => _option(
  slot: slot,
  records: records,
  now: now ?? DateTime.now(),
  name: '',
);

/// Who gets the booking unless someone else is picked: the free attendant
/// with the fewest bookings that day, then by name. Falls back to "Myself"
/// when all staff attendants are busy and "Myself" is free.
AttendantOption? autoPickAttendant(List<AttendantOption> options) {
  AttendantOption? best;
  for (final o in options) {
    if (o.attendantUuid == null || !o.isFree) continue;
    if (best == null || o.bookingsThatDay < best.bookingsThatDay) best = o;
  }
  if (best != null) return best;
  for (final o in options) {
    if (o.userId != null && o.isFree) return o;
  }
  return null;
}

/// Who can do it soonest when nobody is free (including "Myself"), skipping
/// anyone blocked by an open-ended booking with no known end time.
AttendantOption? soonestAttendant(List<AttendantOption> options) {
  AttendantOption? best;
  for (final o in options) {
    if (o.attendantUuid == null && o.userId == null) continue;
    final next = o.nextFree;
    if (next == null) continue;
    if (best == null || next.isBefore(best.nextFree!)) best = o;
  }
  return best;
}

/// A service's badge: "Available", "In Use", "2 of 3 free", "Fully Booked"
/// or "Unavailable".
class ServiceAvailability {
  final ServiceLiveStatus status;
  final String label;

  const ServiceAvailability(this.status, this.label);
}

/// [service]'s badge at [at]. [attendants] are those that can do it, active
/// or not; a service left with only deleted ones has none. When [myUserId]
/// is given, "Myself" is counted alongside active attendants so the service
/// only shows "Fully Booked" when every staff member including "Myself" is
/// booked.
ServiceAvailability serviceAvailabilityAt({
  required ServiceModel service,
  required Iterable<ServiceAttendant> attendants,
  required Iterable<ServiceRecord> records,
  String? myUserId,
  DateTime? at,
}) {
  final moment = at ?? DateTime.now();
  if (service.serviceStatusEnum == ServiceStatus.unavailable ||
      !service.isActive) {
    return const ServiceAvailability(
      ServiceLiveStatus.unavailable,
      'Unavailable',
    );
  }
  if (attendants.isEmpty) {
    final status = serviceLiveStatusAt(
      service: service,
      records: records,
      at: moment,
    );
    return ServiceAvailability(
      status,
      status == ServiceLiveStatus.inUse ? 'In Use' : 'Available',
    );
  }
  final active = attendants.where((a) => a.isActive).toList();
  if (active.isEmpty) {
    return const ServiceAvailability(
      ServiceLiveStatus.unavailable,
      'Unavailable',
    );
  }
  final now =
      records.where((r) {
        if (isServiceRecordActiveAt(r, moment)) return true;
        final hold = serviceRecordHold(r, now: moment);
        return hold != null &&
            !moment.isBefore(hold.start) &&
            (hold.end == null || moment.isBefore(hold.end!));
      }).toList();
  final slot = ServiceSlot(serviceUuid: service.uuid, start: moment);
  var free =
      active
          .where(
            (a) =>
                !now.any(
                  (r) => serviceRecordsCompete(
                    slot.bookingFor(attendantUuid: a.uuid),
                    r,
                  ),
                ),
          )
          .length;
  final includeMyself = myUserId != null && myUserId.trim().isNotEmpty;
  if (includeMyself &&
      !now.any(
        (r) => serviceRecordsCompete(
          slot.bookingFor(userId: myUserId),
          r,
        ),
      )) {
    free++;
  }
  final total = active.length + (includeMyself ? 1 : 0);
  if (free == 0) {
    return const ServiceAvailability(ServiceLiveStatus.inUse, 'Fully Booked');
  }
  return ServiceAvailability(
    ServiceLiveStatus.available,
    total == 1 ? 'Available' : '$free of $total free',
  );
}

/// The open bookings that clash with [record], which can happen when two
/// devices book while one is offline. None once [record] is over.
List<ServiceRecord> openServiceClashes(
  ServiceRecord record,
  Iterable<ServiceRecord> records, {
  DateTime? now,
}) {
  if (isServiceRecordEnded(record, now: now)) return const [];
  return serviceRecordClashes(
    record,
    records.where((r) => !isServiceRecordEnded(r, now: now)),
    now: now,
  );
}
