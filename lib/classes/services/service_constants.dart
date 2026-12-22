import 'package:flutter/material.dart';

/// How a service is timed and recorded:
/// - [quick]: Walk-in / instant services (Haircut, Car Wash) — single date/time,
///   optional "Mark as Completed Now", no end-time clutter.
/// - [scheduled]: Appointment / time-slot services (Consultation, Massage, Studio) —
///   Start & End times, duration/buffer, calendar availability & clash checks.
/// - [dropOff]: Turnaround services (Laundry, Dry Cleaning, Tailoring, Repairs) —
///   Drop-off & Expected Pickup dates, Claim Tag # & Intake Notes, concurrent by default.
enum ServiceTimingMode {
  quick,
  scheduled,
  dropOff;

  String get value {
    switch (this) {
      case ServiceTimingMode.quick:
        return 'quick';
      case ServiceTimingMode.scheduled:
        return 'scheduled';
      case ServiceTimingMode.dropOff:
        return 'drop_off';
    }
  }

  String get label {
    switch (this) {
      case ServiceTimingMode.quick:
        return 'Quick / Walk-in';
      case ServiceTimingMode.scheduled:
        return 'Scheduled / Appointment';
      case ServiceTimingMode.dropOff:
        return 'Drop-off / Turnaround';
    }
  }

  String get description {
    switch (this) {
      case ServiceTimingMode.quick:
        return 'Single date/time (e.g. Haircut, Car Wash). No end-time needed.';
      case ServiceTimingMode.scheduled:
        return 'Start & end time slots with duration & clash checks (e.g. Consultation, Spa).';
      case ServiceTimingMode.dropOff:
        return 'Drop-off & pickup dates with claim tag & intake notes (e.g. Laundry, Repair).';
    }
  }

  bool get defaultAllowConcurrent =>
      this != ServiceTimingMode.scheduled;

  static ServiceTimingMode fromString(
    String? raw, {
    ServiceTimingMode fallback = ServiceTimingMode.quick,
  }) {
    switch (raw?.trim().toLowerCase()) {
      case 'scheduled':
      case 'appointment':
        return ServiceTimingMode.scheduled;
      case 'drop_off':
      case 'dropoff':
      case 'turnaround':
        return ServiceTimingMode.dropOff;
      case 'quick':
      case 'walk_in':
      case 'walkin':
        return ServiceTimingMode.quick;
      default:
        return fallback;
    }
  }
}

/// Structured pricing methods for generic services.
enum ServicePricingMethod {
  fixed,
  unitBased,
  custom;

  String get value {
    switch (this) {
      case ServicePricingMethod.fixed:
        return 'fixed';
      case ServicePricingMethod.unitBased:
        return 'unit_based';
      case ServicePricingMethod.custom:
        return 'custom';
    }
  }

  String get label {
    switch (this) {
      case ServicePricingMethod.fixed:
        return 'Fixed Price';
      case ServicePricingMethod.unitBased:
        return 'Unit / Quantity-Based';
      case ServicePricingMethod.custom:
        return 'Custom / Variable Price';
    }
  }

  int toLegacyPricingType() {
    switch (this) {
      case ServicePricingMethod.fixed:
        return ServicePricingType.fixed;
      case ServicePricingMethod.unitBased:
        return ServicePricingType.hourly;
      case ServicePricingMethod.custom:
        return ServicePricingType.custom;
    }
  }

  static ServicePricingMethod fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'unit_based':
      case 'unitbased':
      case 'unit':
        return ServicePricingMethod.unitBased;
      case 'custom':
      case 'variable':
        return ServicePricingMethod.custom;
      case 'fixed':
      default:
        return ServicePricingMethod.fixed;
    }
  }

  static ServicePricingMethod fromLegacyPricingType(int? type) {
    switch (type) {
      case ServicePricingType.hourly:
      case ServicePricingType.daily:
        return ServicePricingMethod.unitBased;
      case ServicePricingType.custom:
        return ServicePricingMethod.custom;
      case ServicePricingType.fixed:
      default:
        return ServicePricingMethod.fixed;
    }
  }
}

/// Structured pricing configuration for a service.
/// Supports Fixed, Unit/Quantity-Based (Total = Quantity * Unit Price),
/// and Custom/Variable pricing.
class ServicePricingConfig {
  final ServicePricingMethod method;
  final double price;
  final String? unitName;

