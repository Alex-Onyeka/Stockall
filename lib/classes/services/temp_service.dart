import 'package:hive/hive.dart';
import 'package:stockall/classes/temp_product_class/temp_product_class.dart';
import 'package:stockall/classes/temp_product_class/units_class/product_units_class.dart';

part 'temp_service.g.dart';

@HiveType(typeId: 155)
class ServiceModel extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  int shopId;

  @HiveField(2)
  String name;

  @HiveField(3)
  String? description;

  @HiveField(4)
  String? serviceCode;

  @HiveField(5)
  String? category;

  @HiveField(6)
  String? image;

  @HiveField(7)
  String? staffId;

  @HiveField(8)
  String? staffName;

  @HiveField(9)
  String? departmentId;

  @HiveField(10)
  String? departmentName;

  @HiveField(11)
  double cost;

  @HiveField(12)
  double price;

  @HiveField(13)
  int pricingType; // 0: Fixed, 1: Hourly, 2: Daily, 3: Custom

  @HiveField(14)
  int duration;

  @HiveField(15)
  int durationUnit; // 0: Minutes, 1: Hours, 2: Days

  @HiveField(16)
  bool requiresScheduling;

  @HiveField(17)
  bool allowOverlapping;

  @HiveField(18)
  int locationType; // 0: Business premises, 1: Customer location, 2: Online, 3: Other

  @HiveField(19)
  String? location;

  @HiveField(20)
  String? address;

  @HiveField(21)
  bool isTaxable;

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

  ServiceModel({
    required this.uuid,
    required this.shopId,
    required this.name,
    this.description,
    this.serviceCode,
    this.category,
    this.image,
    this.staffId,
    this.staffName,
    this.departmentId,
    this.departmentName,
    this.cost = 0.0,
    this.price = 0.0,
    this.pricingType = 0,
    this.duration = 0,
    this.durationUnit = 0,
    this.requiresScheduling = false,
    this.allowOverlapping = false,
    this.locationType = 0,
    this.location,
    this.address,
    this.isTaxable = false,
    this.allowDiscount = true,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
    this.startDate,
    this.end,
    this.quantity,
    this.comment,
  });

  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    return ServiceModel(
      uuid: json['uuid']?.toString() ?? '',
      shopId: json['shop_id'] is int
          ? json['shop_id']
          : int.tryParse(json['shop_id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? '',
      description: json['description']?.toString(),
      serviceCode: json['service_code']?.toString(),
      category: json['category']?.toString(),
      image: json['image']?.toString(),
      staffId: json['staff_id']?.toString(),
      staffName: json['staff_name']?.toString(),
      departmentId: json['department_id']?.toString(),
      departmentName: json['department_name']?.toString(),
      cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      pricingType: (json['pricing_type'] as num?)?.toInt() ?? 0,
      duration: (json['duration'] as num?)?.toInt() ?? 0,
      durationUnit: (json['duration_unit'] as num?)?.toInt() ?? 0,
      requiresScheduling: json['requires_scheduling'] == true,
      allowOverlapping: json['allow_overlapping'] == true,
      locationType: (json['location_type'] as num?)?.toInt() ?? 0,
      location: json['location']?.toString(),
      address: json['address']?.toString(),
      isTaxable: json['is_taxable'] == true,
      allowDiscount: json['allow_discount'] != false,
      isActive: json['is_active'] != false,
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
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uuid': uuid,
      'shop_id': shopId,
      'name': name,
      'description': description,
      'service_code': serviceCode,
      'category': category,
      'image': image,
      'staff_id': staffId,
      'staff_name': staffName,
      'department_id': departmentId,
      'department_name': departmentName,
      'cost': cost,
      'price': price,
      'pricing_type': pricingType,
      'duration': duration,
      'duration_unit': durationUnit,
      'requires_scheduling': requiresScheduling,
      'allow_overlapping': allowOverlapping,
      'location_type': locationType,
      'location': location,
      'address': address,
      'is_taxable': isTaxable,
      'allow_discount': allowDiscount,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'start_date': startDate?.toIso8601String(),
      'end': end?.toIso8601String(),
      'quantity': quantity,
      'comment': comment,
    };
  }

  TempProductClass toTempProduct({
    Map<String, dynamic>? details,
    String? assignedStaffId,
    String? assignedStaffName,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final primaryUnit = ProductUnitsClass(
      uuid: 'unit-$uuid',
      staffUuid: '',
      createdAt: DateTime.now(),
      staffName: '',
      conversion: 1.0,
      name: 'Service',
      isPrimary: true,
      productUuid: uuid,
    );
    return TempProductClass(
      uuid: uuid,
      name: name,
      shopId: shopId,
      barcode: serviceCode,
      category: category,
      unit: 'Service',
      isRefundable: false,
      costPrice: cost,
      sellingPrice: price,
      discount: allowDiscount ? 0.0 : null,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.end,
      setCustomPrice: pricingType == 3,
      departmentName: departmentName ?? '',
      departmentUuid: departmentId ?? '',
      isManaged: false,
      groupUnit: '',
      qttyPerGroup: 1.0,
      wholeSalePrice: 0.0,
      storageUuid: '',
      categories: [],
      useGroupUnit: false,
      unitsList: [primaryUnit],
      pricesList: [],
      widthDimension: 0.0,
      heightDimension: 0.0,
      manageSalesWastage: false,
    );
  }
}

