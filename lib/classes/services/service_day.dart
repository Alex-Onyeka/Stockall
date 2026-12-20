import 'dart:math' as math;

import 'package:stockall/classes/service_attendants/service_attendant.dart';
import 'package:stockall/classes/services/service_record.dart';
import 'package:stockall/classes/services/service_record_logic.dart';

// The day view: each attendant's bookings for one day. Pure functions.

/// One person's day (or that of the bookings with nobody assigned).
class ServiceDayColumn {
  final String key;
  final String name;

  /// False for one who takes no new bookings, or was deleted.
  final bool isActive;

  /// Soonest first.
  final List<ServiceRecord> bookings;

  const ServiceDayColumn({
    required this.key,
    required this.name,
    required this.isActive,
    required this.bookings,
  });
}

/// The time [r] is drawn at: what it takes, or its start alone when it ended
/// as it began. Open-ended bookings draw up to now (at least 1 hour) so they
/// fit on the day grid.
({DateTime start, DateTime end}) serviceDaySpan(
  ServiceRecord r, {
  DateTime? now,
}) {
  final hold = serviceRecordHold(r, now: now);
  if (hold == null) return (start: r.start, end: r.start);
  if (hold.end != null) return (start: hold.start, end: hold.end!);
  final current = now ?? DateTime.now();
  var end = r.start.add(openEndedServiceHold);
  if (current.isAfter(end)) end = current;
  final buffer = r.bufferMinutes ?? 0;
  if (buffer > 0) end = end.add(Duration(minutes: buffer));
  return (start: hold.start, end: end);
}

/// The bookings on [day], one that runs past midnight included on both days.
/// Cancelled ones and no-shows take no time, so they are left out.
List<ServiceRecord> serviceDayBookings(
  Iterable<ServiceRecord> records,
  DateTime day, {
  DateTime? now,
}) {
  final from = serviceDayStart(day);
  final to = DateTime(day.year, day.month, day.day + 1);
  return records.where((r) {
      if (r.isCalledOff) return false;
      final span = serviceDaySpan(r, now: now);
      if (!span.start.isBefore(to)) return false;
      return span.end.isAfter(from) || !span.start.isBefore(from);
    }).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
}

/// [day] for the active [attendants], by name, free ones included. Then
/// those who only have bookings left (inactive, deleted, or staff who picked
/// "Myself"), then "No Attendant".
List<ServiceDayColumn> serviceDayColumns({
  required DateTime day,
  required Iterable<ServiceAttendant> attendants,
  required Iterable<ServiceRecord> records,
  DateTime? now,
}) {
  final byKey = <String, List<ServiceRecord>>{};
  for (final r in serviceDayBookings(records, day, now: now)) {
    final keys = r.attendantKeys;
    if (keys.isEmpty) {
      byKey.putIfAbsent('', () => []).add(r);
    } else {
      for (final key in keys) {
        byKey.putIfAbsent(key, () => []).add(r);
      }
    }
  }
  int byName(ServiceDayColumn a, ServiceDayColumn b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());

  final known = {for (final a in attendants) a.uuid: a};
  final active = [
    for (final a in known.values)
      if (a.isActive)
        ServiceDayColumn(
          key: a.uuid,
          name: a.name,
          isActive: true,
          bookings: byKey[a.uuid] ?? const [],
        ),
  ]..sort(byName);
  final others = [
    for (final MapEntry(:key, value: bookings) in byKey.entries)
      if (key.isNotEmpty && known[key]?.isActive != true)
        ServiceDayColumn(
          key: key,
          name:
              known[key]?.name ?? bookings.last.attendantLabel ?? 'Unknown',
          isActive: key.startsWith('user:'),
          bookings: bookings,
        ),
  ]..sort(byName);
  return [
    ...active,
    ...others,
    if (byKey[''] case final bookings?)
      ServiceDayColumn(
        key: '',
        name: 'No Attendant',
        isActive: true,
        bookings: bookings,
      ),
  ];
}

/// Where a booking is drawn in its column. Bookings at the same time share
/// the width: [lane] of [lanes].
class ServiceDayBlock {
  final ServiceRecord record;

  /// Minutes from midnight, kept inside the day.
  final int startMinute;
  final int endMinute;
  final int lane;
  final int lanes;

  const ServiceDayBlock({
    required this.record,
    required this.startMinute,
    required this.endMinute,
    required this.lane,
    required this.lanes,
  });
}

/// The shortest a booking is drawn, so that it can be read and tapped.
const int serviceDayMinBlock = 20;

List<ServiceDayBlock> serviceDayBlocks(
  List<ServiceRecord> bookings,
  DateTime day, {
  DateTime? now,
}) {
  final from = serviceDayStart(day);
  int minuteOf(DateTime d) {
    if (d.isBefore(from)) return 0;
    if (serviceDayStart(d).isAfter(from)) return 24 * 60;
    return d.hour * 60 + d.minute;
  }

  final blocks = <ServiceDayBlock>[];
  // Bookings that touch each other, and the end of each lane so far.
  var group = <({ServiceRecord record, int start, int end, int lane})>[];
  var laneEnds = <int>[];

  void close() {
    for (final g in group) {
      blocks.add(
        ServiceDayBlock(
          record: g.record,
          startMinute: g.start,
          endMinute: g.end,
          lane: g.lane,
          lanes: laneEnds.length,
        ),
      );
    }
    group = [];
    laneEnds = [];
  }

  for (final r in bookings) {
    final span = serviceDaySpan(r, now: now);
    final start = math.min(
      minuteOf(span.start),
      24 * 60 - serviceDayMinBlock,
    );
    final end = math.max(minuteOf(span.end), start + serviceDayMinBlock);
    if (laneEnds.every((e) => e <= start)) close();
    var lane = laneEnds.indexWhere((e) => e <= start);
    if (lane < 0) {
      lane = laneEnds.length;
      laneEnds.add(end);
    } else {
      laneEnds[lane] = end;
    }
    group.add((record: r, start: start, end: end, lane: lane));
  }
  close();
  return blocks;
}

/// The hours to draw: 8 AM to 6 PM, or more when a booking or [nowMinute]
/// is outside them.
({int from, int to}) serviceDayHours(
  Iterable<ServiceDayBlock> blocks, {
  int? nowMinute,
}) {
  var from = 8;
  var to = 18;
  for (final b in blocks) {
    from = math.min(from, b.startMinute ~/ 60);
    to = math.max(to, (b.endMinute / 60).ceil());
  }
  if (nowMinute != null) {
    from = math.min(from, nowMinute ~/ 60);
    to = math.max(to, nowMinute ~/ 60 + 1);
  }
  return (from: from, to: to);
}