  static const List<String> commonUnits = [
    'Hour',
    'Day',
    'Week',
    'Month',
    'Year',
    'Minute',
    'KM',
    'Mile',
    'KG',
    'Gram',
    'Sqm',
    'Sqcm',
  ];

  /// Listed first when picking a service's unit. The quantity of one priced
  /// by time also sets how long a booking takes.
  static const List<String> timeUnits = [
    'Minute',
    'Hour',
    'Day',
    'Week',
    'Month',
    'Year',
  ];

  const ServicePricingConfig({
    required this.method,
    this.price = 0.0,
    this.unitName,
  });

  const ServicePricingConfig.fixed({required double price})
      : method = ServicePricingMethod.fixed,
        price = price,
        unitName = null;

  const ServicePricingConfig.unitBased({
    required String unitName,
    required double unitPrice,
  })  : method = ServicePricingMethod.unitBased,
        price = unitPrice,
        unitName = unitName;

  const ServicePricingConfig.custom({double defaultPrice = 0.0})
      : method = ServicePricingMethod.custom,
        price = defaultPrice,
        unitName = null;

  double get unitPrice => price;

  bool get isValid {
    switch (method) {
      case ServicePricingMethod.fixed:
        return price >= 0;
      case ServicePricingMethod.unitBased:
        return price >= 0 && unitName != null && unitName!.trim().isNotEmpty;
      case ServicePricingMethod.custom:
        return true;
    }
  }

  /// Calculates the total price for a service transaction.
  /// - Fixed: uses the predefined service price.
  /// - Unit-based: Quantity * Unit Price.
  /// - Custom: uses the manually entered [customPrice] (falling back to [price]).
  double calculateTotal({
    double quantity = 1.0,
    double? customPrice,
  }) {
    switch (method) {
      case ServicePricingMethod.fixed:
        return price;
      case ServicePricingMethod.unitBased:
        final qty = quantity < 0 ? 0.0 : quantity;
        return qty * price;
      case ServicePricingMethod.custom:
        return customPrice ?? price;
    }
  }

  factory ServicePricingConfig.fromJson(Map<String, dynamic> json) {
    final legacyType = (json['pricing_type'] as num?)?.toInt();
    final method = json['pricing_method'] != null
        ? ServicePricingMethod.fromString(json['pricing_method']?.toString())
        : ServicePricingMethod.fromLegacyPricingType(legacyType);

    String? unit = json['unit_name']?.toString();
    if ((unit == null || unit.trim().isEmpty) &&
        method == ServicePricingMethod.unitBased) {
      if (legacyType == ServicePricingType.hourly) {
        unit = 'Hour';
      } else if (legacyType == ServicePricingType.daily) {
        unit = 'Day';
      }
    }

    final double resolvedPrice = method == ServicePricingMethod.unitBased
        ? ((json['unit_price'] as num?)?.toDouble() ??
            (json['price'] as num?)?.toDouble() ??
            0.0)
        : ((json['price'] as num?)?.toDouble() ?? 0.0);

    return ServicePricingConfig(
      method: method,
      price: resolvedPrice,
      unitName: unit,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'pricing_method': method.value,
      'price': price,
      'unit_name': method == ServicePricingMethod.unitBased ? unitName : null,
      'unit_price': method == ServicePricingMethod.unitBased ? price : null,
    };
  }

  ServicePricingConfig copyWith({
    ServicePricingMethod? method,
    double? price,
    String? unitName,
  }) {
    return ServicePricingConfig(
      method: method ?? this.method,
      price: price ?? this.price,
      unitName: unitName ?? this.unitName,
    );
  }
}

/// Distinguishes between a Real User (users.user_id) and a Sub-Staff (sub_staff.uuid).
enum ServiceStaffType {
  realUser,
  subStaff;

  String get value {
    switch (this) {
      case ServiceStaffType.realUser:
        return 'real_user';
      case ServiceStaffType.subStaff:
        return 'sub_staff';
    }
  }

  static ServiceStaffType? fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'real_user':
      case 'realuser':
      case 'user':
        return ServiceStaffType.realUser;
      case 'sub_staff':
      case 'substaff':
        return ServiceStaffType.subStaff;
      default:
        return null;
    }
  }
}

/// Represents a staff assignment to either a Real User or a Sub-Staff.
/// Preserves the distinct identifier types rather than conflating them.
class ServiceStaffAssignment {
  final ServiceStaffType staffType;
  final String? userId;
  final String? subStaffUuid;
  final String? staffName;

