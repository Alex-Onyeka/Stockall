import 'package:hive/hive.dart';
import 'package:stockall/classes/services/service_cart_mapper.dart';
import 'package:stockall/classes/services/service_constants.dart';
import 'package:stockall/classes/temp_product_class/prices_class/product_prices_class.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';

part 'temp_service.g.dart';

@HiveType(typeId: 194)
class ServiceModel extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  int shopId;

  @HiveField(2)
  String name;

  @HiveField(3)
  String? description;

  // Legacy field preserved for backward compatibility
  @HiveField(4)
  String? serviceCode;

  // Legacy field preserved for backward compatibility
  @HiveField(6)
  String? image;

  @HiveField(11)
  double cost;

  @HiveField(12)
  double price;

  @HiveField(13)
  int pricingType; // Legacy: 0: Fixed, 1: Hourly, 2: Daily, 3: Custom

  @HiveField(16)
  bool requiresScheduling;

  @HiveField(22)
  bool allowDiscount;

  @HiveField(23)
  bool isActive;

  @HiveField(24)
  DateTime createdAt;

  @HiveField(25)
  DateTime updatedAt;

  // Legacy columns in Supabase public.services
  @HiveField(26)
  DateTime? startDate;

  @HiveField(27)
  DateTime? end;

  @HiveField(28)
  int? quantity;

  @HiveField(29)
  String? comment;

  // Generic Services structural fields
  @HiveField(30)
  String status; // 'available' | 'unavailable'

  @HiveField(31)
  String pricingMethod; // 'fixed' | 'unit_based' | 'custom'

  @HiveField(32)
  String? unitName;

  @HiveField(33)
  double? unitPrice;

  @HiveField(34)
  bool enableScheduling;

  @HiveField(38)
  String? createdByUserId;

  @HiveField(39)
  List<dynamic>? allowedStatusesRaw;

  @HiveField(40)
  List<String>? categories;

  @HiveField(41)
  List<String>? departmentUuids;

  @HiveField(42)
  bool setCustomPrice;

  @HiveField(43)
  bool useMultiplePrices;

  @HiveField(44)
  List<ProductPricesClass>? pricesList;

  @HiveField(45)
  String? unavailableReason;

  // The service attendants who can do this service. Null or empty: the
  // service itself is booked, one customer at a time.
  @HiveField(46)
  List<String>? attendantUuids;

  // How long one booking takes. Null: staff set each booking's end.
  @HiveField(47)
  int? durationMinutes;

  // Kept free after each booking (cleaning up, setting up).
  @HiveField(48, defaultValue: 0)
  int? bufferMinutes;

  // ServiceTimingMode.value: 'quick' | 'scheduled' | 'drop_off'.
  // Null on legacy services: inferred from durationMinutes / enableScheduling.
  @HiveField(49)
  String? timingMode;

  // Whether multiple active records can run at the same time (e.g. laundry,
  // tailoring, walk-in). Null: defaults from timingModeEnum.
  @HiveField(50)
  bool? allowConcurrent;

  ServiceModel({
    required this.uuid,
    required this.shopId,
    required this.name,
    this.description,
    this.serviceCode,
    this.image,
    this.cost = 0.0,
    this.price = 0.0,
    int? pricingType,
    bool? requiresScheduling,
    this.allowDiscount = true,
    bool? isActive,
    required this.createdAt,
    required this.updatedAt,
    this.startDate,
    this.end,
    this.quantity,
    this.comment,
    String? status,
    String? pricingMethod,
    this.unitName,
    this.unitPrice,
    bool? enableScheduling,
    this.createdByUserId,
    this.allowedStatusesRaw,
    this.categories,
    this.departmentUuids,
    this.setCustomPrice = false,
    this.useMultiplePrices = false,
    this.pricesList,
    this.unavailableReason,
    this.attendantUuids,
    this.durationMinutes,
    this.bufferMinutes,
    this.timingMode,
    this.allowConcurrent,
  }) : status = status ??
            (isActive == false
                ? ServiceStatus.unavailable.value
                : ServiceStatus.available.value),
        isActive = isActive ?? (status != ServiceStatus.unavailable.value),
        enableScheduling = enableScheduling ?? requiresScheduling ?? false,
        requiresScheduling = requiresScheduling ?? enableScheduling ?? false,
        pricingMethod = pricingMethod ??
            ServicePricingMethod.fromLegacyPricingType(pricingType).value,
        pricingType = pricingType ??
            ServicePricingMethod.fromString(pricingMethod)
                .toLegacyPricingType();

  List<String> get effectiveDepartmentUuids => departmentUuids ?? const [];

  ServiceTimingMode get timingModeEnum => ServiceTimingMode.fromString(
    timingMode,
    fallback:
        ((durationMinutes ?? 0) > 0 || enableScheduling)
            ? ServiceTimingMode.scheduled
            : ServiceTimingMode.quick,
  );

  bool get allowsConcurrentBookings =>
      allowConcurrent ?? timingModeEnum.defaultAllowConcurrent;

  double get effectivePrice {
    if (useMultiplePrices && pricesList != null && pricesList!.isNotEmpty) {
      final primary = pricesList!.where((p) => p.isPrimary).firstOrNull;
      return primary?.priceValue ?? pricesList!.first.priceValue;
    }
    return pricingConfig.price;
  }

  ServiceStatus get serviceStatusEnum {
    final parsed = ServiceStatus.fromString(
      status,
      fallback: isActive ? ServiceStatus.available : ServiceStatus.unavailable,
    );
    return parsed.isCatalogStatus
        ? parsed
        : (isActive ? ServiceStatus.available : ServiceStatus.unavailable);
  }

  set serviceStatusEnum(ServiceStatus newStatus) {
    final normalized =
        newStatus.isCatalogStatus ? newStatus : ServiceStatus.available;
    status = normalized.value;
    isActive = normalized == ServiceStatus.available;
  }

  /// Configured statuses attached to this specific service.
  List<ServiceStatusDefinition> get allowedStatuses {
    if (allowedStatusesRaw == null || allowedStatusesRaw!.isEmpty) {
      return const [];
    }
    return allowedStatusesRaw!
        .whereType<Map>()
        .map(
          (m) => ServiceStatusDefinition.fromJson(
            Map<String, dynamic>.from(m),
          ),
        )
        .toList();
  }

  set allowedStatuses(List<ServiceStatusDefinition> statuses) {
    allowedStatusesRaw = statuses.map((s) => s.toJson()).toList();
  }

  /// The statuses a sold line of this service moves through, in catalogue
  /// order. Available/Unavailable are the service's availability, not
  /// sale statuses, so they are left out.
  List<ServiceStatusDefinition> get saleStatuses =>
      ServiceStatusCatalog.inCatalogOrder(
        allowedStatuses.where((s) => s.isTransactionStatus).toList(),
      );

  /// The status a new sale of this service starts at, or null when the
  /// service has no sale statuses.
  ServiceStatusDefinition? get startingStatus =>
      saleStatuses.firstOrNull;

  void addAllowedStatus(ServiceStatusDefinition statusDef) {
    final current = List<ServiceStatusDefinition>.from(allowedStatuses);
    final idx = current.indexWhere((s) => s.key == statusDef.key);
    if (idx != -1) {
      current[idx] = statusDef;
    } else {
      current.add(statusDef);
    }
    allowedStatuses = current;
  }

  void removeAllowedStatus(String key) {
    final normalized = ServiceStatusDefinition.normalizeKey(key);
    allowedStatuses =
        allowedStatuses.where((s) => s.key != normalized).toList();
  }

  bool supportsStatus(String key) {
    final normalized = ServiceStatusDefinition.normalizeKey(key);
    return allowedStatuses.any((s) => s.key == normalized);
  }

  ServiceStatusDefinition? getStatusDefinition(String key) {
    final normalized = ServiceStatusDefinition.normalizeKey(key);
    for (final s in allowedStatuses) {
      if (s.key == normalized) return s;
    }
    return ServiceStatusCatalog.findByKey(normalized);
  }

  ServiceStatusDefinition get serviceStatusDefinition {
    return getStatusDefinition(status) ??
        (isActive
            ? ServiceStatusCatalog.available
            : ServiceStatusCatalog.unavailable);
  }

  ServicePricingMethod get pricingMethodEnum =>
      ServicePricingMethod.fromString(pricingMethod);

  ServicePricingConfig get pricingConfig {
    final method = pricingMethodEnum;
    return ServicePricingConfig(
      method: method,
      price: method == ServicePricingMethod.unitBased
          ? (unitPrice ?? price)
          : price,
      unitName: method == ServicePricingMethod.unitBased ? unitName : null,
    );
  }

  void applyPricingConfig(ServicePricingConfig config) {
    pricingMethod = config.method.value;
    pricingType = config.method.toLegacyPricingType();
    if (config.method == ServicePricingMethod.unitBased) {
      unitName = config.unitName;
      unitPrice = config.price;
      price = config.price;
    } else {
      unitName = null;
      unitPrice = null;
      price = config.price;
    }
  }

  double calculatePrice({double quantity = 1.0, double? customPrice}) {
    return pricingConfig.calculateTotal(
      quantity: quantity,
      customPrice: customPrice,
    );
  }

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    final bool parsedIsActive = json['is_active'] != false;
    final String parsedStatus = json['status']?.toString() ??
        (parsedIsActive
            ? ServiceStatus.available.value
            : ServiceStatus.unavailable.value);

    final pricingConfig = ServicePricingConfig.fromJson(json);
    final int legacyPricingType = (json['pricing_type'] as num?)?.toInt() ??
        pricingConfig.method.toLegacyPricingType();

    final bool parsedEnableScheduling =
        json['enable_scheduling'] == true ||
            json['requires_scheduling'] == true;

    return ServiceModel(
      uuid: json['uuid']?.toString() ?? '',
      shopId: json['shop_id'] is int
          ? json['shop_id']
          : int.tryParse(json['shop_id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      serviceCode: json['service_code']?.toString(),
      image: json['image']?.toString(),
      cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
      price: pricingConfig.price,
      pricingType: legacyPricingType,
      requiresScheduling: parsedEnableScheduling,
      allowDiscount: json['allow_discount'] != false,
      isActive: parsedStatus != ServiceStatus.unavailable.value,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      startDate: json['start_date'] != null
          ? DateTime.tryParse(json['start_date'].toString())
          : null,
      end: json['end'] != null ? DateTime.tryParse(json['end'].toString()) : null,
      quantity: (json['quantity'] as num?)?.toInt(),
      comment: json['comment']?.toString(),
      status: parsedStatus,
      pricingMethod: pricingConfig.method.value,
      unitName: pricingConfig.unitName,
      unitPrice: pricingConfig.method == ServicePricingMethod.unitBased
          ? pricingConfig.price
          : null,
      enableScheduling: parsedEnableScheduling,
      createdByUserId: json['created_by_user_id']?.toString(),
      allowedStatusesRaw: json['allowed_statuses'] is List
          ? List<dynamic>.from(json['allowed_statuses'] as List)
          : null,
      categories: (json['categories'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      departmentUuids: (json['department_uuids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      setCustomPrice: json['set_custom_price'] == true,
      useMultiplePrices: json['use_multiple_prices'] == true,
      pricesList: (json['prices_list'] as List<dynamic>?)
          ?.whereType<Map>()
          .map((e) => ProductPricesClass.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      unavailableReason: json['unavailable_reason']?.toString(),
      attendantUuids: (json['attendant_uuids'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      durationMinutes: (json['duration_minutes'] as num?)?.toInt(),
      bufferMinutes: (json['buffer_minutes'] as num?)?.toInt(),
      timingMode: json['timing_mode']?.toString(),
      allowConcurrent:
          json['allow_concurrent'] is bool
              ? json['allow_concurrent'] as bool
              : null,
    );
  }

  Map<String, dynamic> toJson() {
    final config = pricingConfig;
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'name': name,
      'description': description,
      'cost': cost,
      'price': price,
      'pricing_type': pricingType,
      'pricing_method': config.method.value,
      'unit_name': config.unitName,
      'unit_price':
          config.method == ServicePricingMethod.unitBased ? config.price : null,
      'enable_scheduling': enableScheduling,
      'requires_scheduling': enableScheduling,
      'status': serviceStatusEnum.value,
      'is_active': serviceStatusEnum == ServiceStatus.available,
      'created_by_user_id': createdByUserId,
      'allowed_statuses': allowedStatuses.map((s) => s.toJson()).toList(),
      'categories': categories ?? [],
      'department_uuids': effectiveDepartmentUuids,
      'set_custom_price': setCustomPrice,
      'use_multiple_prices': useMultiplePrices,
      'prices_list': pricesList?.map((p) => p.toJson()).toList() ?? [],
      'allow_discount': allowDiscount,
      // Sent even when empty, so turning the service back on clears it.
      'unavailable_reason': unavailableReason,
      'attendant_uuids': attendantUuids ?? [],
      'duration_minutes': durationMinutes,
      'buffer_minutes': bufferMinutes,
      if (timingMode != null) 'timing_mode': timingMode,
      if (allowConcurrent != null) 'allow_concurrent': allowConcurrent,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  ServiceModel copyWith({
    String? uuid,
    int? shopId,
    String? name,
    String? description,
    bool clearDescription = false,
    String? serviceCode,
    String? image,
    double? cost,
    double? price,
    int? pricingType,
    bool? requiresScheduling,
    bool? allowDiscount,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? startDate,
    DateTime? end,
    int? quantity,
    String? comment,
    String? status,
    String? pricingMethod,
    String? unitName,
    double? unitPrice,
    bool? enableScheduling,
    String? createdByUserId,
    List<dynamic>? allowedStatusesRaw,
    List<String>? categories,
    List<String>? departmentUuids,
    bool? setCustomPrice,
    bool? useMultiplePrices,
    List<ProductPricesClass>? pricesList,
    String? unavailableReason,
    bool clearUnavailableReason = false,
    List<String>? attendantUuids,
    int? durationMinutes,
    bool clearDuration = false,
    int? bufferMinutes,
    String? timingMode,
    bool? allowConcurrent,
  }) {
    return ServiceModel(
      uuid: uuid ?? this.uuid,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      description:
          clearDescription ? null : (description ?? this.description),
      serviceCode: serviceCode ?? this.serviceCode,
      image: image ?? this.image,
      cost: cost ?? this.cost,
      price: price ?? this.price,
      pricingType: pricingType ?? this.pricingType,
      requiresScheduling: requiresScheduling ?? this.requiresScheduling,
      allowDiscount: allowDiscount ?? this.allowDiscount,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      startDate: startDate ?? this.startDate,
      end: end ?? this.end,
      quantity: quantity ?? this.quantity,
      comment: comment ?? this.comment,
      status: status ?? this.status,
      pricingMethod: pricingMethod ?? this.pricingMethod,
      unitName: unitName ?? this.unitName,
      unitPrice: unitPrice ?? this.unitPrice,
      enableScheduling: enableScheduling ?? this.enableScheduling,
      createdByUserId: createdByUserId ?? this.createdByUserId,
      allowedStatusesRaw: allowedStatusesRaw ?? this.allowedStatusesRaw,
      categories: categories ?? this.categories,
      departmentUuids: departmentUuids ?? this.departmentUuids,
      setCustomPrice: setCustomPrice ?? this.setCustomPrice,
      useMultiplePrices: useMultiplePrices ?? this.useMultiplePrices,
      pricesList: pricesList ?? this.pricesList,
      unavailableReason:
          clearUnavailableReason
              ? null
              : (unavailableReason ?? this.unavailableReason),
      attendantUuids: attendantUuids ?? this.attendantUuids,
      durationMinutes:
          clearDuration ? null : (durationMinutes ?? this.durationMinutes),
      bufferMinutes: bufferMinutes ?? this.bufferMinutes,
      timingMode: timingMode ?? this.timingMode,
      allowConcurrent: allowConcurrent ?? this.allowConcurrent,
    );
  }

  // The cart line snapshot; serviceCartProduct is the one mapper.
  TempProductClass toTempProduct({
    Map<String, dynamic>? details,
    String? assignedStaffId,
    String? assignedStaffName,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    return serviceCartProduct(this)
      ..startDate = startDate
      ..endDate = endDate;
  }
}
