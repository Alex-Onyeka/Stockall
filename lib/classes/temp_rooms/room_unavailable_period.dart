import 'package:hive/hive.dart';

part 'room_unavailable_period.g.dart';

// A time range when staff made a room unavailable (e.g. construction).
// Stored inside the room (rooms.unavailable_periods).
@HiveType(typeId: 172)
class RoomUnavailablePeriod extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  DateTime start;

  // Null means open-ended.
  @HiveField(2)
  DateTime? end;

  @HiveField(3)
  String? reason;

  @HiveField(4)
  DateTime createdAt;

  @HiveField(5)
  String? staffUuid;

  @HiveField(6)
  String? staffName;

  RoomUnavailablePeriod({
    required this.uuid,
    required this.start,
    this.end,
    this.reason,
    required this.createdAt,
    this.staffUuid,
    this.staffName,
  });

  // [start, end): the end moment itself is outside the period.
  bool covers(DateTime moment) {
    if (moment.isBefore(start)) return false;
    return end == null || moment.isBefore(end!);
  }

  bool overlaps(DateTime rangeStart, DateTime rangeEnd) {
    final endsAfterStart = end == null || end!.isAfter(rangeStart);
    return start.isBefore(rangeEnd) && endsAfterStart;
  }

  factory RoomUnavailablePeriod.fromJson(Map<String, dynamic> json) {
    return RoomUnavailablePeriod(
      uuid: json['uuid'] as String,
      start: DateTime.parse(json['start']).toLocal(),
      end:
          json['end'] != null
              ? DateTime.parse(json['end']).toLocal()
              : null,
      reason: json['reason'] as String?,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : DateTime.now(),
      staffUuid: json['staff_uuid'] as String?,
      staffName: json['staff_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'start': start.toUtc().toIso8601String(),
      'end': end?.toUtc().toIso8601String(),
      'reason': reason,
      'created_at': createdAt.toUtc().toIso8601String(),
      'staff_uuid': staffUuid,
      'staff_name': staffName,
    };
  }

  static List<RoomUnavailablePeriod> listFromJson(dynamic json) {
    if (json is! List) return [];
    return json
        .map(
          (e) => RoomUnavailablePeriod.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }
}