  const ServiceStaffAssignment._({
    required this.staffType,
    this.userId,
    this.subStaffUuid,
    this.staffName,
  });

  factory ServiceStaffAssignment.realUser({
    required String userId,
    String? staffName,
  }) {
    return ServiceStaffAssignment._(
      staffType: ServiceStaffType.realUser,
      userId: userId,
      subStaffUuid: null,
      staffName: staffName,
    );
  }

  factory ServiceStaffAssignment.subStaff({
    required String subStaffUuid,
    String? staffName,
  }) {
    return ServiceStaffAssignment._(
      staffType: ServiceStaffType.subStaff,
      userId: null,
      subStaffUuid: subStaffUuid,
      staffName: staffName,
    );
  }

  bool get isRealUser => staffType == ServiceStaffType.realUser;
  bool get isSubStaff => staffType == ServiceStaffType.subStaff;

  String? get effectiveId =>
      staffType == ServiceStaffType.subStaff ? subStaffUuid : userId;

  static ServiceStaffAssignment? fromJson(Map<String, dynamic> json) {
    final type =
        ServiceStaffType.fromString(json['assigned_staff_type']?.toString());
    final userId = json['assigned_user_id']?.toString();
    final subStaffUuid = json['assigned_sub_staff_uuid']?.toString();
    final name =
        json['assigned_staff_name']?.toString() ?? json['staff_name']?.toString();

    if (type == ServiceStaffType.subStaff &&
        subStaffUuid != null &&
        subStaffUuid.isNotEmpty) {
      return ServiceStaffAssignment.subStaff(
        subStaffUuid: subStaffUuid,
        staffName: name,
      );
    }
    if (type == ServiceStaffType.realUser &&
        userId != null &&
        userId.isNotEmpty) {
      return ServiceStaffAssignment.realUser(
        userId: userId,
        staffName: name,
      );
    }
    if (subStaffUuid != null && subStaffUuid.isNotEmpty) {
      return ServiceStaffAssignment.subStaff(
        subStaffUuid: subStaffUuid,
        staffName: name,
      );
    }
    if (userId != null && userId.isNotEmpty) {
      return ServiceStaffAssignment.realUser(
        userId: userId,
        staffName: name,
      );
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      'assigned_staff_type': staffType.value,
      'assigned_user_id': userId,
      'assigned_sub_staff_uuid': subStaffUuid,
    };
  }
}

/// Consistent status representation across Generic Services.
/// Catalogue services use [catalogStatuses] (available, unavailable).
/// Service transactions/records use [transactionStatuses] (booked, inProgress, completed, cancelled).
enum ServiceStatus {
  available,
  unavailable,
  booked,
  inProgress,
  completed,
  cancelled;

  static const List<ServiceStatus> catalogStatuses = [
    ServiceStatus.available,
    ServiceStatus.unavailable,
  ];

  static const List<ServiceStatus> transactionStatuses = [
    ServiceStatus.booked,
    ServiceStatus.inProgress,
    ServiceStatus.completed,
    ServiceStatus.cancelled,
  ];

  bool get isCatalogStatus =>
      this == ServiceStatus.available || this == ServiceStatus.unavailable;

  bool get isTransactionStatus => !isCatalogStatus;

  String get value {
    switch (this) {
      case ServiceStatus.available:
        return 'available';
      case ServiceStatus.unavailable:
        return 'unavailable';
      case ServiceStatus.booked:
        return 'booked';
      case ServiceStatus.inProgress:
        return 'in_progress';
      case ServiceStatus.completed:
        return 'completed';
      case ServiceStatus.cancelled:
        return 'cancelled';
    }
  }

  String get label {
    switch (this) {
      case ServiceStatus.available:
        return 'Available';
      case ServiceStatus.unavailable:
        return 'Unavailable';
      case ServiceStatus.booked:
        return 'Booked';
      case ServiceStatus.inProgress:
        return 'In Progress';
      case ServiceStatus.completed:
        return 'Completed';
      case ServiceStatus.cancelled:
        return 'Cancelled';
    }
  }

  int toLegacyServiceStatus() {
    switch (this) {
      case ServiceStatus.booked:
        return ServiceFulfilmentStatus.scheduled;
      case ServiceStatus.inProgress:
        return ServiceFulfilmentStatus.ongoing;
      case ServiceStatus.completed:
        return ServiceFulfilmentStatus.completed;
      case ServiceStatus.cancelled:
        return ServiceFulfilmentStatus.cancelled;
      case ServiceStatus.available:
      case ServiceStatus.unavailable:
        return ServiceFulfilmentStatus.pending;
    }
  }

