import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_rooms/room_price_class.dart';
import 'package:stockall/classes/temp_rooms/room_unavailable_period.dart';

part 'room_class.g.dart';

class RoomHousekeepingStatus {
  static const int clean = 0;
  static const int dirty = 1;
  static const int cleaning = 2;

  static String label(int status) => switch (status) {
    dirty => 'Needs Cleaning',
    cleaning => 'Cleaning',
    _ => 'Ready',
  };

  // Staff move a room one step at a time: Needs Cleaning, Cleaning,
  // Ready, then Needs Cleaning again.
  static int next(int status) => switch (status) {
    dirty => cleaning,
    cleaning => clean,
    _ => dirty,
  };

  // The button that moves a room on from [status].
  static String nextLabel(int status) => switch (status) {
    dirty => 'Start Cleaning',
    cleaning => 'Mark Ready',
    _ => 'Mark Needs Cleaning',
  };
}

@HiveType(typeId: 170)
class RoomClass extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  int shopId;

  @HiveField(2)
  String name;

  // Unit prices (hourly/daily/weekly/monthly) and custom named prices.
  @HiveField(3)
  List<RoomPriceClass>? pricesList;

  @HiveField(4)
  bool setCustomPrice;

  // Percentage, like an item's discount.
  @HiveField(5)
  double? discount;

  // On: Stockall sets Booked/Available from bookings.
  // Off: staff set it with manualBooked.
  @HiveField(6)
  bool manageAvailability;

  // Off: staff made the room unavailable until they turn it back on.
  @HiveField(7)
  bool isAvailable;

  @HiveField(8)
  String? unavailableReason;

  // Used only when manageAvailability is off.
  @HiveField(9)
  bool manualBooked;

  @HiveField(10)
  List<RoomUnavailablePeriod>? unavailablePeriods;

  // Room category uuids (room_categories, not item categories).
  @HiveField(11)
  List<String>? categories;

  @HiveField(12)
  List<String>? departmentUuids;

  @HiveField(13)
  String? staffUuid;

  @HiveField(14)
  String? staffName;

  @HiveField(15)
  DateTime createdAt;

  @HiveField(16)
  DateTime? updatedAt;

  // Sub-staff (TempSubStaff uuids) who look after the room. A new room
  // service record on a booking defaults to the first one.
  @HiveField(17)
  List<String>? attendantUuids;

  @HiveField(18)
  String? imageUrl;

  @HiveField(19)
  List<String>? imageUrls;

  // The status last saved. Read [housekeeping] instead: it also turns
  // Ready once housekeepingReadyAt passes.
  @HiveField(20)
  int? housekeepingStatus;

  // On: no new order, extra service, or room service can be entered for
  // bookings in this room until an authorized user lifts the restriction.
  @HiveField(21, defaultValue: false)
  bool ordersRestricted;

  @HiveField(22)
  String? restrictedReason;

  // When housekeepingStatus was set. The newest change wins between
  // devices.
  @HiveField(23)
  DateTime? housekeepingUpdatedAt;

  // When the room is ready by itself (auto-ready after check out). Null:
  // it stays as it is until staff change it.
  @HiveField(24)
  DateTime? housekeepingReadyAt;

  // Optional per-room Check-In time override ("HH:mm"). Null = use General Room Settings.
  @HiveField(25)
  String? bookingStartTimeString;

  // Optional per-room Check-Out time override ("HH:mm"). Null = use General Room Settings.
  @HiveField(26)
  String? bookingEndTimeString;

  RoomClass({
    required this.uuid,
    required this.shopId,
    required this.name,
    this.pricesList,
    this.setCustomPrice = false,
    this.discount,
    this.manageAvailability = true,
    this.isAvailable = true,
    this.unavailableReason,
    this.manualBooked = false,
    this.unavailablePeriods,
    this.categories,
    this.departmentUuids,
    this.staffUuid,
    this.staffName,
    required this.createdAt,
    this.updatedAt,
    this.attendantUuids,
    this.imageUrl,
    this.imageUrls,
    this.housekeepingStatus,
    this.ordersRestricted = false,
    this.restrictedReason,
    this.housekeepingUpdatedAt,
    this.housekeepingReadyAt,
    this.bookingStartTimeString,
    this.bookingEndTimeString,
  });

  static TimeOfDay? parseTimeString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final parts = raw.trim().split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return TimeOfDay(hour: h, minute: m);
  }

  TimeOfDay? get customCheckInTime => parseTimeString(bookingStartTimeString);

  TimeOfDay? get customCheckOutTime => parseTimeString(bookingEndTimeString);

  TimeOfDay effectiveCheckInTime({TimeOfDay? shopDefault}) =>
      customCheckInTime ?? shopDefault ?? const TimeOfDay(hour: 12, minute: 0);

  TimeOfDay effectiveCheckOutTime({TimeOfDay? shopDefault}) =>
      customCheckOutTime ?? shopDefault ?? const TimeOfDay(hour: 12, minute: 0);

  // Worked out from the saved times, so every device agrees, offline and
  // after a restart.
  int housekeepingAt(DateTime now) {
    final readyAt = housekeepingReadyAt;
    if (readyAt != null && !now.isBefore(readyAt)) {
      return RoomHousekeepingStatus.clean;
    }
    return housekeepingStatus ?? RoomHousekeepingStatus.clean;
  }

  int get housekeeping => housekeepingAt(DateTime.now());

  // Takes [other]'s housekeeping.
  void setHousekeepingFrom(RoomClass other) {
    housekeepingStatus = other.housekeepingStatus;
    housekeepingUpdatedAt = other.housekeepingUpdatedAt;
    housekeepingReadyAt = other.housekeepingReadyAt;
  }

  List<String> get effectiveImageUrls {
    final list = <String>[];
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      list.add(imageUrl!);
    }
    if (imageUrls != null) {
      for (final u in imageUrls!) {
        if (u.isNotEmpty && !list.contains(u)) {
          list.add(u);
        }
      }
    }
    return list;
  }

  List<RoomPriceClass> getPrices() => pricesList ?? [];

  List<String> getAttendantUuids() => attendantUuids ?? [];

  List<RoomUnavailablePeriod> getUnavailablePeriods() =>
      unavailablePeriods ?? [];

  factory RoomClass.fromJson(Map<String, dynamic> json) {
    return RoomClass(
      uuid: json['uuid'] as String,
      shopId: json['shop_id'] as int,
      name: json['name'] as String? ?? '',
      pricesList: RoomPriceClass.listFromJson(json['prices_list']),
      setCustomPrice: json['set_custom_price'] as bool? ?? false,
      discount: (json['discount'] as num?)?.toDouble(),
      manageAvailability:
          json['manage_availability'] as bool? ?? true,
      isAvailable: json['is_available'] as bool? ?? true,
      unavailableReason: json['unavailable_reason'] as String?,
      manualBooked: json['manual_booked'] as bool? ?? false,
      unavailablePeriods: RoomUnavailablePeriod.listFromJson(
        json['unavailable_periods'],
      ),
      categories:
          (json['categories'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList(),
      departmentUuids:
          (json['department_uuids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList(),
      staffUuid: json['staff_uuid'] as String?,
      staffName: json['staff_name'] as String?,
      createdAt:
          json['created_at'] != null
              ? DateTime.parse(json['created_at']).toLocal()
              : DateTime.now(),
      updatedAt:
          json['updated_at'] != null
              ? DateTime.parse(json['updated_at']).toLocal()
              : null,
      attendantUuids:
          (json['attendant_uuids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList(),
      imageUrl: json['image_url'] as String?,
      imageUrls:
          (json['image_urls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList(),
      ordersRestricted: json['orders_restricted'] as bool? ?? false,
      restrictedReason: json['restricted_reason'] as String?,
      housekeepingStatus: (json['housekeeping_status'] as num?)?.toInt(),
      housekeepingUpdatedAt: _parseTime(json['housekeeping_updated_at']),
      housekeepingReadyAt: _parseTime(json['housekeeping_ready_at']),
      bookingStartTimeString: json['booking_start_time'] as String?,
      bookingEndTimeString: json['booking_end_time'] as String?,
    );
  }

  static DateTime? _parseTime(dynamic value) =>
      value == null ? null : DateTime.parse(value as String).toLocal();

  // The only columns a housekeeping change uploads, so it can't undo a
  // price or name changed on another device.
  Map<String, dynamic> housekeepingJson() => {
    'housekeeping_status': housekeepingStatus,
    'housekeeping_updated_at':
        housekeepingUpdatedAt?.toUtc().toIso8601String(),
    'housekeeping_ready_at': housekeepingReadyAt?.toUtc().toIso8601String(),
  };

  // Everything except housekeeping, which housekeepingJson sends.
  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'name': name,
      'prices_list': getPrices().map((e) => e.toJson()).toList(),
      'set_custom_price': setCustomPrice,
      'discount': discount,
      'manage_availability': manageAvailability,
      'is_available': isAvailable,
      'unavailable_reason': unavailableReason,
      'manual_booked': manualBooked,
      'unavailable_periods':
          getUnavailablePeriods().map((e) => e.toJson()).toList(),
      'categories': categories ?? [],
      'department_uuids': departmentUuids ?? [],
      'staff_uuid': staffUuid,
      'staff_name': staffName,
      'created_at': createdAt.toUtc().toIso8601String(),
      'updated_at': updatedAt?.toUtc().toIso8601String(),
      // Sent only once attendants were set, so rooms without any don't
      // depend on the attendant_uuids column.
      if (attendantUuids != null) 'attendant_uuids': attendantUuids,
      if (imageUrl != null) 'image_url': imageUrl,
      if (imageUrls != null) 'image_urls': imageUrls,
      'orders_restricted': ordersRestricted,
      'restricted_reason': restrictedReason,
      'booking_start_time': bookingStartTimeString,
      'booking_end_time': bookingEndTimeString,
    };
  }

  RoomClass copyWith({
    String? uuid,
    int? shopId,
    String? name,
    List<RoomPriceClass>? pricesList,
    bool? setCustomPrice,
    double? discount,
    bool? manageAvailability,
    bool? isAvailable,
    String? unavailableReason,
    bool? manualBooked,
    List<RoomUnavailablePeriod>? unavailablePeriods,
    List<String>? categories,
    List<String>? departmentUuids,
    String? staffUuid,
    String? staffName,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<String>? attendantUuids,
    String? imageUrl,
    List<String>? imageUrls,
    int? housekeepingStatus,
    bool? ordersRestricted,
    String? restrictedReason,
    DateTime? housekeepingUpdatedAt,
    DateTime? housekeepingReadyAt,
    String? bookingStartTimeString,
    String? bookingEndTimeString,
  }) {
    return RoomClass(
      uuid: uuid ?? this.uuid,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      pricesList: pricesList ?? this.pricesList,
      setCustomPrice: setCustomPrice ?? this.setCustomPrice,
      discount: discount ?? this.discount,
      manageAvailability:
          manageAvailability ?? this.manageAvailability,
      isAvailable: isAvailable ?? this.isAvailable,
      unavailableReason:
          unavailableReason ?? this.unavailableReason,
      manualBooked: manualBooked ?? this.manualBooked,
      unavailablePeriods:
          unavailablePeriods ?? this.unavailablePeriods,
      categories: categories ?? this.categories,
      departmentUuids: departmentUuids ?? this.departmentUuids,
      staffUuid: staffUuid ?? this.staffUuid,
      staffName: staffName ?? this.staffName,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      attendantUuids: attendantUuids ?? this.attendantUuids,
      imageUrl: imageUrl ?? this.imageUrl,
      imageUrls: imageUrls ?? this.imageUrls,
      housekeepingStatus: housekeepingStatus ?? this.housekeepingStatus,
      ordersRestricted: ordersRestricted ?? this.ordersRestricted,
      restrictedReason: restrictedReason ?? this.restrictedReason,
      housekeepingUpdatedAt:
          housekeepingUpdatedAt ?? this.housekeepingUpdatedAt,
      housekeepingReadyAt: housekeepingReadyAt ?? this.housekeepingReadyAt,
      bookingStartTimeString:
          bookingStartTimeString ?? this.bookingStartTimeString,
      bookingEndTimeString: bookingEndTimeString ?? this.bookingEndTimeString,
    );
  }
}
