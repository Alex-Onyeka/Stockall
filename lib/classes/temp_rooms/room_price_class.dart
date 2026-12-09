import 'package:hive/hive.dart';

part 'room_price_class.g.dart';

// Units a room price can be charged in. Custom is a named price
// (e.g. a promo) with no unit.
class RoomPriceUnit {
  static const int custom = 0;
  static const int hourly = 1;
  static const int daily = 2;
  static const int weekly = 3;
  static const int monthly = 4;

  // Largest first.
  static const List<int> timeUnitsDescending = [
    monthly,
    weekly,
    daily,
    hourly,
  ];

  static String label(int unit) {
    switch (unit) {
      case hourly:
        return 'Hourly';
      case daily:
        return 'Daily';
      case weekly:
        return 'Weekly';
      case monthly:
        return 'Monthly';
      default:
        return 'Custom';
    }
  }
}

// One entry in a room's price list, like ProductPricesClass for items.
@HiveType(typeId: 171)
class RoomPriceClass extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  String roomUuid;

  @HiveField(2)
  int unit;

  // Shown for custom prices (e.g. "Weekend promo"); optional for units.
  @HiveField(3)
  String? name;

  @HiveField(4)
  double priceValue;

  @HiveField(5)
  DateTime createdAt;

  @HiveField(6)
  String? staffUuid;

  @HiveField(7)
  String? staffName;

  RoomPriceClass({
    required this.uuid,
    required this.roomUuid,
    required this.unit,
    this.name,
    required this.priceValue,
    required this.createdAt,
    this.staffUuid,
    this.staffName,
  });

  bool get isCustom => unit == RoomPriceUnit.custom;

  String displayName() {
    if (isCustom) {
      return (name == null || name!.trim().isEmpty)
          ? 'Custom'
          : name!;
    }
    return RoomPriceUnit.label(unit);
  }

  factory RoomPriceClass.fromJson(Map<String, dynamic> json) {
    return RoomPriceClass(
      uuid: json['uuid'] as String,
      roomUuid: json['room_uuid'] as String? ?? '',
      unit: json['unit'] as int? ?? RoomPriceUnit.custom,
      name: json['name'] as String?,
      priceValue: (json['price_value'] as num?)?.toDouble() ?? 0,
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
      'room_uuid': roomUuid,
      'unit': unit,
      'name': name,
      'price_value': priceValue,
      'created_at': createdAt.toUtc().toIso8601String(),
      'staff_uuid': staffUuid,
      'staff_name': staffName,
    };
  }

  RoomPriceClass copyWith({
    String? uuid,
    String? roomUuid,
    int? unit,
    String? name,
    double? priceValue,
    DateTime? createdAt,
    String? staffUuid,
    String? staffName,
  }) {
    return RoomPriceClass(
      uuid: uuid ?? this.uuid,
      roomUuid: roomUuid ?? this.roomUuid,
      unit: unit ?? this.unit,
      name: name ?? this.name,
      priceValue: priceValue ?? this.priceValue,
      createdAt: createdAt ?? this.createdAt,
      staffUuid: staffUuid ?? this.staffUuid,
      staffName: staffName ?? this.staffName,
    );
  }

  static List<RoomPriceClass> listFromJson(dynamic json) {
    if (json is! List) return [];
    return json
        .map(
          (e) => RoomPriceClass.fromJson(
            Map<String, dynamic>.from(e as Map),
          ),
        )
        .toList();
  }
}