  static ServiceStatus fromString(
    String? raw, {
    ServiceStatus fallback = ServiceStatus.available,
  }) {
    switch (raw?.trim().toLowerCase()) {
      case 'available':
        return ServiceStatus.available;
      case 'unavailable':
        return ServiceStatus.unavailable;
      case 'booked':
      case 'pending':
      case 'scheduled':
        return ServiceStatus.booked;
      case 'in_progress':
      case 'inprogress':
      case 'ongoing':
        return ServiceStatus.inProgress;
      case 'completed':
        return ServiceStatus.completed;
      case 'cancelled':
      case 'canceled':
        return ServiceStatus.cancelled;
      default:
        return fallback;
    }
  }

  static ServiceStatus fromLegacyServiceStatus(int? status) {
    switch (status) {
      case ServiceFulfilmentStatus.ongoing:
        return ServiceStatus.inProgress;
      case ServiceFulfilmentStatus.completed:
        return ServiceStatus.completed;
      case ServiceFulfilmentStatus.cancelled:
        return ServiceStatus.cancelled;
      case ServiceFulfilmentStatus.pending:
      case ServiceFulfilmentStatus.scheduled:
      default:
        return ServiceStatus.booked;
    }
  }
}

/// Indicates whether a status applies to service catalogue availability,
/// individual service transactions/bookings, or both.
enum ServiceStatusScope {
  catalog,
  transaction,
  both;

  String get value {
    switch (this) {
      case ServiceStatusScope.catalog:
        return 'catalog';
      case ServiceStatusScope.transaction:
        return 'transaction';
      case ServiceStatusScope.both:
        return 'both';
    }
  }

  static ServiceStatusScope fromString(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'catalog':
        return ServiceStatusScope.catalog;
      case 'both':
        return ServiceStatusScope.both;
      case 'transaction':
      default:
        return ServiceStatusScope.transaction;
    }
  }
}

/// Rich status definition with key, display label, color, and scope.
/// Allows services to attach a tailored set of local or custom statuses
/// (e.g., Hotel Room: Available, Unavailable, Booked; Delivery: Processing, En-Route, Delivered).
class ServiceStatusDefinition {
  final String key;
  final String label;
  final int colorValue;
  final ServiceStatusScope scope;
  final bool isCustom;

  const ServiceStatusDefinition({
    required this.key,
    required this.label,
    required this.colorValue,
    this.scope = ServiceStatusScope.transaction,
    this.isCustom = false,
  });

  /// Creates a custom status definition from a user-provided label and color.
  factory ServiceStatusDefinition.custom({
    required String label,
    required int colorValue,
    ServiceStatusScope scope = ServiceStatusScope.transaction,
    String? key,
  }) {
    final normalizedKey =
        (key != null && key.trim().isNotEmpty) ? normalizeKey(key) : normalizeKey(label);
    return ServiceStatusDefinition(
      key: normalizedKey,
      label: label.trim(),
      colorValue: colorValue,
      scope: scope,
      isCustom: true,
    );
  }

  static String normalizeKey(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[\s\-]+'), '_')
        .replaceAll(RegExp(r'[^a-z0-9_]'), '');
  }

  Color get color => Color(colorValue);

  bool get isCatalogStatus =>
      scope == ServiceStatusScope.catalog || scope == ServiceStatusScope.both;

  bool get isTransactionStatus =>
      scope == ServiceStatusScope.transaction || scope == ServiceStatusScope.both;

  factory ServiceStatusDefinition.fromJson(Map<String, dynamic> json) {
    final key = normalizeKey(json['key']?.toString() ?? json['label']?.toString() ?? 'booked');
    final preset = ServiceStatusCatalog.findByKey(key);
    return ServiceStatusDefinition(
      key: key,
      label: json['label']?.toString() ?? preset?.label ?? key,
      colorValue: (json['color_value'] as num?)?.toInt() ??
          (json['colorValue'] as num?)?.toInt() ??
          preset?.colorValue ??
          0xFF607D8B,
      scope: json['scope'] != null
          ? ServiceStatusScope.fromString(json['scope']?.toString())
          : (preset?.scope ?? ServiceStatusScope.transaction),
      isCustom: json['is_custom'] == true || json['isCustom'] == true || preset == null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'key': key,
      'label': label,
      'color_value': colorValue,
      'scope': scope.value,
      'is_custom': isCustom,
    };
  }

  ServiceStatusDefinition copyWith({
    String? key,
    String? label,
    int? colorValue,
    ServiceStatusScope? scope,
    bool? isCustom,
  }) {
    return ServiceStatusDefinition(
      key: key ?? this.key,
      label: label ?? this.label,
      colorValue: colorValue ?? this.colorValue,
      scope: scope ?? this.scope,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceStatusDefinition &&
          runtimeType == other.runtimeType &&
          key == other.key;

  @override
  int get hashCode => key.hashCode;
}

/// Local library of predefined service statuses with representative colors.
class ServiceStatusCatalog {
  static const ServiceStatusDefinition available = ServiceStatusDefinition(
    key: 'available',
    label: 'Available',
    colorValue: 0xFF16A34A, // Green
    scope: ServiceStatusScope.catalog,
  );

  static const ServiceStatusDefinition unavailable = ServiceStatusDefinition(
    key: 'unavailable',
    label: 'Unavailable',
    colorValue: 0xFF757575, // Grey
    scope: ServiceStatusScope.catalog,
  );

  static const ServiceStatusDefinition booked = ServiceStatusDefinition(
    key: 'booked',
    label: 'Booked',
    colorValue: 0xFF2E7D32, // Green
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition pending = ServiceStatusDefinition(
    key: 'pending',
    label: 'Pending',
    colorValue: 0xFFF59E0B, // Amber
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition confirmed = ServiceStatusDefinition(
    key: 'confirmed',
    label: 'Confirmed',
    colorValue: 0xFF0288D1, // Light Blue
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition processing = ServiceStatusDefinition(
    key: 'processing',
    label: 'Processing',
    colorValue: 0xFFEF6C00, // Orange
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition inProgress = ServiceStatusDefinition(
    key: 'in_progress',
    label: 'In Progress',
    colorValue: 0xFF7B1FA2, // Purple
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition ready = ServiceStatusDefinition(
    key: 'ready',
    label: 'Ready',
    colorValue: 0xFF558B2F, // Olive / Light Green
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition enRoute = ServiceStatusDefinition(
    key: 'en_route',
    label: 'En-Route',
    colorValue: 0xFF1E88E5, // Blue
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition delivered = ServiceStatusDefinition(
    key: 'delivered',
    label: 'Delivered',
    colorValue: 0xFF00796B, // Teal
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition completed = ServiceStatusDefinition(
    key: 'completed',
    label: 'Completed',
    colorValue: 0xFF1565C0, // Deep Blue
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition onHold = ServiceStatusDefinition(
    key: 'on_hold',
    label: 'On Hold',
    colorValue: 0xFF8D6E63, // Brown Grey
    scope: ServiceStatusScope.transaction,
  );

  static const ServiceStatusDefinition cancelled = ServiceStatusDefinition(
    key: 'cancelled',
    label: 'Cancelled',
    colorValue: 0xFFD32F2F, // Red
    scope: ServiceStatusScope.transaction,
  );

  /// All predefined local statuses.
  static const List<ServiceStatusDefinition> defaults = [
    available,
    unavailable,
    booked,
    pending,
    confirmed,
    processing,
    inProgress,
    ready,
    enRoute,
    delivered,
    completed,
    onHold,
    cancelled,
  ];

  /// Default catalogue-level availability statuses.
  static const List<ServiceStatusDefinition> catalogDefaults = [
    available,
    unavailable,
  ];

  /// Default transaction/workflow statuses.
  static const List<ServiceStatusDefinition> transactionDefaults = [
    booked,
    pending,
    confirmed,
    processing,
    inProgress,
    ready,
    enRoute,
    delivered,
    completed,
    onHold,
    cancelled,
  ];

  /// Delivery and workshop statuses, left out of what a new service is
  /// offered. Services that have them keep them, and they can still be
  /// added from the service's details.
  static const List<ServiceStatusDefinition> notSuggested = [
    processing,
    ready,
    enRoute,
    delivered,
  ];

  /// [statuses] in catalogue order ([defaults]), then any custom statuses
  /// in the order given. A key that appears twice is kept once.
  static List<ServiceStatusDefinition> inCatalogOrder(
    List<ServiceStatusDefinition> statuses,
  ) {
    final seen = <String>{};
    final unique = <ServiceStatusDefinition>[];
    for (final s in statuses) {
      if (seen.add(s.key)) unique.add(s);
    }
    int rank(ServiceStatusDefinition s) {
      final i = defaults.indexWhere((d) => d.key == s.key);
      return i == -1 ? defaults.length : i;
    }

    final indexed = unique.asMap().entries.toList()
      ..sort((a, b) {
        final byRank = rank(a.value).compareTo(rank(b.value));
        return byRank != 0 ? byRank : a.key.compareTo(b.key);
      });
    return indexed.map((e) => e.value).toList();
  }

  static ServiceStatusDefinition? findByKey(String? rawKey) {
    if (rawKey == null || rawKey.trim().isEmpty) return null;
    final key = ServiceStatusDefinition.normalizeKey(rawKey);
    for (final item in defaults) {
      if (item.key == key) return item;
    }
    return null;
  }

  static Color getColor(String? rawKey, {Color fallback = Colors.grey}) {
    return findByKey(rawKey)?.color ?? fallback;
  }

  static String getLabel(String? rawKey) {
    return findByKey(rawKey)?.label ?? (rawKey ?? '');
  }
}

/// Legacy pricing types preserved for backward compatibility
class ServicePricingType {
  static const int fixed = 0;
  static const int hourly = 1;
  static const int daily = 2;
  static const int custom = 3;

  static String getLabel(int type) {
    switch (type) {
      case fixed:
        return 'Fixed Price';
      case hourly:
        return 'Hourly Rate';
      case daily:
        return 'Daily Rate';
      case custom:
        return 'Custom Price';
      default:
        return 'Fixed Price';
    }
  }

  static List<int> get all => [fixed, hourly, daily, custom];
}

/// Duration units for services
class ServiceDurationUnit {
  static const int minutes = 0;
  static const int hours = 1;
  static const int days = 2;

  static String getLabel(int unit) {
    switch (unit) {
      case minutes:
        return 'Minutes';
      case hours:
        return 'Hours';
      case days:
        return 'Days';
      default:
        return 'Minutes';
    }
  }

  static String getShortLabel(int unit) {
    switch (unit) {
      case minutes:
        return 'mins';
      case hours:
        return 'hrs';
      case days:
        return 'days';
      default:
        return 'mins';
    }
  }

  static List<int> get all => [minutes, hours, days];
}

/// Location types for where a service is performed
class ServiceLocationType {
  static const int businessPremises = 0;
  static const int customerLocation = 1;
  static const int online = 2;
  static const int custom = 3;

  static String getLabel(int type) {
    switch (type) {
      case businessPremises:
        return 'Business Premises';
      case customerLocation:
        return 'Customer Location';
      case online:
        return 'Online / Remote';
      case custom:
        return 'Other Location';
      default:
        return 'Business Premises';
    }
  }

  static List<int> get all => [businessPremises, customerLocation, online, custom];
}

/// Payment status conventions
class ServicePaymentStatus {
  static const int unpaid = 0;
  static const int partiallyPaid = 1;
  static const int fullyPaid = 2;

  static String getLabel(int status) {
    switch (status) {
      case unpaid:
        return 'Unpaid';
      case partiallyPaid:
        return 'Partially Paid';
      case fullyPaid:
        return 'Fully Paid';
      default:
        return 'Unpaid';
    }
  }

  static Color getColor(int status) {
    switch (status) {
      case unpaid:
        return Colors.red;
      case partiallyPaid:
        return Colors.orange;
      case fullyPaid:
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}

/// Fulfilment / service status conventions
class ServiceFulfilmentStatus {
  static const int pending = 0;
  static const int scheduled = 1;
  static const int ongoing = 2;
  static const int completed = 3;
  static const int cancelled = 4;

  static String getLabel(int status) {
    switch (status) {
      case pending:
        return 'Pending';
      case scheduled:
        return 'Scheduled';
      case ongoing:
        return 'Ongoing';
      case completed:
        return 'Completed';
      case cancelled:
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }

  static Color getColor(int status) {
    switch (status) {
      case pending:
        return Colors.amber.shade700;
      case scheduled:
        return Colors.blue;
      case ongoing:
        return Colors.purple;
      case completed:
        return Colors.green;
      case cancelled:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  static List<int> get all => [pending, scheduled, ongoing, completed, cancelled];
}
